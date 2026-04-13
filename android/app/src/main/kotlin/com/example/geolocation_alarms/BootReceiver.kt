package com.example.geolocation_alarms

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

class BootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val relevant = intent.action == Intent.ACTION_BOOT_COMPLETED ||
                intent.action == Intent.ACTION_MY_PACKAGE_REPLACED
        if (!relevant) return

        val prefs = context.getSharedPreferences("geo_alarm_prefs", Context.MODE_PRIVATE)
        val hasActive = prefs.getBoolean("has_active_alarms", false)
        if (hasActive) {
            val serviceIntent = Intent(context, id.flutter.flutter_background_service.BackgroundService::class.java)
            context.startForegroundService(serviceIntent)
        }
    }
}
