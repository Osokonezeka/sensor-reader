package com.osokonezeka.sensor_reader

import android.content.Intent
import android.net.Uri
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    companion object {
        private const val PLATFORM_CHANNEL = "sensor_reader/platform"
        private const val METHOD_OPEN_BATTERY_SETTINGS = "openBatteryOptimizationSettings"
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            PLATFORM_CHANNEL,
        ).setMethodCallHandler { call, result ->
            if (call.method == METHOD_OPEN_BATTERY_SETTINGS) {
                val opened = openBatteryOptimizationSettings()
                if (opened) {
                    result.success(true)
                } else {
                    result.error(
                        "UNAVAILABLE",
                        "Could not open battery optimization settings.",
                        null,
                    )
                }
            } else {
                result.notImplemented()
            }
        }
    }

    private fun openBatteryOptimizationSettings(): Boolean {
        val batteryIntent = Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS)
        if (batteryIntent.resolveActivity(packageManager) != null) {
            return try {
                startActivity(batteryIntent)
                true
            } catch (_: Exception) {
                openAppDetailsSettings()
            }
        }
        return openAppDetailsSettings()
    }

    private fun openAppDetailsSettings(): Boolean {
        val appDetailsIntent = Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS).apply {
            data = Uri.fromParts("package", packageName, null)
        }
        return try {
            startActivity(appDetailsIntent)
            true
        } catch (_: Exception) {
            false
        }
    }
}
