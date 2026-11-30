package com.meditime.meditime

import android.app.AlarmManager
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.util.Log
import org.json.JSONObject
import org.json.JSONArray
import java.time.OffsetDateTime

/** Native fallback for Taken and Skip on the audible alarm notification.
 * Flutter reconciles the per-dose decisions on resume/relaunch; the receiver
 * NEVER edits the account JSON directly. This also works before Dart starts. */
class DoseAlarmDecisionReceiver : BroadcastReceiver() {
    companion object {
        const val ACTION_DECISION = "com.meditime.meditime.DOSE_DECISION"
        private const val TAG = "MediTimeDoseDecision"
        private const val SESSION = "flutter.meditime_local_session_v2"
        private const val ACCOUNTS = "flutter.meditime_local_accounts_v2"
    }

    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action != ACTION_DECISION) return
        val payload = intent.getStringExtra("dose_payload") ?: return
        val status = intent.getStringExtra("dose_status") ?: return
        if (status != "taken" && status != "skipped") return
        try {
            if (!queueDecision(context, payload, status)) return
            // Only silence/dismiss after the decision was durably queued.
            // The separate Flutter notification may have a later "Missed" event
            // that must not fire after a deliberate Skip or Taken decision.
            DoseAlarmAudioScheduler.stopPlayback(context)
            cancelScheduledMissed(context, payload)
            val manager = context.getSystemService(Context.NOTIFICATION_SERVICE)
                as NotificationManager
            val id = intent.getIntExtra("alarm_id", -1)
            if (id >= 0) manager.cancel(id)
        } catch (error: Exception) {
            Log.e(TAG, "Could not record $status. Keeping the reminder available.", error)
        }
    }

    private fun fnvHash(input: String, mask: Int): Int {
        var hash = 0x811c9dc5.toInt()
        for (character in input) {
            hash = (hash xor character.code) * 0x01000193
            hash = hash and mask
        }
        return hash
    }

    private fun marker(email: String): String =
        java.lang.Integer.toUnsignedString(fnvHash(email, -1), 16)

    private fun takenKey(email: String, medId: String, date: String, time: String): String {
        val id = fnvHash("$medId|$date|$time|Taken", 0x7fffffff)
        return "flutter.meditime_pending_taken_v21_${marker(email)}_$id"
    }

    /**
     * A native dose decision may happen while Flutter is fully closed.
     * Cancel the +60-minute Missed alarms, including their plugin persistence
     * cache, so a deliberate Skip doesn't produce a misleading Missed alert.
     * If the plugin cache format changes, the per-dose pending decisions
     * remain intact; Flutter will clean the queue at next app resume.
     */
    private fun cancelScheduledMissed(context: Context, payload: String) {
        try {
            val envelope = JSONObject(payload)
            val date = envelope.optString("date")
            val doses = envelope.optJSONArray("doses") ?: return
            val ids = mutableSetOf<Int>()
            for (i in 0 until doses.length()) {
                val d = doses.optJSONObject(i) ?: continue
                val medId = d.optString("medicationId")
                val time = d.optString("time")
                if (medId.isNotBlank() && time.isNotBlank()) {
                    ids.add(fnvHash("$medId|$date|$time|Missed", 0x7fffffff))
                }
            }
            if (ids.isEmpty()) return
            val alarms = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
            val notifications = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            for (id in ids) {
                val scheduled = Intent(context,
                    com.dexterous.flutterlocalnotifications.ScheduledNotificationReceiver::class.java)
                val pending = PendingIntent.getBroadcast(context, id, scheduled,
                    PendingIntent.FLAG_NO_CREATE or PendingIntent.FLAG_IMMUTABLE)
                if (pending != null) {
                    alarms.cancel(pending)
                    pending.cancel()
                }
                notifications.cancel(id)
            }
            // flutter_local_notifications 23.x stores one JSON array of
            // non-recurring scheduled notifications in this preference file.
            val prefs = context.getSharedPreferences("scheduled_notifications", Context.MODE_PRIVATE)
            val raw = prefs.getString("scheduled_notifications", null) ?: return
            val existing = JSONArray(raw)
            val remaining = JSONArray()
            for (i in 0 until existing.length()) {
                val item = existing.optJSONObject(i)
                if (item == null || !ids.contains(item.optInt("id", -1))) {
                    remaining.put(existing.get(i))
                }
            }
            if (!prefs.edit().putString("scheduled_notifications", remaining.toString()).commit()) {
                Log.w(TAG, "Could not persist cancelled Missed reminders")
            }
        } catch (error: Exception) {
            Log.w(TAG, "Could not cancel every future Missed reminder; Flutter will resync", error)
        }
    }

    private fun queueDecision(context: Context, payload: String, status: String): Boolean {
        val prefs = context.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
        val email = prefs.getString(SESSION, null) ?: return false
        val accountsText = prefs.getString(ACCOUNTS, null) ?: return false
        val envelope = JSONObject(payload)
        if (envelope.optInt("v") != 20 || envelope.optString("account") != marker(email)) {
            Log.w(TAG, "Notification does not belong to the active account")
            return false
        }
        val date = envelope.optString("date")
        if (!Regex("\\d{4}-\\d{2}-\\d{2}").matches(date)) return false
        val entries = envelope.optJSONArray("doses") ?: return false
        if (entries.length() == 0) return false
        val account = JSONObject(accountsText).optJSONObject(email) ?: return false
        val data = account.optJSONObject("data") ?: return false
        val medications = data.optJSONArray("medications") ?: return false
        val records = data.optJSONArray("doses")
        val editor = prefs.edit()
        var newActions = 0
        for (i in 0 until entries.length()) {
            val entry = entries.optJSONObject(i) ?: return false
            val medId = entry.optString("medicationId")
            val profileId = entry.optString("profileId")
            val time = entry.optString("time")
            if (medId.isBlank() || profileId.isBlank() ||
                !Regex("\\d{2}:\\d{2}").matches(time)) return false
            var medication: JSONObject? = null
            for (j in 0 until medications.length()) {
                val m = medications.optJSONObject(j) ?: continue
                if (m.optString("id") == medId && m.optString("profileId") == profileId &&
                    !m.optBoolean("archived", false)) {
                    medication = m
                    break
                }
            }
            val med = medication ?: return false
            var alreadyDecided = false
            if (records != null) {
                for (j in 0 until records.length()) {
                    val r = records.optJSONObject(j) ?: continue
                    if (r.optString("medicationId") == medId &&
                        r.optString("profileId") == profileId &&
                        r.optString("date") == date && r.optString("time") == time &&
                        (r.optString("status") == "taken" ||
                            r.optString("status") == "skipped")) {
                        if (r.optString("status") != status) {
                            Log.w(TAG, "Conflicting dose decision; keeping original status")
                            return false
                        }
                        alreadyDecided = true
                        break
                    }
                }
            }
            if (alreadyDecided) continue
            val key = takenKey(email, medId, date, time)
            if (prefs.contains(key)) {
                val previous = try {
                    JSONObject(prefs.getString(key, "") ?: "")
                } catch (_: Exception) { return false }
                if (previous.optString("status") != status) {
                    Log.w(TAG, "Opposite dose decision already queued")
                    return false
                }
                continue
            }
            val record = JSONObject()
                .put("medicationId", medId).put("profileId", profileId)
                .put("date", date).put("time", time).put("status", status)
                .put("medicationName", med.optString("name"))
                .put("medicationDosage", med.optString("dosage"))
                .put("recordedAt", OffsetDateTime.now().toString())
            editor.putString(key, record.toString())
            newActions++
        }
        // If this was already decided (a second tap), it is safe to silence
        // the duplicate notification; if new writes fail, DO NOT dismiss it.
        return if (newActions == 0) true else editor.commit()
    }
}
