# Spesifikasi 04 — Edge Cases Wajib Lolos Unit Test

Setiap implementasi pada `RecalculationEngine` wajib diuji menggunakan `flutter test` untuk seluruh skenario berikut:

1. **EC-01 (Siklus Default 14 Hari & Potong 50%):**
   - Saldo awal `0`. Target `Pocket Kakak = 200000`, `Pocket PayLater = 200000`.
   - Pemasukan utama `500000` dicatat (`cycle_duration_days = 14`).
   - Ekspektasi: `Pocket Kakak.allocated_amount == 100000`, `Pocket PayLater.allocated_amount == 100000`, `Main_Safe_To_Spend == 300000`, `Daily_Spending_Limit == 21428` (`300000 ~/ 14`).

2. **EC-02 (Kiriman Kedua & Pencegahan Over-Deduction):**
   - Setelah `EC-01`, pemasukan kedua `500000` masuk sebelum pocket dibelanjakan.
   - Ekspektasi: `Pocket Kakak.allocated_amount == 200000` (genap 100% target), `Pocket PayLater.allocated_amount == 200000`.
   - Jika pemasukan ketiga `500000` masuk saat `allocated_amount == target_amount`, potongan otomatis untuk pocket tersebut `== 0` (tidak melebihi `target_amount`).

3. **EC-03 (Perubahan Durasi Siklus ke 23 Hari atau 30 Hari):**
   - User mengubah `cycle_duration_days` dari `14` menjadi `30` -> pemasukan utama baru memotong `100%` target bulanan (selama belum mencapai `target_amount`).
   - User mengubah `cycle_duration_days` menjadi `23` -> sistem menghitung rasio proporsional `(target_amount * 23) ~/ 30` menggunakan pembagian integer (`~/`) tanpa error pembulatan float.

4. **EC-04 (Pemasukan Masuk Lebih Cepat atau Telat dari Jadwal):**
   - Pemasukan utama baru dicatat di hari ke-10 (lebih cepat 4 hari) atau hari ke-18 (telat 4 hari) pada mode `EVENT_DRIVEN`.
   - Ekspektasi: `active_cycle_start` langsung di-reset ke timestamp pemasukan baru, dan `active_cycle_end` maju `cycle_duration_days * 86400000` ms dari timestamp baru tersebut.

5. **EC-05 (Penambahan Custom Pocket Mendadak Hingga Defisit):**
   - `Main_Safe_To_Spend` tersisa `100000`. User membuat `Pocket Servis Laptop` baru (`FIXED_COMMITMENT`, `allocated_amount = 150000`).
   - Ekspektasi: `Main_Safe_To_Spend == -50000` (bernilai minus, tidak di-clamp ke 0) dan `Daily_Spending_Limit == 0`.

6. **EC-06 (Pengeluaran dari Pocket Wajib Tidak Memotong Main Pocket):**
   - Saldo Bank Jago `500000`, `Pocket Kakak.allocated_amount = 200000`, `Main_Safe_To_Spend = 300000`.
   - User mencatat pengeluaran `200000` dengan `pocket_id = Pocket Kakak`.
   - Ekspektasi: Saldo Bank Jago menjadi `300000`, `Pocket Kakak.allocated_amount == 0`, dan `Main_Safe_To_Spend` tetap `300000`.

7. **EC-07 (Belanja PayLater Mengunci Dana Tunai):**
   - `Main_Safe_To_Spend = 300000`, `Pocket PayLater.allocated_amount = 0`.
   - User mencatat pengeluaran `120000` memakai akun `LIABILITY` (`Shopee PayLater`).
   - Ekspektasi: `Shopee PayLater.balance == 120000`, `Pocket PayLater.allocated_amount == 120000`, dan `Main_Safe_To_Spend` langsung turun menjadi `180000`.

8. **EC-08 (Sisa Hari = 0 / Lewat Batas Siklus):**
   - Ketika timestamp `now >= active_cycle_end` dan `Main_Safe_To_Spend > 0`, pembagi `Remaining_Days` bernilai `1` sehingga `Daily_Spending_Limit == Main_Safe_To_Spend` dan tidak memicu `IntegerDivisionByZeroException`.
