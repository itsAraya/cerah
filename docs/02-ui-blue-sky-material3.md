# Spesifikasi 02 — Design System Blue Sky (Soft Minimalism × Expressive M3)

## 1. Color Tokens (Palet Blue Sky)
- **Background Canvas:** `#F4F9FD` (Soft Sky Mist — latar lembut bebas silau)
- **Surface Card (Elevated):** `#FFFFFF` dengan border halus `1px` `#DCEEFB`
- **Hero Safe-to-Spend Card:** LinearGradient `#0284C7` (Sky 600) ke `#38BDF8` (Sky 400), teks `#FFFFFF`
- **Soft Container / Pocket Pill:** `#E0F2FE` (Sky 100) dengan teks `#0369A1` (Sky 700)
- **Primary Action / FAB:** `#0284C7` (Sky 600)
- **Text Primary:** `#0F172A` (Slate 900)
- **Text Secondary:** `#475569` (Slate 600)
- **Positive / Safe Indicator:** `#059669` (Emerald 600)
- **Warning / Tight Budget:** `#D97706` (Amber 600)
- **Deficit / Minus Alert:** `#E11D48` (Rose 600) dengan background `#FFE4E6`

## 2. Tipografi, Bentuk & Preview Setup
- **Expressive Material 3 Shapes:**
  - Hero Card: `BorderRadius.circular(28)`
  - Pocket Card & List Tile: `BorderRadius.circular(22)`
  - Tombol & Input Field: `BorderRadius.circular(16)`
  - Modal Bottom Sheet: `BorderRadius.vertical(top: Radius.circular(32))`
- **Tipografi Angka:** Seluruh nominal Rupiah wajib memakai `fontFeatures: [FontFeature.tabularFigures()]` agar digit sejajar rapi.
- **Spacing (Soft Minimalism):** Padding layar horizontal `20dp`, jarak antar-seksi `20dp`.
- **Desktop Mobile-Frame Preview:** Bungkus root widget di `main.dart` dengan `DevicePreview(enabled: !kReleaseMode && (Platform.isWindows || Platform.isMacOS || Platform.isLinux), builder: (context) => const CerahApp())` agar saat dijalankan di desktop tetap tampil dalam bingkai layar HP Android.

## 3. Hierarki Layar Utama (Home Screen)
1. **Top Header:** Nama aplikasi `"Cerah"` + Badge status siklus (contoh: `Hari ke-4 dari 14 • Sisa 10 hari`) + Tombol ikon Pengaturan Siklus.
2. **Hero Card (`Main_Safe_To_Spend`):**
   - Label: `Uang Bebas Pakai`
   - Nominal Utama (`36sp`, Bold): `Rp 285.000` (berubah menjadi banner merah `#FFE4E6` dengan teks `#E11D48` jika saldo `< 0`).
   - Kapsul Jatah Harian: `Batas aman hari ini: Rp 28.500 / hari`.
   - Sub-info bawah: `Total Saldo Bank: Rp 485.000 • Terkunci di Pocket: Rp 200.000`.
3. **Custom Pockets Section:**
   - Grid 2 kolom / horizontal list untuk setiap pocket aktif (`Kirim Kakak`, `Cadangan PayLater`, dll.) + kartu aksi `+ Tambah Pocket`.
   - Setiap kartu menampilkan nama pocket, status terkumpul (`Rp 100.000 / Rp 200.000`), dan progress bar lembut.
4. **Recent Transactions (5 Terakhir):**
   - Ikon kategori, nama tujuan (`Tahu Walik`), badge akun (`Bank Jago`), dan nominal.
5. **Bottom Action Dock:**
   - Tombol utama `+ Catat` (membuka Quick-Add Bottom Sheet) + tombol ikon `Scan QRIS / Struk`.

## 4. UX Quick-Add Form & Pengaturan Siklus
- **Quick-Add 3 Langkah:**
  1. Keypad angka besar langsung fokus otomatis saat sheet terbuka.
  2. Input singkat `Tujuan / Catatan` (contoh: `"Tahu Walik"`).
  3. Pilihan *ChoiceChips* sekali ketuk untuk **Kategori**, **Akun** (default akun utama), dan **Sumber Pocket** (default `Main Pocket`, hanya diganti saat membayar kewajiban dari pocket tertentu).
- **Halaman Pengaturan Siklus:**
  - Preset cepat (`14 Hari`, `30 Hari`) + input angka bebas (`23 Hari`, dll.).
  - Kartu *Live Simulation Preview* yang langsung menunjukkan berapa Rupiah yang akan terpotong untuk tiap pocket wajib setiap kali pemasukan diterima berdasarkan durasi siklus yang dipilih.
