<p align="center">
  <img src="assets/branding/cerah_logo_transparent.png" alt="Logo Cerah" width="128" />
</p>

<h1 align="center">Cerah</h1>

<p align="center">
  <strong>Aplikasi Personal Money Management 100% Offline-First untuk Menghilangkan <em>Phantom Balance</em></strong>
</p>

<p align="center">
  <a href="https://github.com/itsAraya/cerah/actions/workflows/build-android.yml">
    <img src="https://github.com/itsAraya/cerah/actions/workflows/build-android.yml/badge.svg" alt="Build Android APK (Release)" />
  </a>
  <img src="https://img.shields.io/badge/Flutter-3.x%20%7C%20Dart%203-0284C7?logo=flutter&logoColor=white" alt="Flutter" />
  <img src="https://img.shields.io/badge/Platform-Android--First-0EA5E9?logo=android&logoColor=white" alt="Android-First" />
  <img src="https://img.shields.io/badge/Storage-100%25%20Offline%20SQLite-0369A1?logo=sqlite&logoColor=white" alt="100% Offline-First" />
  <img src="https://img.shields.io/badge/Privacy-Zero%20Cloud%20%7C%20100%25%20RAM%20Notif-10B981" alt="Privacy-First" />
</p>

---

## Mengapa Cerah? (Masalah *Phantom Balance*)

Pernah melihat saldo rekening terlihat masih lega, padahal diam-diam sebagian besar uang tersebut sudah terikat kewajiban rutin (kirim ke keluarga, kos, tagihan bulanan), cicilan *PayLater* yang baru jatuh tempo bulan depan, atau tabungan darurat? Itulah ***Phantom Balance*** — ilusi saldo aman yang sering membuat pengeluaran terasa ringan hingga akhirnya defisit di akhir siklus.

**Cerah** memisahkan secara tegas antara **uang fisik di rekening (`Account`)**, **uang yang sudah dikunci untuk kewajiban/tujuan (`Pocket`)**, dan **label analitik (`Category`)**. Hasilnya adalah satu angka jujur di layar utama:

- **Uang Bebas Pakai (*Safe-to-Spend*):** sisa dana likuid yang benar-benar aman dibelanjakan setelah seluruh kewajiban terkunci.
- **Batas Aman Harian (*Daily Spending Limit*):** panduan belanja harian otomatis berdasarkan sisa hari pada siklus pemasukan aktif Anda.
- **Transparansi Penuh:** bila penambahan pos kewajiban baru membuat *Safe-to-Spend* minus, Cerah menampilkannya secara jujur dengan peringatan defisit — tidak pernah disembunyikan atau di-*clamp* ke `Rp 0`.

---

## Galeri Tampilan Aplikasi

> *Seluruh tangkapan layar di bawah menggunakan data simulasi anonim pada tema **Blue Sky Expressive Material 3**.*

### Dashboard Utama (Light Mode & Dark Mode)

| Home Dashboard — Light Mode | Home Dashboard — Dark Mode |
| :---: | :---: |
| <img src="docs/screenshots/01_home_light.png" alt="Home Dashboard Light Mode" width="270" /> | <img src="docs/screenshots/02_home_dark.png" alt="Home Dashboard Dark Mode" width="270" /> |
| *Hero Safe-to-Spend, Cycle Progress Ring, Pockets Grid, Privacy Peek, Arsip, & Transaksi Terakhir* | *Palet Blue Sky Dark adaptif dengan tombol tema Matahari ↔ Bulan & efek Solar-Lunar Reveal* |

### Pencatatan Cepat & Riwayat Transaksi

| Quick-Add Transaction | Full Transaction History |
| :---: | :---: |
| <img src="docs/screenshots/03_quick_add.png" alt="Quick-Add Transaction" width="270" /> | <img src="docs/screenshots/04_transaction_history.png" alt="Transaction History" width="270" /> |
| *Catat Pengeluaran, Pemasukan Utama, atau Transfer dalam 3 langkah + pemilih waktu* | *Pencarian real-time, filter Tipe/Periode/Akun/Kategori, alur Transfer `A → B`, & edit/hapus atomik* |

### Patungan (*Smart Split Bill*) & Rincian Piutang

| Smart Split Bill (Bagi Rata & Struk) | Receivable Detail & Tagihan WhatsApp |
| :---: | :---: |
| <img src="docs/screenshots/05_split_bill.png" alt="Smart Split Bill" width="270" /> | <img src="docs/screenshots/06_receivable_detail.png" alt="Receivable Detail" width="270" /> |
| *Mode Bagi Rata & Per Pesanan (ShopeeFood/GoFood/Resto) dengan item shared, ongkir, & voucher* | *Pelunasan penuh/sebagian per teman, tampilkan QRIS Saya, & salin rincian tagihan siap kirim ke WhatsApp* |

### Dompet & Akun serta Penyesuaian Saldo

| Accounts Management | Balance Reconciliation |
| :---: | :---: |
| <img src="docs/screenshots/07_accounts.png" alt="Accounts Management" width="270" /> | <img src="docs/screenshots/08_reconcile_balance.png" alt="Reconcile Balance" width="270" /> |
| *Pemisahan ketat aset `LIQUID` vs liabilitas `LIABILITY` dengan proteksi akun default tunggal* | *Pratinjau langsung selisih saldo & proyeksi Safe-to-Spend (Koreksi Langsung vs Transaksi Penyesuaian)* |

### Analitik, Proyeksi Pertumbuhan, OCR Struk, & Notifikasi Bank

| Analitik & Arus Kas Bulanan | Proyeksi Pertumbuhan (Dark Mode) |
| :---: | :---: |
| <img src="docs/screenshots/09_analytics_cashflow.png" alt="Analytics Cashflow" width="270" /> | <img src="docs/screenshots/10_analytics_projection_dark.png" alt="Growth Projection Dark Mode" width="270" /> |
| *Net Worth, Savings Rate, grafik arus kas bulanan (tanpa transfer internal), & ekspor CSV ramah AI* | *Proyeksi kekayaan bersih 3/6/12/36 bulan & rincian pengeluaran per kategori* |

| Smart Receipt OCR (On-Device) | Deteksi Notifikasi Bank (100% RAM) |
| :---: | :---: |
| <img src="docs/screenshots/11_receipt_ocr.png" alt="Smart Receipt OCR" width="270" /> | <img src="docs/screenshots/12_notification_settings.png" alt="Bank Notification Settings" width="270" /> |
| *Dual-Pass OCR 100% di perangkat via Google ML Kit dengan pemilihan cepat kandidat nominal* | *Strict Package Whitelist, nol penyimpanan OTP/teks mentah, Instant Rebind, & pintasan Autostart OEM* |

---

## Daftar Fitur Utama

### 1. *Safe-to-Spend Engine* & *Configurable Income Cycle*
- **Siklus Fleksibel:** Durasi siklus tidak pernah di-*hardcode* — default `14` hari, namun bebas diubah kapan saja ke `7`, `23`, `30` hari, atau angka kustom (`1–365` hari).
- **Dua Mode Pemicu Siklus:** Mendukung **`EVENT_DRIVEN`** (siklus otomatis reset & menghitung ulang batas harian setiap kali *Pemasukan Utama* dicatat) serta **`FIXED_DATE`** (tanggal gajian tetap tiap bulan, aman termasuk tanggal 31 pada bulan Februari/April).
- **Potongan Kewajiban Dinamis (*Dynamic Obligation Split*):** Setiap *Pemasukan Utama* masuk otomatis memotong jatah pocket kewajiban secara proporsional terhadap siklus aktif & periode tagihan pocket (`50%` pada siklus `14` hari, `100%` pada siklus `30` hari, dst.) dengan batas maksimal **100% target** (*anti-overdeduction*).
- **Simulasi Langsung (*Live Simulation Preview*):** Lihat proyeksi potongan otomatis tiap pocket secara real-time sebelum menyimpan perubahan siklus.

### 2. *Dynamic Custom Pockets* & Siklus Hidup Amplop
- **6 Tipe Perilaku Pocket:**
  - `FIXED_COMMITMENT` — Kewajiban rutin (kirim keluarga, kos, listrik).
  - `INSTALLMENT_RESERVE` — Akrual *PayLater* otomatis (setiap belanja memakai akun `LIABILITY` langsung menambah cadangan di pocket ini agar *Safe-to-Spend* turun seketika).
  - `SINKING_FUND` — Dana darurat & tabungan terencana.
  - `SPENDING_CAP` — Batas belanja berkala.
  - `DEBT_PAYABLE` (**Hutangku**) — Pelacakan hutang pribadi dengan tombol cepat *Kunci Penuh*.
  - `DEBT_RECEIVABLE` (**Piutang Teman**) — Dana talangan yang tidak memotong kas dua kali dan ditampilkan transparan pada kapsul *Total hak uangmu*.
- **Privasi & Kontrol Penuh (*Hide*, *End/Close*, & *Archive*):**
  - ***Hide Pocket* + *Privacy Peek*:** Sembunyikan pocket sensitif dari Beranda tanpa melepas kunci kasnya; tetap ikut potongan siklus otomatis & bisa diintip kapan saja lewat chip `Tersembunyi (N)`.
  - ***End / Close Pocket*:** Tutup pocket saat target tercapai atau hutang/piutang lunas — jika masih ada saldo terkunci, pilih **Cairkan Sisa ke Safe-to-Spend** atau **Catat Pengeluaran Penutup + Tutup** secara atomik.
  - **Arsip Pocket:** Bedakan pocket **Selesai / Lunas** vs **Dijeda**, aktifkan kembali kapan saja dengan pratinjau dampak defisit, atau hapus permanen secara FK-safe.

### 3. *Multi-Person Split Bill* & Pelunasan Piutang
- **Mode Bagi Rata:** Hitung patungan cepat (ikut atau tidak ikut patungan) dengan distribusi sisa pembagian `+Rp 1` secara adil tanpa desimal.
- **Mode Per Pesanan (*Itemized* Struk):** Pindai/tempel struk ShopeeFood, GoFood, GrabFood, atau restoran — mendukung item *shared*, ongkir, biaya layanan, kemasan, pajak, serta diskon/voucher menggunakan perhitungan presisi `int`/`BigInt` (*Largest Remainder*).
- **Rincian Piutang & Tagihan WhatsApp:** Catat pelunasan **Tandai Lunas** atau **Bayar Sebagian** per teman (tanpa mereset siklus pemasukan), tampilkan **QRIS Saya**, dan salin rekap tagihan rapi siap tempel ke grup WhatsApp.

### 4. Manajemen Akun & Penyesuaian Saldo (*Balance Reconciliation*)
- Kelola akun likuid (`Bank Jago`, `GoPay`, `DANA`, `ShopeePay`, `BRImo BRI`, `Grab`, `BYOND by BSI`, `Flip`, `Tunai`, atau akun kustom) serta akun liabilitas (`Shopee PayLater`, `GoPayLater`, kartu kredit) dalam satu tempat.
- **Sesuaikan Saldo (*Reconcile*):** Cocokkan saldo aplikasi dengan saldo nyata di bank melalui **Koreksi Langsung** (tanpa mengotori grafik pengeluaran) atau **Catat Transaksi Penyesuaian** (non-utama), lengkap dengan pratinjau langsung selisih & proyeksi *Safe-to-Spend*.

### 5. Riwayat Transaksi Lengkap & Edit/Hapus Atomik
- Pencarian real-time berdasarkan merchant/catatan, kategori, atau akun.
- Filter multi-dimensi (Tipe, Periode *Siklus Ini* / *Bulan Ini* / *Kustom*, Akun, Kategori) dengan kartu ringkasan arus kas yang secara cerdas mengecualikan `TRANSFER` internal.
- **Edit & Hapus Atomik:** Mengubah nominal, akun, pocket, atau menghapus transaksi akan membalikkan dan menerapkan ulang seluruh saldo akun & alokasi pocket secara akurat dalam satu transaksi SQLite.

### 6. *On-Device Receipt OCR*, *Share-to-Cerah*, & *QRIS Saya*
- **Dual-Pass OCR 100% Offline:** Foto struk atau pilih tangkapan layar bukti transfer dari galeri; diproses langsung di perangkat memakai `Google ML Kit Text Recognition` + *image pre-processing* di isolate tanpa mengirim gambar ke server mana pun, lengkap dengan pilihan cepat kandidat nominal (*1-tap quick-pick*).
- ***Share-to-Cerah* (Android):** Kirim langsung tangkapan layar bukti transfer atau teks dari aplikasi bank/e-wallet ke Cerah melalui menu *Share* Android — file cache sementara otomatis dihapus di blok `finally` dan form *Quick-Add* langsung terisi.
- **QRIS Saya:** Unggah gambar QRIS pribadi Anda secara lokal (tidak ada aset QRIS bawaan di dalam APK), tampilkan dengan latar putih murni & *auto-brightness* otomatis di Android, serta bagikan/simpan dengan satu ketukan.

### 7. Deteksi Notifikasi Bank *Privacy-First* (Android)
- **Strict Package Whitelist:** Baris pertama `CerahNotificationListener.onNotificationPosted` memeriksa `packageName` terhadap daftar whitelist aplikasi keuangan yang Anda pilih. Aplikasi lain langsung dilewati tanpa dibaca.
- **100% Pemrosesan di RAM:** Ekstraksi nominal, tipe transaksi, dan merchant terjadi murni di memori sementara (RAM). Pesan OTP, kode verifikasi, dan promo langsung ditolak; **nol penyimpanan teks mentah ke SQLite & nol logging**.
- **Anti-Unbind & *Instant Rebind*:** Dilengkapi *auto-rebind* saat `onListenerDisconnected`, saat aplikasi dibuka, pasca-ganti ikon dinamis, pasca-reboot (`BOOT_COMPLETED`), tombol **Sambungkan Ulang Instan** tanpa mencabut izin (bebas hitung mundur 10 detik Xiaomi/HyperOS), serta pintasan **Baterai Tanpa Batasan** & **Autostart OEM**.

### 8. Analitik, Proyeksi Pertumbuhan, Ekspor CSV AI, & Backup JSON Lokal
- **Analitik & Proyeksi:** Pantau Kekayaan Bersih (*Net Worth* = `LIQUID - LIABILITY`), *Savings Rate*, diagram arus kas bulanan (`3 Bln` / `6 Bln` / `1 Thn`), proyeksi pertumbuhan (`3` / `6` / `12` / `36` bulan), dan rincian pengeluaran per kategori.
- **AI-Ready CSV Export:** Ekspor riwayat transaksi berstandar RFC-4180 (dengan kolom `signed_cashflow_idr` & `destination_account`) untuk dianalisis di spreadsheet atau asisten AI favorit Anda.
- **Local JSON Backup & Restore:** Cadangkan dan pulihkan seluruh 6 tabel database lokal ke file `.json` secara atomik dengan validasi skema, enum, integritas *foreign key*, dan pratinjau data sebelum menimpa.

### 9. *Blue Sky Expressive M3*, Dwibahasa (ID / EN), & *In-App Update Checker*
- Tampilan *Soft Minimalism* + Expressive Material 3 dengan tipografi angka sejajar (`FontFeature.tabularFigures()`).
- **Light & Dark Mode + *Solar-Lunar Circular Reveal*:** Ketuk logo Matahari ↔ Bulan di header untuk transisi tema melingkar halus sekaligus sinkronisasi ***Dynamic Launcher Icon*** Android otomatis.
- Dukungan penuh **Bahasa Indonesia (`id`)** dan **English (`en`)** secara instan tanpa restart aplikasi (termasuk notifikasi lokal Android).
- ***In-App Update Checker* & *Changelog* (100% *Offline-Safe* & *Read-Only*):** Pengecekan versi rilis otomatis di latar belakang (maksimal 1x/24 jam, nol transmisi data keuangan) serta tombol **Cek Pembaruan** manual di menu Pengaturan lengkap dengan ringkasan *Apa yang Baru* dan tombol unduh APK 1-klik.

---

## Cara Download & Install APK

### Opsi 1: GitHub Releases *(Direkomendasikan — 1 Klik Tanpa Login GitHub)*

1. **Buka Halaman Releases:** Kunjungi **[GitHub Releases Cerah](https://github.com/itsAraya/cerah/releases)** dan pilih versi rilis stabil terbaru di bagian atas.
2. **Unduh APK Langsung:** Pada bagian **Assets**, ketuk file **`cerah-vX.Y.Z.apk`** untuk mengunduh langsung ke perangkat Android Anda (tidak perlu login GitHub dan tidak perlu ekstrak `.zip`).
3. **Install di Android:** Buka file `.apk` yang baru diunduh lalu pilih **Install / Pasang**.
   > **Catatan *Install Unknown Apps*:** Karena APK diinstal langsung di luar Google Play Store, Android akan meminta izin **Install unknown apps / Pasang aplikasi tidak dikenal** satu kali untuk aplikasi *Browser* atau *File Manager* Anda. Aktifkan izin tersebut, lalu lanjutkan instalasi.
4. **Update Berikutnya Lebih Praktis:** Setelah terpasang, Cerah akan memberi tahu Anda secara otomatis jika ada rilis baru melalui jendela **Update Tersedia** (*What's New* + tombol unduh APK 1-klik) — atau Anda dapat mengecek kapan saja lewat **Pengaturan → Pembaruan Aplikasi**.

### Opsi 2: GitHub Actions Artifacts *(Alternatif untuk Development Build Terbaru)*

Jika Anda ingin mencoba perubahan terbaru di branch `main` sebelum tag rilis diterbitkan:

1. Buka tab **[Actions](https://github.com/itsAraya/cerah/actions)** *(login akun GitHub diperlukan untuk mengunduh artifact)*.
2. Pilih workflow **[Build Android APK (Release)](https://github.com/itsAraya/cerah/actions/workflows/build-android.yml)**, lalu buka run terbaru yang berstatus hijau (**✓**).
3. Gulir ke bagian **Artifacts**, unduh **`cerah-app-release`** (`.zip`), ekstrak untuk mendapatkan **`app-release.apk`**, lalu pasang di Android.

---

## Panduan Setup Awal & Penggunaan Singkat

1. **Langkah 1 — Sesuaikan Saldo Awal Rekening**
   Buka menu **Dompet & Akun** (ketuk tulisan *Total Saldo Bank* pada kartu utama di Beranda atau buka melalui **Pengaturan**). Pilih rekening/e-wallet yang Anda gunakan (`Bank Jago`, `GoPay`, `DANA`, `Tunai`, `Shopee PayLater`, dll.) lalu ketuk **Sesuaikan Saldo** untuk memasukkan saldo nyata Anda saat ini.
2. **Langkah 2 — Buat Pocket Kewajiban/Tabungan & Atur Siklus Pemasukan**
   - Di Beranda, ketuk **+ Tambah Pocket** untuk membuat amplop kewajiban rutin, tabungan, atau cadangan cicilan (misal *Kirim Keluarga*, *Kos*, *Dana Darurat*).
   - Ketuk indikator siklus (**Hari X/Y • Sisa Z hr**) di header atau buka **Pengaturan** untuk memilih durasi siklus (`14`, `23`, `30`, atau kustom) serta mode **`EVENT_DRIVEN`** vs **`FIXED_DATE`**.
3. **Langkah 3 — Catat Pemasukan Utama Pertama**
   Ketuk **+ Catat** → pilih tab **Pemasukan** → masukkan nominal gaji/pemasukan utama dan pastikan toggle **Pemasukan Utama** aktif. Cerah otomatis mereset siklus aktif dan menyisihkan alokasi ke seluruh Pocket kewajiban sesuai rasio siklus Anda.
4. **Langkah 4 — (Opsional) Aktifkan Deteksi Notifikasi Bank & Backup Rutin**
   - Masuk ke **Pengaturan → Deteksi Notifikasi Bank**, aktifkan **Akses Notifikasi** & izin **Notifikasi Lokal (Android 13+)**, lalu pilih aplikasi bank/e-wallet pada daftar Whitelist.
   - Untuk keandalan penuh di perangkat **Xiaomi / HyperOS, Oppo / ColorOS, Vivo, atau Samsung**, ketuk pintasan **Penghemat Baterai (Tanpa Batasan / Unrestricted)** dan **Mulai Otomatis (Autostart)** langsung dari layar tersebut. Jika koneksi service sempat terputus oleh OS, ketuk **Sambungkan Ulang Instan**.
   - Karena seluruh data tersimpan **100% lokal di perangkat Anda**, lakukan ekspor file **Cadangan JSON** secara berkala melalui **Pengaturan → Cadangkan & Pulihkan Data**.

---

## Arsitektur & Panduan Development Lokal

### Tech Stack
| Lapisan | Teknologi |
| :--- | :--- |
| **Framework & Bahasa** | Flutter & Dart 3 (`sdk: ^3.14.0`) |
| **Database Lokal** | Drift (`drift: ^2.35.4`) + SQLite3 Native Assets (`sqlite3: ^3.9.1`), Schema `v5` |
| **State Management** | Riverpod (`flutter_riverpod: ^2.6.1`) |
| **Grafik & Visualisasi** | `fl_chart: ^1.0.0`, Blue Sky Expressive Material 3 |
| **On-Device OCR & Gambar** | `google_mlkit_text_recognition: ^0.15.0`, `image_picker`, `image` |
| **Preferensi & Berkas** | `shared_preferences`, `share_plus`, `file_selector`, `path_provider` |
| **Preview Desktop** | Linux Desktop native (`flutter run -d linux`) + `device_preview: ^1.2.0` |
| **CI/CD Build** | GitHub Actions (`ubuntu-latest`, JDK 21, Flutter `stable`) |

### Aturan Arsitektur & Keamanan Inti
- **Pemisahan 3 Entitas Data:** `Account` (aset likuid & liabilitas), `Pocket` (amplop virtual yang memengaruhi *Safe-to-Spend*), dan `Category` (label analitik murni tanpa saldo).
- **Rumus Invarian Keuangan:**
  ```text
  Main_Safe_To_Spend   = Total_Liquid_Assets - SUM(Active_Locking_Pockets.allocated_amount)
  Daily_Spending_Limit = Main_Safe_To_Spend > 0 ? (Main_Safe_To_Spend ~/ max(1, Remaining_Days)) : 0
  ```
- **Presisi Rupiah Murni `int`:** Seluruh nominal uang Rupiah di Dart dan SQLite wajib bertipe `int` (`INTEGER`) / `BigInt` — tanpa `double` atau `float` untuk mencegah galat pembulatan.
- **100% Offline-First & Zero Raw Notification Storage:** Tidak ada backend/cloud server. Pemrosesan OCR dan Notifikasi Bank terjadi sepenuhnya di perangkat/RAM tanpa menyimpan teks mentah atau mencetak log sensitif.
- **Multi-Platform Guard:** Seluruh API khusus Android (`NotificationListenerService`, ML Kit, MediaStore, Dynamic App Icon, Auto-Brightness) dibungkus `if (!kIsWeb && Platform.isAndroid)` agar dapat dikompilasi dan diuji mulus di Linux Desktop tanpa Android Studio.

### Menjalankan Secara Lokal (Linux Desktop + `DevicePreview`)

```bash
# 1. Clone repository
git clone https://github.com/itsAraya/cerah.git
cd cerah

# 2. Pasang dependensi Flutter
flutter pub get

# 3. (Opsional, bila mengubah tabel Drift) Generate kode database
dart run build_runner build --delete-conflicting-outputs

# 4. Analisis statis & jalankan seluruh unit/widget test
dart analyze
flutter test

# 5. Jalankan preview interaktif Linux Desktop dengan bingkai DevicePreview
flutter run -d linux
```

### Menerbitkan Rilis Baru (Auto GitHub Releases)

Setiap kali tag SemVer berpola `vX.Y.Z` di-push ke GitHub, workflow **[Build Android APK (Release)](.github/workflows/build-android.yml)** otomatis menjalankan seluruh unit test, mengompilasi APK rilis (`--build-name` + `--build-number` + `--dart-define=CERAH_APP_VERSION`), dan menerbitkan halaman **GitHub Release** lengkap dengan *release notes* otomatis serta lampiran file **`cerah-vX.Y.Z.apk`**:

```bash
# Pastikan versi di pubspec.yaml & AppUpdateService.defaultAppVersion selaras,
# lalu buat dan push tag rilis:
git tag v1.1.0
git push origin v1.1.0
```

> **Opsional — Release Signing Keystore di CI:** Untuk menandatangani APK rilis dengan keystore produksi Anda sendiri (agar pembaruan di Android dapat menimpa instalasi sebelumnya tanpa *uninstall*), tambahkan 4 GitHub Repository Secrets: `CERAH_KEYSTORE_BASE64`, `CERAH_KEYSTORE_PASSWORD`, `CERAH_KEY_ALIAS`, dan `CERAH_KEY_PASSWORD`. Jika secret belum diset, workflow tetap aman memakai *debug signing fallback*.

### Dokumentasi Teknis Internal
- [GEMINI.md](GEMINI.md) — Arsitektur global, aturan keuangan, privasi, dan standar kerja proyek.
- [docs/01-database-and-core-engine.md](docs/01-database-and-core-engine.md) — Desain skema database & *Recalculation Engine*.
- [docs/02-ui-blue-sky-material3.md](docs/02-ui-blue-sky-material3.md) — Panduan desain sistem *Blue Sky Expressive M3*.
- [docs/03-smart-scanner-and-notif.md](docs/03-smart-scanner-and-notif.md) — Spesifikasi OCR struk & *NotificationListenerService*.
- [docs/04-edge-cases-checklist.md](docs/04-edge-cases-checklist.md) — Daftar skenario *edge-case* perhitungan keuangan (`EC-01` s.d. `EC-08`).
- [docs/PROGRESS.md](docs/PROGRESS.md) — Pelacak progres implementasi fase 1 hingga fase 6 & skema aktif `v5`.
