package com.araya.cerah

import android.Manifest
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.os.Bundle
import android.os.SystemClock
import android.provider.Settings
import android.service.notification.NotificationListenerService
import android.service.notification.StatusBarNotification
import java.text.NumberFormat
import java.util.Locale
import java.util.concurrent.atomic.AtomicBoolean

class CerahNotificationListener : NotificationListenerService() {

    companion object {
        const val PREFS_NAME = "cerah_notification_prefs"
        const val KEY_WHITELIST = "whitelisted_packages"
        const val KEY_LOCALE_CODE = "locale_code"
        private const val FLUTTER_PREFS_NAME = "FlutterSharedPreferences"
        private const val FLUTTER_LOCALE_KEY = "flutter.cerah_locale_code"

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

        const val CHANNEL_ID = "cerah_tx_detection_v2"
        const val ACTION_DETECTED_TX = "com.cerah.app.ACTION_CERAH_DETECTED_TX"

        const val EXTRA_AMOUNT = "cerah_tx_amount"
        const val EXTRA_MERCHANT = "cerah_tx_merchant"
        const val EXTRA_ACCOUNT_ID = "cerah_tx_account_id"
        const val EXTRA_TYPE = "cerah_tx_type"

        private const val MAX_RUPIAH_AMOUNT = 999_999_999_999L
        private const val DEDUP_WINDOW_MS = 10_000L

        private val listenerConnected = AtomicBoolean(false)

        fun isServiceConnected(): Boolean = listenerConnected.get()

        fun isNotificationAccessGranted(context: Context): Boolean {
            return try {
                val enabledListeners = Settings.Secure.getString(
                    context.contentResolver,
                    "enabled_notification_listeners",
                ) ?: return false

                val component = ComponentName(context, CerahNotificationListener::class.java)
                val fullName = component.flattenToString()
                val shortName = component.flattenToShortString()
                enabledListeners.split(':').any { entry ->
                    val trimmed = entry.trim()
                    trimmed == fullName || trimmed == shortName
                }
            } catch (_: Exception) {
                false
            }
        }

        fun tryRequestRebind(context: Context): Boolean {
            if (Build.VERSION.SDK_INT < Build.VERSION_CODES.N) {
                return false
            }
            return try {
                requestRebind(ComponentName(context, CerahNotificationListener::class.java))
                true
            } catch (_: SecurityException) {
                false
            } catch (_: Exception) {
                false
            }
        }

        fun normalizeLocaleCode(raw: String?): String {
            return if (raw?.trim()?.lowercase(Locale.ROOT)?.startsWith("en") == true) {
                "en"
            } else {
                "id"
            }
        }

        fun readLocaleCode(context: Context): String {
            val nativePrefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            val nativeLocale = nativePrefs.getString(KEY_LOCALE_CODE, null)
            if (!nativeLocale.isNullOrBlank()) {
                return normalizeLocaleCode(nativeLocale)
            }
            val flutterPrefs = context.getSharedPreferences(FLUTTER_PREFS_NAME, Context.MODE_PRIVATE)
            val flutterLocale = flutterPrefs.getString(FLUTTER_LOCALE_KEY, null)
            return normalizeLocaleCode(flutterLocale)
        }

        fun saveLocaleCode(context: Context, rawLocaleCode: String?) {
            val normalized = normalizeLocaleCode(rawLocaleCode)
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            prefs.edit().putString(KEY_LOCALE_CODE, normalized).apply()
            syncNotificationChannelLocale(context, normalized)
        }

        fun syncNotificationChannelLocale(
            context: Context,
            overrideLocaleCode: String? = null,
        ) {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                val manager =
                    context.getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager
                        ?: return
                val isEnglish =
                    normalizeLocaleCode(overrideLocaleCode ?: readLocaleCode(context)) == "en"
                val channelName = if (isEnglish) {
                    "Automatic Transaction Detection"
                } else {
                    "Deteksi Transaksi Otomatis"
                }
                val channelDescription = if (isEnglish) {
                    "Instant local notification when a bank/e-wallet transaction is detected in RAM."
                } else {
                    "Notifikasi lokal cepat saat transaksi bank/e-wallet terdeteksi di RAM."
                }
                val channel = NotificationChannel(
                    CHANNEL_ID,
                    channelName,
                    NotificationManager.IMPORTANCE_HIGH,
                ).apply {
                    description = channelDescription
                }
                manager.createNotificationChannel(channel)
            }
        }

        /**
         * Mengirim 1 notifikasi lokal uji statis ke channel `cerah_tx_detection_v2`
         * dengan melewati cache deduplikasi 10 detik untuk memverifikasi izin & tap-to-open.
         */
        fun sendTestDetectionNotification(context: Context): Boolean {
            return postLocalActionNotification(
                context = context,
                amount = 5000L,
                merchant = "Aneka Gorengan Putra Tasi",
                accountId = "account_bank_jago",
                type = "EXPENSE",
            )
        }

        internal fun postLocalActionNotification(
            context: Context,
            amount: Long,
            merchant: String?,
            accountId: String?,
            type: String,
        ): Boolean {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                val granted = context.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) ==
                    PackageManager.PERMISSION_GRANTED
                if (!granted) {
                    return false
                }
            }

            val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager
                ?: return false

            val localeCode = readLocaleCode(context)
            val isEnglish = localeCode == "en"
            syncNotificationChannelLocale(context, localeCode)

            val notificationId = ((System.currentTimeMillis() and 0x7FFFFFFFL).toInt()).let {
                if (it == 0) 1 else it
            }

            val tapIntent = Intent(context, MainActivity::class.java).apply {
                action = ACTION_DETECTED_TX
                flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
                putExtra(EXTRA_AMOUNT, amount)
                if (!merchant.isNullOrEmpty()) {
                    putExtra(EXTRA_MERCHANT, merchant)
                }
                if (!accountId.isNullOrEmpty()) {
                    putExtra(EXTRA_ACCOUNT_ID, accountId)
                }
                putExtra(EXTRA_TYPE, type)
            }

            val pendingIntentFlags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            } else {
                PendingIntent.FLAG_UPDATE_CURRENT
            }

            val pendingIntent = PendingIntent.getActivity(
                context,
                notificationId,
                tapIntent,
                pendingIntentFlags,
            )

            val formattedAmount = NumberFormat.getIntegerInstance(Locale.forLanguageTag("id-ID"))
                .format(amount)

            val contentTitle = if (type == "INCOME") {
                if (isEnglish) "Income Detected" else "Pemasukan Terdeteksi"
            } else {
                if (isEnglish) "Transaction Detected" else "Transaksi Terdeteksi"
            }

            val contentText = if (isEnglish) {
                when {
                    type == "INCOME" && !merchant.isNullOrEmpty() ->
                        "Income of Rp$formattedAmount from $merchant detected — Tap to record"
                    type == "INCOME" ->
                        "Income of Rp$formattedAmount detected — Tap to record"
                    !merchant.isNullOrEmpty() ->
                        "Transaction of Rp$formattedAmount at $merchant detected — Tap to record"
                    else ->
                        "Transaction of Rp$formattedAmount detected — Tap to record"
                }
            } else {
                when {
                    type == "INCOME" && !merchant.isNullOrEmpty() ->
                        "Pemasukan Rp$formattedAmount dari $merchant terdeteksi — Ketuk untuk catat"
                    type == "INCOME" ->
                        "Pemasukan Rp$formattedAmount terdeteksi — Ketuk untuk catat"
                    !merchant.isNullOrEmpty() ->
                        "Transaksi Rp$formattedAmount di $merchant terdeteksi — Ketuk untuk catat"
                    else ->
                        "Transaksi Rp$formattedAmount terdeteksi — Ketuk untuk catat"
                }
            }

            val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                Notification.Builder(context, CHANNEL_ID)
            } else {
                @Suppress("DEPRECATION")
                Notification.Builder(context)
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
            return true
        }

        private val PROMO_CHANNEL_REGEX = Regex(
            pattern = """(promo|promosi|marketing|campaign|advert|ads\b|_ads|ads_|offer|deals?|discount|diskon|voucher|banner|broadcast|newsletter|recommend|info_produk|product_info|promo_notif|engagement|tips)""",
            options = setOf(RegexOption.IGNORE_CASE),
        )

        private val SENSITIVE_REGEX = Regex(
            pattern = """\b(otp|kode\s+verifikasi|verification\s+code|kode\s+rahasia|kode\s+keamanan|security\s+code|pin|password|passcode|kata\s+sandi|rahasia|jangan\s+berikan|do\s+not\s+share|never\s+share)\b""",
            options = setOf(RegexOption.IGNORE_CASE),
        )

        private val PROMO_OR_MARKETING_REGEX = Regex(
            pattern = """\b(promo|promosi|promos|diskon|discount|discounts|voucher|kupon|coupon|coupons|deals?|flash\s*sale|big\s*sale|super\s*sale|mega\s*sale|birthday\s+sale|harbolnas|cashback|potongan\s+harga|potongan\s+langsung|ekstra\s+potongan|extra\s+off|gratis\s+ongkir|free\s+ongkir|free\s+delivery|free\s+shipping|bebas\s+ongkir|bebas\s+biaya|tanpa\s+biaya|gratis\s+admin|biaya\s+admin\s+cuma|hadiah|giveaway|undian|menangkan|nikmati|dapatkan|raih|klaim|claim|serbu|buruan|jangan\s+lewatkan|don'?t\s+miss|limited\s+time|penawaran|offers?|special\s+(?:offer|discount|promo|deal)|eksklusif|exclusive|curated|recap|wrapped|discover\s+(?:cashback|promo|deals?|offers?|rewards?)|enjoy\s+(?:special|exclusive|up\s+to|cashback|discounts?|promo|free|your)|check\s+out|cek\s+sekarang|klik\s+di\s+sini|tunggu\s+apa\s+lagi|makin\s+hemat|lebih\s+hemat|hemat\s+(?:hingga|sampai|s[/.]?d|up\s+to)|save\s+up\s+to|kode\s+promo|promo\s+code|pakai\s+kode|use\s+code|lebih\s+murah|paling\s+murah|turun\s+harga|hangus|hampir\s+kedaluwarsa|rewards?|dana\s+kaget|dana\s+deals|dana\s+cicil|dana\s+emas|dana\s+poly|shopee\s+live|shopee\s+video|koin\s+shopee|gopay\s+coins|spinjam|gopay\s+pinjam|briguna|grabunlimited|ajak\s+teman|referral|informasi\s+harga|update\s+harga|harga\s+beli|harga\s+jual|harga\s+emas|tabungan\s+emas|investasi\s+emas|cicil\s+emas|gadai\s+emas|kurs\s+(?:paket|hari\s+ini|jual|beli|valas)|suku\s+bunga|bunga\s+(?:hingga|rendah)|imbal\s+hasil|reksa\s*dana|deposito|pembiayaan\s+syariah|kartu\s+pembiayaan|pinjaman\s+tunai|plafon|tenor|limit\s+(?:hingga|sampai|s[/.]?d|kredit|pinjaman|spaylater|paylater|gopay|dana|kamu|anda|naik|up\s+to)|aktifkan\s+(?:sekarang|dana|spaylater|gopay|jago)|ajukan\s+(?:sekarang|kredit|pinjaman)|daftar\s+sekarang|buka\s+rekening|langganan\s+\w+\s+cuma)\b|(?:\b(?:dp|cicilan|bunga)\s+0%|\bhemat\s+\d+%)""",
            options = setOf(RegexOption.IGNORE_CASE),
        )

        private val NON_COMPLETED_OR_REMINDER_REGEX = Regex(
            pattern = """\b(menunggu\s+pembayaran|belum\s+dibayar|segera\s+bayar|selesaikan\s+pembayaran|complete\s+your\s+payment|awaiting\s+payment|pending\s+payment|pay\s+before|bayar\s+sebelum|jatuh\s+tempo|due\s+date|pengingat\s+tagihan|bill\s+reminder|jangan\s+lupa\s+bayar|terhindar\s+dari\s+denda|keranjang(?:mu)?|check\s*out\s+sekarang|sedang\s+dikirim|dalam\s+pengiriman|pesanan\s+(?:tiba|dikirim|dibatalkan|selesai)|nilai\s+produk|beri\s+penilaian|dibatalkan|transaksi\s+gagal|pembayaran\s+gagal|transfer\s+gagal|gagal\s+diproses|failed|declined|cancelled|canceled|expired|kadaluarsa|kedaluwarsa)\b""",
            options = setOf(RegexOption.IGNORE_CASE),
        )

        private val PROMO_AMOUNT_PHRASE_REGEX = Regex(
            pattern = """(?:\b(?:hingga|sampai(?:\s+dengan)?|s[/.]?d\.?|up\s+to|mulai(?:\s+dari)?|starting\s+(?:from|at)|cuma|hanya|only)\s+(?:rp|idr)\.?\s*\d)|(?:\b(?:rp|idr)\.?\s*\d[\d.,]*(?:[.,]-|-)?(?:\s*(?:ribu|rb|juta|jt|miliar|milyar|triliun|million|thousand|billion)\b|(?:k|m|b)\b|\s*/\s*(?:gram|gr|g|bulan|bln|hari|tahun|thn|pcs|pack|kg|liter|porsi|org|orang|month|day|year|sar|usd)\b))""",
            options = setOf(RegexOption.IGNORE_CASE),
        )

        private val NON_TRANSACTION_AMOUNT_SUFFIX_REGEX = Regex(
            pattern = """^(?:\s*(?:ribu|rb|juta|jt|miliar|milyar|triliun|million|thousand|billion)\b|(?:k|m|b)\b|\s*/\s*(?:gram|gr|g|bulan|bln|hari|tahun|thn|pcs|pack|kg|liter|porsi|org|orang|month|day|year|sar|usd)\b)""",
            options = setOf(RegexOption.IGNORE_CASE),
        )

        private val INCOME_KEYWORD_REGEX = Regex(
            pattern = """\b(transfer\s+masuk|uang\s+masuk|dana\s+masuk|saldo\s+masuk|saldo\s+\w*\s*bertambah|(?:kamu|anda)\s+menerima|menerima\s+(?:transfer|uang|dana|saldo|pembayaran|(?:rp|idr)\.?\s*\d+)|(?:dapat|mendapat|mendapatkan)\s+transfer|(?:berhasil|telah)\s+diterima|diterima\s+(?:sebesar|senilai|(?:rp|idr)\.?\s*\d+)|mutasi\s+kredit|kredit\s+(?:sebesar|senilai|(?:rp|idr)\.?\s*\d+)|top\s*up\b[^\n]{0,50}\b(?:berhasil|sukses|successful|completed)|isi\s+saldo\b[^\n]{0,50}\b(?:berhasil|sukses|successful)|pengembalian\s+dana|refund\b[^\n]{0,50}\b(?:berhasil|sukses|masuk|completed|credited)|you\s+(?:have\s+)?received|received\s+(?:(?:rp|idr)\.?\s*\d+|a\s+transfer|money|payment)|credited|incoming\s+transfer|money\s+in|transferred\s+to\s+you)\b""",
            options = setOf(RegexOption.IGNORE_CASE),
        )

        private val EXPENSE_KEYWORD_REGEX = Regex(
            pattern = """\b(pembayaran\s+(?:qris|berhasil|sukses|selesai|sebesar|senilai|dana|gopay|shopeepay|spaylater|(?:rp|idr)\.?\s*\d+)|pembayaran\b[^\n]{0,60}\b(?:berhasil|sukses|selesai|dibayar)|berhasil\s+(?:bayar|membayar|dibayar|beli|membeli|transfer|kirim\s+uang)|bayar\b[^\n]{0,60}\b(?:berhasil|sukses)|telah\s+(?:membayar|dibayar|terbayar|terpotong|dideb[ie]t|ditransfer)|kamu\s+(?:membayar|bayar)\s+(?:sebesar|senilai|(?:rp|idr)\.?\s*\d+)|pembelian\s+(?:sebesar|senilai|(?:rp|idr)\.?\s*\d+)|pembelian\b[^\n]{0,60}\b(?:berhasil|sukses|selesai)|transfer\s+(?:ke|berhasil|sukses|keluar|sebesar|senilai|(?:rp|idr)\.?\s*\d+)|kirim\s+uang\b[^\n]{0,60}\b(?:berhasil|sukses)|transaksi\b[^\n]{0,60}\b(?:berhasil|sukses)|tarik\s+tunai\b[^\n]{0,50}\b(?:berhasil|sukses|(?:rp|idr)\.?\s*\d+)|penarikan\s+tunai\b[^\n]{0,50}\b(?:berhasil|sukses|(?:rp|idr)\.?\s*\d+)|terpotong|mutasi\s+deb[ie]t|deb[ie]t\s+(?:sebesar|senilai|(?:rp|idr)\.?\s*\d+)|qris\b[^\n]{0,60}\b(?:berhasil|sukses|(?:rp|idr)\.?\s*\d+)|you\s+(?:have\s+)?paid|paid\s+(?:(?:rp|idr)\.?\s*\d+|sebesar)|payment\s+(?:of|successful|completed|to)|payment\b[^\n]{0,60}\b(?:successful|completed|confirmed)|you\s+(?:have\s+)?spent|spent\s+(?:rp|idr)\.?\s*\d+|you\s+(?:have\s+)?transferred|transferred\s+(?:rp|idr)\.?\s*\d+|transfer\s+to\b[^\n]{0,60}\b(?:successful|completed|(?:rp|idr)\.?\s*\d+)|you\s+(?:have\s+)?sent|sent\s+(?:rp|idr)\.?\s*\d+|debited|(?:has\s+been\s+|was\s+)?charged|charged\s+(?:rp|idr)\.?\s*\d+|purchase\b[^\n]{0,60}\b(?:successful|completed|confirmed))\b""",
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

        private val HYPHEN_LINE_WRAP_REGEX = Regex(
            pattern = """([A-Za-z])-\s+([A-Za-z])""",
        )

        private val INCOME_SOURCE_PREPOSITION_REGEX = Regex(
            pattern = """(?:^|[\s,(])\b(?:dari|from)\b\s+([A-Za-z0-9][^\n;!?]{1,80})""",
            options = setOf(RegexOption.IGNORE_CASE),
        )

        private val MERCHANT_PREPOSITION_REGEX = Regex(
            pattern = """(?:^|[\s,(])\b(?:merchant\s*:?|kepada|transfer\s+ke|bayar\s+ke|transfer\s+to|paid\s+to|payment\s+to|dari|from|di|ke|pada|to|at|for)\b\s+([A-Za-z0-9][^\n;!?]{1,80})""",
            options = setOf(RegexOption.IGNORE_CASE),
        )

        private val PRESERVED_UPPERCASE_ACRONYMS: Set<String> = setOf(
            "PT",
            "PT.",
            "CV",
            "CV.",
            "UD",
            "UD.",
            "RM",
            "RM.",
            "TBK",
            "QRIS",
            "BCA",
            "BRI",
            "BNI",
            "BSI",
            "BTN",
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

    override fun onListenerConnected() {
        super.onListenerConnected()
        listenerConnected.set(true)
    }

    override fun onListenerDisconnected() {
        listenerConnected.set(false)
        super.onListenerDisconnected()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N &&
            isNotificationAccessGranted(applicationContext)
        ) {
            try {
                requestRebind(ComponentName(this, CerahNotificationListener::class.java))
            } catch (_: SecurityException) {
                // Abaikan tanpa logging
            } catch (_: Exception) {
                // Abaikan tanpa logging
            }
        }
    }

    override fun onNotificationPosted(sbn: StatusBarNotification?) {
        // Baris pertama: validasi dasar & Strict Package Whitelist (case-insensitive) sebelum menyentuh extras
        if (sbn == null) return
        val pkg = sbn.packageName?.trim() ?: return
        if (pkg.isEmpty() || pkg.equals(applicationContext.packageName, ignoreCase = true)) return

        val flags = sbn.notification.flags
        if ((flags and Notification.FLAG_GROUP_SUMMARY) != 0) return
        if ((flags and Notification.FLAG_ONGOING_EVENT) != 0) return

        val activeWhitelist = readActiveWhitelist(this)
        if (activeWhitelist.none { it.trim().equals(pkg, ignoreCase = true) }) {
            return
        }

        // Baca konten hanya ke variabel lokal RAM menggunakan getCharSequence (aman untuk SpannableString)
        val extras = sbn.notification.extras ?: return
        if (isPromotionalNotificationMetadata(sbn.notification, extras)) {
            return
        }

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

        postLocalActionNotification(
            context = this,
            amount = parsed.amount,
            merchant = parsed.merchant,
            accountId = parsed.accountId,
            type = parsed.type,
        )
    }

    private fun readActiveWhitelist(context: Context): Set<String> {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        if (!prefs.contains(KEY_WHITELIST)) {
            return DEFAULT_WHITELIST
        }
        return prefs.getStringSet(KEY_WHITELIST, emptySet()) ?: emptySet()
    }

    private fun isPromotionalNotificationMetadata(
        notification: Notification,
        extras: Bundle,
    ): Boolean {
        val category = notification.category
        if (category == Notification.CATEGORY_PROMO ||
            category == Notification.CATEGORY_RECOMMENDATION
        ) {
            return true
        }

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channelId = notification.channelId?.trim().orEmpty()
            if (channelId.isNotEmpty() && PROMO_CHANNEL_REGEX.containsMatchIn(channelId)) {
                return true
            }
        }

        val template = extras.getString(Notification.EXTRA_TEMPLATE)
        if (template != null && template.contains("BigPictureStyle", ignoreCase = true)) {
            return true
        }

        @Suppress("DEPRECATION")
        if (extras.get(Notification.EXTRA_PICTURE) != null) {
            return true
        }

        @Suppress("DEPRECATION")
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S &&
            extras.get(Notification.EXTRA_PICTURE_ICON) != null
        ) {
            return true
        }

        return false
    }

    private fun isSensitiveOrNonTransaction(combined: String): Boolean {
        return SENSITIVE_REGEX.containsMatchIn(combined) ||
            PROMO_OR_MARKETING_REGEX.containsMatchIn(combined) ||
            NON_COMPLETED_OR_REMINDER_REGEX.containsMatchIn(combined) ||
            PROMO_AMOUNT_PHRASE_REGEX.containsMatchIn(combined)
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

        // Tolak keras OTP, kredensial, promo/iklan, pengingat belum dibayar, dan nominal marketing
        if (isSensitiveOrNonTransaction(combined)) {
            return null
        }

        // Wajib cocok dengan sinyal transaksi nyata (tanpa fallback buta ke EXPENSE)
        val type = when {
            INCOME_KEYWORD_REGEX.containsMatchIn(combined) -> "INCOME"
            EXPENSE_KEYWORD_REGEX.containsMatchIn(combined) -> "EXPENSE"
            else -> return null
        }

        val amount = extractAmount(combined) ?: return null
        if (amount <= 0L) return null

        val merchant = extractMerchant(body, type) ?: extractMerchant(title, type)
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
            val endIndex = match.range.last + 1
            val suffixContext = if (endIndex < text.length) text.substring(endIndex) else ""
            if (NON_TRANSACTION_AMOUNT_SUFFIX_REGEX.containsMatchIn(suffixContext)) {
                continue
            }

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

    private fun extractMerchant(sourceText: String, transactionType: String): String? {
        if (sourceText.isEmpty()) return null

        val unwrapped = sourceText.replace(HYPHEN_LINE_WRAP_REGEX, "$1$2")

        if (transactionType == "INCOME") {
            val fromIncomeSource = findFirstValidMerchant(unwrapped, INCOME_SOURCE_PREPOSITION_REGEX)
            if (fromIncomeSource != null) {
                return fromIncomeSource
            }
        }

        return findFirstValidMerchant(unwrapped, MERCHANT_PREPOSITION_REGEX)
    }

    private fun findFirstValidMerchant(text: String, regex: Regex): String? {
        for (match in regex.findAll(text)) {
            val rawCandidate = match.groupValues.getOrNull(1)?.trim().orEmpty()
            if (rawCandidate.isEmpty()) continue

            if (Regex(
                    """^(tanggal|pukul|jam|aplikasi|rekening\s+(?:anda|kamu|utama)|kantong\s+(?:utama|anda|kamu)|your\s+(?:account|pocket|wallet)|you\b|anda\b|kamu\b|\d{1,2}[/-]\d)""",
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
                """\.\s+(?:need\s+help|contact\s+tanya\s+jago|contact\b|hubungi\b|info\s+lebih\s+lanjut|info\b|sisa\s+saldo|saldo\b|balance\b|no\.?\s*ref\b|ref\b|id\b|terima\s+kasih|thank\s+you).*$""",
                RegexOption.IGNORE_CASE,
            ),
            "",
        )

        cleaned = cleaned.replaceFirst(
            Regex(
                """(?<!\b(?:pt|cv|ud|rm|tb|pd|dr|ir|hj|jl|no|st|mt|ny|tn|co|inc|ltd))(?<!\b[a-z])\.\s+.*$""",
                RegexOption.IGNORE_CASE,
            ),
            "",
        )

        cleaned = cleaned.replaceFirst(
            Regex(
                """\s+(?:(?:rp|idr)\.?\s*\d|(?:need\s+help|contact\s+tanya\s+jago|contact|hubungi|info\s+lebih\s+lanjut|sisa\s+saldo|saldo\s+akhir|saldo|balance|no\.?\s*ref|ref\s*:|ref\s+id|id\s+transaksi|sebesar|senilai|nominal|dengan|menggunakan|melalui|via|untuk|pada\s+tanggal|pada\s+\d|telah|berhasil|sukses|diterima|using|with|on\s+\d|has\s+been|was\s+successful|successful|successfully)\b).*$""",
                RegexOption.IGNORE_CASE,
            ),
            "",
        )

        cleaned = cleaned.replaceFirst(Regex("""\s*[|\[\]].*$"""), "")
        cleaned = cleaned.replace(
            Regex(
                """\s*\b(?:berhasil|telah|sukses|diterima|successful|successfully|need\s+help|contact|hubungi|saldo|balance|ref|id)\b[\s.,!?:;\-]*$""",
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
                """^(aplikasi|akun|saldo|rekening|qris|transaksi|pembayaran|you|anda|kamu|your\s+account|your\s+pocket|balance|ref|id|contact|tanya\s+jago)$""",
                RegexOption.IGNORE_CASE,
            ).matches(cleaned)
        ) {
            return null
        }

        cleaned = formatMerchantTitleCase(cleaned)

        if (cleaned.length > 50) {
            cleaned = cleaned.substring(0, 50).trim()
        }
        return cleaned
    }

    private fun formatMerchantTitleCase(text: String): String {
        val upper = text.uppercase(Locale.ROOT)
        val lower = text.lowercase(Locale.ROOT)
        if (text != upper || text == lower) {
            return text
        }
        return text.split(" ").joinToString(" ") { word ->
            if (word.isEmpty()) {
                word
            } else {
                val wordUpper = word.uppercase(Locale.ROOT)
                if (PRESERVED_UPPERCASE_ACRONYMS.contains(wordUpper)) {
                    wordUpper
                } else {
                    word.substring(0, 1).uppercase(Locale.ROOT) +
                        word.substring(1).lowercase(Locale.ROOT)
                }
            }
        }
    }

    private fun mapPackageToAccountId(packageName: String, combinedText: String): String? {
        return when (packageName.trim().lowercase(Locale.ROOT)) {
            "com.jago.digitalbanking" -> "account_bank_jago"
            "com.gojek.app" -> "account_gopay"
            "id.dana" -> "account_dana"
            "com.shopee.id" -> {
                if (Regex("""\b(spaylater|paylater|shopee\s*paylater)\b""", RegexOption.IGNORE_CASE)
                        .containsMatchIn(combinedText)
                ) {
                    "account_shopee_paylater"
                } else {
                    "account_shopeepay"
                }
            }
            "id.co.bri.brimo" -> "account_brimo"
            "com.grabtaxi.passenger" -> "account_grab"
            "co.id.bankbsi.superapp" -> "account_bsi"
            "id.flip" -> "account_flip"
            else -> null
        }
    }

    private fun isDuplicateRecentEvent(packageName: String, parsed: ParsedTx): Boolean {
        val now = SystemClock.elapsedRealtime()
        val pkgKey = packageName.lowercase(Locale.ROOT)
        val merchantKey = parsed.merchant.orEmpty().lowercase(Locale.ROOT)
        val eventKey = "$pkgKey|${parsed.amount}|$merchantKey"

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
}
