package com.example.kaconnect

import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import kotlin.system.exitProcess

class MainActivity : FlutterActivity() {
    private val updaterChannel = "com.example.kaconnect/updater"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, updaterChannel)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getUpdateFilePath" -> {
                        try {
                            val dir = File(cacheDir, "updates")
                            if (!dir.exists()) {
                                dir.mkdirs()
                            }
                            val file = File(dir, "kaconnect-update.apk")
                            result.success(file.absolutePath)
                        } catch (e: Exception) {
                            result.error("CACHE_ERROR", e.message, null)
                        }
                    }

                    "canInstallPackages" -> {
                        val allowed = Build.VERSION.SDK_INT < Build.VERSION_CODES.O ||
                            packageManager.canRequestPackageInstalls()
                        result.success(allowed)
                    }

                    "restartApp" -> {
                        try {
                            val launchIntent = packageManager.getLaunchIntentForPackage(packageName)
                            val component = launchIntent?.component
                            if (component != null) {
                                val restartIntent = Intent.makeRestartActivityTask(component).apply {
                                    setPackage(packageName)
                                }
                                startActivity(restartIntent)
                                result.success(true)
                                Handler(Looper.getMainLooper()).postDelayed({
                                    finishAffinity()
                                    exitProcess(0)
                                }, 180L)
                            } else {
                                result.success(false)
                            }
                        } catch (e: Exception) {
                            result.error("RESTART_ERROR", e.message ?: "Unable to restart app.", null)
                        }
                    }

                    "installApk" -> {
                        val path = call.argument<String>("path")
                        if (path.isNullOrBlank()) {
                            result.error("INVALID_PATH", "APK file path is missing.", null)
                            return@setMethodCallHandler
                        }

                        val apkFile = File(path)
                        if (!apkFile.exists() || apkFile.length() <= 0L) {
                            result.error("FILE_NOT_FOUND", "Downloaded APK file could not be found.", null)
                            return@setMethodCallHandler
                        }

                        try {
                            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
                                !packageManager.canRequestPackageInstalls()
                            ) {
                                val settingsIntent = Intent(
                                    Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                                    Uri.parse("package:$packageName")
                                ).apply {
                                    addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                                }
                                startActivity(settingsIntent)
                                result.success("permission_required")
                                return@setMethodCallHandler
                            }

                            val apkUri = FileProvider.getUriForFile(
                                this,
                                "$packageName.updater.fileprovider",
                                apkFile
                            )
                            val installIntent = Intent(Intent.ACTION_VIEW).apply {
                                setDataAndType(apkUri, "application/vnd.android.package-archive")
                                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            }
                            startActivity(installIntent)
                            result.success("launched")
                        } catch (e: Exception) {
                            result.error("INSTALL_ERROR", e.message ?: "Unable to launch installer.", null)
                        }
                    }

                    else -> result.notImplemented()
                }
            }
    }
}
