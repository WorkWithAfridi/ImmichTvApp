package com.workwithafridi.immichtv

import android.content.ActivityNotFoundException
import android.content.Intent
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "immichtv/system_screensaver",
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "openSettings" -> result.success(openScreensaverSettings())
                else -> result.notImplemented()
            }
        }
    }

    /** Some TVs hide the screensaver picker; report false instead of failing. */
    private fun openScreensaverSettings(): Boolean = try {
        startActivity(Intent(Settings.ACTION_DREAM_SETTINGS))
        true
    } catch (_: ActivityNotFoundException) {
        false
    } catch (_: SecurityException) {
        false
    }
}
