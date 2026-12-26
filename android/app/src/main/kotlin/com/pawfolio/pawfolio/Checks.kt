package com.pawfolio.pawfolio

import android.app.AlarmManager
import android.app.PendingIntent
import android.app.job.JobInfo
import android.app.job.JobParameters
import android.app.job.JobScheduler
import android.app.job.JobService
import android.content.BroadcastReceiver
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.os.Build

private const val STORE = "checks"
private const val AT = "at"
private const val CHECK = "com.pawfolio.pawfolio.CHECK"
private const val SENDING = 1
private const val DAY_MILLIS = 24 * 60 * 60 * 1000L

/**
 * Has the app look, while it is closed, at what the household did: right before the phone
 * announces something, which may be done already. lib/notices.dart says when.
 */
class CheckReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action == CHECK) {
            // The app plans the next one itself. This is in case it can't be reached.
            planCheck(context, System.currentTimeMillis() + DAY_MILLIS)
            val broadcast = goAsync()
            askApp(context.applicationContext, "check", null) { broadcast.finish() }
        } else {
            // The phone was restarted, or the app updated: Android has forgotten its alarms.
            val at = context.getSharedPreferences(STORE, Context.MODE_PRIVATE).getLong(AT, 0)
            if (at > System.currentTimeMillis()) setAlarm(context, at)
        }
    }
}

/** Sends what was noted without a connection as soon as there is one, the app being closed. */
class SendingService : JobService() {
    override fun onStartJob(job: JobParameters): Boolean {
        askApp(applicationContext, "check", null) { isAllSent -> jobFinished(job, isAllSent != true) }
        return true
    }

    /** The connection is gone again. */
    override fun onStopJob(job: JobParameters) = true
}

/** Replaces the check planned before by one at the time [at]. None when it is null. */
internal fun planCheck(context: Context, at: Long?) {
    val store = context.getSharedPreferences(STORE, Context.MODE_PRIVATE).edit()
    if (at == null) {
        store.remove(AT).apply()
        context.getSystemService(AlarmManager::class.java).cancel(checkIntent(context))
    } else {
        store.putLong(AT, at).apply()
        setAlarm(context, at)
    }
}

internal fun sendOnceConnected(context: Context) {
    val jobs = context.getSystemService(JobScheduler::class.java)
    // Planned again while it runs, it would be stopped.
    if (jobs.getPendingJob(SENDING) != null) return
    jobs.schedule(
        JobInfo.Builder(SENDING, ComponentName(context, SendingService::class.java))
            .setRequiredNetworkType(JobInfo.NETWORK_TYPE_ANY)
            .setPersisted(true)
            .build(),
    )
}

/** On time when Android lets it: any later, the phone would announce it first. */
private fun setAlarm(context: Context, at: Long) {
    val alarms = context.getSystemService(AlarmManager::class.java)
    val intent = checkIntent(context)
    if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S || alarms.canScheduleExactAlarms()) {
        alarms.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, intent)
    } else {
        alarms.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, intent)
    }
}

private fun checkIntent(context: Context) = PendingIntent.getBroadcast(
    context,
    0,
    Intent(context, CheckReceiver::class.java).setAction(CHECK),
    PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
)
