package com.pawfolio.pawfolio

import android.content.Context
import android.os.Handler
import android.os.Looper
import io.flutter.FlutterInjector
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.dart.DartExecutor.DartEntrypoint
import io.flutter.plugin.common.MethodChannel

/** Android gives a widget, or an alarm, a minute, app start included. */
private const val TIMEOUT_MILLIS = 30_000L

private val main = Handler(Looper.getMainLooper())

/** What is left to ask, once the first one has answered. Empty when nothing is going on. */
private val questions = ArrayDeque<() -> Unit>()

/**
 * Has the Dart side do [method] with [subject], whether the app is open or not, then hands over
 * what it answers, or null without an answer. See the listen method of lib/reminders_widget.dart.
 *
 * One at a time, and by the app itself when it is open: started twice, it would renew the
 * session twice, and one of the two would be signed out. Otherwise it is started without a screen.
 */
internal fun askApp(context: Context, method: String, subject: String?, onAnswer: (Any?) -> Unit) {
    main.post {
        questions.addLast {
            ask(context, method, subject) {
                onAnswer(it)
                questions.removeFirst()
                questions.firstOrNull()?.invoke()
            }
        }
        if (questions.size == 1) questions.first().invoke()
    }
}

private fun ask(context: Context, method: String, subject: String?, onAnswer: (Any?) -> Unit) {
    var engine: FlutterEngine? = null
    var isOver = false
    fun answer(outcome: Any?) {
        if (isOver) return
        isOver = true
        engine?.destroy()
        onAnswer(outcome)
    }
    main.postDelayed({ answer(null) }, TIMEOUT_MILLIS)

    fun ask(app: MethodChannel) = app.invokeMethod(
        method,
        subject,
        object : MethodChannel.Result {
            // Later: the engine can't be destroyed in the middle of its own answer.
            override fun success(result: Any?) {
                main.post { answer(result) }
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
            DartEntrypoint(FlutterInjector.instance().flutterLoader().findAppBundlePath(), "closedAppMain"),
        )
    }
}
