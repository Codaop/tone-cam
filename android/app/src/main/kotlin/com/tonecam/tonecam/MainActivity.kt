package com.tonecam.tonecam

import android.content.ClipData
import android.content.Intent
import android.content.pm.PackageManager
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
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
