package com.example.agenda_reza

import android.Manifest
import android.app.Notification
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build

class ReZyDayReminderReceiver : BroadcastReceiver() {

    override fun onReceive(context: Context, intent: Intent) {
        val reminderId = intent.getStringExtra(ReminderScheduler.EXTRA_REMINDER_ID) ?: return
        val title = intent.getStringExtra(ReminderScheduler.EXTRA_TITLE) ?: "Pengingat ReZyDay"
        val body = intent.getStringExtra(ReminderScheduler.EXTRA_BODY) ?: ""
        val kind = intent.getStringExtra(ReminderScheduler.EXTRA_KIND) ?: "event"

        ReminderScheduler.removeFromRegistryOnly(context, reminderId)

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            val granted = context.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) ==
                PackageManager.PERMISSION_GRANTED
            if (!granted) return
        }

        ReminderScheduler.ensureChannel(context)
        val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager
            ?: return

        val openIntent = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or
                Intent.FLAG_ACTIVITY_CLEAR_TOP or
                Intent.FLAG_ACTIVITY_SINGLE_TOP
            putExtra(ReminderScheduler.EXTRA_REMINDER_ID, reminderId)
            putExtra(ReminderScheduler.EXTRA_KIND, kind)
        }
        val contentIntent = PendingIntent.getActivity(
            context,
            reminderId.hashCode(),
            openIntent,
            ReminderScheduler.pendingIntentUpdateFlags(),
        )

        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(context, ReminderScheduler.CHANNEL_ID)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(context)
                .setPriority(Notification.PRIORITY_HIGH)
                .setDefaults(Notification.DEFAULT_ALL)
        }

        builder
            .setSmallIcon(R.drawable.ic_notif_rezyday)
            .setContentTitle(title)
            .setContentText(if (body.isNotBlank()) body else if (kind == "task") "Waktunya selesaikan tugas ini." else "Jadwalmu akan segera dimulai.")
            .setContentIntent(contentIntent)
            .setAutoCancel(true)
            .setColor(0xFF1565F0.toInt())

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.LOLLIPOP) {
            builder.setCategory(Notification.CATEGORY_REMINDER)
        }

        if (body.length > 40) {
            builder.setStyle(Notification.BigTextStyle().bigText(body))
        }

        manager.notify(reminderId.hashCode(), builder.build())
    }
}
