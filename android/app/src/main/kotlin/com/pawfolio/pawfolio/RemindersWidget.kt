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
import android.view.View
import android.widget.RemoteViews
import java.time.LocalDate
import java.time.ZoneId
import java.time.format.DateTimeFormatter
import java.time.temporal.ChronoUnit
import java.util.Locale
import org.json.JSONArray

private const val STORE = "reminders_widget"
private const val REMINDERS = "reminders"
private const val NEW_DAY = "com.pawfolio.pawfolio.NEW_DAY"

/** What the title and the margins take, then each reminder, in dp. */
private const val FRAME_HEIGHT = 60
private const val ROW_HEIGHT = 44
private const val MAX_ROWS = 6

/**
 * The next reminders, on the phone's home screen. The app leaves them here each time they change;
 * how far away each one is gets worked out here, every day, whether the app is opened or not.
 */
class RemindersWidget : AppWidgetProvider() {
    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        if (intent.action == NEW_DAY) refresh(context)
    }

    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        ids.forEach { draw(context, manager, it) }
        waitForNewDay(context)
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
        /** Keeps [reminders], a list in JSON, and shows it. Null once signed out. */
        fun show(context: Context, reminders: String?) {
            context.getSharedPreferences(STORE, Context.MODE_PRIVATE)
                .edit()
                .putString(REMINDERS, reminders)
                .apply()
            refresh(context)
        }

        fun canAdd(context: Context) =
            Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
                AppWidgetManager.getInstance(context).isRequestPinAppWidgetSupported

        /** Has the phone offer to put the widget on its home screen. */
        fun add(context: Context) =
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
    waitForNewDay(context)
}

private fun newDayIntent(context: Context) = PendingIntent.getBroadcast(
    context,
    0,
    Intent(context, RemindersWidget::class.java).setAction(NEW_DAY),
    PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
)

/** "Demain" becomes "aujourd'hui" at midnight, or when the phone is next used. */
private fun waitForNewDay(context: Context) {
    val midnight = LocalDate.now().plusDays(1).atStartOfDay(ZoneId.systemDefault())
    context.getSystemService(AlarmManager::class.java)
        .set(AlarmManager.RTC, midnight.toInstant().toEpochMilli(), newDayIntent(context))
}

private class Reminder(
    val label: String,
    val pet: String,
    val date: LocalDate,
    /** "8 h 30", when an appointment or a dose has one. */
    val time: String?,
    val isAppointment: Boolean,
    /** "8 h et 20 h", for a treatment given every day until [lastDay], if it has one. */
    val daily: String?,
    val lastDay: LocalDate?,
) {
    /** Yesterday's dose is over, and today has its own. Null once there are none left. */
    fun on(today: LocalDate) = when {
        !date.isBefore(today) -> this
        isAppointment || (daily != null && lastDay?.isBefore(today) == true) -> null
        daily != null -> Reminder(label, pet, today, daily, isAppointment, daily, lastDay)
        else -> this
    }
}

/** What the app left, without the visits and treatments that are over. Null when signed out. */
private fun storedReminders(context: Context, today: LocalDate): List<Reminder>? {
    val stored = context.getSharedPreferences(STORE, Context.MODE_PRIVATE)
        .getString(REMINDERS, null) ?: return null
    val rows = JSONArray(stored)
    return List(rows.length()) { index ->
        val row = rows.getJSONObject(index)
        Reminder(
            label = row.getString("label"),
            pet = row.getString("pet"),
            date = LocalDate.parse(row.getString("date")),
            time = if (row.isNull("time")) null else row.getString("time"),
            isAppointment = row.getBoolean("appointment"),
            daily = if (row.isNull("daily")) null else row.getString("daily"),
            lastDay = if (row.isNull("last_day")) null else LocalDate.parse(row.getString("last_day")),
        )
    }.mapNotNull { it.on(today) }
}

private fun draw(context: Context, manager: AppWidgetManager, id: Int) {
    val today = LocalDate.now()
    val reminders = storedReminders(context, today)
    val views = RemoteViews(context.packageName, R.layout.reminders_widget)
    views.setOnClickPendingIntent(
        android.R.id.background,
        PendingIntent.getActivity(
            context,
            0,
            // As the launcher does: the app comes back where it was left.
            Intent(context, MainActivity::class.java)
                .setAction(Intent.ACTION_MAIN)
                .addCategory(Intent.CATEGORY_LAUNCHER)
                .setFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
            PendingIntent.FLAG_IMMUTABLE,
        ),
    )

    // Portrait: the widest it gets is on its side.
    val height = manager.getAppWidgetOptions(id)
        .getInt(AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT, FRAME_HEIGHT + 2 * ROW_HEIGHT)
    val room = ((height - FRAME_HEIGHT) / ROW_HEIGHT).coerceIn(1, MAX_ROWS)
    val shown = reminders.orEmpty().take(room)
    val left = reminders.orEmpty().size - shown.size

    views.removeAllViews(R.id.reminders)
    shown.forEach { views.addView(R.id.reminders, row(context, it, today)) }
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

private fun row(context: Context, reminder: Reminder, today: LocalDate): RemoteViews {
    val days = ChronoUnit.DAYS.between(today, reminder.date).toInt()
    // One text for each color, so that the phone picks the light or dark one itself. A booked
    // visit has nothing urgent about it, nor does tomorrow's dose.
    val due = when {
        reminder.isAppointment || days > 7 || (reminder.daily != null && days > 0) -> R.id.due_later
        days < 0 -> R.id.due_late
        else -> R.id.due_soon
    }
    return RemoteViews(context.packageName, R.layout.reminders_widget_row).apply {
        setTextViewText(R.id.label, reminder.label)
        setTextViewText(R.id.pet, "${reminder.pet} · ")
        setTextViewText(
            due,
            dueLabel(days, reminder.date) + reminder.time?.let { " à $it" }.orEmpty(),
        )
        setViewVisibility(due, View.VISIBLE)
    }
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
