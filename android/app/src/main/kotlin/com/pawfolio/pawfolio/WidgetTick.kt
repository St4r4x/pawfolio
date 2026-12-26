package com.pawfolio.pawfolio

import android.content.Context
import android.os.Handler
import android.os.Looper
import io.flutter.FlutterInjector
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.dart.DartExecutor.DartEntrypoint
import io.flutter.plugin.common.MethodChannel

/** Android gives a widget a minute, app start included. */
private const val TIMEOUT_MILLIS = 30_000L

/**
 * Has the Dart side note that [subject] is done, then says how it went: the name of a WidgetTick
 * of lib/reminders_widget.dart, or null without an answer.
 *
 * The app does it when it is open: started twice, it would renew the session twice, and one of
 * the two would be signed out. Otherwise it is started without a screen.
 */
internal fun tick(context: Context, subject: String, onAnswer: (String?) -> Unit) {
    val main = Handler(Looper.getMainLooper())
    var engine: FlutterEngine? = null
    var isOver = false
    fun answer(outcome: String?) {
        if (isOver) return
        isOver = true
        main.removeCallbacksAndMessages(null)
        onAnswer(outcome)
        engine?.destroy()
    }
    main.postDelayed({ answer(null) }, TIMEOUT_MILLIS)

    fun ask(app: MethodChannel) = app.invokeMethod(
        "tick",
        subject,
        object : MethodChannel.Result {
            // Later: the engine can't be destroyed in the middle of its own answer.
            override fun success(result: Any?) {
                main.post { answer(result as String?) }
            }

            override fun error(code: String, message: String?, details: Any?) {
                main.post { answer(null) }
            }

            override fun notImplemented() {
                main.post { answer(null) }
            }
        },
    )

    RemindersWidget.app?.let { return ask(it) }
    engine = FlutterEngine(context).also {
        RemindersWidget.channel(it.dartExecutor.binaryMessenger, context) { app ->
            ask(app)
            null
        }
        it.dartExecutor.executeDartEntrypoint(
            DartEntrypoint(FlutterInjector.instance().flutterLoader().findAppBundlePath(), "widgetMain"),
        )
    }
}
