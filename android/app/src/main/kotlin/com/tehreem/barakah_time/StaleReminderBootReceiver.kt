package com.tehreem.barakah_time

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.util.Log
import com.dexterous.flutterlocalnotifications.ScheduledNotificationBootReceiver
import org.json.JSONArray
import java.time.LocalDateTime
import java.time.ZoneId
import java.time.ZonedDateTime

/**
 * Replaces flutter_local_notifications' boot receiver.
 *
 * After a reboot or an app update the plugin re-schedules every reminder in
 * its cache, including ones whose time already passed (their alarm was lost
 * while the phone was off, or the app was stopped by the system). Android
 * fires past alarms at once, so a whole day of adhans arrived together
 * (tester report: Fajr..Isha all at 9:00).
 *
 * This drops one-off reminders more than [GRACE_MINUTES] in the past from
 * the plugin's cache, then lets the plugin re-schedule the rest as usual.
 * Same limit as the forked plugin's ScheduledNotificationReceiver, which
 * drops alarms the system delivers late (third_party/).
 */
class StaleReminderBootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        try {
            pruneStale(context)
        } catch (e: Exception) {
            Log.w(TAG, "Could not prune past reminders", e)
        }
        ScheduledNotificationBootReceiver().onReceive(context, intent)
    }

    private fun pruneStale(context: Context) {
        // Same file and key the plugin uses for its cache.
        val prefs = context.getSharedPreferences(CACHE, Context.MODE_PRIVATE)
        val json = prefs.getString(CACHE, null) ?: return
        val all = JSONArray(json)
        val cutoff = ZonedDateTime.now().minusMinutes(GRACE_MINUTES)
        val kept = JSONArray()
        var dropped = 0
        for (i in 0 until all.length()) {
            val n = all.getJSONObject(i)
            val repeating = REPEAT_KEYS.any { n.has(it) && !n.isNull(it) }
            val date = n.optString("scheduledDateTime", "")
            val zone = n.optString("timeZoneName", "")
            val stale =
                !repeating && date.isNotEmpty() && zone.isNotEmpty() &&
                    try {
                        ZonedDateTime.of(LocalDateTime.parse(date), ZoneId.of(zone))
                            .isBefore(cutoff)
                    } catch (_: Exception) {
                        false
                    }
            if (stale) dropped++ else kept.put(n)
        }
        if (dropped > 0) {
            prefs.edit().putString(CACHE, kept.toString()).commit()
            Log.i(TAG, "Dropped $dropped past reminder(s)")
        }
    }

    private companion object {
        const val TAG = "StaleReminderBoot"
        const val CACHE = "scheduled_notifications"
        const val GRACE_MINUTES = 60L
        val REPEAT_KEYS = listOf(
            "repeatInterval",
            "repeatIntervalMilliseconds",
            "scheduledNotificationRepeatFrequency",
            "matchDateTimeComponents",
        )
    }
}
