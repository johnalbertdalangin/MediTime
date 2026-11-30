package com.meditime.meditime

import android.app.Activity
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.Settings
import java.io.ByteArrayOutputStream
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var backupResult: MethodChannel.Result? = null
    private var backupContent: String? = null
    private val saveBackupRequest = 42101
    private val openBackupRequest = 42102

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger,
            "com.meditime.meditime/alert_settings")
            .setMethodCallHandler { call, result ->
                val intent = when (call.method) {
                    "openNotificationSettings" -> {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                            Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).apply {
                                putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
                            }
                        } else {
                            appDetailsIntent()
                        }
                    }
                    "openExactAlarmSettings" -> {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                            Intent(Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM).apply {
                                data = Uri.parse("package:$packageName")
                            }
                        } else {
                            appDetailsIntent()
                        }
                    }
                    else -> {
                        result.notImplemented()
                        return@setMethodCallHandler
                    }
                }
                try {
                    startActivity(intent)
                    result.success(null)
                } catch (error: Exception) {
                    // Some manufacturers do not expose the exact settings
                    // screen; app details can still be opened as a fallback.
                    try {
                        startActivity(appDetailsIntent())
                        result.success(null)
                    } catch (fallback: Exception) {
                        result.error("SETTINGS_UNAVAILABLE", fallback.message, null)
                    }
                }
            }

        // Native 30-second alarm audio can be silenced independently of the
        // temporary Android heads-up banner. The real dose notification stays
        // available until the user records Taken or Skipped.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger,
            "com.meditime.meditime/alarm_audio")
            .setMethodCallHandler { call, result ->
                try {
                    when (call.method) {
                        "syncAlarms" -> {
                            val alarms = call.argument<List<Any>>("alarms") ?: emptyList()
                            result.success(DoseAlarmAudioScheduler.sync(this, alarms))
                        }
                        "isSoundPlaying" -> result.success(DoseAlarmPlayerService.isPlaying)
                        "stopSound" -> {
                            DoseAlarmAudioScheduler.stopPlayback(this)
                            result.success(true)
                        }
                        "playTestSound" -> {
                            DoseAlarmAudioScheduler.startPlayback(this, 1987001)
                            result.success(true)
                        }
                        "scheduleTestSound" -> {
                            val at = call.argument<Long>("at")
                            if (at == null) {
                                result.error("INVALID_TIME", "Missing alarm time", null)
                            } else {
                                DoseAlarmAudioScheduler.scheduleTest(this, at)
                                result.success(true)
                            }
                        }
                        else -> result.notImplemented()
                    }
                } catch (error: Exception) {
                    result.error("ALARM_AUDIO", error.message, null)
                }
            }

        // Android Storage Access Framework: no storage permissions or new
        // Flutter packages needed. The user explicitly chooses each file.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger,
            "com.meditime.meditime/backup")
            .setMethodCallHandler { call, result ->
                if (backupResult != null) {
                    result.error("BUSY", "Another backup operation is active", null)
                    return@setMethodCallHandler
                }
                val intent: Intent
                val request: Int
                when (call.method) {
                    "saveBackup" -> {
                        backupContent = call.argument<String>("json")
                        if (backupContent == null) {
                            result.error("BAD_DATA", "Backup is empty", null)
                            return@setMethodCallHandler
                        }
                        intent = Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
                            addCategory(Intent.CATEGORY_OPENABLE)
                            type = "application/json"
                            putExtra(Intent.EXTRA_TITLE, "MediTime_care_backup.json")
                        }
                        request = saveBackupRequest
                    }
                    "openBackup" -> {
                        backupContent = null
                        intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                            addCategory(Intent.CATEGORY_OPENABLE)
                            type = "*/*"
                            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                        }
                        request = openBackupRequest
                    }
                    else -> { result.notImplemented(); return@setMethodCallHandler }
                }
                backupResult = result
                try { startActivityForResult(intent, request) }
                catch (error: Exception) {
                    backupResult = null
                    backupContent = null
                    result.error("PICKER_FAILED", error.message, null)
                }
            }

    }

    @Deprecated("Android document picker activity result")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != saveBackupRequest && requestCode != openBackupRequest) return
        val callback = backupResult ?: return
        backupResult = null
        try {
            if (resultCode != Activity.RESULT_OK || data?.data == null) {
                callback.success(null)
                return
            }
            val uri = data.data!!
            if (requestCode == saveBackupRequest) {
                val content = backupContent ?: throw IllegalStateException("Backup not found")
                contentResolver.openOutputStream(uri, "w")?.use {
                    it.write(content.toByteArray(Charsets.UTF_8))
                    it.flush()
                } ?: throw IllegalStateException("Cannot write selected document")
                callback.success(true)
            } else {
                val stream = contentResolver.openInputStream(uri)
                    ?: throw IllegalStateException("Cannot open selected document")
                val output = ByteArrayOutputStream()
                stream.use { input ->
                    val buffer = ByteArray(32768)
                    while (true) {
                        val read = input.read(buffer)
                        if (read < 0) break
                        if (output.size() + read > 32 * 1024 * 1024) {
                            throw IllegalArgumentException("Backup exceeds 32 MB")
                        }
                        output.write(buffer, 0, read)
                    }
                }
                callback.success(output.toString(Charsets.UTF_8.name()))
            }
        } catch (error: Exception) {
            callback.error("BACKUP_IO", error.message, null)
        } finally {
            backupContent = null
        }
    }

    private fun appDetailsIntent(): Intent =
        Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS).apply {
            data = Uri.parse("package:$packageName")
        }
}
