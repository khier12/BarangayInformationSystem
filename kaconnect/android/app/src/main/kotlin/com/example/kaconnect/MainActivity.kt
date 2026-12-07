package com.example.kaconnect

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.graphics.Color
import android.net.Uri
import android.os.Build
import android.os.Process
import android.provider.Settings
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    private val updaterChannel = "com.example.kaconnect/updater"
    private val notificationsChannel = "com.example.kaconnect/notifications"

    override fun getInitialRoute(): String? {
        if (intent?.data?.scheme == "kaconnect") {
            return "/"
        }
        return super.getInitialRoute()
    }

    override fun onNewIntent(intent: Intent) {
        if (intent.data?.scheme == "kaconnect") {
            setIntent(intent)
            return
        }
        super.onNewIntent(intent)
    }

    private fun ensureNotificationChannels() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val manager = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager

        val urgent = NotificationChannel(
            "kaconnect_urgent_alerts",
            "Emergency & Walang Pasok Alerts",
            NotificationManager.IMPORTANCE_HIGH
        ).apply {
            description = "Automatic Barangay Kay-Anlog class suspension, PAGASA heat, Taal Vog, and earthquake alerts."
            enableVibration(true)
            enableLights(true)
            lightColor = Color.parseColor("#A32828")
            lockscreenVisibility = Notification.VISIBILITY_PUBLIC
        }

        val updates = NotificationChannel(
            "kaconnect_updates",
            "Barangay Request & Report Updates",
            NotificationManager.IMPORTANCE_HIGH
        ).apply {
            description = "Status updates for certificates, Maya / PayPal payments, blotters, and Online Sumbong reports."
            enableVibration(true)
            enableLights(true)
            lightColor = Color.parseColor("#276747")
            lockscreenVisibility = Notification.VISIBILITY_PUBLIC
        }

        manager.createNotificationChannel(urgent)
        manager.createNotificationChannel(updates)
    }

    private fun showForegroundNotification(title: String, body: String, channelId: String, urgent: Boolean) {
        ensureNotificationChannels()

        val launchIntent = Intent(this, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        val pendingFlags = PendingIntent.FLAG_UPDATE_CURRENT or
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) PendingIntent.FLAG_IMMUTABLE else 0
        val pendingIntent = PendingIntent.getActivity(this, 0, launchIntent, pendingFlags)

        val resolvedChannel = if (channelId.isNotBlank()) channelId else if (urgent) "kaconnect_urgent_alerts" else "kaconnect_updates"
        val accentColor = Color.parseColor(if (urgent) "#A32828" else "#276747")

        val notification = NotificationCompat.Builder(this, resolvedChannel)
            .setSmallIcon(R.mipmap.ic_launcher)
            .setColor(accentColor)
            .setContentTitle(title)
            .setContentText(body)
            .setStyle(NotificationCompat.BigTextStyle().bigText(body))
            .setPriority(if (urgent) NotificationCompat.PRIORITY_MAX else NotificationCompat.PRIORITY_HIGH)
            .setCategory(if (urgent) NotificationCompat.CATEGORY_ALARM else NotificationCompat.CATEGORY_MESSAGE)
            .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
            .setAutoCancel(true)
            .setContentIntent(pendingIntent)
            .build()

        try {
            NotificationManagerCompat.from(this).notify((System.currentTimeMillis() % 100000).toInt(), notification)
        } catch (_: SecurityException) {
            // POST_NOTIFICATIONS not granted yet on Android 13+; ignore safely.
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        ensureNotificationChannels()

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, notificationsChannel)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "ensureChannels" -> {
                        ensureNotificationChannels()
                        result.success(true)
                    }

                    "showLocalNotification" -> {
                        val title = call.argument<String>("title") ?: "Kay-Anlog Connect"
                        val body = call.argument<String>("body") ?: ""
                        val channelId = call.argument<String>("channelId") ?: "kaconnect_updates"
                        val urgent = call.argument<Boolean>("urgent") ?: false
                        showForegroundNotification(title, body, channelId, urgent)
                        result.success(true)
                    }

                    else -> result.notImplemented()
                }
            }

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
                            val phoenixIntent = Intent(this, RestartActivity::class.java).apply {
                                addFlags(
                                    Intent.FLAG_ACTIVITY_NEW_TASK or
                                        Intent.FLAG_ACTIVITY_EXCLUDE_FROM_RECENTS
                                )
                                putExtra(RestartActivity.EXTRA_MAIN_PID, Process.myPid())
                            }
                            startActivity(phoenixIntent)
                            @Suppress("DEPRECATION")
                            overridePendingTransition(0, 0)
                            finishAndRemoveTask()
                            result.success(true)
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
