package com.pawfolio.pawfolio

import android.content.ActivityNotFoundException
import android.content.Intent
import android.provider.CalendarContract
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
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
        // The other side is lib/calendar.dart.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "pawfolio/calendar")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "add" -> result.success(addToCalendar(call))
                    else -> result.notImplemented()
                }
            }
    }

    /** Opens a new event, filled in. False without a calendar app to show it. */
    private fun addToCalendar(call: MethodCall): Boolean {
        val event = Intent(Intent.ACTION_INSERT, CalendarContract.Events.CONTENT_URI)
            .putExtra(CalendarContract.Events.TITLE, call.argument<String>("title"))
            .putExtra(CalendarContract.Events.EVENT_LOCATION, call.argument<String>("place"))
            .putExtra(CalendarContract.Events.DESCRIPTION, call.argument<String>("notes"))
            .putExtra(CalendarContract.EXTRA_EVENT_BEGIN_TIME, call.argument<Long>("start"))
            .putExtra(CalendarContract.EXTRA_EVENT_ALL_DAY, call.argument<Boolean>("all_day"))
        return try {
            startActivity(event)
            true
        } catch (_: ActivityNotFoundException) {
            false
        }
    }
}
