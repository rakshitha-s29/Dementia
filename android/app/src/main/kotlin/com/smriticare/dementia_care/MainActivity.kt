package com.smriticare.dementia_care

import android.content.Intent
import android.nfc.NfcAdapter
import android.os.Bundle
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

// FlutterFragmentActivity: Health Connect's permission screen needs a
// ComponentActivity to return its result.
class MainActivity : FlutterFragmentActivity() {
    /** The cogne tag link that opened the app, until the app takes it. */
    private var launchTagUri: String? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "cogne/nfc_launch")
            .setMethodCallHandler { call, result ->
                if (call.method == "take") {
                    result.success(launchTagUri)
                    launchTagUri = null
                } else {
                    result.notImplemented()
                }
            }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        remember(intent)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        remember(intent)
    }

    /** A tapped tag (cogne://tag/{id}) that opened or reopened the app. */
    private fun remember(intent: Intent?) {
        val action = intent?.action
        if (action == NfcAdapter.ACTION_NDEF_DISCOVERED || action == Intent.ACTION_VIEW) {
            val uri = intent.data?.toString()
            if (uri != null && uri.startsWith("cogne://tag/")) launchTagUri = uri
        }
    }
}
