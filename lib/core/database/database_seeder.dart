import 'package:drift/drift.dart';

import 'app_database.dart';

class DatabaseSeeder {
  final AppDatabase _db;

  const DatabaseSeeder(this._db);

  /// Menjalankan seeding data awal hanya jika database masih kosong.
  Future<bool> seedIfNeeded({int? currentTimestamp}) async {
    final existingSettings = await _db.select(_db.cycleSettings).get();
    if (existingSettings.isNotEmpty) {
      return false; // Database sudah terisi, abaikan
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

      // 2. Accounts (Bank Jago, GoPay, Tunai, Shopee PayLater)
      await _db.batch((batch) {
        batch.insertAll(_db.accounts, [
          const AccountsCompanion(
            id: Value('account_bank_jago'),
            name: Value('Bank Jago'),
            type: Value('LIQUID'),
            balance: Value(0),
            isDefaultPayment: Value(true),
          ),
          const AccountsCompanion(
            id: Value('account_gopay'),
            name: Value('GoPay'),
            type: Value('LIQUID'),
            balance: Value(0),
            isDefaultPayment: Value(false),
          ),
          const AccountsCompanion(
            id: Value('account_tunai'),
            name: Value('Tunai'),
            type: Value('LIQUID'),
            balance: Value(0),
            isDefaultPayment: Value(false),
          ),
          const AccountsCompanion(
            id: Value('account_shopee_paylater'),
            name: Value('Shopee PayLater'),
            type: Value('LIABILITY'),
            balance: Value(0),
            isDefaultPayment: Value(false),
          ),
        ]);

        // 3. Pockets sengaja dibiarkan kosong saat awal instalasi agar user
        // membuat Custom Pockets sendiri. Cadangan PayLater akan dibuat otomatis
        // oleh FinanceRepository saat transaksi PayLater pertama dicatat.

        // 4. Categories
        batch.insertAll(_db.categories, [
          const CategoriesCompanion(
            id: Value('cat_makan'),
            name: Value('Makan & Jajan'),
            type: Value('EXPENSE'),
            icon: Value('restaurant'),
          ),
          const CategoriesCompanion(
            id: Value('cat_transport'),
            name: Value('Transport'),
            type: Value('EXPENSE'),
            icon: Value('commute'),
          ),
          const CategoriesCompanion(
            id: Value('cat_belanja'),
            name: Value('Belanja'),
            type: Value('EXPENSE'),
            icon: Value('shopping_bag'),
          ),
          const CategoriesCompanion(
            id: Value('cat_keluarga'),
            name: Value('Keluarga'),
            type: Value('EXPENSE'),
            icon: Value('group'),
          ),
          const CategoriesCompanion(
            id: Value('cat_cicilan'),
            name: Value('Cicilan'),
            type: Value('EXPENSE'),
            icon: Value('receipt_long'),
          ),
          const CategoriesCompanion(
            id: Value('cat_gaji'),
            name: Value('Gaji / Kiriman'),
            type: Value('INCOME'),
            icon: Value('payments'),
          ),
        ]);
      });
    });

    return true;
  }
}
