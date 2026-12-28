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

/** What the actions of res/xml-v26/shortcuts.xml start with. */
private const val SHORTCUT = "com.pawfolio.pawfolio.shortcut."

class MainActivity : FlutterActivity() {
    /** Null until the app listens. */
    private var widget: MethodChannel? = null

    /** The reminder whose button, on the widget, opened the app. */
    private var subject: String? = null

    /** The same, for what was chosen by holding the app's icon down. */
    private var shortcuts: MethodChannel? = null
    private var shortcut: String? = null

    private var backups: Backups? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        // Brought back after Android closed it: what opened it was tapped long ago.
        if (savedInstanceState != null) {
            RemindersWidget.takeSubject(intent)
            takeShortcut(intent)
        }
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
        shortcut = takeShortcut(intent)
        // The other side is lib/shortcuts.dart.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "pawfolio/shortcuts").let {
            it.setMethodCallHandler { call, result ->
                when (call.method) {
                    "ready" -> {
                        shortcuts = it
                        result.success(shortcut)
                        shortcut = null
                    }
                    else -> result.notImplemented()
                }
            }
        }
        backups = Backups(this, flutterEngine.dartExecutor.binaryMessenger)
        Videos(applicationContext, flutterEngine.dartExecutor.binaryMessenger)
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

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        val chosen = data?.data.takeIf { resultCode == RESULT_OK }
        if (backups?.onActivityResult(requestCode, chosen) == true) return
        super.onActivityResult(requestCode, resultCode, data)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        RemindersWidget.takeSubject(intent)?.let {
            widget?.invokeMethod("open", it) ?: run { subject = it }
        }
        takeShortcut(intent)?.let {
            shortcuts?.invokeMethod("open", it) ?: run { shortcut = it }
        }
    }

    /** What [intent] was sent for by the app's icon, once: it stays the activity's own. */
    private fun takeShortcut(intent: Intent?): String? {
        val action = intent?.action?.takeIf { it.startsWith(SHORTCUT) } ?: return null
        intent.action = Intent.ACTION_MAIN
        return action.removePrefix(SHORTCUT)
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        // Another one may have started since.
        if (RemindersWidget.app === widget) RemindersWidget.app = null
        widget = null
        shortcuts = null
        backups = null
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
