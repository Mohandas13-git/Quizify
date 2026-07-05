package com.bmsce.quizify

import android.view.WindowManager
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import android.content.pm.ApplicationInfo
import android.content.pm.PackageManager
import android.os.Build
import java.security.MessageDigest
import java.util.Base64

class MainActivity: FlutterActivity() {
    private val CHANNEL = "com.bmsce.quizify/integrity"

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // Block screenshots only in release builds (allows demo mirroring in debug)
        val isDebuggable = (applicationInfo.flags and ApplicationInfo.FLAG_DEBUGGABLE) != 0
        if (!isDebuggable) {
            window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
            if (call.method == "getAppSignature") {
                try {
                    val signature = getSignature()
                    result.success(signature)
                } catch (e: Exception) {
                    result.error("UNAVAILABLE", "Signature not available.", e.message)
                }
            } else {
                result.notImplemented()
            }
        }
    }

    private fun getSignature(): String? {
        val packageManager = packageManager
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            val packageInfo = packageManager.getPackageInfo(packageName, PackageManager.GET_SIGNING_CERTIFICATES)
            val signatures = packageInfo.signingInfo?.apkContentsSigners
            signatures?.get(0)?.toCharsString()
        } else {
            @Suppress("DEPRECATION")
            val packageInfo = packageManager.getPackageInfo(packageName, PackageManager.GET_SIGNATURES)
            @Suppress("DEPRECATION")
            val signatures = packageInfo.signatures
            signatures?.get(0)?.toCharsString()
        }
    }
}
