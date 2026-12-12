package com.codefest.clockme

import android.content.pm.ApplicationInfo
import android.os.Debug
import android.view.WindowManager
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterFragmentActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "setSecure" -> {
                        val secure = call.argument<Boolean>("secure")
                        if (secure == null) {
                            result.error("bad_args", "Missing secure flag", null)
                            return@setMethodCallHandler
                        }
                        if (secure) {
                            window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
                        } else {
                            window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
                        }
                        result.success(null)
                    }
                    "integrity" -> {
                        val debuggable =
                            (applicationInfo.flags and ApplicationInfo.FLAG_DEBUGGABLE) != 0
                        result.success(
                            mapOf(
                                "debuggerConnected" to Debug.isDebuggerConnected(),
                                "waitingForDebugger" to Debug.waitingForDebugger(),
                                "debuggable" to debuggable,
                            ),
                        )
                    }
                    else -> result.notImplemented()
                }
            }
    }

    companion object {
        private const val CHANNEL = "com.codefest.clockme/hardening"
    }
}
