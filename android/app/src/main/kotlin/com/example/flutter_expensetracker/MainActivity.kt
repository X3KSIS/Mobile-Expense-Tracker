package com.example.flutter_expensetracker

import android.content.Intent
import android.net.Uri
import android.os.PowerManager
import android.provider.Settings
import android.view.WindowManager
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

// A FragmentActivity so local_auth can show the fingerprint or PIN prompt.
class MainActivity : FlutterFragmentActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger

        // Privacy screen: hides the app's content in recent apps and blocks
        // screenshots while it is on (a preference in the app).
        MethodChannel(messenger, "expense_tracker/privacy")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "setSecure" -> {
                        if (call.arguments == true) {
                            window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
                        } else {
                            window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
                        }
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }

        // Battery: whether the phone may stop the app in the background
        // (which would miss payment messages), and asking it not to.
        MethodChannel(messenger, "expense_tracker/battery")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "isUnrestricted" -> result.success(isUnrestricted())
                    "requestUnrestricted" -> {
                        requestUnrestricted()
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun isUnrestricted(): Boolean {
        val power = getSystemService(POWER_SERVICE) as PowerManager
        return power.isIgnoringBatteryOptimizations(packageName)
    }

    private fun requestUnrestricted() {
        val ask = Intent(
            Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS,
            Uri.parse("package:$packageName"),
        )
        try {
            startActivity(ask)
        } catch (e: Exception) {
            // Some phones hide that dialog: open the battery list instead.
            try {
                startActivity(Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS))
            } catch (ignored: Exception) {
                startActivity(
                    Intent(
                        Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                        Uri.parse("package:$packageName"),
                    ),
                )
            }
        }
    }
}
