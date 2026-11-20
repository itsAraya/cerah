package com.example.cerah

import android.Manifest
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.os.SystemClock
import android.service.notification.NotificationListenerService
import android.service.notification.StatusBarNotification
import java.text.NumberFormat
import java.util.Locale

class CerahNotificationListener : NotificationListenerService() {

    companion object {
        const val PREFS_NAME = "cerah_notification_prefs"
        const val KEY_WHITELIST = "whitelisted_packages"

        val DEFAULT_WHITELIST: Set<String> = setOf(
            "com.jago.digitalBanking",
            "com.gojek.app",
            "id.dana",
            "com.shopee.id",
            "id.co.bri.brimo",
            "com.grabtaxi.passenger",
            "co.id.bankbsi.superapp",
            "id.flip",
        )

        const val CHANNEL_ID = "cerah_tx_detection"
        const val ACTION_DETECTED_TX = "com.cerah.app.ACTION_CERAH_DETECTED_TX"

        const val EXTRA_AMOUNT = "cerah_tx_amount"
        const val EXTRA_MERCHANT = "cerah_tx_merchant"
        const val EXTRA_ACCOUNT_ID = "cerah_tx_account_id"
        const val EXTRA_TYPE = "cerah_tx_type"

        private const val MAX_RUPIAH_AMOUNT = 999_999_999_999L
        private const val DEDUP_WINDOW_MS = 10_000L

        private val SENSITIVE_OR_PROMO_REGEX = Regex(
            pattern = """\b(otp|kode\s+verifikasi|verification\s+code|kode\s+rahasia|pin|password|rahasia|jangan\s+berikan|promo|diskon|cashback\s+hingga|voucher)\b""",
            options = setOf(RegexOption.IGNORE_CASE),
        )

        private val INCOME_KEYWORD_REGEX = Regex(
            pattern = """\b(transfer\s+masuk|uang\s+masuk|menerima|diterima|kredit|top\s*up\s+berhasil)\b""",
            options = setOf(RegexOption.IGNORE_CASE),
        )

        private val EXPENSE_KEYWORD_REGEX = Regex(
            pattern = """\b(pembayaran|berhasil\s+bayar|qris|transfer\s+ke|debit|pembelian|terpotong)\b""",
            options = setOf(RegexOption.IGNORE_CASE),
        )

        private val CURRENCY_TOKEN_REGEX = Regex(
            pattern = """(?:rp|idr)\.?\s*[0-9][0-9.,]*(?:[.,]-|-)?""",
            options = setOf(RegexOption.IGNORE_CASE),
        )

        private val BALANCE_PREFIX_REGEX = Regex(
            pattern = """(?:sisa\s+saldo|saldo\s+akhir|saldo\s+tersisa|saldo|balance)\s*:?\s*$""",
            options = setOf(RegexOption.IGNORE_CASE),
        )

        private val MERCHANT_PREPOSITION_REGEX = Regex(
            pattern = """(?:^|[\s,(])(?:merchant\s*:?|kepada|transfer\s+ke|bayar\s+ke|di|ke|pada|dari)\s+([A-Za-z0-9][^\n.;!?]{1,70})""",
            options = setOf(RegexOption.IGNORE_CASE),
        )

        private val dedupLock = Any()
        private val recentEvents = HashMap<String, Long>()
    }

    private data class ParsedTx(
        val amount: Long,
        val merchant: String?,
        val accountId: String?,
        val type: String,
    )

    override fun onNotificationPosted(sbn: StatusBarNotification?) {
        // Baris pertama: validasi dasar & Strict Package Whitelist sebelum menyentuh extras
        if (sbn == null) return
        val pkg = sbn.packageName?.trim() ?: return
        if (pkg.isEmpty() || pkg == applicationContext.packageName) return

        val flags = sbn.notification.flags
        if ((flags and Notification.FLAG_GROUP_SUMMARY) != 0) return
        if ((flags and Notification.FLAG_ONGOING_EVENT) != 0) return

        val activeWhitelist = readActiveWhitelist(this)
        if (!activeWhitelist.contains(pkg)) {
            return
        }

        // Baca konten hanya ke variabel lokal RAM menggunakan getCharSequence (aman untuk SpannableString)
        val extras = sbn.notification.extras ?: return
        val title = extras.getCharSequence(Notification.EXTRA_TITLE)?.toString()?.trim().orEmpty()
        val text = extras.getCharSequence(Notification.EXTRA_TEXT)?.toString()?.trim().orEmpty()
        val bigText = extras.getCharSequence(Notification.EXTRA_BIG_TEXT)?.toString()?.trim().orEmpty()

        val body = when {
            bigText.isNotEmpty() && bigText.length >= text.length -> bigText
            text.isNotEmpty() -> text
            else -> bigText
        }

        val parsed = parseNotificationInMemory(
            packageName = pkg,
            title = title,
            body = body,
        ) ?: return

        if (isDuplicateRecentEvent(pkg, parsed)) {
            return
        }

        showLocalActionNotification(parsed)
    }

    private fun readActiveWhitelist(context: Context): Set<String> {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        if (!prefs.contains(KEY_WHITELIST)) {
            return DEFAULT_WHITELIST
        }
        return prefs.getStringSet(KEY_WHITELIST, emptySet()) ?: emptySet()
    }

    private fun parseNotificationInMemory(
        packageName: String,
        title: String,
        body: String,
    ): ParsedTx? {
        val combined = buildString {
            if (title.isNotEmpty()) append(title)
            if (title.isNotEmpty() && body.isNotEmpty()) append('\n')
            if (body.isNotEmpty()) append(body)
        }
        if (combined.isEmpty()) return null

        // Tolak keras OTP, kode verifikasi, PIN, password, dan promo
        if (SENSITIVE_OR_PROMO_REGEX.containsMatchIn(combined)) {
            return null
        }

        val amount = extractAmount(combined) ?: return null
        if (amount <= 0L) return null

        val type = if (INCOME_KEYWORD_REGEX.containsMatchIn(combined)) {
            "INCOME"
        } else if (EXPENSE_KEYWORD_REGEX.containsMatchIn(combined)) {
            "EXPENSE"
        } else {
            "EXPENSE"
        }

        val merchant = extractMerchant(body) ?: extractMerchant(title)
        val accountId = mapPackageToAccountId(packageName, combined)

        return ParsedTx(
            amount = amount,
            merchant = merchant,
            accountId = accountId,
            type = type,
        )
    }

    private fun extractAmount(text: String): Long? {
        val matches = CURRENCY_TOKEN_REGEX.findAll(text).toList()
        if (matches.isEmpty()) return null

        var fallbackAmount: Long? = null
        for (match in matches) {
            val parsed = parseRupiahTokenToLong(match.value) ?: continue
            val start = match.range.first
            val lookbackStart = if (start >= 24) start - 24 else 0
            val prefixContext = text.substring(lookbackStart, start)
            if (BALANCE_PREFIX_REGEX.containsMatchIn(prefixContext)) {
                if (fallbackAmount == null) {
                    fallbackAmount = parsed
                }
                continue
            }
            return parsed
        }
        return fallbackAmount
    }

    private fun parseRupiahTokenToLong(rawToken: String): Long? {
        var working = rawToken
            .replaceFirst(Regex("""^(?:rp|idr)\.?\s*""", RegexOption.IGNORE_CASE), "")
            .trim()

        working = working.replace(Regex("""([.,]-|-)+$"""), "")
        working = working.replace(Regex("""[.,]+$"""), "")
        if (working.isEmpty()) return null

        val decimalMatch = Regex("""^(.+)[.,](\d{2})$""").matchEntire(working)
        if (decimalMatch != null) {
            working = decimalMatch.groupValues[1]
        }

        val digitsOnly = working.replace(Regex("""[^0-9]"""), "")
        if (digitsOnly.isEmpty() || digitsOnly.length > 12) return null

        val parsed = digitsOnly.toLongOrNull() ?: return null
        if (parsed <= 0L || parsed > MAX_RUPIAH_AMOUNT) return null
        return parsed
    }

    private fun extractMerchant(sourceText: String): String? {
        if (sourceText.isEmpty()) return null

        for (match in MERCHANT_PREPOSITION_REGEX.findAll(sourceText)) {
            val rawCandidate = match.groupValues.getOrNull(1)?.trim().orEmpty()
            if (rawCandidate.isEmpty()) continue

            if (Regex(
                    """^(tanggal|pukul|jam|aplikasi|rekening\s+(?:anda|kamu|utama)|kantong\s+utama|\d{1,2}[/-]\d)""",
                    RegexOption.IGNORE_CASE,
                ).containsMatchIn(rawCandidate)
            ) {
                continue
            }

            val cleaned = cleanMerchantCandidate(rawCandidate)
            if (cleaned != null) return cleaned
        }
        return null
    }

    private fun cleanMerchantCandidate(raw: String): String? {
        var cleaned = raw.replaceFirst(
            Regex(
                """\s+(?:(?:rp|idr)\.?\s*\d|(?:sebesar|senilai|nominal|dengan|menggunakan|melalui|via|untuk|pada\s+tanggal|pada\s+\d|telah|berhasil|sukses|diterima)\b).*$""",
                RegexOption.IGNORE_CASE,
            ),
            "",
        )
        cleaned = cleaned.replaceFirst(Regex("""\s*[|\[\]].*$"""), "")
        cleaned = cleaned.replace(
            Regex(
                """\s*\b(?:berhasil|telah|sukses|diterima)\b[\s.,!?:;\-]*$""",
                RegexOption.IGNORE_CASE,
            ),
            "",
        )
        cleaned = cleaned
            .replace(Regex("""^[:\-•*#\s.,;!?]+|[:\-•*#\s.,;!?]+$"""), "")
            .replace(Regex("""\s+"""), " ")
            .trim()

        if (cleaned.length < 2) return null
        if (!Regex("""[a-zA-Z]{2,}""").containsMatchIn(cleaned)) return null
        if (Regex(
                """^(aplikasi|akun|saldo|rekening|qris|transaksi|pembayaran)$""",
                RegexOption.IGNORE_CASE,
            ).matches(cleaned)
        ) {
            return null
        }

        if (cleaned.length > 50) {
            cleaned = cleaned.substring(0, 50).trim()
        }
        return cleaned
    }

    private fun mapPackageToAccountId(packageName: String, combinedText: String): String? {
        return when (packageName) {
            "com.jago.digitalBanking" -> "account_bank_jago"
            "com.gojek.app" -> "account_gopay"
            "com.shopee.id" -> {
                if (Regex("""\b(spaylater|paylater|shopee\s*paylater)\b""", RegexOption.IGNORE_CASE)
                        .containsMatchIn(combinedText)
                ) {
                    "account_shopee_paylater"
                } else {
                    null
                }
            }
            else -> null
        }
    }

    private fun isDuplicateRecentEvent(packageName: String, parsed: ParsedTx): Boolean {
        val now = SystemClock.elapsedRealtime()
        val merchantKey = parsed.merchant.orEmpty().lowercase(Locale.ROOT)
        val eventKey = "$packageName|${parsed.amount}|$merchantKey"

        synchronized(dedupLock) {
            val iterator = recentEvents.entries.iterator()
            while (iterator.hasNext()) {
                val entry = iterator.next()
                if (now - entry.value > DEDUP_WINDOW_MS) {
                    iterator.remove()
                }
            }

            val lastSeen = recentEvents[eventKey]
            if (lastSeen != null && (now - lastSeen) <= DEDUP_WINDOW_MS) {
                return true
            }
            recentEvents[eventKey] = now
            return false
        }
    }

    private fun showLocalActionNotification(parsed: ParsedTx) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            val granted = checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) ==
                PackageManager.PERMISSION_GRANTED
            if (!granted) {
                return
            }
        }

        val manager = getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager
            ?: return

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                CHANNEL_ID,
                "Deteksi Transaksi Otomatis",
                NotificationManager.IMPORTANCE_HIGH,
            ).apply {
                description = "Notifikasi lokal cepat saat transaksi bank/e-wallet terdeteksi di RAM."
            }
            manager.createNotificationChannel(channel)
        }

        val notificationId = ((System.currentTimeMillis() and 0x7FFFFFFFL).toInt()).let {
            if (it == 0) 1 else it
        }

        val tapIntent = Intent(this, MainActivity::class.java).apply {
            action = ACTION_DETECTED_TX
            flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
            putExtra(EXTRA_AMOUNT, parsed.amount)
            if (!parsed.merchant.isNullOrEmpty()) {
                putExtra(EXTRA_MERCHANT, parsed.merchant)
            }
            if (!parsed.accountId.isNullOrEmpty()) {
                putExtra(EXTRA_ACCOUNT_ID, parsed.accountId)
            }
            putExtra(EXTRA_TYPE, parsed.type)
        }

        val pendingIntentFlags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        } else {
            PendingIntent.FLAG_UPDATE_CURRENT
        }

        val pendingIntent = PendingIntent.getActivity(
            this,
            notificationId,
            tapIntent,
            pendingIntentFlags,
        )

        val formattedAmount = NumberFormat.getIntegerInstance(Locale.forLanguageTag("id-ID"))
            .format(parsed.amount)

        val contentTitle = if (parsed.type == "INCOME") {
            "Pemasukan Terdeteksi"
        } else {
            "Transaksi Terdeteksi"
        }

        val contentText = when {
            parsed.type == "INCOME" && !parsed.merchant.isNullOrEmpty() ->
                "Pemasukan Rp$formattedAmount dari ${parsed.merchant} terdeteksi — Ketuk untuk catat"
            parsed.type == "INCOME" ->
                "Pemasukan Rp$formattedAmount terdeteksi — Ketuk untuk catat"
            !parsed.merchant.isNullOrEmpty() ->
                "Transaksi Rp$formattedAmount di ${parsed.merchant} terdeteksi — Ketuk untuk catat"
            else ->
                "Transaksi Rp$formattedAmount terdeteksi — Ketuk untuk catat"
        }

        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(this, CHANNEL_ID)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(this)
        }

        val notification = builder
            .setSmallIcon(R.drawable.ic_stat_cerah)
            .setContentTitle(contentTitle)
            .setContentText(contentText)
            .setStyle(Notification.BigTextStyle().bigText(contentText))
            .setContentIntent(pendingIntent)
            .setAutoCancel(true)
            .build()

        manager.notify(notificationId, notification)
    }
}
