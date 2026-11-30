package com.araya.cerah

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

/**
 * Memicu `NotificationListenerService.requestRebind(...)` pasca-restart perangkat
 * apabila izin Notification Access sudah aktif. Tanpa logging & tanpa membaca konten notifikasi.
 */
class CerahBootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context?, intent: Intent?) {
        val safeContext = context ?: return
        val action = intent?.action ?: return
        if (action != Intent.ACTION_BOOT_COMPLETED &&
            action != Intent.ACTION_LOCKED_BOOT_COMPLETED
        ) {
            return
        }

        try {
            val appContext = safeContext.applicationContext ?: safeContext
            if (CerahNotificationListener.isNotificationAccessGranted(appContext)) {
                CerahNotificationListener.tryRequestRebind(appContext)
            }
        } catch (_: Exception) {
            // Abaikan tanpa logging sesuai aturan privasi mutlak
        }
    }
}
