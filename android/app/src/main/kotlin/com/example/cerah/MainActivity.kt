package com.example.cerah

import android.Manifest
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileOutputStream
import java.util.Locale
import java.util.UUID

class MainActivity : FlutterActivity() {
    companion object {
        private const val SHARE_CHANNEL = "com.cerah.app/share_intake"
        private const val NOTIFICATION_CHANNEL = "com.cerah.app/notification_listener"
        private const val SHARED_FILE_PREFIX = "shared_receipt_"
        private const val ORPHAN_FILE_MAX_AGE_MS = 5 * 60 * 1000L // 5 menit
        private const val REQUEST_CODE_POST_NOTIFICATIONS = 4101
    }

    private var shareChannel: MethodChannel? = null
    private var notificationChannel: MethodChannel? = null

    private var pendingSharedPayload: Map<String, String>? = null
    private var pendingDetectedTransaction: Map<String, Any?>? = null
    private var pendingPostNotificationResult: MethodChannel.Result? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        sweepOrphanedSharedReceiptFiles()
        handleIncomingIntent(intent, isWarmStart = false)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        val messenger = flutterEngine.dartExecutor.binaryMessenger

        val sChannel = MethodChannel(messenger, SHARE_CHANNEL)
        sChannel.setMethodCallHandler { call, result ->
            when (call.method) {
                "getInitialSharedPayload" -> {
                    val payload = pendingSharedPayload
                    pendingSharedPayload = null
                    result.success(payload)
                }
                else -> result.notImplemented()
            }
        }
        shareChannel = sChannel

        val nChannel = MethodChannel(messenger, NOTIFICATION_CHANNEL)
        nChannel.setMethodCallHandler { call, result ->
            when (call.method) {
                "isNotificationAccessGranted" -> {
                    result.success(isNotificationAccessGranted())
                }
                "openNotificationAccessSettings" -> {
                    result.success(openNotificationAccessSettings())
                }
                "isPostNotificationGranted" -> {
                    result.success(isPostNotificationGranted())
                }
                "requestPostNotificationPermission" -> {
                    requestPostNotificationPermission(result)
                }
                "openBatteryOptimizationSettings" -> {
                    result.success(openBatteryOptimizationSettings())
                }
                "getWhitelistedPackages" -> {
                    result.success(getWhitelistedPackages())
                }
                "setWhitelistedPackages" -> {
                    val packages = call.argument<List<String>>("packages") ?: emptyList()
                    setWhitelistedPackages(packages)
                    result.success(true)
                }
                "getInitialDetectedTransaction" -> {
                    val payload = pendingDetectedTransaction
                    pendingDetectedTransaction = null
                    result.success(payload)
                }
                else -> result.notImplemented()
            }
        }
        notificationChannel = nChannel
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        handleIncomingIntent(intent, isWarmStart = true)
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == REQUEST_CODE_POST_NOTIFICATIONS) {
            val granted = grantResults.isNotEmpty() &&
                grantResults[0] == PackageManager.PERMISSION_GRANTED
            val pendingResult = pendingPostNotificationResult
            pendingPostNotificationResult = null
            pendingResult?.success(granted)
        }
    }

    override fun onDestroy() {
        shareChannel?.setMethodCallHandler(null)
        shareChannel = null
        notificationChannel?.setMethodCallHandler(null)
        notificationChannel = null
        pendingPostNotificationResult = null
        super.onDestroy()
    }

    private fun handleIncomingIntent(incomingIntent: Intent?, isWarmStart: Boolean) {
        if (incomingIntent == null) return

        when (incomingIntent.action) {
            Intent.ACTION_SEND -> {
                val payload = extractSharedPayload(incomingIntent)
                // Netralkan action agar rotasi layar atau lifecycle recreate tidak memproses ulang intent yang sama
                incomingIntent.action = Intent.ACTION_MAIN
                if (payload == null) return

                val activeChannel = shareChannel
                if (isWarmStart && activeChannel != null) {
                    activeChannel.invokeMethod("onSharedPayloadReceived", payload)
                } else {
                    pendingSharedPayload = payload
                }
            }
            CerahNotificationListener.ACTION_DETECTED_TX -> {
                val payload = extractDetectedTransactionPayload(incomingIntent)
                // Netralkan action agar rotasi layar tidak memicu sheet ganda
                incomingIntent.action = Intent.ACTION_MAIN
                if (payload == null) return

                val activeChannel = notificationChannel
                if (isWarmStart && activeChannel != null) {
                    activeChannel.invokeMethod("onDetectedTransactionTapped", payload)
                } else {
                    pendingDetectedTransaction = payload
                }
            }
        }
    }

    private fun extractDetectedTransactionPayload(intent: Intent): Map<String, Any?>? {
        val amount = intent.getLongExtra(CerahNotificationListener.EXTRA_AMOUNT, 0L)
        if (amount <= 0L) return null

        val merchant = intent.getStringExtra(CerahNotificationListener.EXTRA_MERCHANT)?.trim()
        val accountId = intent.getStringExtra(CerahNotificationListener.EXTRA_ACCOUNT_ID)?.trim()
        val type = intent.getStringExtra(CerahNotificationListener.EXTRA_TYPE)?.trim() ?: "EXPENSE"

        return mapOf(
            "amount" to amount,
            "merchantOrNote" to if (merchant.isNullOrEmpty()) null else merchant,
            "accountId" to if (accountId.isNullOrEmpty()) null else accountId,
            "type" to if (type == "INCOME") "INCOME" else "EXPENSE",
        )
    }

    private fun isNotificationAccessGranted(): Boolean {
        val enabledListeners = Settings.Secure.getString(
            contentResolver,
            "enabled_notification_listeners",
        ) ?: return false

        val component = ComponentName(this, CerahNotificationListener::class.java)
        val fullName = component.flattenToString()
        val shortName = component.flattenToShortString()
        return enabledListeners.split(':').any { entry ->
            val trimmed = entry.trim()
            trimmed == fullName || trimmed == shortName
        }
    }

    private fun openNotificationAccessSettings(): Boolean {
        return try {
            val action = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.LOLLIPOP_MR1) {
                Settings.ACTION_NOTIFICATION_LISTENER_SETTINGS
            } else {
                "android.settings.ACTION_NOTIFICATION_LISTENER_SETTINGS"
            }
            val intent = Intent(action).apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            startActivity(intent)
            true
        } catch (_: Exception) {
            false
        }
    }

    private fun isPostNotificationGranted(): Boolean {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) ==
                PackageManager.PERMISSION_GRANTED
        } else {
            true
        }
    }

    private fun requestPostNotificationPermission(result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) {
            result.success(true)
            return
        }
        if (isPostNotificationGranted()) {
            result.success(true)
            return
        }

        // Selesaikan request lama jika ada agar MethodChannel.Result tidak menggantung
        pendingPostNotificationResult?.success(false)
        pendingPostNotificationResult = result
        requestPermissions(
            arrayOf(Manifest.permission.POST_NOTIFICATIONS),
            REQUEST_CODE_POST_NOTIFICATIONS,
        )
    }

    private fun openBatteryOptimizationSettings(): Boolean {
        return try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                val intent = Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS).apply {
                    addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                }
                startActivity(intent)
                true
            } else {
                openAppDetailsSettings()
            }
        } catch (_: Exception) {
            openAppDetailsSettings()
        }
    }

    private fun openAppDetailsSettings(): Boolean {
        return try {
            val fallback = Intent(
                Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                Uri.fromParts("package", packageName, null),
            ).apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            startActivity(fallback)
            true
        } catch (_: Exception) {
            false
        }
    }

    private fun getWhitelistedPackages(): List<String> {
        val prefs = getSharedPreferences(
            CerahNotificationListener.PREFS_NAME,
            Context.MODE_PRIVATE,
        )
        if (!prefs.contains(CerahNotificationListener.KEY_WHITELIST)) {
            return CerahNotificationListener.DEFAULT_WHITELIST.toList()
        }
        val stored = prefs.getStringSet(
            CerahNotificationListener.KEY_WHITELIST,
            emptySet(),
        ) ?: emptySet()
        return stored.toList()
    }

    private fun setWhitelistedPackages(packages: List<String>) {
        val prefs = getSharedPreferences(
            CerahNotificationListener.PREFS_NAME,
            Context.MODE_PRIVATE,
        )
        val sanitized = packages
            .map { it.trim() }
            .filter { it.isNotEmpty() }
        prefs.edit()
            .putStringSet(CerahNotificationListener.KEY_WHITELIST, HashSet(sanitized))
            .apply()
    }

    private fun extractSharedPayload(shareIntent: Intent): Map<String, String>? {
        val mimeType = shareIntent.type?.lowercase(Locale.ROOT) ?: return null

        return when {
            mimeType.startsWith("image/") -> {
                val streamUri = extractStreamUri(shareIntent)
                    ?: return mapOf(
                        "type" to "error",
                        "errorMessage" to "Gambar struk yang dibagikan tidak ditemukan.",
                    )
                copySharedUriToTempFile(streamUri, mimeType)
            }
            mimeType == "text/plain" -> {
                val sharedText = shareIntent.getStringExtra(Intent.EXTRA_TEXT)
                    ?: shareIntent.clipData
                        ?.takeIf { it.itemCount > 0 }
                        ?.getItemAt(0)
                        ?.text
                        ?.toString()

                if (!sharedText.isNullOrBlank()) {
                    mapOf(
                        "type" to "text",
                        "text" to sharedText,
                    )
                } else {
                    mapOf(
                        "type" to "error",
                        "errorMessage" to "Teks rincian transaksi yang dibagikan kosong.",
                    )
                }
            }
            else -> null
        }
    }

    private fun extractStreamUri(shareIntent: Intent): Uri? {
        val extraUri: Uri? = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            shareIntent.getParcelableExtra(Intent.EXTRA_STREAM, Uri::class.java)
        } else {
            @Suppress("DEPRECATION")
            shareIntent.getParcelableExtra(Intent.EXTRA_STREAM) as? Uri
        }
        if (extraUri != null) {
            return extraUri
        }
        return shareIntent.clipData?.takeIf { it.itemCount > 0 }?.getItemAt(0)?.uri
    }

    private fun copySharedUriToTempFile(uri: Uri, fallbackMimeType: String): Map<String, String> {
        val resolvedMime = (contentResolver.getType(uri) ?: fallbackMimeType).lowercase(Locale.ROOT)
        val extension = when {
            resolvedMime.contains("png") -> ".png"
            resolvedMime.contains("webp") -> ".webp"
            else -> ".jpg"
        }

        val tempFile = File(
            cacheDir,
            "$SHARED_FILE_PREFIX${System.currentTimeMillis()}_${UUID.randomUUID()}$extension",
        )

        return try {
            val copied = contentResolver.openInputStream(uri)?.use { input ->
                FileOutputStream(tempFile).use { output ->
                    input.copyTo(output)
                }
                true
            } ?: false

            if (copied && tempFile.exists() && tempFile.length() > 0L) {
                mapOf(
                    "type" to "image",
                    "imagePath" to tempFile.absolutePath,
                )
            } else {
                if (tempFile.exists()) {
                    tempFile.delete()
                }
                mapOf(
                    "type" to "error",
                    "errorMessage" to "Gagal membaca file gambar struk yang dibagikan.",
                )
            }
        } catch (_: Exception) {
            try {
                if (tempFile.exists()) {
                    tempFile.delete()
                }
            } catch (_: Exception) {
                // Abaikan error hapus file sementara; dilarang mencatat log URI/konten sensitif
            }
            mapOf(
                "type" to "error",
                "errorMessage" to "Gagal menyalin gambar struk yang dibagikan.",
            )
        }
    }

    /**
     * Menghapus file sementara `shared_receipt_*` di `cacheDir` yang berusia > 5 menit
     * sebagai pengaman tambahan bila aplikasi pernah tertutup paksa sebelum blok `finally` di Dart selesai.
     */
    private fun sweepOrphanedSharedReceiptFiles() {
        try {
            val now = System.currentTimeMillis()
            val files = cacheDir.listFiles() ?: return
            for (file in files) {
                if (file.isFile &&
                    file.name.startsWith(SHARED_FILE_PREFIX) &&
                    (now - file.lastModified() > ORPHAN_FILE_MAX_AGE_MS)
                ) {
                    try {
                        file.delete()
                    } catch (_: Exception) {
                        // Abaikan tanpa logging
                    }
                }
            }
        } catch (_: Exception) {
            // Abaikan tanpa logging
        }
    }
}
