package com.example.geolocation_alarms

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import id.flutter.flutter_background_service.BackgroundService

/**
 * Restarts the background monitoring service after a device reboot,
 * so active alarms keep working without the user having to open the app.
 *
 * The Flutter side writes a flag to SharedPreferences ("has_active_alarms")
 * before the service starts; this receiver reads it before bothering to
 * restart anything.
 */
class BootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val relevant = intent.action == Intent.ACTION_BOOT_COMPLETED ||
                intent.action == Intent.ACTION_MY_PACKAGE_REPLACED
        if (!relevant) return

        val prefs = context.getSharedPreferences("geo_alarm_prefs", Context.MODE_PRIVATE)
        val hasActive = prefs.getBoolean("has_active_alarms", false)
        if (hasActive) {
            BackgroundService.enqueue(context)
        }
    }
}
