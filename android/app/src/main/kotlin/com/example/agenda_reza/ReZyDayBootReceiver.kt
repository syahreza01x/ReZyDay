package com.example.agenda_reza

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

class ReZyDayBootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val action = intent.action ?: return
        if (action == Intent.ACTION_BOOT_COMPLETED || action == Intent.ACTION_MY_PACKAGE_REPLACED) {
            ReminderScheduler.rescheduleAll(context)
        }
    }
}
