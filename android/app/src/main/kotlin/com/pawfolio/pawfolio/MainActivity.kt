package com.pawfolio.pawfolio

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // The other side is lib/reminders_widget.dart.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "pawfolio/reminders_widget")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "show" -> {
                        RemindersWidget.show(this, call.arguments as String?)
                        result.success(null)
                    }
                    "canAdd" -> result.success(RemindersWidget.canAdd(this))
                    "add" -> result.success(RemindersWidget.add(this))
                    else -> result.notImplemented()
                }
            }
    }
}
