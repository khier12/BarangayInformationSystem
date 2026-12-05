package com.example.kaconnect

import android.app.Activity
import android.content.Intent
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.os.Process

/**
 * Isolated helper Activity running in the `:phoenix` process so the main
 * Flutter/Shorebird process can be terminated cleanly and immediately
 * relaunched from a foreground Activity without hitting Android 10-15+
 * background activity launch restrictions.
 */
class RestartActivity : Activity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)

        val oldPid = intent.getIntExtra(EXTRA_MAIN_PID, -1)
        val nextIntent = packageManager.getLaunchIntentForPackage(packageName)?.apply {
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TASK)
        }

        if (oldPid > 0 && oldPid != Process.myPid()) {
            Process.killProcess(oldPid)
        }

        Handler(Looper.getMainLooper()).postDelayed({
            if (nextIntent != null) {
                startActivity(nextIntent)
            }
            finishAndRemoveTask()
            @Suppress("DEPRECATION")
            overridePendingTransition(0, 0)
            Handler(Looper.getMainLooper()).postDelayed({
                Process.killProcess(Process.myPid())
            }, 300L)
        }, 250L)
    }

    companion object {
        const val EXTRA_MAIN_PID = "extra_main_pid"
    }
}
