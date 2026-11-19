# GEMINI.md — Global Architecture & Guardrails for "Cerah"

## 1. Identitas & Arsitektur Proyek
- **Nama Aplikasi:** Cerah
- **Tujuan Utama:** Aplikasi *personal money management* untuk menghilangkan *Phantom Balance* (saldo rekening terlihat aman padahal sudah terikat kewajiban kirim ke kakak, cicilan PayLater, atau tanggungan mendadak).
- **Platform & Tech Stack:** Flutter (Dart), **Android-First**, **100% Offline-First** (penyimpanan lokal SQLite/Drift, tanpa server/cloud backend).
- **Multi-Platform & Lightweight Preview Guard:**
  - Aplikasi dikembangkan tanpa Android Studio (menggunakan preview Desktop + `device_preview` untuk UI, dan GitHub Actions untuk kompilasi `.apk`).
  - Seluruh pemanggilan API khusus Android (`NotificationListenerService`, kamera langsung, izin sistem) **wajib** dibungkus kondisi `if (!kIsWeb && Platform.isAndroid)` agar aplikasi tetap dapat di-*compile* dan dijalankan mulus di Desktop tanpa *crash*.

---

## 2. Aturan Inti Logika Keuangan (Strict Financial Rules)

### A. Pemisahan 3 Entitas Data (Dilarang Dicampur)
1. **`Account` (Tempat Uang Fisik / Liabilitas):**
   - Menyimpan saldo nyata (`LIQUID`: Bank Jago, GoPay, Tunai) atau total utang berjalan (`LIABILITY`: Shopee PayLater, GoPayLater).
2. **`Pocket` (Amplop Anggaran Virtual):**
   - Menyimpan alokasi dana yang terkunci dari saldo utama (`Main Pocket`, `Pocket Kakak`, `Pocket PayLater`, serta *Dynamic Custom Pockets* yang bisa ditambah/diubah user kapan saja).
   - **Hanya Pocket** yang memiliki alokasi anggaran dan memengaruhi perhitungan *Safe-to-Spend*.
3. **`Category` (Label Pelaporan Grafik):**
   - Sekadar tag analitik (`Makan & Jajan`, `Transport`, `Keluarga`, `Cicilan`, `Gaji`).
   - **Category tidak memiliki saldo dan tidak pernah memotong Pocket.**

### B. Configurable Income Cycle & Dynamic Split Engine
- **Siklus Fleksibel (Tidak Di-hardcode):** Durasi siklus disimpan di `cycle_settings.cycle_duration_days` (default awal **`14` hari**, namun bebas diubah user kapan saja menjadi `7`, `23`, `30` hari, atau angka kustom).
- **Mode Pemicu:** Mendukung `EVENT_DRIVEN` (siklus reset dan menghitung ulang batas harian setiap kali pemasukan utama dicatat) serta `FIXED_DATE`.
- **Potongan Kewajiban Dinamis (*Dynamic Obligation Split*):**
  - Saat pemasukan utama dicatat, sistem memotong otomatis jatah `Pocket` kewajiban bulanan sesuai rasio siklus aktif (misal: **50%** saat siklus `14` hari, **100%** saat siklus `30` hari, atau proporsional saat siklus `23` hari).
  - **Batas Maksimal (Cap):** Potongan otomatis tidak boleh melebihi `100%` dari `target_amount` pocket tersebut dalam satu periode agar tidak terjadi kelebihan potong (*over-deduction*).
- **Rumus Invarian Utama:**
  - `Main_Safe_To_Spend = Total_Liquid_Assets - SUM(Active_Pockets.allocated_amount)`
  - `Daily_Spending_Limit = Main_Safe_To_Spend > 0 ? (Main_Safe_To_Spend ~/ max(1, Remaining_Days)) : 0`
  - Jika `Main_Safe_To_Spend` bernilai negatif akibat penambahan *Custom Pocket* mendadak, tampilkan angka minus secara jujur (jangan di-*clamp* ke 0) dengan indikator peringatan defisit.

### C. Akrual PayLater (*Liability Reserve*)
- Setiap transaksi pengeluaran yang menggunakan akun bertipe `LIABILITY` (PayLater) tidak mengurangi saldo bank saat itu juga, melainkan **otomatis menambah `allocated_amount` pada `Pocket PayLater`** sehingga angka `Main_Safe_To_Spend` langsung berkurang sebesar nilai belanja PayLater tersebut.

### D. Presisi Tipe Data Rupiah
- Seluruh nilai nominal uang Rupiah di Dart dan SQLite **wajib** menggunakan tipe data **`int` (`INTEGER`)**.
- **Dilarang keras** menggunakan `double` atau `float` untuk menyimpan atau menghitung nominal mata uang.

---

## 3. Standar UI & Design System
- **Tema Warna (Blue Sky):**
  - Background Canvas: `#F4F9FD`
  - Elevated Surface Card: `#FFFFFF` (border `#DCEEFB`)
  - Hero Safe-to-Spend Card: Gradient `#0284C7` ke `#38BDF8`
  - Soft Pocket Container: `#E0F2FE` (teks `#0369A1`)
  - Deficit / Minus Alert: `#E11D48` (background `#FFE4E6`)
- **Gaya Visual:** *Soft Minimalism paired with Expressive Material 3* (`24dp–28dp` corner radius, padding lega, dan wajib menggunakan `FontFeature.tabularFigures()` pada seluruh tampilan angka keuangan).

---

## 4. Aturan Privasi & Keamanan Mutlak
1. **Strict Package Whitelist:** Pada Android `NotificationListenerService`, baris pertama fungsi `onNotificationPosted` wajib memeriksa `packageName` terhadap daftar whitelist aplikasi bank/e-wallet milik user. Jika tidak cocok, langsung `return` tanpa membaca isi notifikasi.
2. **Zero Raw Notification & OTP Storage:** Ekstraksi nominal dan nama merchant wajib dilakukan di memori sementara (RAM) menggunakan Regex. **Dilarang keras** menyimpan teks mentah notifikasi ke database SQLite atau mencetaknya ke terminal (`print`, `debugPrint`, `Log.d`).

---

## 5. Protokol Kerja Agent (Wajib Diikuti Setiap Sesi)
1. **Satu Tiket per Sesi:** Kerjakan hanya tiket yang diminta secara spesifik oleh user sesuai daftar di `docs/PROGRESS.md`. Jangan melompat ke fase berikutnya tanpa instruksi.
2. **Test-Driven Verification:** Setiap perubahan pada logika perhitungan keuangan (`RecalculationEngine` atau database) wajib disertai unit test yang menguji skenario di `docs/04-edge-cases-checklist.md` dan lolos perintah `flutter test`.
3. **Estafet Konteks (`docs/PROGRESS.md`):** Sebelum mengakhiri sesi, wajib memperbarui `docs/PROGRESS.md` dengan daftar file yang dibuat/diubah, skema aktif, serta status tiket terakhir agar sesi percakapan berikutnya tetap sinkron.
4. **Auto Git Commit & Push per Tiket:** Setiap selesai mengerjakan satu tiket — **hanya setelah** `dart analyze` bersih, seluruh `flutter test` lulus 100% hijau, dan `docs/PROGRESS.md` diperbarui — wajib memeriksa `.gitignore` (pastikan file database lokal `.sqlite`/`.db` tidak ikut ter-track), lalu jalankan `git add -A`, `git commit -m "feat(<Kode-Tiket>): <ringkasan fitur>"`, dan `git push` ke branch aktif. Jika remote repository atau autentikasi Git belum terkonfigurasi, laporkan ke user alih-alih mengabaikannya secara diam-diam.
5. **Auto Live App Preview per Tiket:** Setiap selesai menyelesaikan tiket (terutama yang menyentuh UI/alur pengguna), selain commit & push ke GitHub, wajib menjalankan pratinjau aplikasi secara langsung menggunakan **Flutter Web Server** (`flutter run -d web-server --web-port=5050`, atau port kosong lain jika sedang terpakai) dengan bingkai **`DevicePreview`** aktif, lalu memverifikasi hasil render di browser dan menyertakan tautan `http://localhost:<port>` agar user dapat langsung melakukan review visual & interaktif.
