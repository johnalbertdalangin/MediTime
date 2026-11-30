package com.meditime.meditime

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Intent
import android.content.Context
import android.media.AudioAttributes
import android.media.MediaPlayer
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.util.Log
import java.io.File

/** Plays one 30-second alarm as app-owned audio rather than an uncancellable
 * 30-second Android notification sound. Android may limit service launching. */
class DoseAlarmPlayerService : Service() {
    companion object {
        private const val CHANNEL_ID = "meditime_alarm_playback_controls_v238"
        private const val NOTIFICATION_ID = 1987301
        private const val TAG = "MediTimeAlarmPlayer"
        @Volatile var isPlaying = false
            private set
    }

    private var mediaPlayer: MediaPlayer? = null
    private val handler = Handler(Looper.getMainLooper())
    private val deadline = Runnable { stopSelf() }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent?.action != DoseAlarmAudioScheduler.ACTION_FIRE) {
            stopSelf()
            return START_NOT_STICKY
        }
        try {
            showStopControl(intent.getIntExtra("alarm_id", 0),
                intent.getStringExtra("dose_payload"))
            stopAudio()
            val player = MediaPlayer()
            player.setAudioAttributes(AudioAttributes.Builder()
                .setUsage(AudioAttributes.USAGE_ALARM)
                .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION).build())
            // Android may compress raw resources in some build variants.
            // Copy to the app's private cache so playback always has a real file.
            val file = File(cacheDir, "meditime_30s_alarm.wav")
            if (!file.exists() || file.length() < 960_000L) {
                resources.openRawResource(R.raw.meditime_dose_30s).use { input ->
                    file.outputStream().use { output -> input.copyTo(output) }
                }
            }
            player.setDataSource(file.absolutePath)
            player.isLooping = false
            player.setOnCompletionListener { stopSelf() }
            player.prepare()
            mediaPlayer = player
            player.start()
            isPlaying = true
            handler.removeCallbacks(deadline)
            handler.postDelayed(deadline, 30_500L)
        } catch (error: Exception) {
            Log.w(TAG, "Unable to start medication alarm sound", error)
            stopSelf()
        }
        return START_NOT_STICKY
    }

    private fun showStopControl(alarmId: Int, payload: String?) {
        val manager = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(CHANNEL_ID,
                "Alarm playback controls", NotificationManager.IMPORTANCE_HIGH)
            channel.description = "Record Taken/Skipped or stop medication alarm playback"
            channel.setSound(null, null)
            channel.enableVibration(false)
            manager.createNotificationChannel(channel)
        }
        val stop = PendingIntent.getBroadcast(this, 1987302,
            Intent(this, DoseAlarmStopReceiver::class.java),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        val open = PendingIntent.getActivity(this, 1987303,
            Intent(this, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
            }, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        // Unlike earlier editions, this is also an actionable medication alarm:
        // the loud foreground-service notification now includes Taken/Skip.
        val doseCount = try {
            org.json.JSONObject(payload ?: "").optJSONArray("doses")?.length() ?: 0
        } catch (_: Exception) { 0 }
        fun decisionIntent(status: String, index: Int): PendingIntent {
            val i = Intent(this, DoseAlarmDecisionReceiver::class.java).apply {
                action = DoseAlarmDecisionReceiver.ACTION_DECISION
                data = android.net.Uri.parse("meditime-decision://$alarmId/$status")
                putExtra("alarm_id", alarmId)
                putExtra("dose_payload", payload)
                putExtra("dose_status", status)
            }
            return PendingIntent.getBroadcast(this, alarmId * 2 + index, i,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        }
        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(this, CHANNEL_ID)
        } else {
            Notification.Builder(this)
        }
        val notification = builder
            .setSmallIcon(R.drawable.ic_medication)
            .setContentTitle("Medication alarm")
            .setContentText(if (doseCount > 0) "Record Taken or Skipped. Stop sound only silences."
                else "Tap Stop sound to silence the alarm.")
            .setContentIntent(open)
            .setCategory(Notification.CATEGORY_ALARM)
            .setPriority(Notification.PRIORITY_HIGH)
            .setOngoing(true)
            .setAutoCancel(false)
        if (doseCount > 0) {
            notification.addAction(android.R.drawable.checkbox_on_background,
                if (doseCount == 1) "Mark taken" else "Mark all taken",
                decisionIntent("taken", 1))
            notification.addAction(android.R.drawable.ic_menu_close_clear_cancel,
                if (doseCount == 1) "Skip dose" else "Skip all doses",
                decisionIntent("skipped", 2))
        }
        notification.addAction(android.R.drawable.ic_media_pause, "Stop sound", stop)
        val built = notification.build()
        startForeground(NOTIFICATION_ID, built)
    }

    private fun stopAudio() {
        isPlaying = false
        handler.removeCallbacks(deadline)
        mediaPlayer?.setOnCompletionListener(null)
        try { mediaPlayer?.stop() } catch (_: Exception) {}
        try { mediaPlayer?.release() } catch (_: Exception) {}
        mediaPlayer = null
    }

    override fun onDestroy() {
        stopAudio()
        super.onDestroy()
    }
}
