package com.tonecam.tonecam

import android.content.ClipData
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.media.AudioManager
import android.media.MediaActionSound
import android.os.Bundle
import android.view.WindowManager
import androidx.core.content.ContextCompat
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    private var shutterSound: MediaActionSound? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        try {
            shutterSound = MediaActionSound().apply {
                load(MediaActionSound.SHUTTER_CLICK)
            }
        } catch (_: Exception) {
            shutterSound = null
        }
    }

    override fun onDestroy() {
        try {
            shutterSound?.release()
        } catch (_: Exception) {
        }
        shutterSound = null
        super.onDestroy()
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "com.tonecam.tonecam/camera_hardware"
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "setScreenBrightness" -> {
                    val brightness = (call.argument<Double>("brightness") ?: -1.0).toFloat()
                    runOnUiThread {
                        val lp = window.attributes
                        lp.screenBrightness = if (brightness < 0f) {
                            WindowManager.LayoutParams.BRIGHTNESS_OVERRIDE_NONE
                        } else {
                            brightness.coerceIn(0.01f, 1.0f)
                        }
                        window.attributes = lp
                    }
                    result.success(null)
                }

                "playShutterSound" -> {
                    try {
                        val audioManager =
                            getSystemService(Context.AUDIO_SERVICE) as? AudioManager
                        if (audioManager != null &&
                            audioManager.ringerMode == AudioManager.RINGER_MODE_NORMAL
                        ) {
                            shutterSound?.play(MediaActionSound.SHUTTER_CLICK)
                        }
                    } catch (_: Exception) {
                    }
                    result.success(null)
                }

                "startBackgroundExport" -> {
                    try {
                        val intent = Intent(this, ExportForegroundService::class.java)
                            .setAction(ExportForegroundService.ACTION_START)
                        ContextCompat.startForegroundService(this, intent)
                        result.success(true)
                    } catch (_: Exception) {
                        result.success(false)
                    }
                }

                "stopBackgroundExport" -> {
                    try {
                        val intent = Intent(this, ExportForegroundService::class.java)
                            .setAction(ExportForegroundService.ACTION_STOP)
                        startService(intent)
                        result.success(true)
                    } catch (_: Exception) {
                        try {
                            stopService(Intent(this, ExportForegroundService::class.java))
                        } catch (_: Exception) {
                        }
                        result.success(false)
                    }
                }

                else -> result.notImplemented()
            }
        }

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "com.tonecam.tonecam/social_share"
        ).setMethodCallHandler { call, result ->
            if (call.method != "shareImage") {
                result.notImplemented()
                return@setMethodCallHandler
            }

            val filePath = call.argument<String>("filePath")
            val packages = call.argument<List<String>>("packages") ?: emptyList()
            val chooserTitle = call.argument<String>("chooserTitle") ?: "Bagikan foto"

            if (filePath.isNullOrBlank()) {
                result.error("INVALID_ARGS", "Path file kosong.", null)
                return@setMethodCallHandler
            }

            try {
                val file = File(filePath)
                if (!file.exists()) {
                    result.error("FILE_NOT_FOUND", "File share tidak ditemukan.", null)
                    return@setMethodCallHandler
                }

                val uri = FileProvider.getUriForFile(
                    this,
                    "$packageName.fileprovider",
                    file
                )

                var launchedPackage: String? = null
                for (pkg in packages) {
                    val directIntent = Intent(Intent.ACTION_SEND).apply {
                        type = "image/jpeg"
                        putExtra(Intent.EXTRA_STREAM, uri)
                        clipData = ClipData.newRawUri("ToneCam", uri)
                        setPackage(pkg)
                        addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                    }
                    @Suppress("DEPRECATION")
                    val resolved = packageManager.resolveActivity(
                        directIntent,
                        PackageManager.MATCH_DEFAULT_ONLY
                    )
                    if (resolved != null) {
                        grantUriPermission(
                            pkg,
                            uri,
                            Intent.FLAG_GRANT_READ_URI_PERMISSION
                        )
                        startActivity(directIntent)
                        launchedPackage = pkg
                        break
                    }
                }

                if (launchedPackage != null) {
                    result.success("shared")
                } else {
                    val shareIntent = Intent(Intent.ACTION_SEND).apply {
                        type = "image/jpeg"
                        putExtra(Intent.EXTRA_STREAM, uri)
                        clipData = ClipData.newRawUri("ToneCam", uri)
                        addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                    }
                    val chooser = Intent.createChooser(shareIntent, chooserTitle).apply {
                        addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                    }
                    startActivity(chooser)
                    result.success("chooser")
                }
            } catch (e: Exception) {
                result.error(
                    "SHARE_ERROR",
                    e.localizedMessage ?: "Gagal membagikan foto.",
                    null
                )
            }
        }
    }
}
