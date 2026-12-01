import 'package:cerah/core/database/app_database.dart';
import 'package:cerah/core/engine/recalculation_engine.dart';
import 'package:cerah/core/models/pocket_model.dart';
import 'package:cerah/core/models/transaction_model.dart';
import 'package:cerah/core/providers/finance_providers.dart';
import 'package:cerah/core/repositories/finance_repository.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUpAll(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  late AppDatabase db;
  late ProviderContainer container;
  final fixedNow = 1700000000000;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        currentTimeProvider.overrideWithValue(fixedNow),
      ],
    );
  });

  tearDown(() async {
    container.dispose();
    await db.close();
  });

  test('Providers reactively reflect seed, custom pocket, primary income, expense, and PayLater fallback', () async {
    final repo = container.read(financeRepositoryProvider);
    await repo.initialize(currentTimestamp: fixedNow);

    container.listen(mainSafeToSpendProvider, (previous, next) {});
    container.listen(dailySpendingLimitProvider, (previous, next) {});
    container.listen(activeCycleStatusProvider, (previous, next) {});

    // Initial state check: 10 accounts, 0 pockets
    final initialAccounts = await container.read(accountsStreamProvider.future);
    final initialPockets = await container.read(pocketsStreamProvider.future);
    await container.read(cycleSettingsStreamProvider.future);
    expect(initialAccounts.length, equals(10));
    expect(initialPockets, isEmpty);

    expect(container.read(mainSafeToSpendProvider).value, equals(0));
    expect(container.read(dailySpendingLimitProvider).value, equals(0));

    final initialCycle = container.read(activeCycleStatusProvider).value!;
    expect(initialCycle.cycleDurationDays, equals(14));
    expect(initialCycle.remainingDays, equals(14));

    // Buat pocket kewajiban Kirim Kakak secara eksplisit
    await repo.createPocket(
      const PocketModel(
        id: 'pocket_kirim_kakak',
        name: 'Kirim Kakak',
        icon: 'family_restroom',
        behaviorType: 'FIXED_COMMITMENT',
        targetAmount: 200000,
        allocatedAmount: 0,
        allocationRule: 'AUTO_BY_CYCLE',
        isActive: true,
      ),
    );

    // 1. Catat Pemasukan Utama Rp2.500.000
    await repo.recordTransaction(
      TransactionModel(
        id: 'tx_income_main',
        type: 'INCOME',
        amount: 2500000,
        accountId: 'account_bank_jago',
        categoryId: 'cat_gaji',
        isPrimaryIncome: true,
        timestamp: fixedNow,
      ),
    );

    // Kirim Kakak terpotong 50% = 100.000
    // Main Safe To Spend = 2.400.000, Daily Limit = 2.400.000 ~/ 14 = 171.428
    await pumpEventQueue();

    expect(container.read(mainSafeToSpendProvider).value, equals(2400000));
    expect(container.read(dailySpendingLimitProvider).value, equals(171428));

    // 2. Catat Pengeluaran Harian Rp100.000 (Makan)
    await repo.recordTransaction(
      TransactionModel(
        id: 'tx_expense_makan',
        type: 'EXPENSE',
        amount: 100000,
        accountId: 'account_bank_jago',
        categoryId: 'cat_makan',
        timestamp: fixedNow + 3600000,
      ),
    );

    // Main Safe To Spend = 2.300.000, Daily Limit = 164.285
    await pumpEventQueue();

    expect(container.read(mainSafeToSpendProvider).value, equals(2300000));
    expect(container.read(dailySpendingLimitProvider).value, equals(164285));

    // 3. Catat Belanja PayLater Rp300.000 (auto-create Cadangan PayLater)
    await repo.recordTransaction(
      TransactionModel(
        id: 'tx_paylater_belanja',
        type: 'EXPENSE',
        amount: 300000,
        accountId: 'account_shopee_paylater',
        categoryId: 'cat_belanja',
        timestamp: fixedNow + 7200000,
      ),
    );

    // Total Locked = 100.000 + 300.000 = 400.000 -> Main Safe To Spend = 2.000.000
    // Daily Limit = 2.000.000 ~/ 14 = 142.857
    await pumpEventQueue();

    expect(container.read(mainSafeToSpendProvider).value, equals(2000000));
    expect(container.read(dailySpendingLimitProvider).value, equals(142857));

    // 4. Tambah Dynamic Custom Pocket di Tengah Siklus (Alokasi Rp200.000)
    await repo.createPocket(
      const PocketModel(
        id: 'pocket_liburan',
        name: 'Liburan',
        icon: 'flight',
        behaviorType: 'SINKING_FUND',
        targetAmount: 1000000,
        allocatedAmount: 200000,
        allocationRule: 'AUTO_BY_CYCLE',
        isActive: true,
      ),
    );

    // Total Locked = 600.000 -> Main Safe To Spend = 1.800.000, Daily Limit = 128.571
    await pumpEventQueue();

    expect(container.read(mainSafeToSpendProvider).value, equals(1800000));
    expect(container.read(dailySpendingLimitProvider).value, equals(128571));

    // 5. Riwayat transaksi terpantau
    final txs = await container.read(recentTransactionsStreamProvider.future);
    expect(txs.length, equals(3));

    // 6. Tambah pocket DEBT_RECEIVABLE & catat talangan -> totalReceivablesProvider & effectiveMainWithReceivablesProvider reaktif
    container.listen(totalReceivablesProvider, (previous, next) {});
    container.listen(effectiveMainWithReceivablesProvider, (previous, next) {});

    await repo.createPocket(
      const PocketModel(
        id: 'pocket_talangan_teman',
        name: 'Talangan Rina',
        icon: 'wallet',
        behaviorType: PocketModel.behaviorDebtReceivable,
        targetAmount: 0,
        allocatedAmount: 0,
        isActive: true,
      ),
    );
    await pumpEventQueue();
    expect(container.read(totalReceivablesProvider).value, equals(0));
    expect(container.read(effectiveMainWithReceivablesProvider).value, equals(1800000));

    // Catat pengeluaran nalangin Rina Rp 250.000
    await repo.recordTransaction(
      TransactionModel(
        id: 'tx_nalangin_rina',
        type: 'EXPENSE',
        amount: 250000,
        accountId: 'account_bank_jago',
        pocketId: 'pocket_talangan_teman',
        categoryId: 'cat_makan',
        timestamp: fixedNow + 10800000,
      ),
    );
    await pumpEventQueue();

    // Uang bebas pakai turun 250.000 menjadi 1.550.000, piutang naik menjadi 250.000,
    // tetapi EffectiveMainWithReceivables tetap 1.800.000!
    expect(container.read(mainSafeToSpendProvider).value, equals(1550000));
    expect(container.read(totalReceivablesProvider).value, equals(250000));
    expect(container.read(effectiveMainWithReceivablesProvider).value, equals(1800000));
  });

  test('AppClockNotifier & archivedPocketsProvider bekerja reaktif tanpa stale clock (Tiket 5.1 & 5.4)', () async {
    var mutableNow = DateTime(2026, 11, 10, 9, 0).millisecondsSinceEpoch;
    final localDb = AppDatabase.forTesting(NativeDatabase.memory());
    const localEngine = RecalculationEngine();
    final localRepo = FinanceRepository(db: localDb, engine: localEngine);
    await localRepo.initialize(currentTimestamp: mutableNow);

    await localRepo.recordTransaction(
      TransactionModel(
        id: 'tx_gaji_clock',
        type: 'INCOME',
        amount: 1400000,
        accountId: 'account_bank_jago',
        categoryId: 'cat_gaji',
        isPrimaryIncome: true,
        timestamp: mutableNow,
      ),
    );

    final localContainer = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(localDb),
        recalculationEngineProvider.overrideWithValue(localEngine),
        financeRepositoryProvider.overrideWithValue(localRepo),
        transactionClockProvider.overrideWithValue(() => mutableNow),
      ],
    );
    addTearDown(() async {
      localContainer.dispose();
      await localDb.close();
    });

    localContainer.listen(currentTimeProvider, (_, _) {});
    localContainer.listen(activeCycleStatusProvider, (_, _) {});
    localContainer.listen(dailySpendingLimitProvider, (_, _) {});
    localContainer.listen(archivedPocketsProvider, (_, _) {});
    await pumpEventQueue();

    // Hari 1: sisa 14 hari -> 1.400.000 ~/ 14 = 100.000
    expect(localContainer.read(currentTimeProvider), equals(mutableNow));
    expect(localContainer.read(activeCycleStatusProvider).value?.remainingDays, equals(14));
    expect(localContainer.read(dailySpendingLimitProvider).value, equals(100000));

    // Geser jam maju 2 hari lalu panggil refresh()
    mutableNow += 2 * 86400000;
    localContainer.read(appClockProvider.notifier).refresh();
    await pumpEventQueue();

    expect(localContainer.read(currentTimeProvider), equals(mutableNow));
    expect(localContainer.read(activeCycleStatusProvider).value?.remainingDays, equals(12));
    expect(localContainer.read(dailySpendingLimitProvider).value, equals(1400000 ~/ 12));

    // Uji archivedPocketsProvider: buat pocket -> arsipkan -> pulihkan
    await localRepo.createPocket(
      const PocketModel(
        id: 'p_arsip_test',
        name: 'Servis Motor',
        icon: 'build',
        behaviorType: PocketModel.behaviorSinkingFund,
        targetAmount: 200000,
        allocatedAmount: 50000,
        isActive: true,
      ),
    );
    await pumpEventQueue();
    expect(localContainer.read(archivedPocketsProvider).value, isEmpty);

    await localRepo.setPocketActive('p_arsip_test', false);
    await pumpEventQueue();
    expect(localContainer.read(archivedPocketsProvider).value?.length, equals(1));
    expect(localContainer.read(archivedPocketsProvider).value?.first.id, equals('p_arsip_test'));

    await localRepo.restorePocket('p_arsip_test');
    await pumpEventQueue();
    expect(localContainer.read(archivedPocketsProvider).value, isEmpty);
  });
}
