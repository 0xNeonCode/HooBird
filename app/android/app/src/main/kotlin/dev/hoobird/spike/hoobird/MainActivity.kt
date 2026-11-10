package dev.hoobird.spike.hoobird

import android.Manifest
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.content.ContentValues
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.provider.MediaStore
import android.provider.Settings
import android.util.Log
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var permissionResult: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        Log.i("HooBirdVoice", "channel ready")
        val messenger = flutterEngine.dartExecutor.binaryMessenger
        MethodChannel(messenger, "dev.hoobird.spike.hoobird/notify").setMethodCallHandler { call, result ->
            when (call.method) {
                "lockscreen" -> {
                    val hide = call.argument<Boolean>("hideContent") ?: true
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                        val manager = getSystemService(NotificationManager::class.java)
                        val channel =
                            NotificationChannel(
                                "hoobird.messages",
                                "Nachrichten",
                                NotificationManager.IMPORTANCE_DEFAULT,
                            )
                        channel.lockscreenVisibility =
                            if (hide) Notification.VISIBILITY_SECRET else Notification.VISIBILITY_PRIVATE
                        channel.description =
                            "HooBird stellt in dieser Fassung keine Push-Nachricht zu. Die Sperrbildschirm-Sichtbarkeit ist nur vorgemerkt."
                        manager.createNotificationChannel(channel)
                    }
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
        MethodChannel(messenger, "dev.hoobird.spike.hoobird/media").setMethodCallHandler { call, result ->
            when (call.method) {
                "saveJpeg" -> saveJpeg(call.argument<ByteArray>("bytes"), result)
                "shareJpeg" -> shareJpeg(call.argument<ByteArray>("bytes"), result)
                else -> result.notImplemented()
            }
        }
        MethodChannel(messenger, "dev.hoobird.spike.hoobird/voice").setMethodCallHandler { call, result ->
            when (call.method) {
                "permission" -> requestMic(result)
                "openSettings" -> {
                    val intent = Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS)
                    intent.data = Uri.parse("package:$packageName")
                    startActivity(intent)
                    result.success(null)
                }
                "log" -> {
                    Log.i("HooBirdVoice", "ui ${call.argument<String>("message")}")
                    result.success(null)
                }
                "sdk" -> result.success(Build.VERSION.SDK_INT)
                "analyze" -> {
                    val path = call.argument<String>("path")
                    val buckets = call.argument<Int>("buckets") ?: 64
                    if (path.isNullOrEmpty()) {
                        result.error("analyze_failed", "Kein Pfad.", null)
                    } else {
                        Thread {
                            val report = VoiceAnalyzer.analyze(path, buckets)
                            runOnUiThread { result.success(report) }
                        }.start()
                    }
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun requestMic(result: MethodChannel.Result) {
        val granted = checkSelfPermission(Manifest.permission.RECORD_AUDIO) == PackageManager.PERMISSION_GRANTED
        if (granted) {
            result.success("granted")
            return
        }
        if (permissionResult != null) {
            result.error("permission_busy", "Eine Berechtigungsfrage läuft schon.", null)
            return
        }
        permissionResult = result
        requestPermissions(arrayOf(Manifest.permission.RECORD_AUDIO), 4101)
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode != 4101) return
        val granted = grantResults.isNotEmpty() && grantResults[0] == PackageManager.PERMISSION_GRANTED
        val askAgain = shouldShowRequestPermissionRationale(Manifest.permission.RECORD_AUDIO)
        val status =
            when {
                granted -> "granted"
                askAgain -> "denied"
                else -> "blocked"
            }
        permissionResult?.success(status)
        permissionResult = null
    }

    override fun onResume() {
        super.onResume()
        Log.i("HooBirdVoice", "onResume")
    }

    override fun onPause() {
        Log.i("HooBirdVoice", "onPause")
        super.onPause()
    }

    private fun saveJpeg(bytes: ByteArray?, result: MethodChannel.Result) {
        if (bytes == null || bytes.isEmpty()) {
            result.error("save_failed", "Das Bild ist leer.", null)
            return
        }
        try {
            val name = "hoobird-${System.currentTimeMillis()}.jpg"
            val values =
                ContentValues().apply {
                    put(MediaStore.Images.Media.DISPLAY_NAME, name)
                    put(MediaStore.Images.Media.MIME_TYPE, "image/jpeg")
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                        put(MediaStore.Images.Media.RELATIVE_PATH, Environment.DIRECTORY_PICTURES + "/HooBird")
                        put(MediaStore.Images.Media.IS_PENDING, 1)
                    }
                }
            val uri =
                contentResolver.insert(MediaStore.Images.Media.EXTERNAL_CONTENT_URI, values)
                    ?: throw IllegalStateException("Speichern wurde abgelehnt.")
            contentResolver.openOutputStream(uri)?.use { it.write(bytes) }
                ?: throw IllegalStateException("Speichern wurde abgelehnt.")
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                values.clear()
                values.put(MediaStore.Images.Media.IS_PENDING, 0)
                contentResolver.update(uri, values, null, null)
            }
            result.success(null)
        } catch (exc: Exception) {
            result.error("save_failed", exc.message ?: "Speichern ist fehlgeschlagen.", null)
        }
    }

    private fun shareJpeg(bytes: ByteArray?, result: MethodChannel.Result) {
        if (bytes == null || bytes.isEmpty()) {
            result.error("share_failed", "Das Bild ist leer.", null)
            return
        }
        try {
            val dir = java.io.File(cacheDir, "images")
            dir.mkdirs()
            val file = java.io.File(dir, "hoobird-share.jpg")
            file.writeBytes(bytes)
            val uri = FileProvider.getUriForFile(this, "$packageName.files", file)
            val send =
                Intent(Intent.ACTION_SEND).apply {
                    type = "image/jpeg"
                    putExtra(Intent.EXTRA_STREAM, uri)
                    addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                }
            startActivity(Intent.createChooser(send, "Bild teilen"))
            result.success(null)
        } catch (exc: Exception) {
            result.error("share_failed", exc.message ?: "Teilen ist fehlgeschlagen.", null)
        }
    }

    override fun onDestroy() {
        permissionResult?.error("permission_cancelled", "Die Aktivität wurde geschlossen.", null)
        permissionResult = null
        super.onDestroy()
    }
}
