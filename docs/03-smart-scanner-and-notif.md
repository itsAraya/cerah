# Spesifikasi 03 — Hybrid Smart Scanner & Android Notification Listener

## 1. Platform Guard Rule
Seluruh fitur kamera langsung dan listener notifikasi Android wajib dibungkus pengecekan:
```dart
if (!kIsWeb && Platform.isAndroid) { ... }
```
Pada platform Desktop, tombol `Scan` tetap dapat dibuka untuk memilih file gambar struk/screenshot transfer dari komputer (OCR Galeri), sementara layanan notifikasi menampilkan status `"Hanya aktif di perangkat Android"`.

## 2. Hybrid Smart Scanner (100% Offline)
1. **Mode A — EMVCo QRIS Parser (`mobile_scanner`):**
   - Baca string QRIS standar Bank Indonesia (format TLV: `Tag` 2 digit + `Length` 2 digit + `Value`).
   - Ekstrak **Tag `59`** (`Merchant Name`) -> isi otomatis ke field `merchant_or_note`.
   - Ekstrak **Tag `60`** (`Merchant City`) -> pelengkap catatan.
   - Ekstrak **Tag `54`** (`Transaction Amount`) -> jika ada (QRIS Dinamis), langsung isi nominal. Jika tidak ada (QRIS Statis warung/gerobak), arahkan fokus kursor ke field nominal.
   - Pilih akun pembayaran default (`is_default_payment == 1`) secara otomatis.
2. **Mode B — Receipt & Transfer Screenshot OCR (`google_mlkit_text_recognition`):**
   - Mendukung tangkapan kamera maupun pemilihan gambar dari galeri.
   - Jalankan ekstraksi teks lokal di perangkat, cari angka nominal terbesar di sekitar kata kunci (`Total`, `Total Bayar`, `Nominal`, `Rp`) via Regex, lalu lempar hasilnya ke form konfirmasi Quick-Add.

## 3. Android `NotificationListenerService` (Privacy-First)
- **Implementasi Native:** Class Kotlin `CerahNotificationListener` mewarisi `NotificationListenerService` pada `android/app/src/main/kotlin/...`, terhubung ke Flutter melalui `MethodChannel` / `EventChannel` serta `flutter_local_notifications`.
- **3 Aturan Keamanan Mutlak:**
  1. **Strict Package Whitelist:** Baris pertama di dalam `onNotificationPosted(sbn: StatusBarNotification)` wajib memeriksa `sbn.packageName` terhadap daftar whitelist aplikasi keuangan milik user (misal: `com.jago.digitalBanking`, `com.gojek.app`, `id.dana`, `com.shopee.id`, `com.bca`). Jika tidak cocok, langsung `return` tanpa membaca isi notifikasi.
  2. **Zero Raw Storage & Zero Logging:** Ekstrak nominal (`Rp[\d.,]+`) dan nama merchant menggunakan Regex di RAM. **Dilarang keras** menyimpan teks mentah notifikasi ke SQLite atau mencetaknya ke `Log.d()`, `print()`, maupun `debugPrint()`.
  3. **Interaksi Tanpa Overlay:** Jangan meminta izin *Draw Over Other Apps*. Munculkan **Local Notification** dari aplikasi Cerah sendiri: *"Transaksi Rp15.000 di Tahu Walik terdeteksi — Ketuk untuk catat"*, yang ketika diketuk langsung membuka Quick-Add Bottom Sheet dengan nominal dan tujuan sudah terisi.
