package com.pawfolio.pawfolio

import android.content.ActivityNotFoundException
import android.content.Intent
import android.os.Bundle
import android.provider.CalendarContract
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    /** Null until the app listens. */
    private var widget: MethodChannel? = null

    /** The reminder whose button, on the widget, opened the app. */
    private var subject: String? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        // Brought back after Android closed it: its button was tapped long ago.
        if (savedInstanceState != null) RemindersWidget.takeSubject(intent)
        super.onCreate(savedInstanceState)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        subject = RemindersWidget.takeSubject(intent)
        RemindersWidget.channel(flutterEngine.dartExecutor.binaryMessenger, applicationContext) {
            widget = it
            RemindersWidget.app = it
            subject.also { subject = null }
        }
        // The other side is lib/calendar.dart.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "pawfolio/calendar")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "add" -> result.success(addToCalendar(call))
                    else -> result.notImplemented()
                }
            }
        // The other side is lib/export/open_file.dart.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "pawfolio/documents")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "open" -> result.success(openInReader(call))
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

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        val tapped = RemindersWidget.takeSubject(intent) ?: return
        widget?.invokeMethod("open", tapped) ?: run { subject = tapped }
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        // Another one may have started since.
        if (RemindersWidget.app === widget) RemindersWidget.app = null
        widget = null
        super.cleanUpFlutterEngine(flutterEngine)
    }

    private fun openInstaller(app: File) = startActivity(
        Intent(Intent.ACTION_VIEW)
            .setDataAndType(
                FileProvider.getUriForFile(this, "$packageName.files", app),
                "application/vnd.android.package-archive",
            )
            .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION),
    )

    /** False without an app to read it with. */
    private fun openInReader(call: MethodCall): Boolean {
        val file = FileProvider.getUriForFile(
            this,
            "$packageName.files",
            File(call.argument<String>("path")!!),
            // Its own name means nothing to the user.
            call.argument<String>("name")!!,
        )
        val reader = Intent(Intent.ACTION_VIEW)
            .setDataAndType(file, call.argument<String>("type"))
            .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        return try {
            startActivity(reader)
            true
        } catch (_: ActivityNotFoundException) {
            false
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
