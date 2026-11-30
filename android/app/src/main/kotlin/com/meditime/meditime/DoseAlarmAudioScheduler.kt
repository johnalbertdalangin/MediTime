package com.meditime.meditime

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Build
import android.util.Log

/** Schedules short-lived, independently stoppable alarm playback. Flutter
 * continues to own the actual medication notification and its dose actions. */
object DoseAlarmAudioScheduler {
    private const val PREFS = "meditime_native_alarm_audio_v238"
    private const val IDS = "scheduled_ids"
    private const val TAG = "MediTimeAlarmAudio"
    const val ACTION_FIRE = "com.meditime.meditime.AUDIO_FIRE"
    const val ACTION_STOP = "com.meditime.meditime.AUDIO_STOP"

    private fun intent(context: Context, id: Int, payload: String? = null): Intent =
        Intent(context, DoseAlarmAudioReceiver::class.java).apply {
            action = ACTION_FIRE
            putExtra("alarm_id", id)
            if (!payload.isNullOrEmpty()) putExtra("dose_payload", payload)
            data = android.net.Uri.parse("meditime-audio://scheduled/$id")
        }

    private fun pending(context: Context, id: Int, payload: String? = null): PendingIntent =
        PendingIntent.getBroadcast(context, id, intent(context, id, payload),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)

    private fun manager(context: Context) =
        context.getSystemService(Context.ALARM_SERVICE) as AlarmManager

    private fun schedule(context: Context, id: Int, atMillis: Long, payload: String? = null) {
        val alarm = manager(context)
        val operation = pending(context, id, payload)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S && !alarm.canScheduleExactAlarms()) {
            alarm.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, atMillis, operation)
        } else if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            alarm.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, atMillis, operation)
        } else {
            alarm.setExact(AlarmManager.RTC_WAKEUP, atMillis, operation)
        }
    }

    /** Sync up to the next 100 accepted audio events. Keep capacity for
     * Flutter notifications and NEVER remember an event that failed. */
    fun sync(context: Context, entries: List<*>): Int {
        val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        val previous = prefs.getStringSet(IDS, emptySet())?.toSet() ?: emptySet()
        val wanted = linkedMapOf<String, Pair<Long, String>>()
        for (raw in entries) {
            val entry = raw as? Map<*, *> ?: continue
            val id = (entry["id"] as? Number)?.toInt() ?: continue
            val at = (entry["at"] as? Number)?.toLong() ?: continue
            if (at <= System.currentTimeMillis() || wanted.size >= 100) continue
            wanted[id.toString()] = at to ((entry["payload"] as? String) ?: "")
        }
        val editor = prefs.edit()
        val accepted = mutableSetOf<String>()
        for (old in previous - wanted.keys) {
            val oldId = old.toIntOrNull() ?: continue
            manager(context).cancel(pending(context, oldId))
            editor.remove("at_$oldId")
            editor.remove("payload_$oldId")
        }
        for ((idString, plan) in wanted) {
            val id = idString.toInt()
            val (at, payload) = plan
            if (prefs.getLong("at_$id", -1) == at &&
                prefs.getString("payload_$id", "") == payload &&
                previous.contains(idString)) {
                accepted.add(idString)
                continue
            }
            try {
                schedule(context, id, at, payload)
                editor.putLong("at_$id", at)
                editor.putString("payload_$id", payload)
                accepted.add(idString)
            } catch (error: Exception) {
                Log.w(TAG, "Unable to schedule audio alarm $id", error)
                editor.remove("at_$id")
                editor.remove("payload_$id")
            }
        }
        editor.putStringSet(IDS, accepted).apply()
        return accepted.size
    }

    /** Test alarm is intentionally not part of the managed medication queue. */
    fun scheduleTest(context: Context, at: Long) {
        schedule(context, 1987101, at)
    }

    fun restoreAfterBoot(context: Context) {
        val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        val ids = prefs.getStringSet(IDS, emptySet())?.toSet() ?: emptySet()
        val now = System.currentTimeMillis()
        for (value in ids) {
            val id = value.toIntOrNull() ?: continue
            val at = prefs.getLong("at_$id", -1)
            if (at <= now) continue
            try { schedule(context, id, at, prefs.getString("payload_$id", "")) }
            catch (error: Exception) { Log.w(TAG, "Unable to restore audio alarm $id", error) }
        }
    }

    fun startPlayback(context: Context, id: Int, payload: String? = null) {
        val intent = Intent(context, DoseAlarmPlayerService::class.java).apply {
            action = ACTION_FIRE
            putExtra("alarm_id", id)
            if (!payload.isNullOrEmpty()) putExtra("dose_payload", payload)
        }
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                context.startForegroundService(intent)
            } else {
                context.startService(intent)
            }
        } catch (error: Exception) {
            // The normal Flutter reminder still sounds its short chime on
            // devices that deny background foreground-service launches.
            Log.w(TAG, "Alarm playback restricted by Android", error)
        }
    }

    fun stopPlayback(context: Context) {
        context.stopService(Intent(context, DoseAlarmPlayerService::class.java))
    }
}
