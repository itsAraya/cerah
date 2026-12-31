<div align="center">

<img src="assets/branding/cerah_logo_transparent.png" alt="Cerah Logo" width="120" />

# Cerah

**Personal Money Management 100% Offline-First untuk Menghilangkan *Phantom Balance***

[![Latest Release](https://img.shields.io/github/v/release/itsAraya/cerah?style=for-the-badge&color=0284C7&label=Release)](https://github.com/itsAraya/cerah/releases/latest)
[![Build Android APK](https://img.shields.io/github/actions/workflow/status/itsAraya/cerah/build-android.yml?branch=main&style=for-the-badge&label=Android%20APK)](https://github.com/itsAraya/cerah/actions/workflows/build-android.yml)
[![Flutter](https://img.shields.io/badge/Flutter-3.x%20%7C%20Dart%203-0EA5E9?style=for-the-badge&logo=flutter&logoColor=white)](#tech-stack)
[![Offline First](https://img.shields.io/badge/100%25_Offline-SQLite%2FDrift-0369A1?style=for-the-badge&logo=sqlite&logoColor=white)](#architecture)
[![Privacy First](https://img.shields.io/badge/Privacy-RAM--Only_%7C_Zero_Cloud-10B981?style=for-the-badge&logo=shield&logoColor=white)](#security--privacy)

<p>
  <a href="#why-cerah">Mengapa Cerah?</a> •
  <a href="#screenshots">Screenshots</a> •
  <a href="#features">Fitur Utama</a> •
  <a href="#download-install">Download APK</a> •
  <a href="#quick-start">Mulai Cepat</a> •
  <a href="#architecture">Arsitektur</a> •
  <a href="#development">Development</a>
</p>

</div>

---

<a id="why-cerah"></a>
## Mengapa Cerah?

Sebagian besar aplikasi pencatat keuangan hanya menampilkan **total saldo rekening**. Masalahnya, saldo yang tampak besar sering kali adalah ***Phantom Balance*** — uang yang sebenarnya sudah terikat untuk kirim keluarga, bayar kos, cicilan *PayLater* bulan depan, atau dana darurat.

**Cerah** memisahkan secara ketat **tempat uang fisik (`Account`)**, **uang yang dikunci untuk kewajiban/tujuan (`Pocket`)**, dan **label analitik (`Category`)**, lalu menyajikannya menjadi satu angka jujur yang benar-benar aman dibelanjakan hari ini:

| Aspek | Pencatat Keuangan Umum | Cerah |
| :--- | :--- | :--- |
| **Angka Utama** | Total saldo bank *(rawan ilusi)* | **Uang Bebas Pakai (*Safe-to-Spend*)** + **Batas Aman Harian** |
| **Siklus Gajian** | Terkunci 1 bulanan (`1–30`) | **Fleksibel** (`14`, `23`, `30`, atau `1–365` hari; `EVENT_DRIVEN` & `FIXED_DATE`) |
| **Belanja PayLater** | Baru terasa saat jatuh tempo | **Langsung mengunci kas** ke *Cadangan PayLater* pada saat transaksi |
| **Defisit Anggaran** | Disembunyikan / di-*clamp* `Rp 0` | **Ditampilkan minus secara jujur** dengan indikator peringatan defisit |
| **Privasi & Penyimpanan** | Cloud server / sinkronisasi akun | **100% Offline SQLite lokal**, OCR on-device, & deteksi notifikasi **100% RAM** |

> [!IMPORTANT]
> **Rumus Invarian Keuangan Cerah (100% Integer Rupiah — Tanpa `double`/`float`):**
> ```text
> Main_Safe_To_Spend   = Total_Liquid_Assets - SUM(Active_Locking_Pockets.allocated_amount)
> Daily_Spending_Limit = Main_Safe_To_Spend > 0 ? (Main_Safe_To_Spend ~/ max(1, Remaining_Days)) : 0
> ```

---

<a id="screenshots"></a>
## Screenshots

> *Desain **Blue Sky Expressive Material 3** (Light & Dark Mode) dengan tipografi angka sejajar (`tabularFigures`). Seluruh tangkapan layar menggunakan data simulasi anonim.*

<table>
  <tr>
    <td align="center" width="33%">
      <strong>Home Dashboard (Light)</strong><br />
      <img src="docs/screenshots/01_home_light.png" alt="Home Dashboard Light Mode" width="230" /><br />
      <sub>Hero Safe-to-Spend, Cycle Ring, Pockets Grid, & Transaksi Terakhir</sub>
    </td>
    <td align="center" width="33%">
      <strong>Home Dashboard (Dark)</strong><br />
      <img src="docs/screenshots/02_home_dark.png" alt="Home Dashboard Dark Mode" width="230" /><br />
      <sub>Blue Sky Dark adaptif, toggle Matahari ↔ Bulan, & Solar-Lunar Reveal</sub>
    </td>
    <td align="center" width="33%">
      <strong>Quick-Add Transaction</strong><br />
      <img src="docs/screenshots/03_quick_add.png" alt="Quick-Add Transaction" width="230" /><br />
      <sub>Catat Pengeluaran, Pemasukan Utama, atau Transfer dalam 3 langkah</sub>
    </td>
  </tr>
  <tr>
    <td align="center" width="33%">
      <strong>Transaction History</strong><br />
      <img src="docs/screenshots/04_transaction_history.png" alt="Transaction History" width="230" /><br />
      <sub>Search real-time, multi-filter, alur Transfer <code>A → B</code>, & edit atomik</sub>
    </td>
    <td align="center" width="33%">
      <strong>Smart Split Bill</strong><br />
      <img src="docs/screenshots/05_split_bill.png" alt="Smart Split Bill" width="230" /><br />
      <sub>Mode Bagi Rata & Itemized Struk ShopeeFood/GoFood + ongkir & voucher</sub>
    </td>
    <td align="center" width="33%">
      <strong>Receivable Detail</strong><br />
      <img src="docs/screenshots/06_receivable_detail.png" alt="Receivable Detail" width="230" /><br />
      <sub>Pelunasan per teman, QRIS Saya, & salin rincian tagihan WhatsApp</sub>
    </td>
  </tr>
  <tr>
    <td align="center" width="33%">
      <strong>Accounts Management</strong><br />
      <img src="docs/screenshots/07_accounts.png" alt="Accounts Management" width="230" /><br />
      <sub>Pemisahan ketat aset <code>LIQUID</code> vs utang berjalan <code>LIABILITY</code></sub>
    </td>
    <td align="center" width="33%">
      <strong>Balance Reconciliation</strong><br />
      <img src="docs/screenshots/08_reconcile_balance.png" alt="Reconcile Balance" width="230" /><br />
      <sub>Pratinjau selisih langsung & proyeksi Safe-to-Spend secara atomik</sub>
    </td>
    <td align="center" width="33%">
      <strong>Analytics & Cashflow</strong><br />
      <img src="docs/screenshots/09_analytics_cashflow.png" alt="Analytics Cashflow" width="230" /><br />
      <sub>Net Worth, Savings Rate, arus kas bulanan, & ekspor CSV ramah AI</sub>
    </td>
  </tr>
  <tr>
    <td align="center" width="33%">
      <strong>Growth Projection (Dark)</strong><br />
      <img src="docs/screenshots/10_analytics_projection_dark.png" alt="Growth Projection Dark Mode" width="230" /><br />
      <sub>Proyeksi kekayaan bersih 3/6/12/36 bulan & rincian per kategori</sub>
    </td>
    <td align="center" width="33%">
      <strong>Smart Receipt OCR</strong><br />
      <img src="docs/screenshots/11_receipt_ocr.png" alt="Smart Receipt OCR" width="230" /><br />
      <sub>Dual-Pass OCR 100% on-device (Google ML Kit) + 1-tap quick-pick nominal</sub>
    </td>
    <td align="center" width="33%">
      <strong>Bank Notification Settings</strong><br />
      <img src="docs/screenshots/12_notification_settings.png" alt="Bank Notification Settings" width="230" /><br />
      <sub>Strict Whitelist 100% RAM, Instant Rebind, & pintasan Autostart OEM</sub>
    </td>
  </tr>
</table>

---

<a id="features"></a>
## Fitur Utama

| Modul | Kemampuan Inti |
| :--- | :--- |
| **Safe-to-Spend & Income Cycle** | Siklus fleksibel (`14`/`23`/`30`/kustom `1–365` hari), mode `EVENT_DRIVEN` & `FIXED_DATE`, potongan kewajiban otomatis proporsional dengan batas maksimal `100%` (*anti-overdeduction*), serta *Live Simulation Preview*. |
| **Dynamic Custom Pockets** | 6 tipe perilaku (`FIXED_COMMITMENT`, `INSTALLMENT_RESERVE` akrual & riwayat belanja PayLater, `SINKING_FUND`, `SPENDING_CAP`, `DEBT_PAYABLE` Hutangku, `DEBT_RECEIVABLE` Piutang), **Pocket Detail & Rincian Barang/Masa Pakai** (*auto-restock* & penguncian otomatis saat butuh dibeli), **Hide Pocket** + *Privacy Peek*, **End/Close Pocket** (Cairkan Sisa vs Pengeluaran Penutup), & **Arsip Pocket** (*Selesai/Lunas* vs *Dijeda*). |
| **Smart Split Bill & Piutang** | **Inline Split Bill** langsung di layar Catat Transaksi (Bagi Rata / Custom + kalkulator diskon `%` & *Total Akhir* 100% `int`/`BigInt`) & mode **Per Pesanan** (struk ShopeeFood/GoFood/Resto, item *shared*, ongkir & diskon via *Largest Remainder*), pelunasan per anggota langsung dari tab Pemasukan (grid 2 kolom + auto-disable nominal tak cukup), & salin tagihan siap tempel ke WhatsApp. |
| **Accounts & Reconciliation** | Manajemen akun `LIQUID` & `LIABILITY` dengan proteksi akun default tunggal; **Sesuaikan Saldo** via *Koreksi Langsung* (tanpa mengotori analitik) atau *Transaksi Penyesuaian* non-utama dengan pratinjau langsung selisih, sinkronisasi otomatis *Cadangan PayLater*, & proyeksi *Safe-to-Spend*. |
| **Transaction History** | Pencarian real-time (termasuk **Merchant, Catatan, & Lokasi + Android GPS Auto-Fill**), filter Tipe / Periode (*Siklus Ini*, *Bulan Ini*, *Kustom*) / Akun / Kategori, ringkasan arus kas bebas `TRANSFER`, alur `Akun Asal → Akun Tujuan`, serta **Edit & Hapus Atomik** yang me-rollback saldo & alokasi pocket secara presisi. |
| **OCR, Share-to-Cerah, & QRIS** | **Dual-Pass OCR** 100% on-device via Google ML Kit + isolate *pre-processing*; **Share-to-Cerah** (`ACTION_SEND` gambar/teks + auto-cleanup cache di `finally`); serta **QRIS Saya** *user-uploaded only* dengan latar putih murni & *auto-brightness* Android. |
| **Privacy-First Bank Notif** | `NotificationListenerService` dengan **Strict Package Whitelist** di baris pertama, ekstraksi 100% di RAM, penolakan keras OTP/verifikasi/promo, nol penyimpanan teks mentah/log, **Instant Rebind**, auto-rebind pasca-reboot (`BOOT_COMPLETED`), & pintasan **Autostart OEM**. |
| **Analytics, CSV AI, & Backup** | Net Worth, *Savings Rate*, grafik arus kas & proyeksi fleksibel (`1`/`3`/`6`/`12`/`36`/kustom bulan via `fl_chart`), ekspor **CSV RFC-4180** ramah AI (`signed_cashflow_idr`, `destination_account`, `note`, & `location`), serta **Backup/Restore JSON** lokal atomik penuh 7 tabel (`v6`) dengan validasi ketat. |
| **UX, Theme, & Auto Update** | **Blue Sky Expressive M3** Light/Dark + animasi *Solar-Lunar Circular Reveal* + ***Dynamic Launcher Icon*** Android, dwibahasa **ID / EN** instan, serta **In-App Update Checker & Changelog** read-only langsung dari GitHub Releases. |

---

<a id="download-install"></a>
## Download & Install APK

<div align="left">
  <a href="https://github.com/itsAraya/cerah/releases/latest">
    <img src="https://img.shields.io/badge/Download_Latest_APK-GitHub_Releases-0284C7?style=for-the-badge&logo=android&logoColor=white" alt="Download Latest APK" />
  </a>
</div>

### Opsi 1: GitHub Releases *(Direkomendasikan — 1 Klik Langsung)*

1. Buka halaman **[GitHub Releases Cerah](https://github.com/itsAraya/cerah/releases/latest)** dan pilih rilis stabil terbaru.
2. Pada bagian **Assets**, ketuk file **`cerah-vX.Y.Z.apk`** untuk mengunduh langsung ke perangkat Android Anda *(tanpa perlu ekstrak `.zip`)*.
3. Ketuk file `.apk` yang selesai diunduh lalu pilih **Install / Pasang**.
4. Setelah terpasang, Cerah akan memberi tahu Anda secara otomatis jika versi baru tersedia melalui sheet **Update Tersedia** (*Apa yang Baru* + tombol unduh 1-klik), atau cek manual kapan saja di **Pengaturan → Pembaruan Aplikasi**.

> [!NOTE]
> **Izin *Install Unknown Apps*:** Karena APK diinstal langsung di luar Google Play Store, Android akan meminta izin **Install unknown apps / Pasang aplikasi tidak dikenal** satu kali untuk aplikasi *Browser* atau *File Manager* Anda. Aktifkan izin tersebut lalu lanjutkan instalasi.

<details>
<summary><strong>Opsi 2: GitHub Actions Artifacts (Development Build Terbaru dari branch <code>main</code>)</strong></summary>

1. Buka tab **[Actions](https://github.com/itsAraya/cerah/actions)** *(login akun GitHub diperlukan untuk mengunduh artifact)*.
2. Pilih workflow **[Build Android APK (Release)](https://github.com/itsAraya/cerah/actions/workflows/build-android.yml)** lalu buka run terbaru yang berstatus hijau (**✓**).
3. Gulir ke bagian **Artifacts**, unduh **`cerah-app-release`** (`.zip`), ekstrak untuk mendapatkan **`app-release.apk`**, lalu pasang di perangkat Android Anda.

</details>

---

<a id="quick-start"></a>
## Panduan Mulai Cepat (4 Langkah)

1. **Sesuaikan Saldo Awal Rekening**
   Buka **Dompet & Akun** *(ketuk Total Saldo Bank di kartu utama atau via Pengaturan)*, lalu gunakan **Sesuaikan Saldo** pada rekening/e-wallet yang Anda pakai (`Bank Jago`, `GoPay`, `DANA`, `Tunai`, `Shopee PayLater`, dll.).
2. **Buat Pocket & Atur Siklus Pemasukan**
   Ketuk **+ Tambah Pocket** untuk mengunci kewajiban/tabungan Anda, lalu ketuk indikator siklus **Hari X/Y** di header untuk menentukan durasi siklus (`14`, `23`, `30`, atau kustom) dan mode **`EVENT_DRIVEN`** vs **`FIXED_DATE`**.
3. **Catat Pemasukan Utama Pertama**
   Ketuk **+ Catat → Pemasukan** dan pastikan toggle **Pemasukan Utama** aktif. Cerah otomatis mereset siklus dan menyisihkan alokasi ke setiap Pocket kewajiban sesuai rasio siklus aktif.
4. **(Opsional) Aktifkan Deteksi Notifikasi Bank & Backup Rutin**
   - Masuk ke **Pengaturan → Deteksi Notifikasi Bank**, aktifkan **Akses Notifikasi** & **Notifikasi Lokal (Android 13+)**, lalu pilih aplikasi bank/e-wallet pada Whitelist.
   - Pada perangkat **Xiaomi / HyperOS, Oppo / ColorOS, Vivo, atau Samsung**, gunakan pintasan **Baterai Tanpa Batasan (*Unrestricted*)** dan **Mulai Otomatis (*Autostart*)** yang tersedia di layar tersebut. Jika service sempat terputus oleh OS, ketuk **Sambungkan Ulang Instan**.
   - Lakukan ekspor **Cadangan JSON** secara berkala melalui **Pengaturan → Cadangkan & Pulihkan Data** karena seluruh data Anda tersimpan 100% lokal di perangkat.

---

<a id="architecture"></a>
## Arsitektur & Privasi

```mermaid
flowchart LR
  UI["Blue Sky M3 UI<br/>(Riverpod Reactive State)"] --> REPO["FinanceRepository<br/>(Atomic SQLite Transactions)"]
  REPO --> ENGINE["RecalculationEngine<br/>(Pure Dart • 100% int)"]
  REPO --> DB[("Drift / SQLite3<br/>Local Schema v6")]

  OCR["On-Device ML Kit OCR<br/>& Share-to-Cerah"] -. "RAM + Auto-Cleanup" .-> UI
  NOTIF["Android NotificationListener<br/>(Strict Whitelist • 100% RAM)"] -. "Zero Raw Storage" .-> UI
  UPD["AppUpdateService<br/>(Read-Only HTTPS)"] -. "GitHub Releases API<br/>(Zero User Data)" .-> UI
```

<a id="security--privacy"></a>
### Jaminan Keamanan & Privasi Mutlak
- **100% Offline-First & Zero Cloud Backend:** Tidak ada server eksternal, tidak ada akun/login, dan tidak ada analitik pelacakan. Satu-satunya permintaan jaringan read-only adalah pengecekan opsional versi rilis terbaru ke `api.github.com` tanpa mengirim data pengguna apa pun.
- **Strict Package Whitelist & Zero Raw Notification Storage:** Baris pertama `CerahNotificationListener.onNotificationPosted` memfilter `packageName` sebelum membaca isi notifikasi; OTP/verifikasi/promo langsung ditolak di RAM dan teks mentah tidak pernah ditulis ke SQLite maupun log (`print`/`debugPrint`/`Log.d`).
- **Domain Whitelist Ketat untuk Update:** Pembukaan tautan unduhan rilis memvalidasi skema `https://` eksklusif ke `github.com` dan `objects.githubusercontent.com`.
- **Presisi Rupiah Murni `int`:** Seluruh nominal Rupiah di Dart dan SQLite menggunakan tipe `int` (`INTEGER`) / `BigInt` tanpa `double`/`float`.
- **Multi-Platform Guard:** Seluruh API khusus Android dibungkus `if (!kIsWeb && Platform.isAndroid)` agar tetap dapat dikompilasi dan diuji mulus di Linux Desktop.

<a id="tech-stack"></a>
### Tech Stack

| Lapisan | Teknologi |
| :--- | :--- |
| **Framework & Bahasa** | Flutter & Dart 3 (`sdk: ^3.14.0`) |
| **Database Lokal** | `drift: ^2.35.4` + `sqlite3: ^3.9.1` (Dart Native Assets, Schema `v6`) |
| **State Management** | `flutter_riverpod: ^2.6.1` |
| **Grafik & Visualisasi** | `fl_chart: ^1.0.0`, Blue Sky Expressive Material 3 |
| **On-Device OCR & Gambar** | `google_mlkit_text_recognition: ^0.15.0`, `image_picker`, `image` |
| **Preferensi & Berkas** | `shared_preferences`, `share_plus`, `file_selector`, `path_provider` |
| **Preview & CI/CD** | Linux Desktop native + `device_preview: ^1.2.0` • GitHub Actions (JDK 21, Flutter `stable`) |

---

<a id="development"></a>
## Development Lokal & Rilis

### Struktur Proyek Ringkas
```text
cerah/
├── .github/workflows/build-android.yml   # CI build APK & Auto GitHub Releases (tag v*.*.*)
├── android/app/src/main/kotlin/.../      # Native Kotlin: NotificationListener, BootReceiver, Share, Icon, Location, URL
├── assets/branding/                      # Master logo Cerah Light & Dark
├── docs/                                 # Spesifikasi arsitektur, edge-cases, screenshots, & PROGRESS.md
├── lib/
│   ├── core/                             # Database Drift v6, RecalculationEngine, Theme, Localization, Providers
│   └── features/                         # home, accounts, pockets, transactions, analytics, scanner,
│                                         # notifications, backup, qris, cycle_settings, updates
└── test/                                 # 260+ unit, repository, & widget tests (termasuk regression 360x800)
```

### Menjalankan Secara Lokal (Linux Desktop + `DevicePreview`)

```bash
# 1. Clone repository & pasang dependensi
git clone https://github.com/itsAraya/cerah.git
cd cerah
flutter pub get

# 2. (Opsional, bila mengubah tabel Drift) Generate kode database
dart run build_runner build --delete-conflicting-outputs

# 3. Verifikasi statis & jalankan seluruh unit/widget test
dart analyze
flutter test

# 4. Jalankan preview interaktif native Linux Desktop dengan DevicePreview
flutter run -d linux
```

### Menerbitkan Rilis Baru (Auto GitHub Releases)

Push tag SemVer berpola `vX.Y.Z` untuk memicu **[Build Android APK (Release)](.github/workflows/build-android.yml)** membangun `cerah-vX.Y.Z.apk` (dengan `--build-name`, `--build-number`, dan `--dart-define=CERAH_APP_VERSION` otomatis) serta menerbitkan halaman **GitHub Release** lengkap dengan *release notes*:

```bash
git tag v1.1.0
git push origin v1.1.0
```

> [!TIP]
> **Opsional — Release Signing Keystore di CI:** Agar update APK di Android menimpa instalasi sebelumnya tanpa *uninstall*, tambahkan 4 GitHub Repository Secrets berikut di **Settings → Secrets and variables → Actions**:
> `CERAH_KEYSTORE_BASE64`, `CERAH_KEYSTORE_PASSWORD`, `CERAH_KEY_ALIAS`, dan `CERAH_KEY_PASSWORD`. Jika belum diset, workflow tetap aman memakai *debug signing fallback*.

### Dokumentasi Internal
- [GEMINI.md](GEMINI.md) — Arsitektur global, aturan keuangan, privasi, dan protokol kerja proyek.
- [docs/01-database-and-core-engine.md](docs/01-database-and-core-engine.md) — Desain skema database & *Recalculation Engine*.
- [docs/02-ui-blue-sky-material3.md](docs/02-ui-blue-sky-material3.md) — Standar desain sistem *Blue Sky Expressive M3*.
- [docs/03-smart-scanner-and-notif.md](docs/03-smart-scanner-and-notif.md) — Spesifikasi OCR struk & *NotificationListenerService*.
- [docs/04-edge-cases-checklist.md](docs/04-edge-cases-checklist.md) — Daftar skenario *edge-case* perhitungan keuangan (`EC-01` s.d. `EC-08`).
- [docs/PROGRESS.md](docs/PROGRESS.md) — Pelacak progres implementasi Phase 1 hingga Phase 8 & skema aktif `v6`.
