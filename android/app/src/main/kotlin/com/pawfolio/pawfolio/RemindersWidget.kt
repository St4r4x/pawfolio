package com.pawfolio.pawfolio

import android.app.AlarmManager
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.view.View
import android.widget.RemoteViews
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.time.LocalDate
import java.time.LocalDateTime
import java.time.ZoneId
import java.time.format.DateTimeFormatter
import java.time.temporal.ChronoUnit
import java.util.Locale
import org.json.JSONArray
import org.json.JSONObject

private const val STORE = "reminders_widget"
private const val REMINDERS = "reminders"
private const val NEW_DAY = "com.pawfolio.pawfolio.NEW_DAY"
private const val TAP = "com.pawfolio.pawfolio.TAP"

/** What the button tapped is about, in words that only the Dart side reads. */
private const val SUBJECT = "com.pawfolio.pawfolio.SUBJECT"

/** How long a button waits to be tapped again. */
private const val ASKED_MILLIS = 5000L

/** How long it says what went wrong. */
private const val FAILED_MILLIS = 10_000L

/** What the title and the margins take, then each reminder, in dp. */
private const val FRAME_HEIGHT = 60
private const val ROW_HEIGHT = 44
private const val MAX_ROWS = 6

/** Any narrower, a button would leave no room to say what it is about. */
private const val MIN_WIDTH_WITH_BUTTONS = 200

/**
 * The next reminders, on the phone's home screen. The app leaves them here each time they change;
 * how far away each one is gets worked out here, every day, whether the app is opened or not.
 *
 * What a tap is enough for is noted without opening the app, by ClosedApp.kt. A first tap only
 * asks, as a home screen is easily touched by mistake.
 */
class RemindersWidget : AppWidgetProvider() {
    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        when (intent.action) {
            NEW_DAY -> refresh(context)
            TAP -> intent.getStringExtra(SUBJECT)?.let { onTap(context.applicationContext, it) }
        }
    }

    private fun onTap(context: Context, subject: String) {
        when (tapped) {
            Tapped(subject, Step.ASKED) -> {
                show(context, Tapped(subject, Step.SAVING))
                val broadcast = goAsync()
                askApp(context, "tick", subject) { outcome ->
                    show(
                        context,
                        when (outcome) {
                            "done" -> null
                            "offline" -> Tapped(subject, Step.OFFLINE)
                            else -> Tapped(subject, Step.FAILED)
                        },
                    )
                    broadcast.finish()
                }
            }
            Tapped(subject, Step.SAVING) -> Unit
            else -> show(context, Tapped(subject, Step.ASKED))
        }
    }

    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        ids.forEach { draw(context, manager, it) }
        waitForChange(context)
    }

    override fun onAppWidgetOptionsChanged(
        context: Context,
        manager: AppWidgetManager,
        id: Int,
        options: Bundle,
    ) = draw(context, manager, id)

    override fun onDisabled(context: Context) {
        context.getSystemService(AlarmManager::class.java).cancel(newDayIntent(context))
    }

    companion object {
        /** What the app on screen, or out of sight, listens to. Null while it is closed. */
        var app: MethodChannel? = null

        /**
         * The other side is lib/reminders_widget.dart. [onReady] is called once it listens, and
         * tells it which reminder the app was opened for, if any.
         */
        fun channel(
            messenger: BinaryMessenger,
            context: Context,
            onReady: (MethodChannel) -> String?,
        ): MethodChannel {
            val channel = MethodChannel(messenger, "pawfolio/reminders_widget")
            channel.setMethodCallHandler { call, result ->
                when (call.method) {
                    "show" -> {
                        keep(context, call.arguments as String?)
                        result.success(null)
                    }
                    "checkAt" -> {
                        planCheck(context, (call.arguments as Number?)?.toLong())
                        result.success(null)
                    }
                    "sendOnceConnected" -> {
                        sendOnceConnected(context)
                        result.success(null)
                    }
                    "canAdd" -> result.success(canAdd(context))
                    "add" -> result.success(add(context))
                    "ready" -> result.success(onReady(channel))
                    else -> result.notImplemented()
                }
            }
            return channel
        }

        /** The reminder that [intent] opens the app for, once: it may be delivered again. */
        fun takeSubject(intent: Intent): String? {
            if (intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY != 0) return null
            return intent.getStringExtra(SUBJECT)?.also { intent.removeExtra(SUBJECT) }
        }

        /** Keeps [reminders], a list in JSON, and shows it. Null once signed out. */
        private fun keep(context: Context, reminders: String?) {
            context.getSharedPreferences(STORE, Context.MODE_PRIVATE)
                .edit()
                .putString(REMINDERS, reminders)
                .apply()
            refresh(context)
        }

        private fun canAdd(context: Context) =
            Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
                AppWidgetManager.getInstance(context).isRequestPinAppWidgetSupported

        /** Has the phone offer to put the widget on its home screen. */
        private fun add(context: Context) =
            canAdd(context) &&
                AppWidgetManager.getInstance(context)
                    .requestPinAppWidget(ComponentName(context, RemindersWidget::class.java), null, null)
    }
}

private fun refresh(context: Context) {
    val manager = AppWidgetManager.getInstance(context) ?: return
    val ids = manager.getAppWidgetIds(ComponentName(context, RemindersWidget::class.java))
    if (ids.isEmpty()) return
    ids.forEach { draw(context, manager, it) }
    waitForChange(context)
}

private enum class Step { ASKED, SAVING, OFFLINE, FAILED }

private data class Tapped(val subject: String, val step: Step)

/** The last button tapped, and what it says since. Forgotten with the process: it asks again. */
private var tapped: Tapped? = null
private val later = Handler(Looper.getMainLooper())

private fun show(context: Context, state: Tapped?) {
    later.removeCallbacksAndMessages(null)
    tapped = state
    refresh(context)
    if (state != null && state.step != Step.SAVING) {
        val delay = if (state.step == Step.ASKED) ASKED_MILLIS else FAILED_MILLIS
        later.postDelayed({ show(context, null) }, delay)
    }
}

private fun newDayIntent(context: Context) = PendingIntent.getBroadcast(
    context,
    0,
    Intent(context, RemindersWidget::class.java).setAction(NEW_DAY),
    PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
)

/**
 * "Demain" becomes "aujourd'hui" at midnight, or when the phone is next used. In between, it is
 * time for a dose, or too late.
 */
private fun waitForChange(context: Context) {
    val now = LocalDateTime.now()
    val doses = storedReminders(context).orEmpty().flatMap { it.doses }
    val next = doses.flatMap { listOf(it.ready, it.until) }
        .plus(now.toLocalDate().plusDays(1).atStartOfDay())
        .filter { it.isAfter(now) }
        .min()
    context.getSystemService(AlarmManager::class.java).setWindow(
        AlarmManager.RTC,
        next.atZone(ZoneId.systemDefault()).toInstant().toEpochMilli(),
        // The shortest there is since Android 12.
        10 * 60 * 1000L,
        newDayIntent(context),
    )
}

/** One of the next doses of a treatment, to be noted from [ready] on, and too late at [until]. */
private class NextDose(
    val date: LocalDate,
    val time: String,
    val subject: String,
    val ready: LocalDateTime,
    val until: LocalDateTime,
)

private data class Reminder(
    val label: String,
    val pet: String,
    val date: LocalDate,
    /** "8 h 30", when an appointment or a dose has one. */
    val time: String?,
    val isAppointment: Boolean,
    /** Whether it is still only to be done a few days later, rather than late. */
    val canWait: Boolean,
    /** "8 h et 20 h", for a treatment given over several days until [lastDay], if it has one. */
    val daily: String?,
    /** "un jour sur deux", when that isn't every day. */
    val days: String?,
    val lastDay: LocalDate?,
    /** The next ones of that treatment. */
    val doses: List<NextDose>,
    /** What its button says. Null when nothing can be done about it, or not yet. */
    val button: String?,
    /** Whether that button is all it takes, without opening the app. */
    val oneTap: Boolean,
    val subject: String?,
    /** Whether [days] is all there is to say about when it is given. */
    val isUnsure: Boolean = false,
) {
    /** What it has become by [now]. Null once it is over. */
    fun at(now: LocalDateTime): Reminder? {
        val today = now.toLocalDate()
        // Too late for one dose, the next one takes its place.
        doses.firstOrNull { it.until.isAfter(now) }?.let { dose ->
            return copy(
                date = dose.date,
                time = dose.time,
                subject = dose.subject,
                button = button.takeUnless { dose.ready.isAfter(now) },
            )
        }
        return when {
            isAppointment -> takeUnless { date.isBefore(today) }
            // The app hasn't been opened for days: which dose comes next is not known any more.
            daily != null && lastDay?.isBefore(today) == true -> null
            daily != null && date.isBefore(today) ->
                copy(date = today, time = daily, button = null, isUnsure = days != null)
            else -> copy(button = button.takeUnless { daily != null || date.isAfter(today) })
        }
    }
}

private fun JSONObject.text(name: String) = if (isNull(name)) null else getString(name)

/** What the app left. Null when signed out. */
private fun storedReminders(context: Context): List<Reminder>? {
    val stored = context.getSharedPreferences(STORE, Context.MODE_PRIVATE)
        .getString(REMINDERS, null) ?: return null
    val rows = JSONArray(stored)
    return List(rows.length()) { index ->
        val row = rows.getJSONObject(index)
        Reminder(
            label = row.getString("label"),
            pet = row.getString("pet"),
            date = LocalDate.parse(row.getString("date")),
            time = row.text("time"),
            isAppointment = row.getBoolean("appointment"),
            canWait = row.optBoolean("can_wait"),
            daily = row.text("daily"),
            days = row.text("days"),
            lastDay = row.text("last_day")?.let(LocalDate::parse),
            // Those left by an older version of the app have none of what follows.
            doses = row.optJSONArray("doses")?.let { doses ->
                List(doses.length()) { number ->
                    val dose = doses.getJSONObject(number)
                    NextDose(
                        date = LocalDate.parse(dose.getString("date")),
                        time = dose.getString("time"),
                        subject = dose.getString("subject"),
                        ready = LocalDateTime.parse(dose.getString("ready")),
                        until = LocalDateTime.parse(dose.getString("until")),
                    )
                }
            }.orEmpty(),
            button = row.text("button"),
            oneTap = row.optBoolean("one_tap"),
            subject = row.text("subject"),
        )
    }
}

private fun draw(context: Context, manager: AppWidgetManager, id: Int) {
    val now = LocalDateTime.now()
    val reminders = storedReminders(context)
        ?.mapNotNull { it.at(now) }
        ?.sortedBy { if (it.canWait) maxOf(it.date, now.toLocalDate()) else it.date }
    val views = RemoteViews(context.packageName, R.layout.reminders_widget)
    views.setOnClickPendingIntent(
        android.R.id.background,
        PendingIntent.getActivity(context, 0, openApp(context), PendingIntent.FLAG_IMMUTABLE),
    )

    // Portrait: the widest it gets is on its side.
    val options = manager.getAppWidgetOptions(id)
    val height = options
        .getInt(AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT, FRAME_HEIGHT + 2 * ROW_HEIGHT)
    // Zero for the launchers that don't tell.
    val width = options.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH)
    val hasButtons = width == 0 || width >= MIN_WIDTH_WITH_BUTTONS
    val room = ((height - FRAME_HEIGHT) / ROW_HEIGHT).coerceIn(1, MAX_ROWS)
    val shown = reminders.orEmpty().take(room)
    val left = reminders.orEmpty().size - shown.size

    views.removeAllViews(R.id.reminders)
    shown.forEach { views.addView(R.id.reminders, row(context, it, now.toLocalDate(), hasButtons)) }
    views.setTextViewText(
        R.id.more,
        if (left == 0) "" else context.resources.getQuantityString(R.plurals.widget_more, left, left),
    )
    views.setTextViewText(
        R.id.message,
        context.getString(if (reminders == null) R.string.widget_signed_out else R.string.widget_empty),
    )
    views.setViewVisibility(R.id.message, if (shown.isEmpty()) View.VISIBLE else View.GONE)
    manager.updateAppWidget(id, views)
}

/**
 * As the launcher does: the app comes back where it was left. Opened in any other way, it would
 * be there twice among the recent ones.
 */
private fun openApp(context: Context) = Intent(context, MainActivity::class.java)
    .setAction(Intent.ACTION_MAIN)
    .addCategory(Intent.CATEGORY_LAUNCHER)
    .setFlags(Intent.FLAG_ACTIVITY_NEW_TASK)

private fun row(
    context: Context,
    reminder: Reminder,
    today: LocalDate,
    hasButtons: Boolean,
): RemoteViews {
    val days = ChronoUnit.DAYS.between(today, reminder.date).toInt()
    // One text for each color, so that the phone picks the light or dark one itself. A booked
    // visit has nothing urgent about it, nor does a dose or a care before its time.
    val due = when {
        reminder.isAppointment || days > 7 -> R.id.due_later
        reminder.canWait && days > 0 -> R.id.due_later
        reminder.daily != null && reminder.button == null -> R.id.due_later
        days < 0 && !reminder.canWait -> R.id.due_late
        else -> R.id.due_soon
    }
    return RemoteViews(context.packageName, R.layout.reminders_widget_row).apply {
        setTextViewText(R.id.label, reminder.label)
        val step = tapped?.takeIf { it.subject == reminder.subject }?.step
        when (step) {
            Step.SAVING -> setTextViewText(R.id.pet, context.getString(R.string.widget_saving))
            Step.OFFLINE, Step.FAILED -> {
                val message =
                    if (step == Step.OFFLINE) R.string.widget_offline else R.string.widget_failed
                setTextViewText(R.id.due_late, context.getString(message))
                setViewVisibility(R.id.due_late, View.VISIBLE)
            }
            else -> {
                setTextViewText(R.id.pet, "${reminder.pet} · ")
                val day = when {
                    reminder.isUnsure -> reminder.days
                    days == -1 && reminder.daily != null -> "hier"
                    days < 0 && reminder.canWait ->
                        if (days == -1) "prévu hier" else "prévu il y a ${-days} jours"
                    else -> dueLabel(days, reminder.date)
                }
                setTextViewText(due, day + reminder.time?.let { " à $it" }.orEmpty())
                setViewVisibility(due, View.VISIBLE)
            }
        }
        if (hasButtons && reminder.button != null && reminder.subject != null && step != Step.SAVING) {
            showButton(context, reminder, reminder.button, reminder.subject, step == Step.ASKED)
        }
    }
}

private fun RemoteViews.showButton(
    context: Context,
    reminder: Reminder,
    text: String,
    subject: String,
    isAsking: Boolean,
) {
    // One view for each look, for the same reason as above.
    val view = if (isAsking) R.id.confirm else R.id.button
    if (!isAsking) setTextViewText(view, text)
    setViewVisibility(view, View.VISIBLE)
    setViewVisibility(R.id.action, View.VISIBLE)
    setContentDescription(
        R.id.action,
        context.getString(
            if (isAsking) R.string.widget_confirm_label else R.string.widget_button_label,
            text,
            reminder.label,
            reminder.pet,
        ),
    )
    val flags = PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
    setOnClickPendingIntent(
        R.id.action,
        if (reminder.oneTap) {
            val tap = Intent(context, RemindersWidget::class.java)
                .setAction(TAP)
                .putExtra(SUBJECT, subject)
            PendingIntent.getBroadcast(context, subject.hashCode(), tap, flags)
        } else {
            val open = openApp(context).putExtra(SUBJECT, subject)
            PendingIntent.getActivity(context, subject.hashCode(), open, flags)
        },
    )
}

/** In the words of the app's own screens. */
private fun dueLabel(days: Int, date: LocalDate) = when {
    days == -1 -> "1 jour de retard"
    days < 0 -> "${-days} jours de retard"
    days == 0 -> "aujourd'hui"
    days == 1 -> "demain"
    days <= 30 -> "dans $days jours"
    else -> {
        val day = if (date.dayOfMonth == 1) "1er" else "${date.dayOfMonth}"
        "$day ${date.format(DateTimeFormatter.ofPattern("MMM", Locale.FRENCH))}"
    }
}
