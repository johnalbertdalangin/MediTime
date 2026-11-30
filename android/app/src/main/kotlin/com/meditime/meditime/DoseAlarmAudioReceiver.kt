package com.meditime.meditime

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

class DoseAlarmAudioReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action == DoseAlarmAudioScheduler.ACTION_FIRE) {
            DoseAlarmAudioScheduler.startPlayback(context,
                intent.getIntExtra("alarm_id", 0), intent.getStringExtra("dose_payload"))
        }
    }
}

/** AlarmManager entries do not survive a reboot. Restore future sound events
 * when Android restarts or the APK is upgraded. */
class DoseAlarmAudioBootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action == Intent.ACTION_BOOT_COMPLETED ||
            intent.action == Intent.ACTION_MY_PACKAGE_REPLACED) {
            DoseAlarmAudioScheduler.restoreAfterBoot(context)
        }
    }
}

/** A dedicated Stop sound action; never logs a medication as Skipped/Taken. */
class DoseAlarmStopReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        DoseAlarmAudioScheduler.stopPlayback(context)
    }
}
