package com.araya.cerah

import android.Manifest
import android.content.ComponentName
import android.content.ContentValues
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.location.Address
import android.location.Geocoder
import android.location.Location
import android.location.LocationListener
import android.location.LocationManager
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.CancellationSignal
import android.os.Environment
import android.os.Handler
import android.os.Looper
import android.provider.MediaStore
import android.provider.Settings
import android.service.notification.NotificationListenerService
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileOutputStream
import java.util.Locale
import java.util.UUID
import java.util.concurrent.Executors
import java.util.concurrent.atomic.AtomicBoolean

class MainActivity : FlutterActivity() {
    companion object {
        private const val SHARE_CHANNEL = "com.cerah.app/share_intake"
        private const val NOTIFICATION_CHANNEL = "com.cerah.app/notification_listener"
        private const val MEDIA_STORE_CHANNEL = "com.cerah.app/media_store"
        private const val APP_ICON_CHANNEL = "com.cerah.app/app_icon"
        private const val SCREEN_BRIGHTNESS_CHANNEL = "com.cerah.app/screen_brightness"
        private const val EXTERNAL_URL_CHANNEL = "com.cerah.app/external_url"
        private const val LOCATION_CHANNEL = "com.cerah.app/location"
        private const val SHARED_FILE_PREFIX = "shared_receipt_"
        private const val ORPHAN_FILE_MAX_AGE_MS = 5 * 60 * 1000L // 5 menit
        private const val MAX_SHARED_IMAGE_BYTES = 20L * 1024L * 1024L // 20 MB
        private const val COPY_BUFFER_SIZE = 8192
        private const val REQUEST_CODE_POST_NOTIFICATIONS = 4101
        private const val REQUEST_CODE_LOCATION = 4102
        private const val LAST_LOCATION_FRESHNESS_MS = 15 * 60 * 1000L // 15 menit
        private const val LOCATION_FIX_TIMEOUT_MS = 8000L
    }

    private var shareChannel: MethodChannel? = null
    private var notificationChannel: MethodChannel? = null
    private var mediaStoreChannel: MethodChannel? = null
    private var appIconChannel: MethodChannel? = null
    private var screenBrightnessChannel: MethodChannel? = null
    private var externalUrlChannel: MethodChannel? = null
    private var locationChannel: MethodChannel? = null

    private var pendingSharedPayload: Map<String, String>? = null
    private var pendingDetectedTransaction: Map<String, Any?>? = null
    private var pendingPostNotificationResult: MethodChannel.Result? = null
    private var pendingLocationResult: MethodChannel.Result? = null
    private var pendingIconIsDark: Boolean? = null
    private var isActivityDestroyed: Boolean = false
    private val locationExecutor = Executors.newSingleThreadExecutor()

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        isActivityDestroyed = false
        sweepOrphanedSharedReceiptFiles()
        handleIncomingIntent(intent, isWarmStart = false)
    }

    override fun onResume() {
        super.onResume()
        if (isNotificationAccessGranted() && !CerahNotificationListener.isServiceConnected()) {
            tryRequestListenerRebind()
        }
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
                "setNotificationLocale" -> {
                    val localeCode = call.argument<String>("localeCode")
                    CerahNotificationListener.saveLocaleCode(applicationContext, localeCode)
                    result.success(true)
                }
                "getInitialDetectedTransaction" -> {
                    val payload = pendingDetectedTransaction
                    pendingDetectedTransaction = null
                    result.success(payload)
                }
                "isListenerServiceConnected" -> {
                    val connected = CerahNotificationListener.isServiceConnected()
                    if (!connected && isNotificationAccessGranted()) {
                        tryRequestListenerRebind()
                    }
                    result.success(connected)
                }
                "forceRebindListenerService" -> {
                    forceRebindListenerService(result)
                }
                "openAutostartSettings" -> {
                    result.success(openAutostartSettings())
                }
                "sendTestDetectionNotification" -> {
                    val sent = CerahNotificationListener.sendTestDetectionNotification(
                        applicationContext,
                    )
                    result.success(sent)
                }
                else -> result.notImplemented()
            }
        }
        notificationChannel = nChannel

        val mChannel = MethodChannel(messenger, MEDIA_STORE_CHANNEL)
        mChannel.setMethodCallHandler { call, result ->
            when (call.method) {
                "saveImageToGallery" -> {
                    val bytes = call.argument<ByteArray>("bytes")
                    val fileName = call.argument<String>("fileName") ?: "Cerah_QRIS.png"
                    if (bytes == null || bytes.isEmpty()) {
                        result.error("INVALID_ARGS", "Data gambar kosong.", null)
                        return@setMethodCallHandler
                    }
                    try {
                        val savedLocation = saveImageToGallery(bytes, fileName)
                        result.success(savedLocation)
                    } catch (_: Exception) {
                        result.error("SAVE_FAILED", "Gagal menyimpan gambar ke Galeri.", null)
                    }
                }
                else -> result.notImplemented()
            }
        }
        mediaStoreChannel = mChannel

        val iconChannel = MethodChannel(messenger, APP_ICON_CHANNEL)
        iconChannel.setMethodCallHandler { call, result ->
            when (call.method) {
                "syncLauncherIcon" -> {
                    val isDark = call.argument<Boolean>("isDark")
                    if (isDark == null) {
                        result.error("INVALID_ARGS", "Parameter isDark wajib diisi.", null)
                        return@setMethodCallHandler
                    }
                    queueLauncherIconSync(isDark)
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }
        appIconChannel = iconChannel

        val brightnessChannel = MethodChannel(messenger, SCREEN_BRIGHTNESS_CHANNEL)
        brightnessChannel.setMethodCallHandler { call, result ->
            when (call.method) {
                "setBrightness" -> {
                    val rawBrightness = call.argument<Number>("brightness")?.toFloat()
                    if (rawBrightness == null || rawBrightness.isNaN()) {
                        result.error("INVALID_ARGS", "Parameter brightness wajib diisi.", null)
                        return@setMethodCallHandler
                    }
                    val clamped = rawBrightness.coerceIn(0f, 1f)
                    runOnUiThread {
                        try {
                            val params = window.attributes
                            params.screenBrightness = clamped
                            window.attributes = params
                            result.success(true)
                        } catch (_: Exception) {
                            result.success(false)
                        }
                    }
                }
                "resetBrightness" -> {
                    runOnUiThread {
                        try {
                            val params = window.attributes
                            params.screenBrightness =
                                WindowManager.LayoutParams.BRIGHTNESS_OVERRIDE_NONE
                            window.attributes = params
                            result.success(true)
                        } catch (_: Exception) {
                            result.success(false)
                        }
                    }
                }
                else -> result.notImplemented()
            }
        }
        screenBrightnessChannel = brightnessChannel

        val urlChannel = MethodChannel(messenger, EXTERNAL_URL_CHANNEL)
        urlChannel.setMethodCallHandler { call, result ->
            when (call.method) {
                "openUrl" -> {
                    val rawUrl = call.argument<String>("url")?.trim()
                    if (rawUrl.isNullOrEmpty() || !isAllowedExternalReleaseUrl(rawUrl)) {
                        result.success(false)
                        return@setMethodCallHandler
                    }
                    result.success(openExternalHttpsUrl(rawUrl))
                }
                "getAppVersion" -> {
                    result.success(getInstalledAppVersion())
                }
                else -> result.notImplemented()
            }
        }
        externalUrlChannel = urlChannel

        val locChannel = MethodChannel(messenger, LOCATION_CHANNEL)
        locChannel.setMethodCallHandler { call, result ->
            when (call.method) {
                "hasLocationPermission" -> {
                    result.success(hasLocationPermission())
                }
                "getCurrentLocationName" -> {
                    val requestPermission = call.argument<Boolean>("requestPermission") ?: true
                    handleGetCurrentLocationName(requestPermission, result)
                }
                else -> result.notImplemented()
            }
        }
        locationChannel = locChannel
    }

    override fun onStop() {
        applyPendingLauncherIconIfNeeded()
        super.onStop()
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
        } else if (requestCode == REQUEST_CODE_LOCATION) {
            val granted = grantResults.any { it == PackageManager.PERMISSION_GRANTED }
            val pendingResult = pendingLocationResult
            pendingLocationResult = null
            if (pendingResult != null) {
                if (granted) {
                    fetchLocationNameWithPermission(pendingResult)
                } else {
                    pendingResult.success(mapOf("status" to "permission_denied"))
                }
            }
        }
    }

    override fun onDestroy() {
        isActivityDestroyed = true
        shareChannel?.setMethodCallHandler(null)
        shareChannel = null
        notificationChannel?.setMethodCallHandler(null)
        notificationChannel = null
        mediaStoreChannel?.setMethodCallHandler(null)
        mediaStoreChannel = null
        appIconChannel?.setMethodCallHandler(null)
        appIconChannel = null
        screenBrightnessChannel?.setMethodCallHandler(null)
        screenBrightnessChannel = null
        externalUrlChannel?.setMethodCallHandler(null)
        externalUrlChannel = null
        locationChannel?.setMethodCallHandler(null)
        locationChannel = null
        pendingPostNotificationResult = null
        pendingLocationResult = null
        locationExecutor.shutdownNow()
        super.onDestroy()
    }

    private fun hasLocationPermission(): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) return true
        val fineGranted = checkSelfPermission(Manifest.permission.ACCESS_FINE_LOCATION) ==
            PackageManager.PERMISSION_GRANTED
        val coarseGranted = checkSelfPermission(Manifest.permission.ACCESS_COARSE_LOCATION) ==
            PackageManager.PERMISSION_GRANTED
        return fineGranted || coarseGranted
    }

    private fun handleGetCurrentLocationName(
        requestPermission: Boolean,
        result: MethodChannel.Result,
    ) {
        if (hasLocationPermission()) {
            fetchLocationNameWithPermission(result)
            return
        }
        if (!requestPermission || Build.VERSION.SDK_INT < Build.VERSION_CODES.M) {
            result.success(mapOf("status" to "permission_denied"))
            return
        }
        pendingLocationResult?.success(mapOf("status" to "permission_denied"))
        pendingLocationResult = result
        requestPermissions(
            arrayOf(
                Manifest.permission.ACCESS_COARSE_LOCATION,
                Manifest.permission.ACCESS_FINE_LOCATION,
            ),
            REQUEST_CODE_LOCATION,
        )
    }

    private fun fetchLocationNameWithPermission(result: MethodChannel.Result) {
        val responded = AtomicBoolean(false)
        fun complete(payload: Map<String, Any?>) {
            if (!responded.compareAndSet(false, true)) return
            runOnUiThread {
                if (!isActivityDestroyed) {
                    try {
                        result.success(payload)
                    } catch (_: Exception) {
                        // Abaikan tanpa logging
                    }
                }
            }
        }

        try {
            val locationManager =
                getSystemService(Context.LOCATION_SERVICE) as? LocationManager
            if (locationManager == null) {
                complete(mapOf("status" to "unavailable"))
                return
            }

            val providers = listOf(
                LocationManager.NETWORK_PROVIDER,
                LocationManager.GPS_PROVIDER,
                LocationManager.PASSIVE_PROVIDER,
            )

            var bestLastKnown: Location? = null
            val now = System.currentTimeMillis()
            for (provider in providers) {
                try {
                    if (!locationManager.isProviderEnabled(provider)) continue
                    val loc = locationManager.getLastKnownLocation(provider) ?: continue
                    if (bestLastKnown == null || loc.time > bestLastKnown.time) {
                        bestLastKnown = loc
                    }
                } catch (_: SecurityException) {
                    // Abaikan tanpa logging
                } catch (_: Exception) {
                    // Abaikan tanpa logging
                }
            }

            if (bestLastKnown != null &&
                (now - bestLastKnown.time) <= LAST_LOCATION_FRESHNESS_MS
            ) {
                reverseGeocodeAndComplete(bestLastKnown, ::complete)
                return
            }

            val activeProvider = when {
                isProviderSafeEnabled(locationManager, LocationManager.NETWORK_PROVIDER) ->
                    LocationManager.NETWORK_PROVIDER
                isProviderSafeEnabled(locationManager, LocationManager.GPS_PROVIDER) ->
                    LocationManager.GPS_PROVIDER
                else -> null
            }

            if (activeProvider == null) {
                if (bestLastKnown != null) {
                    reverseGeocodeAndComplete(bestLastKnown, ::complete)
                } else {
                    complete(mapOf("status" to "unavailable"))
                }
                return
            }

            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                val cancellationSignal = CancellationSignal()
                Handler(Looper.getMainLooper()).postDelayed({
                    if (!responded.get()) {
                        cancellationSignal.cancel()
                        if (bestLastKnown != null) {
                            reverseGeocodeAndComplete(bestLastKnown, ::complete)
                        } else {
                            complete(mapOf("status" to "unavailable"))
                        }
                    }
                }, LOCATION_FIX_TIMEOUT_MS)

                locationManager.getCurrentLocation(
                    activeProvider,
                    cancellationSignal,
                    mainExecutor,
                ) { loc ->
                    val chosen = loc ?: bestLastKnown
                    if (chosen != null) {
                        reverseGeocodeAndComplete(chosen, ::complete)
                    } else {
                        complete(mapOf("status" to "unavailable"))
                    }
                }
            } else {
                val listener = object : LocationListener {
                    override fun onLocationChanged(location: Location) {
                        try {
                            locationManager.removeUpdates(this)
                        } catch (_: Exception) {
                            // Abaikan tanpa logging
                        }
                        reverseGeocodeAndComplete(location, ::complete)
                    }

                    @Deprecated("Deprecated in Java")
                    override fun onStatusChanged(provider: String?, status: Int, extras: Bundle?) {}
                    override fun onProviderEnabled(provider: String) {}
                    override fun onProviderDisabled(provider: String) {}
                }

                @Suppress("DEPRECATION")
                locationManager.requestSingleUpdate(
                    activeProvider,
                    listener,
                    Looper.getMainLooper(),
                )

                Handler(Looper.getMainLooper()).postDelayed({
                    if (!responded.get()) {
                        try {
                            locationManager.removeUpdates(listener)
                        } catch (_: Exception) {
                            // Abaikan tanpa logging
                        }
                        if (bestLastKnown != null) {
                            reverseGeocodeAndComplete(bestLastKnown, ::complete)
                        } else {
                            complete(mapOf("status" to "unavailable"))
                        }
                    }
                }, LOCATION_FIX_TIMEOUT_MS)
            }
        } catch (_: SecurityException) {
            complete(mapOf("status" to "permission_denied"))
        } catch (_: Exception) {
            complete(mapOf("status" to "unavailable"))
        }
    }

    private fun isProviderSafeEnabled(
        manager: LocationManager,
        provider: String,
    ): Boolean {
        return try {
            manager.isProviderEnabled(provider)
        } catch (_: Exception) {
            false
        }
    }

    private fun isMeaningfulAreaName(name: String): Boolean {
        if (name.isBlank()) return false
        if (name.matches(Regex("^\\d+$"))) return false
        if (name.matches(Regex("^(RT|RW)\\s*\\d+.*$", RegexOption.IGNORE_CASE))) return false
        return true
    }

    private fun cleanAdminAreaPart(raw: String?): String? {
        val trimmed = raw?.trim() ?: return null
        if (trimmed.isEmpty()) return null
        val cleaned = trimmed
            .replace(
                Regex(
                    "^(Kabupaten|Kab\\.|Kota Administrasi|Kota|Kecamatan|Kec\\.|Kelurahan|Kel\\.|Desa|Kalurahan)\\s+",
                    RegexOption.IGNORE_CASE,
                ),
                "",
            )
            .trim()
        val candidate = cleaned.ifEmpty { trimmed }
        return if (isMeaningfulAreaName(candidate)) candidate else null
    }

    private fun formatReadableLocation(address: Address): String? {
        val cityOrRegency = cleanAdminAreaPart(address.subAdminArea)
        val district = cleanAdminAreaPart(address.locality)
        val subDistrict = cleanAdminAreaPart(address.subLocality)
        val province = cleanAdminAreaPart(address.adminArea)

        val primary = cityOrRegency ?: district ?: subDistrict ?: province ?: return null
        val specific = listOfNotNull(subDistrict, district)
            .firstOrNull { !it.equals(primary, ignoreCase = true) }

        return if (specific != null) {
            "$primary, $specific"
        } else {
            primary
        }
    }

    private fun formatFallbackCoords(location: Location): String {
        return String.format(
            Locale.US,
            "%.4f, %.4f",
            location.latitude,
            location.longitude,
        )
    }

    private fun reverseGeocodeAndComplete(
        location: Location,
        complete: (Map<String, Any?>) -> Unit,
    ) {
        if (!Geocoder.isPresent()) {
            complete(
                mapOf(
                    "status" to "success",
                    "locationName" to formatFallbackCoords(location),
                ),
            )
            return
        }

        val geocoder = Geocoder(applicationContext, Locale("id", "ID"))
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            try {
                geocoder.getFromLocation(
                    location.latitude,
                    location.longitude,
                    1,
                    object : Geocoder.GeocodeListener {
                        override fun onGeocode(addresses: MutableList<Address>) {
                            val label = addresses.firstOrNull()?.let(::formatReadableLocation)
                                ?: formatFallbackCoords(location)
                            complete(
                                mapOf(
                                    "status" to "success",
                                    "locationName" to label,
                                ),
                            )
                        }

                        override fun onError(errorMessage: String?) {
                            complete(
                                mapOf(
                                    "status" to "success",
                                    "locationName" to formatFallbackCoords(location),
                                ),
                            )
                        }
                    },
                )
            } catch (_: Exception) {
                complete(
                    mapOf(
                        "status" to "success",
                        "locationName" to formatFallbackCoords(location),
                    ),
                )
            }
        } else {
            locationExecutor.execute {
                val label = try {
                    @Suppress("DEPRECATION")
                    val list = geocoder.getFromLocation(
                        location.latitude,
                        location.longitude,
                        1,
                    )
                    list?.firstOrNull()?.let(::formatReadableLocation)
                        ?: formatFallbackCoords(location)
                } catch (_: Exception) {
                    formatFallbackCoords(location)
                }
                complete(
                    mapOf(
                        "status" to "success",
                        "locationName" to label,
                    ),
                )
            }
        }
    }

    private fun isAllowedExternalReleaseUrl(rawUrl: String): Boolean {
        return try {
            val uri = Uri.parse(rawUrl)
            val scheme = uri.scheme?.lowercase(Locale.ROOT) ?: return false
            if (scheme != "https") return false
            if (!uri.userInfo.isNullOrEmpty()) return false
            val host = uri.host?.lowercase(Locale.ROOT) ?: return false
            host == "github.com" || host == "objects.githubusercontent.com"
        } catch (_: Exception) {
            false
        }
    }

    private fun openExternalHttpsUrl(rawUrl: String): Boolean {
        return try {
            val intent = Intent(Intent.ACTION_VIEW, Uri.parse(rawUrl)).apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            startActivity(intent)
            true
        } catch (_: Exception) {
            false
        }
    }

    private fun getInstalledAppVersion(): String? {
        return try {
            val packageInfo = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                packageManager.getPackageInfo(
                    packageName,
                    PackageManager.PackageInfoFlags.of(0),
                )
            } else {
                @Suppress("DEPRECATION")
                packageManager.getPackageInfo(packageName, 0)
            }
            packageInfo.versionName?.trim()?.takeIf { it.isNotEmpty() }
        } catch (_: Exception) {
            null
        }
    }

    private fun lightLauncherComponent(): ComponentName {
        return ComponentName(
            applicationContext,
            "${MainActivity::class.java.name}Light",
        )
    }

    private fun darkLauncherComponent(): ComponentName {
        return ComponentName(
            applicationContext,
            "${MainActivity::class.java.name}Dark",
        )
    }

    private fun isLauncherIconAlreadyMatched(targetIsDark: Boolean): Boolean {
        return try {
            val pm = applicationContext.packageManager
            val lightState = pm.getComponentEnabledSetting(lightLauncherComponent())
            val darkState = pm.getComponentEnabledSetting(darkLauncherComponent())

            // MainActivityLight default di manifest: android:enabled="true"
            val lightActive =
                lightState == PackageManager.COMPONENT_ENABLED_STATE_ENABLED ||
                    lightState == PackageManager.COMPONENT_ENABLED_STATE_DEFAULT
            // MainActivityDark default di manifest: android:enabled="false"
            val darkActive =
                darkState == PackageManager.COMPONENT_ENABLED_STATE_ENABLED

            if (targetIsDark) {
                darkActive && !lightActive
            } else {
                lightActive && !darkActive
            }
        } catch (_: Exception) {
            false
        }
    }

    /**
     * Strategi anti-force-close Xiaomi/MIUI/HyperOS:
     * Simpan target di `pendingIconIsDark` tanpa memanggil `setComponentEnabledSetting`
     * di tengah animasi/interaksi. Eksekusi ditunda aman ke `onStop()`.
     */
    private fun queueLauncherIconSync(isDark: Boolean) {
        pendingIconIsDark = if (isLauncherIconAlreadyMatched(isDark)) {
            null
        } else {
            isDark
        }
    }

    private fun applyPendingLauncherIconIfNeeded() {
        val targetIsDark = pendingIconIsDark ?: return
        pendingIconIsDark = null

        if (isLauncherIconAlreadyMatched(targetIsDark)) {
            return
        }

        try {
            val pm = applicationContext.packageManager
            val componentToEnable = if (targetIsDark) {
                darkLauncherComponent()
            } else {
                lightLauncherComponent()
            }
            val componentToDisable = if (targetIsDark) {
                lightLauncherComponent()
            } else {
                darkLauncherComponent()
            }

            // Wajib enable alias target terlebih dahulu sebelum menonaktifkan alias lama
            // agar aplikasi tidak pernah berada dalam kondisi 0 launcher icon aktif.
            pm.setComponentEnabledSetting(
                componentToEnable,
                PackageManager.COMPONENT_ENABLED_STATE_ENABLED,
                PackageManager.DONT_KILL_APP,
            )
            pm.setComponentEnabledSetting(
                componentToDisable,
                PackageManager.COMPONENT_ENABLED_STATE_DISABLED,
                PackageManager.DONT_KILL_APP,
            )

            // Cegah MIUI/HyperOS memutus listener permanen pasca-toggle komponen launcher
            if (isNotificationAccessGranted()) {
                tryRequestListenerRebind()
                val appContext = applicationContext
                Handler(Looper.getMainLooper()).postDelayed({
                    if (CerahNotificationListener.isNotificationAccessGranted(appContext) &&
                        !CerahNotificationListener.isServiceConnected()
                    ) {
                        CerahNotificationListener.tryRequestRebind(appContext)
                    }
                }, 600L)
            }
        } catch (_: Exception) {
            // Abaikan tanpa logging sesuai aturan privasi & anti-crash OS
        }
    }

    private fun saveImageToGallery(bytes: ByteArray, rawFileName: String): String {
        val safeName = rawFileName
            .replace(Regex("""[^A-Za-z0-9._-]"""), "_")
            .let { if (it.endsWith(".png", ignoreCase = true)) it else "$it.png" }

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            val relativePath = "${Environment.DIRECTORY_PICTURES}/Cerah"
            val values = ContentValues().apply {
                put(MediaStore.Images.Media.DISPLAY_NAME, safeName)
                put(MediaStore.Images.Media.MIME_TYPE, "image/png")
                put(MediaStore.Images.Media.RELATIVE_PATH, relativePath)
                put(MediaStore.Images.Media.IS_PENDING, 1)
            }

            val resolver = contentResolver
            val uri = resolver.insert(MediaStore.Images.Media.EXTERNAL_CONTENT_URI, values)
                ?: throw IllegalStateException("MediaStore insert returned null")

            try {
                resolver.openOutputStream(uri)?.use { stream ->
                    stream.write(bytes)
                    stream.flush()
                } ?: throw IllegalStateException("Cannot open MediaStore output stream")

                val doneValues = ContentValues().apply {
                    put(MediaStore.Images.Media.IS_PENDING, 0)
                }
                resolver.update(uri, doneValues, null, null)
                return "$relativePath/$safeName"
            } catch (e: Exception) {
                try {
                    resolver.delete(uri, null, null)
                } catch (_: Exception) {
                    // Abaikan error cleanup tanpa logging
                }
                throw e
            }
        }

        val picturesDir = File(
            getExternalFilesDir(Environment.DIRECTORY_PICTURES) ?: filesDir,
            "Cerah",
        )
        if (!picturesDir.exists()) {
            picturesDir.mkdirs()
        }
        val outFile = File(picturesDir, safeName)
        FileOutputStream(outFile).use { stream ->
            stream.write(bytes)
            stream.flush()
        }
        return outFile.absolutePath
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
        return CerahNotificationListener.isNotificationAccessGranted(applicationContext)
    }

    private fun tryRequestListenerRebind() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
            try {
                NotificationListenerService.requestRebind(
                    ComponentName(applicationContext, CerahNotificationListener::class.java),
                )
            } catch (_: SecurityException) {
                // Abaikan tanpa logging
            } catch (_: Exception) {
                // Abaikan tanpa logging
            }
        }
    }

    /**
     * Memaksa `NotificationManagerService` menyambung ulang `CerahNotificationListener` secara
     * instan (0 detik tunggu) tanpa mencabut izin Notification Access dan tanpa memicu dialog
     * countdown 10 detik pada Xiaomi MIUI/HyperOS.
     */
    private fun forceRebindListenerService(result: MethodChannel.Result) {
        if (!isNotificationAccessGranted()) {
            result.success(false)
            return
        }

        val appContext = applicationContext
        val component = ComponentName(appContext, CerahNotificationListener::class.java)
        val pm = appContext.packageManager

        tryRequestListenerRebind()

        try {
            pm.setComponentEnabledSetting(
                component,
                PackageManager.COMPONENT_ENABLED_STATE_DISABLED,
                PackageManager.DONT_KILL_APP,
            )
        } catch (_: Exception) {
            // Abaikan tanpa logging
        } finally {
            try {
                pm.setComponentEnabledSetting(
                    component,
                    PackageManager.COMPONENT_ENABLED_STATE_ENABLED,
                    PackageManager.DONT_KILL_APP,
                )
            } catch (_: Exception) {
                // Abaikan tanpa logging
            }
        }

        tryRequestListenerRebind()

        Handler(Looper.getMainLooper()).postDelayed({
            if (!CerahNotificationListener.isServiceConnected()) {
                CerahNotificationListener.tryRequestRebind(appContext)
            }
            if (!isActivityDestroyed) {
                try {
                    result.success(CerahNotificationListener.isServiceConnected())
                } catch (_: Exception) {
                    // Abaikan tanpa logging
                }
            }
        }, 450L)
    }

    private fun openAutostartSettings(): Boolean {
        val oemAutostartComponents = listOf(
            // Xiaomi / HyperOS / MIUI
            ComponentName(
                "com.miui.securitycenter",
                "com.miui.permcenter.autostart.AutoStartManagementActivity",
            ),
            ComponentName(
                "com.miui.securitycenter",
                "com.miui.powercenter.PowerSettings",
            ),
            // ColorOS / Oppo / Realme / OnePlus (Oplus)
            ComponentName(
                "com.coloros.safecenter",
                "com.coloros.safecenter.permission.startup.StartupAppListActivity",
            ),
            ComponentName(
                "com.coloros.safecenter",
                "com.coloros.safecenter.startupapp.StartupAppListActivity",
            ),
            ComponentName(
                "com.oplus.safecenter",
                "com.oplus.safecenter.permission.startup.StartupAppListActivity",
            ),
            ComponentName(
                "com.oppo.safe",
                "com.oppo.safe.permission.startup.StartupAppListActivity",
            ),
            // Vivo / iQOO
            ComponentName(
                "com.vivo.permissionmanager",
                "com.vivo.permissionmanager.activity.BgStartUpManagerActivity",
            ),
            ComponentName(
                "com.iqoo.secure",
                "com.iqoo.secure.ui.phoneoptimize.BgStartUpManager",
            ),
            ComponentName(
                "com.iqoo.secure",
                "com.iqoo.secure.ui.phoneoptimize.AddWhiteListActivity",
            ),
            // Samsung One UI
            ComponentName(
                "com.samsung.android.lool",
                "com.samsung.android.sm.battery.ui.BatteryActivity",
            ),
            ComponentName(
                "com.samsung.android.lool",
                "com.samsung.android.sm.ui.battery.BatteryActivity",
            ),
            ComponentName(
                "com.samsung.android.sm",
                "com.samsung.android.sm.ui.battery.BatteryActivity",
            ),
            // Huawei / Honor / Asus / OnePlus legacy
            ComponentName(
                "com.huawei.systemmanager",
                "com.huawei.systemmanager.startupmgr.ui.StartupNormalAppListActivity",
            ),
            ComponentName(
                "com.asus.mobilemanager",
                "com.asus.mobilemanager.autostart.AutoStartActivity",
            ),
            ComponentName(
                "com.oneplus.security",
                "com.oneplus.security.chainlaunch.view.ChainLaunchAppListActivity",
            ),
        )

        for (component in oemAutostartComponents) {
            try {
                val intent = Intent().apply {
                    this.component = component
                    addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                }
                startActivity(intent)
                return true
            } catch (_: Exception) {
                // Coba intent OEM berikutnya tanpa logging
            }
        }

        return openAppDetailsSettings()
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
            var exceededLimit = false
            var totalBytes = 0L
            val copied = contentResolver.openInputStream(uri)?.use { input ->
                FileOutputStream(tempFile).use { output ->
                    val buffer = ByteArray(COPY_BUFFER_SIZE)
                    while (true) {
                        val bytesRead = input.read(buffer)
                        if (bytesRead == -1) break
                        if (bytesRead == 0) continue
                        totalBytes += bytesRead.toLong()
                        if (totalBytes > MAX_SHARED_IMAGE_BYTES) {
                            exceededLimit = true
                            break
                        }
                        output.write(buffer, 0, bytesRead)
                    }
                    if (!exceededLimit) {
                        output.flush()
                    }
                }
                true
            } ?: false

            if (exceededLimit) {
                try {
                    if (tempFile.exists()) {
                        tempFile.delete()
                    }
                } catch (_: Exception) {
                    // Abaikan error hapus file parsial; dilarang mencatat log URI/konten sensitif
                }
                return mapOf(
                    "type" to "error",
                    "errorMessage" to "Ukuran gambar struk terlalu besar (maksimal 20 MB).",
                )
            }

            if (copied && totalBytes > 0L && tempFile.exists() && tempFile.length() > 0L) {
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
