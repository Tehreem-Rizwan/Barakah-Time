package com.dexterous.flutterlocalnotifications;

import android.app.Notification;
import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;
import android.util.Log;

import androidx.annotation.Keep;
import androidx.core.app.NotificationManagerCompat;

import com.dexterous.flutterlocalnotifications.models.NotificationDetails;
import com.dexterous.flutterlocalnotifications.utils.StringUtils;
import com.google.gson.Gson;
import com.google.gson.reflect.TypeToken;

import java.lang.reflect.Type;
import java.time.LocalDateTime;
import java.time.ZoneId;
import java.time.ZonedDateTime;

/** Created by michaelbui on 24/3/18. */
@Keep
public class ScheduledNotificationReceiver extends BroadcastReceiver {

  private static final String TAG = "ScheduledNotifReceiver";

  // Barakah Time patch: a one-off reminder delivered more than this long
  // after its time is dropped instead of shown. Some phones hold a stopped
  // app's alarms and release them all when the app is next opened, so days
  // of adhans used to arrive together.
  static final long MAX_LATE_MINUTES = 60;

  static boolean isTooLate(NotificationDetails d) {
    if (d.scheduledDateTime == null || d.timeZoneName == null) return false;
    if (d.repeatInterval != null
        || d.repeatIntervalMilliseconds != null
        || d.scheduledNotificationRepeatFrequency != null
        || d.matchDateTimeComponents != null) {
      return false;
    }
    try {
      ZonedDateTime due =
          ZonedDateTime.of(LocalDateTime.parse(d.scheduledDateTime), ZoneId.of(d.timeZoneName));
      return due.plusMinutes(MAX_LATE_MINUTES).isBefore(ZonedDateTime.now());
    } catch (Exception e) {
      return false;
    }
  }

  @Override
  @SuppressWarnings("deprecation")
  public void onReceive(final Context context, Intent intent) {
    String notificationDetailsJson =
        intent.getStringExtra(FlutterLocalNotificationsPlugin.NOTIFICATION_DETAILS);
    if (StringUtils.isNullOrEmpty(notificationDetailsJson)) {
      // This logic is needed for apps that used the plugin prior to 0.3.4

      Notification notification;
      int notificationId = intent.getIntExtra("notification_id", 0);

      if (android.os.Build.VERSION.SDK_INT >= android.os.Build.VERSION_CODES.TIRAMISU) {
        notification = intent.getParcelableExtra("notification", Notification.class);
      } else {
        notification = intent.getParcelableExtra("notification");
      }

      if (notification == null) {
        // This means the notification is corrupt
        FlutterLocalNotificationsPlugin.removeNotificationFromCache(context, notificationId);
        Log.e(TAG, "Failed to parse a notification from  Intent. ID: " + notificationId);
        return;
      }

      notification.when = System.currentTimeMillis();
      NotificationManagerCompat notificationManager = NotificationManagerCompat.from(context);
      notificationManager.notify(notificationId, notification);
      boolean repeat = intent.getBooleanExtra("repeat", false);
      if (!repeat) {
        FlutterLocalNotificationsPlugin.removeNotificationFromCache(context, notificationId);
      }
    } else {
      Gson gson = FlutterLocalNotificationsPlugin.buildGson();
      Type type = new TypeToken<NotificationDetails>() {}.getType();
      NotificationDetails notificationDetails = gson.fromJson(notificationDetailsJson, type);

      if (isTooLate(notificationDetails)) {
        Log.i(TAG, "Skipped late notification " + notificationDetails.id
            + " due " + notificationDetails.scheduledDateTime);
        // One-off: removes it from the plugin's cache.
        FlutterLocalNotificationsPlugin.scheduleNextNotification(context, notificationDetails);
        return;
      }

      FlutterLocalNotificationsPlugin.showNotification(context, notificationDetails);
      FlutterLocalNotificationsPlugin.scheduleNextNotification(context, notificationDetails);
    }
  }
}
