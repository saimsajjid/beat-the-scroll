package com.cui.beat_the_scroll

import android.content.ActivityNotFoundException
import android.content.Intent
import android.net.Uri
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.cui.beat_the_scroll/maps")
            .setMethodCallHandler { call, result ->
                if (call.method == "openDirections") {
                    val lat = call.argument<Double>("lat")
                    val lon = call.argument<Double>("lon")
                    val label = call.argument<String>("label") ?: "Study Spot"
                    if (lat == null || lon == null) {
                        result.success(false)
                        return@setMethodCallHandler
                    }
                    result.success(launchDirections(lat, lon, label))
                } else {
                    result.notImplemented()
                }
            }
    }

    private fun launchDirections(lat: Double, lon: Double, label: String): Boolean {
        val candidates = listOf(
            Uri.parse("https://www.google.com/maps/dir/?api=1&destination=$lat,$lon"),
            Uri.parse("geo:$lat,$lon?q=$lat,$lon(${Uri.encode(label)})")
        )
        for (uri in candidates) {
            val intent = Intent(Intent.ACTION_VIEW, uri).apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            if (intent.resolveActivity(packageManager) != null) {
                try {
                    startActivity(intent)
                    return true
                } catch (_: ActivityNotFoundException) {
                    // Try next candidate
                }
            }
        }
        return false
    }
}
