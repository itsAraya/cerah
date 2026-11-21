import 'package:drift/drift.dart';

import 'app_database.dart';

class DatabaseSeeder {
  final AppDatabase _db;

  const DatabaseSeeder(this._db);

  static const List<AccountsCompanion> defaultAccounts = [
    // 4 Akun Bawaan Awal (ID tetap utuh agar riwayat transaksi lama tidak rusak)
    AccountsCompanion(
      id: Value('account_bank_jago'),
      name: Value('Bank Jago'),
      type: Value('LIQUID'),
      balance: Value(0),
      isDefaultPayment: Value(true),
    ),
    AccountsCompanion(
      id: Value('account_gopay'),
      name: Value('GoPay'),
      type: Value('LIQUID'),
      balance: Value(0),
      isDefaultPayment: Value(false),
    ),
    AccountsCompanion(
      id: Value('account_tunai'),
      name: Value('Tunai'),
      type: Value('LIQUID'),
      balance: Value(0),
      isDefaultPayment: Value(false),
    ),
    AccountsCompanion(
      id: Value('account_shopee_paylater'),
      name: Value('Shopee PayLater'),
      type: Value('LIABILITY'),
      balance: Value(0),
      isDefaultPayment: Value(false),
    ),

    // 6 Akun LIQUID Tambahan yang tersinkronisasi dengan Whitelist Notifikasi Bank
    AccountsCompanion(
      id: Value('account_shopeepay'),
      name: Value('ShopeePay'),
      type: Value('LIQUID'),
      balance: Value(0),
      isDefaultPayment: Value(false),
    ),
    AccountsCompanion(
      id: Value('account_dana'),
      name: Value('DANA'),
      type: Value('LIQUID'),
      balance: Value(0),
      isDefaultPayment: Value(false),
    ),
    AccountsCompanion(
      id: Value('account_brimo'),
      name: Value('BRImo BRI'),
      type: Value('LIQUID'),
      balance: Value(0),
      isDefaultPayment: Value(false),
    ),
    AccountsCompanion(
      id: Value('account_grab'),
      name: Value('Grab'),
      type: Value('LIQUID'),
      balance: Value(0),
      isDefaultPayment: Value(false),
    ),
    AccountsCompanion(
      id: Value('account_bsi'),
      name: Value('BYOND by BSI'),
      type: Value('LIQUID'),
      balance: Value(0),
      isDefaultPayment: Value(false),
    ),
    AccountsCompanion(
      id: Value('account_flip'),
      name: Value('Flip'),
      type: Value('LIQUID'),
      balance: Value(0),
      isDefaultPayment: Value(false),
    ),
  ];

  static const List<CategoriesCompanion> defaultCategories = [
    // 6 Kategori Bawaan Awal (ID tetap utuh agar riwayat transaksi lama tidak rusak)
    CategoriesCompanion(
      id: Value('cat_makan'),
      name: Value('Makan & Jajan'),
      type: Value('EXPENSE'),
      icon: Value('restaurant'),
    ),
    CategoriesCompanion(
      id: Value('cat_transport'),
      name: Value('Transport'),
      type: Value('EXPENSE'),
      icon: Value('commute'),
    ),
    CategoriesCompanion(
      id: Value('cat_belanja'),
      name: Value('Belanja'),
      type: Value('EXPENSE'),
      icon: Value('shopping_bag'),
    ),
    CategoriesCompanion(
      id: Value('cat_keluarga'),
      name: Value('Keluarga'),
      type: Value('EXPENSE'),
      icon: Value('group'),
    ),
    CategoriesCompanion(
      id: Value('cat_cicilan'),
      name: Value('Cicilan'),
      type: Value('EXPENSE'),
      icon: Value('receipt_long'),
    ),
    CategoriesCompanion(
      id: Value('cat_gaji'),
      name: Value('Gaji / Kiriman'),
      type: Value('INCOME'),
      icon: Value('payments'),
    ),

    // 7 Kategori EXPENSE Tambahan
    CategoriesCompanion(
      id: Value('cat_olahraga'),
      name: Value('Olahraga & Hobi'),
      type: Value('EXPENSE'),
      icon: Value('sports_tennis'),
    ),
    CategoriesCompanion(
      id: Value('cat_hiburan'),
      name: Value('Hiburan'),
      type: Value('EXPENSE'),
      icon: Value('movie'),
    ),
    CategoriesCompanion(
      id: Value('cat_kebutuhan'),
      name: Value('Kebutuhan Harian'),
      type: Value('EXPENSE'),
      icon: Value('shopping_bag'),
    ),
    CategoriesCompanion(
      id: Value('cat_tagihan'),
      name: Value('Tagihan & Utilitas'),
      type: Value('EXPENSE'),
      icon: Value('receipt_long'),
    ),
    CategoriesCompanion(
      id: Value('cat_kesehatan'),
      name: Value('Kesehatan'),
      type: Value('EXPENSE'),
      icon: Value('medical_services'),
    ),
    CategoriesCompanion(
      id: Value('cat_pendidikan'),
      name: Value('Pendidikan'),
      type: Value('EXPENSE'),
      icon: Value('school'),
    ),
    CategoriesCompanion(
      id: Value('cat_lainnya'),
      name: Value('Lainnya'),
      type: Value('EXPENSE'),
      icon: Value('more_horiz'),
    ),

    // 3 Kategori INCOME Tambahan
    CategoriesCompanion(
      id: Value('cat_bonus'),
      name: Value('Bonus & Hadiah'),
      type: Value('INCOME'),
      icon: Value('card_giftcard'),
    ),
    CategoriesCompanion(
      id: Value('cat_piutang_masuk'),
      name: Value('Pelunasan Piutang'),
      type: Value('INCOME'),
      icon: Value('handshake'),
    ),
    CategoriesCompanion(
      id: Value('cat_income_lainnya'),
      name: Value('Lainnya (Masuk)'),
      type: Value('INCOME'),
      icon: Value('payments'),
    ),
  ];

  /// Memastikan seluruh 10 akun finance bawaan terdaftar secara idempotent (`INSERT OR IGNORE`)
  /// baik pada instalasi baru maupun database pengguna lama tanpa menimpa saldo eksisting.
  Future<void> ensureDefaultAccounts() async {
    await _db.batch((batch) {
      batch.insertAll(
        _db.accounts,
        defaultAccounts,
        mode: InsertMode.insertOrIgnore,
      );
    });
  }

  /// Memastikan seluruh 16 kategori bawaan terdaftar secara idempotent (`INSERT OR IGNORE`)
  /// baik pada instalasi baru maupun database pengguna lama.
  Future<void> ensureDefaultCategories() async {
    await _db.batch((batch) {
      batch.insertAll(
        _db.categories,
        defaultCategories,
        mode: InsertMode.insertOrIgnore,
      );
    });
  }

  /// Menjalankan seeding data awal jika database masih kosong, serta selalu memastikan
  /// akun & kategori bawaan terbaru ditambahkan secara idempotent (`INSERT OR IGNORE`) untuk user eksisting.
  Future<bool> seedIfNeeded({int? currentTimestamp}) async {
    final existingSettings = await _db.select(_db.cycleSettings).get();
    if (existingSettings.isNotEmpty) {
      // Tetap jalankan INSERT OR IGNORE di luar early-return agar user lama otomatis mendapat akun & kategori baru
      await ensureDefaultAccounts();
      await ensureDefaultCategories();
      return false;
    }

    final now = currentTimestamp ?? DateTime.now().millisecondsSinceEpoch;
    final endCycle = now + (14 * 86400000); // 14 hari default

    await _db.transaction(() async {
      // 1. Cycle Settings
      await _db.into(_db.cycleSettings).insert(
            CycleSettingsCompanion(
              id: const Value(1),
              cycleDurationDays: const Value(14),
              triggerMode: const Value('EVENT_DRIVEN'),
              fixedDayOfMonth: const Value(null),
              activeCycleStart: Value(now),
              activeCycleEnd: Value(endCycle),
            ),
          );

      // 2. Accounts (10 akun bawaan dengan INSERT OR IGNORE)
      await _db.batch((batch) {
        batch.insertAll(
          _db.accounts,
          defaultAccounts,
          mode: InsertMode.insertOrIgnore,
        );

        // 3. Pockets sengaja dibiarkan kosong saat awal instalasi agar user
        // membuat Custom Pockets sendiri. Cadangan PayLater akan dibuat otomatis
        // oleh FinanceRepository saat transaksi PayLater pertama dicatat.

        // 4. Categories (16 kategori bawaan dengan INSERT OR IGNORE)
        batch.insertAll(
          _db.categories,
          defaultCategories,
          mode: InsertMode.insertOrIgnore,
        );
      });
    });

    return true;
  }
}
