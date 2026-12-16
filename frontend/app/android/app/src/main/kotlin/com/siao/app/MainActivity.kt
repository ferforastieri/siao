package com.siao.app

import android.Manifest
import android.app.DownloadManager
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Environment
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private fun startApkDownload(url: String): Boolean {
        val uri = Uri.parse(url)
        if (uri.scheme != "https" || uri.host != "github.com") {
            return false
        }
        val path = uri.path ?: return false
        if (!path.startsWith("/ferforastieri/siao/releases/") ||
            !path.lowercase().endsWith(".apk")
        ) {
            return false
        }
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q &&
            ContextCompat.checkSelfPermission(
                this,
                Manifest.permission.WRITE_EXTERNAL_STORAGE,
            ) != PackageManager.PERMISSION_GRANTED
        ) {
            return false
        }
        val fileName = "siao-update-${System.currentTimeMillis()}.apk"
        return try {
            val request = DownloadManager.Request(uri)
                .setTitle("Atualização do Sião")
                .setDescription("Baixando o APK mais recente do GitHub.")
                .setNotificationVisibility(
                    DownloadManager.Request.VISIBILITY_VISIBLE_NOTIFY_COMPLETED,
                )
                .setMimeType("application/vnd.android.package-archive")
                .setAllowedOverMetered(true)
                .setAllowedOverRoaming(false)
                .setDestinationInExternalPublicDir(
                    Environment.DIRECTORY_DOWNLOADS,
                    fileName,
                )
            val manager = getSystemService(Context.DOWNLOAD_SERVICE) as DownloadManager
            val id = manager.enqueue(request)
            id >= 0
        } catch (_: Throwable) {
            false
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.siao.app/update")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "downloadApk" -> {
                        val url = call.argument<String>("url")
                        if (url.isNullOrBlank()) {
                            result.error("invalid_args", "URL de atualização inválida.", null)
                            return@setMethodCallHandler
                        }
                        result.success(startApkDownload(url))
                    }
                    else -> result.notImplemented()
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, BackgroundLocationService.CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "start" -> {
                        val token = call.argument<String>("token")
                        val apiBaseUrl = call.argument<String>("apiBaseUrl")
                        if (token.isNullOrBlank() || apiBaseUrl.isNullOrBlank()) {
                            result.error("invalid_args", "Token e API base são obrigatórios.", null)
                            return@setMethodCallHandler
                        }
                        BackgroundLocationService.saveConfig(this, token, apiBaseUrl)
                        val intent = Intent(this, BackgroundLocationService::class.java)
                            .setAction(BackgroundLocationService.ACTION_START)
                        try {
                            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                                startForegroundService(intent)
                            } else {
                                startService(intent)
                            }
                        } catch (error: Throwable) {
                            BackgroundLocationService.clearConfig(this)
                            result.error(
                                "start_failed",
                                error.message ?: "Não foi possível iniciar a localização.",
                                null,
                            )
                            return@setMethodCallHandler
                        }
                        result.success(true)
                    }
                    "stop" -> {
                        BackgroundLocationService.clearConfig(this)
                        val intent = Intent(this, BackgroundLocationService::class.java)
                            .setAction(BackgroundLocationService.ACTION_STOP)
                        startService(intent)
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }
    }
}
