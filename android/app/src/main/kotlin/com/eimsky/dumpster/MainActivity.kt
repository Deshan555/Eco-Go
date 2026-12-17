package com.eimsky.dumpster

import android.content.Intent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var channel: MethodChannel? = null
    private var pendingRoute: String? = null // a tapped card that started the app, until Flutter asks

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        pendingRoute = intent?.getStringExtra(LiveTripNotifications.EXTRA_ROUTE)
        channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "cmc/live_trip").apply {
            setMethodCallHandler { call, result ->
                when (call.method) {
                    "show" -> {
                        @Suppress("UNCHECKED_CAST")
                        LiveTripNotifications.show(this@MainActivity, call.arguments as Map<String, Any?>)
                        result.success(null)
                    }
                    "clear" -> {
                        LiveTripNotifications.clear(this@MainActivity)
                        result.success(null)
                    }
                    "takeRoute" -> {
                        result.success(pendingRoute)
                        pendingRoute = null
                    }
                    else -> result.notImplemented()
                }
            }
        }
    }

    // A tap on the card while the app is running: open its screen.
    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        val route = intent.getStringExtra(LiveTripNotifications.EXTRA_ROUTE) ?: return
        channel?.invokeMethod("open", route) ?: run { pendingRoute = route }
    }
}
