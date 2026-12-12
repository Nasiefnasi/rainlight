package com.example.rainlight_application

import java.io.File
import java.io.IOException
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val marker = File(noBackupFilesDir, "rainlight-install-initialized")
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "rainlight/install_state")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "isFreshInstall" -> result.success(!marker.exists())
                    "markInitialized" -> {
                        try {
                            marker.createNewFile()
                            result.success(null)
                        } catch (error: IOException) {
                            result.error("install_marker", error.message, null)
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }
}
