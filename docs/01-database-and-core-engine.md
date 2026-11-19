# Spesifikasi 01 — Database Schema & Recalculation Engine

## 1. Skema Tabel Database (SQLite / Drift)
Seluruh kolom nominal uang wajib bertipe `INTEGER` (Rupiah penuh, tanpa desimal).

### `cycle_settings` (Single Row Config, `id = 1`)
- `id`: `INTEGER PRIMARY KEY` (selalu `1`)
- `cycle_duration_days`: `INTEGER NOT NULL DEFAULT 14` (dapat diubah ke `7`, `23`, `30`, atau angka kustom `>= 1`)
- `trigger_mode`: `TEXT NOT NULL DEFAULT 'EVENT_DRIVEN'` (`EVENT_DRIVEN` | `FIXED_DATE`)
- `fixed_day_of_month`: `INTEGER NULL` (`1–31`, digunakan jika `trigger_mode == 'FIXED_DATE'`)
- `active_cycle_start`: `INTEGER NOT NULL` (Unix timestamp ms)
- `active_cycle_end`: `INTEGER NOT NULL` (Unix timestamp ms)

### `accounts`
- `id`: `TEXT PRIMARY KEY`
- `name`: `TEXT NOT NULL` (contoh: `"Bank Jago"`, `"GoPay"`, `"Shopee PayLater"`)
- `type`: `TEXT NOT NULL` (`LIQUID` | `LIABILITY`)
- `balance`: `INTEGER NOT NULL DEFAULT 0` (untuk `LIQUID` = saldo uang; untuk `LIABILITY` = total utang berjalan)
- `is_default_payment`: `INTEGER NOT NULL DEFAULT 0` (`1` = akun default saat scan QRIS/Quick-Add)

### `pockets`
- `id`: `TEXT PRIMARY KEY`
- `name`: `TEXT NOT NULL` (contoh: `"Kirim Kakak"`, `"Cadangan PayLater"`)
- `icon`: `TEXT NOT NULL`
- `behavior_type`: `TEXT NOT NULL` (`FIXED_COMMITMENT` | `INSTALLMENT_RESERVE` | `SINKING_FUND` | `SPENDING_CAP`)
- `target_amount`: `INTEGER NOT NULL DEFAULT 0` (target kewajiban per bulan/siklus)
- `allocated_amount`: `INTEGER NOT NULL DEFAULT 0` (dana tunai yang saat ini terkunci di pocket ini)
- `allocation_rule`: `TEXT NOT NULL DEFAULT 'AUTO_BY_CYCLE'` (`AUTO_BY_CYCLE` | `CUSTOM_PERCENTAGE` | `FIXED_PER_INCOME`)
- `custom_split_value`: `INTEGER NOT NULL DEFAULT 0` (persen `0–100` atau nominal Rupiah tetap sesuai rule)
- `is_active`: `INTEGER NOT NULL DEFAULT 1`

### `categories`
- `id`: `TEXT PRIMARY KEY`
- `name`: `TEXT NOT NULL` (contoh: `"Makan & Jajan"`, `"Transport"`, `"Keluarga"`, `"Cicilan"`, `"Gaji"`)
- `type`: `TEXT NOT NULL` (`INCOME` | `EXPENSE`)
- `icon`: `TEXT NOT NULL`

### `transactions`
- `id`: `TEXT PRIMARY KEY`
- `type`: `TEXT NOT NULL` (`INCOME` | `EXPENSE` | `TRANSFER`)
- `amount`: `INTEGER NOT NULL`
- `account_id`: `TEXT NOT NULL` (FK -> `accounts.id`)
- `pocket_id`: `TEXT NULL` (FK -> `pockets.id`; `NULL` berarti langsung memengaruhi `Main Pocket`)
- `category_id`: `TEXT NOT NULL` (FK -> `categories.id`)
- `merchant_or_note`: `TEXT NULL`
- `is_primary_income`: `INTEGER NOT NULL DEFAULT 0` (`1` = memicu reset siklus & potong pocket otomatis)
- `timestamp`: `INTEGER NOT NULL` (Unix timestamp ms)

## 2. Rumus Inti `RecalculationEngine`

### A. Invarian Saldo Utama (`Main_Safe_To_Spend`)
```text
Total_Liquid_Assets = SUM(accounts.balance WHERE type == 'LIQUID')
Total_Locked_Pockets = SUM(pockets.allocated_amount WHERE is_active == 1)
Main_Safe_To_Spend = Total_Liquid_Assets - Total_Locked_Pockets
```
*(Catatan: Jika `Main_Safe_To_Spend < 0`, kembalikan nilai negatif apa adanya tanpa di-clamp ke 0).*

### B. Batas Aman Harian (`Daily_Spending_Limit`)
```text
Remaining_Days = max(1, ceil((active_cycle_end - now) / 86400000))
Daily_Spending_Limit = Main_Safe_To_Spend > 0 ? (Main_Safe_To_Spend ~/ Remaining_Days) : 0
```

### C. Potongan Otomatis Saat Pemasukan Utama (`is_primary_income == 1`)
1. **Update Siklus:**
   - Jika `trigger_mode == 'EVENT_DRIVEN'`:
     - `active_cycle_start = transaction.timestamp`
     - `active_cycle_end = transaction.timestamp + (cycle_duration_days * 86400000)`
2. **Hitung Potongan per Pocket Aktif (`FIXED_COMMITMENT` & `SINKING_FUND`):**
   - Jika `allocation_rule == 'AUTO_BY_CYCLE'`:
     - `cycle_duration_days <= 15`: `raw_cut = pocket.target_amount ~/ 2` (50%)
     - `cycle_duration_days >= 28`: `raw_cut = pocket.target_amount` (100%)
     - `16 <= cycle_duration_days <= 27` (misal 23 hari): `raw_cut = (pocket.target_amount * cycle_duration_days) ~/ 30`
   - Jika `allocation_rule == 'CUSTOM_PERCENTAGE'`:
     - `raw_cut = (pocket.target_amount * pocket.custom_split_value) ~/ 100`
   - Jika `allocation_rule == 'FIXED_PER_INCOME'`:
     - `raw_cut = pocket.custom_split_value`
   - **Cap Anti-Overdeduction:**
     - `remaining_need = max(0, pocket.target_amount - pocket.allocated_amount)`
     - `actual_cut = min(raw_cut, remaining_need)`
     - `pocket.allocated_amount += actual_cut`

### D. Dampak 4 Skenario Transaksi
1. **Pengeluaran Harian (`account.type == 'LIQUID'`, `pocket_id == NULL`):**
   - `account.balance -= amount` -> otomatis mengurangi `Main_Safe_To_Spend`. `pockets` tidak berubah.
2. **Pengeluaran Kewajiban (`account.type == 'LIQUID'`, `pocket_id != NULL`):**
   - `account.balance -= amount` DAN `pocket.allocated_amount = max(0, pocket.allocated_amount - amount)`.
   - Dampak ke `Main_Safe_To_Spend`: **Rp0** (karena dana memang sudah diamankan sebelumnya).
3. **Belanja Pakai PayLater (`account.type == 'LIABILITY'`):**
   - `liability_account.balance += amount` (utang berjalan bertambah).
   - Cari pocket aktif dengan `behavior_type == 'INSTALLMENT_RESERVE'`, lalu `pocket.allocated_amount += amount` (mengunci uang tunai dari `Main_Safe_To_Spend` agar siap melunasi tagihan nanti).
4. **Bayar Tagihan PayLater (`account.type == 'LIQUID'`, sumber `Pocket PayLater`, tujuan `LIABILITY`):**
   - `liquid_account.balance -= amount`, `liability_account.balance = max(0, liability_account.balance - amount)`, dan `pocket_paylater.allocated_amount = max(0, pocket_paylater.allocated_amount - amount)`.
