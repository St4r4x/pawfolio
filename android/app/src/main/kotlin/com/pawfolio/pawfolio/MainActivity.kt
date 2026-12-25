package com.pawfolio.pawfolio

import android.content.ActivityNotFoundException
import android.content.Intent
import android.provider.CalendarContract
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File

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
        // The other side is lib/app_installer.dart.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "pawfolio/updates")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "install" -> {
                        openInstaller(File(call.arguments as String))
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun openInstaller(app: File) = startActivity(
        Intent(Intent.ACTION_VIEW)
            .setDataAndType(
                FileProvider.getUriForFile(this, "$packageName.updates", app),
                "application/vnd.android.package-archive",
            )
            .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION),
    )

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
