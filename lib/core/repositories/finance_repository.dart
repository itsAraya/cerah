import 'dart:math';

import 'package:drift/drift.dart';

import '../database/app_database.dart';
import '../database/database_mappers.dart';
import '../database/database_seeder.dart';
import '../engine/recalculation_engine.dart';
import '../models/account_model.dart';
import '../models/category_model.dart';
import '../models/cycle_settings_model.dart';
import '../models/pocket_model.dart';
import '../models/transaction_model.dart';

class FinanceRepository {
  final AppDatabase db;
  final RecalculationEngine engine;

  FinanceRepository({
    required this.db,
    required this.engine,
  });

  /// Inisialisasi database dan menjalankan seeder awal jika tabel masih kosong.
  Future<bool> initialize({int? currentTimestamp}) async {
    final seeder = DatabaseSeeder(db);
    return await seeder.seedIfNeeded(currentTimestamp: currentTimestamp);
  }

  // ==========================================
  // TRANSACTIONS
  // ==========================================

  /// Mencatat transaksi baru secara atomik dan memperbarui saldo akun,
  /// alokasi pocket, serta tanggal siklus jika transaksi adalah pemasukan utama.
  Future<void> recordTransaction(
    TransactionModel transaction, {
    String? destinationAccountId,
  }) async {
    await db.transaction(() async {
      var effectiveTransaction = transaction;
      if (transaction.type == 'INCOME' && transaction.pocketId != null) {
        final pocketRow = await (db.select(db.pockets)
              ..where((p) => p.id.equals(transaction.pocketId!)))
            .getSingleOrNull();
        if (pocketRow != null &&
            pocketRow.behaviorType == PocketModel.behaviorDebtReceivable &&
            transaction.isPrimaryIncome) {
          effectiveTransaction = transaction.copyWith(isPrimaryIncome: false);
        }
      }

      // 1. Simpan baris transaksi ke tabel database
      await db.into(db.transactions).insert(effectiveTransaction.toCompanion());

      // 2. Tangani berdasarkan tipe transaksi
      if (effectiveTransaction.type == 'TRANSFER') {
        // Transaksi Transfer: dari akun sumber (liquid) ke tujuan (liquid / liability)
        final sourceRow = await (db.select(db.accounts)..where((a) => a.id.equals(effectiveTransaction.accountId))).getSingle();
        final source = sourceRow.toModel();
        await (db.update(db.accounts)..where((a) => a.id.equals(source.id))).write(
          AccountsCompanion(balance: Value(source.balance - effectiveTransaction.amount)),
        );

        if (destinationAccountId != null) {
          final destRow = await (db.select(db.accounts)..where((a) => a.id.equals(destinationAccountId))).getSingle();
          final dest = destRow.toModel();
          if (dest.type == 'LIABILITY') {
            // Pelunasan utang: kurangi utang berjalan (clamp ke 0)
            await (db.update(db.accounts)..where((a) => a.id.equals(dest.id))).write(
              AccountsCompanion(balance: Value(max(0, dest.balance - effectiveTransaction.amount))),
            );
          } else {
            // Transfer antar rekening liquid: tambah saldo tujuan
            await (db.update(db.accounts)..where((a) => a.id.equals(dest.id))).write(
              AccountsCompanion(balance: Value(dest.balance + effectiveTransaction.amount)),
            );
          }
        }

        // Jika pelunasan didanai dari pocket khusus (misal Cadangan PayLater)
        if (effectiveTransaction.pocketId != null) {
          final pocketRow = await (db.select(db.pockets)..where((p) => p.id.equals(effectiveTransaction.pocketId!))).getSingle();
          final pocket = pocketRow.toModel();
          await (db.update(db.pockets)..where((p) => p.id.equals(pocket.id))).write(
            PocketsCompanion(
              allocatedAmount: Value(max(0, pocket.allocatedAmount - effectiveTransaction.amount)),
            ),
          );
        }
      } else {
        // INCOME atau EXPENSE: delegasikan ke RecalculationEngine untuk akurasi invarian
        final currentAccounts = (await db.select(db.accounts).get()).map((a) => a.toModel()).toList();
        var currentPockets = (await db.select(db.pockets).get()).map((p) => p.toModel()).toList();
        final currentCycle = (await db.select(db.cycleSettings).get()).first.toModel();

        // Fallback PayLater (EC-07): jika pengeluaran memakai akun LIABILITY dan
        // belum ada pocket aktif bertipe INSTALLMENT_RESERVE, buat otomatis secara atomik.
        if (effectiveTransaction.type == 'EXPENSE') {
          final sourceAccount = currentAccounts.firstWhere(
            (a) => a.id == effectiveTransaction.accountId,
            orElse: () => throw StateError('Account ${effectiveTransaction.accountId} not found'),
          );
          if (sourceAccount.type == 'LIABILITY') {
            final hasActiveReserve = currentPockets.any(
              (p) => p.isActive && p.behaviorType == 'INSTALLMENT_RESERVE',
            );
            if (!hasActiveReserve) {
              const fallbackId = 'pocket_cadangan_paylater';
              final existingIndex = currentPockets.indexWhere((p) => p.id == fallbackId);
              if (existingIndex != -1) {
                final reactivated = currentPockets[existingIndex].copyWith(isActive: true);
                await (db.update(db.pockets)..where((p) => p.id.equals(fallbackId)))
                    .write(reactivated.toCompanion());
                currentPockets = [
                  for (var i = 0; i < currentPockets.length; i++)
                    if (i == existingIndex) reactivated else currentPockets[i],
                ];
              } else {
                const newReservePocket = PocketModel(
                  id: fallbackId,
                  name: 'Cadangan PayLater',
                  icon: 'credit_card',
                  behaviorType: 'INSTALLMENT_RESERVE',
                  targetAmount: 0,
                  allocatedAmount: 0,
                  allocationRule: 'AUTO_BY_CYCLE',
                  customSplitValue: 0,
                  isActive: true,
                );
                await db.into(db.pockets).insert(newReservePocket.toCompanion());
                currentPockets = [...currentPockets, newReservePocket];
              }
            }
          }
        }

        final result = engine.processTransaction(
          transaction: effectiveTransaction,
          accounts: currentAccounts,
          pockets: currentPockets,
          cycleSettings: currentCycle,
          currentTimestamp: effectiveTransaction.timestamp,
        );

        // Update cycle jika isPrimaryIncome
        if (effectiveTransaction.isPrimaryIncome) {
          await (db.update(db.cycleSettings)..where((c) => c.id.equals(result.cycleSettings.id))).write(
            result.cycleSettings.toCompanion(),
          );
        }

        // Update accounts
        for (final acc in result.accounts) {
          await (db.update(db.accounts)..where((a) => a.id.equals(acc.id))).write(acc.toCompanion());
        }

        // Update pockets
        for (final pock in result.pockets) {
          await (db.update(db.pockets)..where((p) => p.id.equals(pock.id))).write(pock.toCompanion());
        }
      }
    });
  }

  // ==========================================
  // POCKETS MANAGEMENT
  // ==========================================

  Future<void> createPocket(PocketModel pocket) async {
    await db.into(db.pockets).insert(pocket.toCompanion());
  }

  Future<void> updatePocket(PocketModel pocket) async {
    await (db.update(db.pockets)..where((p) => p.id.equals(pocket.id))).write(pocket.toCompanion());
  }

  Future<void> setPocketActive(String pocketId, bool isActive) async {
    await (db.update(db.pockets)..where((p) => p.id.equals(pocketId))).write(
      PocketsCompanion(isActive: Value(isActive)),
    );
  }

  Future<void> deletePocket(String pocketId) async {
    await db.transaction(() async {
      // Lepas referensi pocket pada riwayat transaksi sebelum menghapus pocket
      // agar tidak melanggar PRAGMA foreign_keys = ON.
      await (db.update(db.transactions)..where((t) => t.pocketId.equals(pocketId))).write(
        const TransactionsCompanion(pocketId: Value(null)),
      );
      await (db.delete(db.pockets)..where((p) => p.id.equals(pocketId))).go();
    });
  }

  // ==========================================
  // ACCOUNTS MANAGEMENT
  // ==========================================

  Future<void> createAccount(AccountModel account) async {
    await db.into(db.accounts).insert(account.toCompanion());
  }

  Future<void> updateAccount(AccountModel account) async {
    await (db.update(db.accounts)..where((a) => a.id.equals(account.id))).write(account.toCompanion());
  }

  Future<void> setDefaultAccount(String accountId) async {
    await db.transaction(() async {
      await db.update(db.accounts).write(
            const AccountsCompanion(isDefaultPayment: Value(false)),
          );
      await (db.update(db.accounts)..where((a) => a.id.equals(accountId))).write(
            const AccountsCompanion(isDefaultPayment: Value(true)),
          );
    });
  }

  // ==========================================
  // CYCLE SETTINGS MANAGEMENT
  // ==========================================

  /// Mengubah durasi siklus dan otomatis menyesuaikan tanggal akhir siklus aktif (EC-03).
  Future<void> updateCycleDuration(int newCycleDurationDays) async {
    await db.transaction(() async {
      final currentSettings = (await db.select(db.cycleSettings).get()).first.toModel();
      final newEnd = currentSettings.activeCycleStart + (newCycleDurationDays * 86400000);

      await (db.update(db.cycleSettings)..where((c) => c.id.equals(currentSettings.id))).write(
        CycleSettingsCompanion(
          cycleDurationDays: Value(newCycleDurationDays),
          activeCycleEnd: Value(newEnd),
        ),
      );
    });
  }

  /// Menyimpan konfigurasi siklus secara atomik (durasi, trigger_mode, fixed_day_of_month)
  /// dan menyinkronkan active_cycle_start serta active_cycle_end melalui RecalculationEngine.
  Future<void> saveCycleSettings({
    required int cycleDurationDays,
    required String triggerMode,
    int? fixedDayOfMonth,
    int? referenceTimestamp,
  }) async {
    if (cycleDurationDays < 1 || cycleDurationDays > 365) {
      throw ArgumentError.value(
        cycleDurationDays,
        'cycleDurationDays',
        'Durasi siklus harus berada di antara 1 sampai 365 hari',
      );
    }
    if (triggerMode != 'EVENT_DRIVEN' && triggerMode != 'FIXED_DATE') {
      throw ArgumentError.value(
        triggerMode,
        'triggerMode',
        'triggerMode harus EVENT_DRIVEN atau FIXED_DATE',
      );
    }
    final int? normalizedFixedDay = triggerMode == 'FIXED_DATE'
        ? (fixedDayOfMonth ?? 1).clamp(1, 31)
        : null;

    await db.transaction(() async {
      final currentSettings = (await db.select(db.cycleSettings).get()).first.toModel();
      final nowMs = referenceTimestamp ?? DateTime.now().millisecondsSinceEpoch;
      final bounds = engine.calculateCycleBoundsForSettings(
        currentSettings: currentSettings,
        newCycleDurationDays: cycleDurationDays,
        newTriggerMode: triggerMode,
        newFixedDayOfMonth: normalizedFixedDay,
        referenceTimestamp: nowMs,
      );

      final updated = currentSettings.copyWith(
        cycleDurationDays: cycleDurationDays,
        triggerMode: triggerMode,
        fixedDayOfMonth: normalizedFixedDay,
        clearFixedDayOfMonth: normalizedFixedDay == null,
        activeCycleStart: bounds.start,
        activeCycleEnd: bounds.end,
      );

      await (db.update(db.cycleSettings)..where((c) => c.id.equals(currentSettings.id))).write(
        updated.toCompanion(),
      );
    });
  }

  Future<void> updateCycleSettings(CycleSettingsModel settings) async {
    await (db.update(db.cycleSettings)..where((c) => c.id.equals(settings.id))).write(
      settings.toCompanion(),
    );
  }

  // ==========================================
  // CATEGORIES MANAGEMENT
  // ==========================================

  Future<void> createCategory(CategoryModel category) async {
    await db.into(db.categories).insert(category.toCompanion());
  }

  // ==========================================
  // REACTIVE STREAMS
  // ==========================================

  Stream<List<AccountModel>> watchAccounts() {
    return db.select(db.accounts).watch().map(
          (rows) => rows.map((r) => r.toModel()).toList(),
        );
  }

  Stream<List<PocketModel>> watchPockets() {
    return db.select(db.pockets).watch().map(
          (rows) => rows.map((r) => r.toModel()).toList(),
        );
  }

  Stream<List<CategoryModel>> watchCategories() {
    return db.select(db.categories).watch().map(
          (rows) => rows.map((r) => r.toModel()).toList(),
        );
  }

  Stream<CycleSettingsModel> watchCycleSettings() {
    return db.select(db.cycleSettings).watchSingle().map(
          (r) => r.toModel(),
        );
  }

  Stream<List<TransactionModel>> watchTransactions({int? limit}) {
    final query = db.select(db.transactions)
      ..orderBy([(t) => OrderingTerm.desc(t.timestamp)]);
    if (limit != null) {
      query.limit(limit);
    }
    return query.watch().map(
          (rows) => rows.map((r) => r.toModel()).toList(),
        );
  }

  // ==========================================
  // GETTERS (ONE-OFF)
  // ==========================================

  Future<List<AccountModel>> getAccounts() async {
    final rows = await db.select(db.accounts).get();
    return rows.map((r) => r.toModel()).toList();
  }

  Future<List<PocketModel>> getPockets() async {
    final rows = await db.select(db.pockets).get();
    return rows.map((r) => r.toModel()).toList();
  }

  Future<List<CategoryModel>> getCategories() async {
    final rows = await db.select(db.categories).get();
    return rows.map((r) => r.toModel()).toList();
  }

  Future<CycleSettingsModel> getCycleSettings() async {
    final row = await db.select(db.cycleSettings).getSingle();
    return row.toModel();
  }

  Future<List<TransactionModel>> getTransactions({int? limit}) async {
    final query = db.select(db.transactions)
      ..orderBy([(t) => OrderingTerm.desc(t.timestamp)]);
    if (limit != null) {
      query.limit(limit);
    }
    final rows = await query.get();
    return rows.map((r) => r.toModel()).toList();
  }
}
