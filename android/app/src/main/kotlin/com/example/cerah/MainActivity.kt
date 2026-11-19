package com.example.cerah

import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Bundle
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
        private const val SHARED_FILE_PREFIX = "shared_receipt_"
        private const val ORPHAN_FILE_MAX_AGE_MS = 5 * 60 * 1000L // 5 menit
    }

    private var shareChannel: MethodChannel? = null
    private var pendingSharedPayload: Map<String, String>? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        sweepOrphanedSharedReceiptFiles()
        handleIncomingIntent(intent, isWarmStart = false)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        val channel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            SHARE_CHANNEL,
        )
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "getInitialSharedPayload" -> {
                    val payload = pendingSharedPayload
                    pendingSharedPayload = null
                    result.success(payload)
                }
                else -> result.notImplemented()
            }
        }
        shareChannel = channel
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        handleIncomingIntent(intent, isWarmStart = true)
    }

    override fun onDestroy() {
        shareChannel?.setMethodCallHandler(null)
        shareChannel = null
        super.onDestroy()
    }

    private fun handleIncomingIntent(incomingIntent: Intent?, isWarmStart: Boolean) {
        if (incomingIntent == null || incomingIntent.action != Intent.ACTION_SEND) {
            return
        }

        val payload = extractSharedPayload(incomingIntent)
        // Netralkan action agar rotasi layar atau lifecycle recreate tidak memproses ulang intent yang sama
        incomingIntent.action = Intent.ACTION_MAIN

        if (payload == null) {
            return
        }

        val activeChannel = shareChannel
        if (isWarmStart && activeChannel != null) {
            activeChannel.invokeMethod("onSharedPayloadReceived", payload)
        } else {
            pendingSharedPayload = payload
        }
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
