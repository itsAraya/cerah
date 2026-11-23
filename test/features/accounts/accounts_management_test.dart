import 'package:cerah/core/database/app_database.dart';
import 'package:cerah/core/engine/recalculation_engine.dart';
import 'package:cerah/core/localization/app_strings.dart';
import 'package:cerah/core/models/account_model.dart';
import 'package:cerah/core/models/pocket_model.dart';
import 'package:cerah/core/models/transaction_model.dart';
import 'package:cerah/core/preferences/app_preferences_provider.dart';
import 'package:cerah/core/providers/finance_providers.dart';
import 'package:cerah/core/repositories/finance_repository.dart';
import 'package:cerah/core/theme/app_theme.dart';
import 'package:cerah/features/accounts/presentation/accounts_screen.dart';
import 'package:cerah/features/home/presentation/home_screen.dart';
import 'package:cerah/features/transactions/presentation/widgets/transaction_detail_sheet.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final fixedNow = DateTime(2026, 11, 23, 11, 0).millisecondsSinceEpoch;

  Future<Widget> buildApp({
    required AppDatabase db,
    required FinanceRepository repo,
    required Widget home,
    Locale locale = const Locale('id'),
    ThemeMode themeMode = ThemeMode.light,
    int? nowMs,
  }) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final notifier = AppPreferencesNotifier(
      initialState: AppPreferencesState(themeMode: themeMode, locale: locale),
      prefs: prefs,
    );
    final effectiveNow = nowMs ?? fixedNow;

    return ProviderScope(
      key: UniqueKey(),
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        recalculationEngineProvider.overrideWithValue(
          const RecalculationEngine(),
        ),
        financeRepositoryProvider.overrideWithValue(repo),
        appPreferencesProvider.overrideWith((_) => notifier),
        currentTimeProvider.overrideWithValue(effectiveNow),
        transactionClockProvider.overrideWithValue(() => effectiveNow),
      ],
      child: MaterialApp(
        theme: AppTheme.lightTheme,
        darkTheme: AppTheme.darkTheme,
        themeMode: themeMode,
        locale: locale,
        localizationsDelegates: AppStrings.localizationsDelegates,
        supportedLocales: AppStrings.supportedLocales,
        home: home,
      ),
    );
  }

  group('FinanceRepository — Accounts CRUD, Default Guard, Reconcile & FK Delete (Tiket 5.3)', () {
    late AppDatabase db;
    late FinanceRepository repo;

    setUp(() async {
      db = AppDatabase.forTesting(NativeDatabase.memory());
      repo = FinanceRepository(db: db, engine: const RecalculationEngine());
      await repo.initialize(currentTimestamp: fixedNow);
    });

    tearDown(() async {
      await db.close();
    });

    test('CRUD akun, setDefaultAccount (tolak LIABILITY), & proteksi default tunggal di updateAccount', () async {
      // 1. Tambah akun LIQUID baru & akun LIABILITY baru
      await repo.createAccount(
        const AccountModel(
          id: 'account_ovo',
          name: 'OVO',
          type: 'LIQUID',
          balance: 150000,
          isDefaultPayment: false,
        ),
      );
      await repo.createAccount(
        const AccountModel(
          id: 'account_gopaylater',
          name: 'GoPayLater',
          type: 'LIABILITY',
          balance: 75000,
          isDefaultPayment: true, // Harus dipaksa false untuk LIABILITY
        ),
      );

      var accounts = await repo.getAccounts();
      final ovo = accounts.firstWhere((a) => a.id == 'account_ovo');
      final gpl = accounts.firstWhere((a) => a.id == 'account_gopaylater');
      expect(ovo.balance, equals(150000));
      expect(gpl.balance, equals(75000));
      expect(gpl.isDefaultPayment, isFalse);

      // 2. setDefaultAccount menolak akun LIABILITY
      await expectLater(
        repo.setDefaultAccount('account_gopaylater'),
        throwsA(isA<ArgumentError>()),
      );

      // 3. setDefaultAccount ke OVO memindahkan flag default secara atomik
      await repo.setDefaultAccount('account_ovo');
      accounts = await repo.getAccounts();
      expect(
        accounts.where((a) => a.isDefaultPayment).map((a) => a.id).toList(),
        equals(['account_ovo']),
      );

      // 4. Guardrail 1: updateAccount tidak pernah membuat 0 akun default
      await repo.updateAccount(
        ovo.copyWith(name: 'OVO Premier', isDefaultPayment: false),
      );
      accounts = await repo.getAccounts();
      final updatedOvo = accounts.firstWhere((a) => a.id == 'account_ovo');
      expect(updatedOvo.name, equals('OVO Premier'));
      expect(updatedOvo.isDefaultPayment, isTrue);
      expect(accounts.where((a) => a.isDefaultPayment).length, equals(1));
    });

    test('reconcileAccountBalance: direct vs adjustment tx, anti-double-mutation, deterministik, & saldo LIQUID negatif', () async {
      final initialCycle = await repo.getCycleSettings();

      // Siapkan pocket PayLater untuk memastikan reconcile LIABILITY tidak mengubahnya
      await repo.createPocket(
        const PocketModel(
          id: 'pocket_cadangan_paylater',
          name: 'Cadangan PayLater',
          icon: 'credit_card',
          behaviorType: PocketModel.behaviorInstallmentReserve,
          targetAmount: 0,
          allocatedAmount: 50000,
          isActive: true,
        ),
      );

      // 1. Direct correction pada Bank Jago: 0 -> 500.000 tanpa membuat transaksi
      final directRes = await repo.reconcileAccountBalance(
        accountId: 'account_bank_jago',
        actualBalance: 500000,
        recordAdjustmentTransaction: false,
        timestamp: fixedNow,
      );
      expect(directRes.previousBalance, equals(0));
      expect(directRes.actualBalance, equals(500000));
      expect(directRes.delta, equals(500000));
      expect(directRes.recordedTransaction, isFalse);
      expect(directRes.transactionId, isNull);
      expect((await repo.getTransactions()).length, equals(0));

      var jago = (await repo.getAccounts())
          .firstWhere((a) => a.id == 'account_bank_jago');
      expect(jago.balance, equals(500000));

      // 2. Adjustment tx pada Bank Jago: 500.000 -> 425.000 (selisih -75.000 -> EXPENSE)
      // Pastikan tidak terjadi double-mutation (saldo akhir persis 425.000, BUKAN 350.000)
      final txTs1 = fixedNow + 60000;
      final expenseAdjRes = await repo.reconcileAccountBalance(
        accountId: 'account_bank_jago',
        actualBalance: 425000,
        recordAdjustmentTransaction: true,
        timestamp: txTs1,
        note: 'Biaya admin bulanan',
      );
      expect(expenseAdjRes.delta, equals(-75000));
      expect(expenseAdjRes.recordedTransaction, isTrue);
      expect(expenseAdjRes.transactionId, isNotNull);

      jago = (await repo.getAccounts())
          .firstWhere((a) => a.id == 'account_bank_jago');
      expect(jago.balance, equals(425000));

      var txs = await repo.getTransactions();
      expect(txs.length, equals(1));
      expect(txs.first.type, equals('EXPENSE'));
      expect(txs.first.amount, equals(75000));
      expect(txs.first.isPrimaryIncome, isFalse);
      expect(txs.first.timestamp, equals(txTs1));
      expect(txs.first.merchantOrNote, equals('Biaya admin bulanan'));

      // 3. Saldo LIQUID negatif (-50.000) -> 100.000 => delta +150.000 -> INCOME non-utama
      await repo.updateAccount(jago.copyWith(balance: -50000));
      final txTs2 = fixedNow + 120000;
      final negToPosRes = await repo.reconcileAccountBalance(
        accountId: 'account_bank_jago',
        actualBalance: 100000,
        recordAdjustmentTransaction: true,
        timestamp: txTs2,
      );
      expect(negToPosRes.previousBalance, equals(-50000));
      expect(negToPosRes.actualBalance, equals(100000));
      expect(negToPosRes.delta, equals(150000));
      expect(negToPosRes.recordedTransaction, isTrue);

      jago = (await repo.getAccounts())
          .firstWhere((a) => a.id == 'account_bank_jago');
      expect(jago.balance, equals(100000));

      txs = await repo.getTransactions();
      final incomeAdjTx = txs.firstWhere((t) => t.id == negToPosRes.transactionId);
      expect(incomeAdjTx.type, equals('INCOME'));
      expect(incomeAdjTx.amount, equals(150000));
      expect(incomeAdjTx.isPrimaryIncome, isFalse);
      expect(incomeAdjTx.timestamp, equals(txTs2));

      // Pastikan siklus tidak berubah sama sekali
      final cycleAfter = await repo.getCycleSettings();
      expect(cycleAfter.activeCycleStart, equals(initialCycle.activeCycleStart));
      expect(cycleAfter.activeCycleEnd, equals(initialCycle.activeCycleEnd));

      // 4. Reconcile akun LIABILITY dengan adjustment tx -> saldo akurat, pocket INSTALLMENT_RESERVE tidak ikut berubah
      final liabUp = await repo.reconcileAccountBalance(
        accountId: 'account_shopee_paylater',
        actualBalance: 120000,
        recordAdjustmentTransaction: true,
        timestamp: fixedNow + 180000,
      );
      expect(liabUp.delta, equals(120000));
      final paylaterAcc = (await repo.getAccounts())
          .firstWhere((a) => a.id == 'account_shopee_paylater');
      expect(paylaterAcc.balance, equals(120000));

      final reservePocket = (await repo.getPockets())
          .firstWhere((p) => p.id == 'pocket_cadangan_paylater');
      expect(reservePocket.allocatedAmount, equals(50000));

      // Penurunan utang LIABILITY mencatat TRANSFER (tidak mengotori arus kas INCOME)
      final liabDown = await repo.reconcileAccountBalance(
        accountId: 'account_shopee_paylater',
        actualBalance: 80000,
        recordAdjustmentTransaction: true,
        timestamp: fixedNow + 240000,
      );
      expect(liabDown.delta, equals(-40000));
      final liabDownTx = (await repo.getTransactions())
          .firstWhere((t) => t.id == liabDown.transactionId);
      expect(liabDownTx.type, equals('TRANSFER'));
      expect(liabDownTx.amount, equals(40000));

      // Menolak saldo negatif untuk akun LIABILITY
      await expectLater(
        repo.reconcileAccountBalance(
          accountId: 'account_shopee_paylater',
          actualBalance: -1000,
          recordAdjustmentTransaction: false,
        ),
        throwsA(isA<ArgumentError>()),
      );
    });

    test('deleteAccount menjaga integritas FK, default LIQUID, & satu-satunya akun LIQUID', () async {
      // 1. Tolak hapus akun default LIQUID (Bank Jago)
      await expectLater(
        repo.deleteAccount('account_bank_jago'),
        throwsA(
          isA<AccountDeleteBlockedException>().having(
            (e) => e.reason,
            'reason',
            AccountDeleteBlockReason.isDefaultLiquidAccount,
          ),
        ),
      );

      // 2. Tolak hapus akun yang masih dirujuk transaksi
      await repo.recordTransaction(
        TransactionModel(
          id: 'tx_gopay_1',
          type: 'INCOME',
          amount: 50000,
          accountId: 'account_gopay',
          categoryId: 'cat_gaji',
          timestamp: fixedNow,
        ),
      );
      await expectLater(
        repo.deleteAccount('account_gopay'),
        throwsA(
          isA<AccountDeleteBlockedException>()
              .having((e) => e.reason, 'reason', AccountDeleteBlockReason.hasTransactions)
              .having((e) => e.transactionCount, 'transactionCount', 1),
        ),
      );

      // 3. Sukses hapus akun LIQUID non-default tanpa transaksi & akun LIABILITY tanpa transaksi
      await repo.deleteAccount('account_flip');
      await repo.deleteAccount('account_shopee_paylater');
      final remainingIds = (await repo.getAccounts()).map((a) => a.id).toSet();
      expect(remainingIds.contains('account_flip'), isFalse);
      expect(remainingIds.contains('account_shopee_paylater'), isFalse);

      // 4. Uji kasus satu-satunya akun LIQUID (hapus semua LIQUID lain dulu)
      final otherLiquids = (await repo.getAccounts())
          .where((a) => a.type == 'LIQUID' && !a.isDefaultPayment && a.id != 'account_gopay')
          .toList();
      for (final acc in otherLiquids) {
        await repo.deleteAccount(acc.id);
      }
      // Hapus transaksi gopay langsung di DB untuk menguji kasus tinggal 1 akun LIQUID
      await db.delete(db.transactions).go();
      await repo.deleteAccount('account_gopay');
      await expectLater(
        repo.deleteAccount('account_bank_jago'),
        throwsA(
          isA<AccountDeleteBlockedException>().having(
            (e) => e.reason,
            'reason',
            AccountDeleteBlockReason.onlyLiquidAccount,
          ),
        ),
      );
    });

    test('Edit & Delete transaksi penyesuaian saldo LIABILITY (tx_adj_*) simetris tanpa memutasi INSTALLMENT_RESERVE', () async {
      // Siapkan pocket Cadangan PayLater dengan saldo terkunci Rp100.000
      await repo.createPocket(
        const PocketModel(
          id: 'pocket_cadangan_paylater',
          name: 'Cadangan PayLater',
          icon: 'credit_card',
          behaviorType: PocketModel.behaviorInstallmentReserve,
          targetAmount: 0,
          allocatedAmount: 100000,
          isActive: true,
        ),
      );

      // 1. Reconcile naik utang Shopee PayLater: 0 -> 200.000 dengan catat transaksi
      final upRes = await repo.reconcileAccountBalance(
        accountId: 'account_shopee_paylater',
        actualBalance: 200000,
        recordAdjustmentTransaction: true,
        timestamp: fixedNow,
        note: 'Bunga & biaya layanan PayLater',
      );
      expect(
        upRes.transactionId,
        startsWith(TransactionModel.balanceAdjustmentIdPrefix),
      );

      var upTx = (await repo.getTransactions())
          .firstWhere((t) => t.id == upRes.transactionId);
      expect(upTx.isBalanceAdjustment, isTrue);
      expect(upTx.type, equals('EXPENSE'));

      // Edit nominal penyesuaian naik: 200.000 -> 250.000 -> utang jadi 250.000, pocket tetap 100.000!
      await repo.updateTransaction(upTx.copyWith(amount: 250000));
      var paylater = (await repo.getAccounts())
          .firstWhere((a) => a.id == 'account_shopee_paylater');
      var reserve = (await repo.getPockets())
          .firstWhere((p) => p.id == 'pocket_cadangan_paylater');
      expect(paylater.balance, equals(250000));
      expect(reserve.allocatedAmount, equals(100000));

      // Hapus penyesuaian naik -> utang kembali ke 0, pocket INSTALLMENT_RESERVE TETAP 100.000!
      final delUp = await repo.deleteTransaction(upTx.id);
      expect(delUp.wasLegacyTransferWithoutDestination, isFalse);
      paylater = (await repo.getAccounts())
          .firstWhere((a) => a.id == 'account_shopee_paylater');
      reserve = (await repo.getPockets())
          .firstWhere((p) => p.id == 'pocket_cadangan_paylater');
      expect(paylater.balance, equals(0));
      expect(reserve.allocatedAmount, equals(100000));

      // 2. Set utang awal 300.000 lalu reconcile turun ke 220.000 (-80.000 -> TRANSFER adj)
      await repo.reconcileAccountBalance(
        accountId: 'account_shopee_paylater',
        actualBalance: 300000,
        recordAdjustmentTransaction: false,
      );
      final downRes = await repo.reconcileAccountBalance(
        accountId: 'account_shopee_paylater',
        actualBalance: 220000,
        recordAdjustmentTransaction: true,
        timestamp: fixedNow + 60000,
      );
      final downTx = (await repo.getTransactions())
          .firstWhere((t) => t.id == downRes.transactionId);
      expect(downTx.isBalanceAdjustment, isTrue);
      expect(downTx.type, equals('TRANSFER'));
      expect(downTx.destinationAccountId, isNull);

      // Edit penyesuaian turun: 80.000 -> 100.000 -> utang jadi 200.000, pocket tetap 100.000
      await repo.updateTransaction(downTx.copyWith(amount: 100000));
      paylater = (await repo.getAccounts())
          .firstWhere((a) => a.id == 'account_shopee_paylater');
      reserve = (await repo.getPockets())
          .firstWhere((p) => p.id == 'pocket_cadangan_paylater');
      expect(paylater.balance, equals(200000));
      expect(reserve.allocatedAmount, equals(100000));

      // Hapus penyesuaian turun -> utang kembali 300.000 & bukan legacy transfer
      final delDown = await repo.deleteTransaction(downTx.id);
      expect(delDown.wasLegacyTransferWithoutDestination, isFalse);
      paylater = (await repo.getAccounts())
          .firstWhere((a) => a.id == 'account_shopee_paylater');
      expect(paylater.balance, equals(300000));
    });
  });

  group('TransactionDetailSheet — Balance Adjustment Display (Tiket 5.6)', () {
    testWidgets(
      'Penyesuaian saldo LIABILITY (TRANSFER tanpa tujuan) tampil dengan badge Penyesuaian Saldo tanpa peringatan transfer lawas',
      (tester) async {
        final db = AppDatabase.forTesting(NativeDatabase.memory());
        final repo = FinanceRepository(
          db: db,
          engine: const RecalculationEngine(),
        );
        await repo.initialize(currentTimestamp: fixedNow);

        await repo.reconcileAccountBalance(
          accountId: 'account_shopee_paylater',
          actualBalance: 300000,
          recordAdjustmentTransaction: false,
        );
        final downRes = await repo.reconcileAccountBalance(
          accountId: 'account_shopee_paylater',
          actualBalance: 250000,
          recordAdjustmentTransaction: true,
          timestamp: fixedNow,
        );
        final adjTx = (await repo.getTransactions())
            .firstWhere((t) => t.id == downRes.transactionId);

        await tester.pumpWidget(
          await buildApp(
            db: db,
            repo: repo,
            home: Scaffold(
              body: TransactionDetailSheet(transaction: adjTx),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('detail_badge_balance_adjustment')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('detail_notice_legacy_transfer')),
          findsNothing,
        );
        expect(find.text('Shopee PayLater'), findsOneWidget);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
        await db.close();
      },
    );
  });

  group('AccountsScreen Widget & Integration Tests (Tiket 5.3)', () {
    testWidgets(
      'Navigasi dari HeroSafeToSpendCard & CycleSettingsScreen, CRUD akun, locked default switch, reconcile saldo negatif, & scroll 10 akun di 360x800',
      (tester) async {
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final db = AppDatabase.forTesting(NativeDatabase.memory());
        final repo = FinanceRepository(
          db: db,
          engine: const RecalculationEngine(),
        );
        await repo.initialize(currentTimestamp: fixedNow);

        // Set nominal jutaan untuk memverifikasi Guardrail 3 (0 overflow di HeroCard 360x800)
        await repo.reconcileAccountBalance(
          accountId: 'account_bank_jago',
          actualBalance: 25000000,
          recordAdjustmentTransaction: false,
          timestamp: fixedNow,
        );
        await repo.createPocket(
          const PocketModel(
            id: 'p_tabungan',
            name: 'Tabungan Darurat',
            icon: 'savings',
            behaviorType: PocketModel.behaviorSinkingFund,
            targetAmount: 15000000,
            allocatedAmount: 10000000,
            isActive: true,
          ),
        );

        await tester.pumpWidget(
          await buildApp(db: db, repo: repo, home: const HomeScreen()),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        // Guardrail 3: Tap area hero utama tetap memicu shine tanpa navigasi
        await tester.tap(find.text('Uang Bebas Pakai'));
        await tester.pump(const Duration(milliseconds: 200));
        expect(find.byType(AccountsScreen), findsNothing);
        await tester.pumpAndSettle();

        // Tap area Total Saldo Bank pada HeroSafeToSpendCard -> membuka AccountsScreen
        await tester.tap(find.byKey(const Key('hero_total_bank_balance_tap')));
        await tester.pumpAndSettle();
        expect(find.byType(AccountsScreen), findsOneWidget);
        expect(find.text('Dompet & Akun'), findsOneWidget);
        expect(find.byKey(const Key('accounts_total_liquid_value')), findsOneWidget);

        // Kembali ke Home, lalu cek navigasi titik ke-2 dari CycleSettingsScreen
        await tester.tap(
          find.descendant(
            of: find.byType(AppBar),
            matching: find.byType(IconButton),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('btn_cycle_settings')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('btn_manage_accounts_settings')));
        await tester.pumpAndSettle();
        expect(find.byType(AccountsScreen), findsOneWidget);

        // Guardrail 1: Buka Edit Bank Jago (default aktif) -> switch default terkunci (onChanged == null)
        await tester.tap(find.byKey(const Key('btn_edit_account_account_bank_jago')));
        await tester.pumpAndSettle();
        final lockedSwitch = tester.widget<Switch>(
          find.byKey(const Key('switch_account_default')),
        );
        expect(lockedSwitch.value, isTrue);
        expect(lockedSwitch.onChanged, isNull);
        await tester.tap(find.byTooltip('Tutup'));
        await tester.pumpAndSettle();

        // Jadikan GoPay sebagai akun utama
        await tester.tap(find.byKey(const Key('btn_set_default_account_account_gopay')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('default_badge_account_gopay')), findsOneWidget);

        // Tambah akun baru: OVO Rp 200.000
        await tester.tap(find.byKey(const Key('btn_add_account')));
        await tester.pumpAndSettle();
        await tester.enterText(find.byKey(const Key('input_account_name')), 'OVO');
        await tester.enterText(
          find.byKey(const Key('input_account_initial_balance')),
          '200000',
        );
        await tester.tap(find.byKey(const Key('btn_save_account')));
        await tester.pumpAndSettle();
        expect(find.text('OVO'), findsOneWidget);

        // Guardrail 2 UI: Reconcile akun LIQUID yang bersaldo negatif (-50.000 -> 100.000)
        final tunai = (await repo.getAccounts())
            .firstWhere((a) => a.id == 'account_tunai');
        await repo.updateAccount(tunai.copyWith(balance: -50000));
        await tester.pumpAndSettle();

        await tester.scrollUntilVisible(
          find.byKey(const Key('btn_reconcile_account_account_tunai')),
          250,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.tap(
          find.byKey(const Key('btn_reconcile_account_account_tunai')),
        );
        await tester.pumpAndSettle();
        expect(
          tester
              .widget<Text>(find.byKey(const Key('reconcile_recorded_balance')))
              .data,
          equals('-Rp 50.000'),
        );
        await tester.enterText(
          find.byKey(const Key('input_reconcile_balance')),
          '100000',
        );
        await tester.pumpAndSettle();
        expect(find.text('+Rp 150.000'), findsOneWidget);

        // Pilih mode Catat Transaksi Penyesuaian & simpan
        await tester.tap(find.byKey(const Key('reconcile_mode_tx')));
        await tester.pumpAndSettle();
        await tester.ensureVisible(
          find.byKey(const Key('btn_confirm_reconcile')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('btn_confirm_reconcile')));
        await tester.pumpAndSettle();

        final tunaiAfter = (await repo.getAccounts())
            .firstWhere((a) => a.id == 'account_tunai');
        expect(tunaiAfter.balance, equals(100000));
        final txs = await repo.getTransactions();
        expect(txs.length, equals(1));
        expect(txs.first.timestamp, equals(fixedNow));
        expect(txs.first.amount, equals(150000));

        // Guardrail 5: Scroll hingga akun terbawah (Shopee PayLater) di 360x800 & ketuk Reconcile tanpa tertutup dock
        await tester.scrollUntilVisible(
          find.byKey(const Key('btn_reconcile_account_account_shopee_paylater')),
          300,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const Key('btn_reconcile_account_account_shopee_paylater')),
        );
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('input_reconcile_balance')), findsOneWidget);
        await tester.tap(find.byTooltip('Tutup'));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        await db.close();
      },
    );

    testWidgets(
      'Regression 360x800: AccountsScreen, AccountFormBottomSheet, & ReconcileAccountSheet 0 overflow & 0 ellipsis AppBar (ID/EN, Light/Dark)',
      (tester) async {
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final db = AppDatabase.forTesting(NativeDatabase.memory());
        final repo = FinanceRepository(
          db: db,
          engine: const RecalculationEngine(),
        );
        await repo.initialize(currentTimestamp: fixedNow);

        for (final locale in [const Locale('id'), const Locale('en')]) {
          for (final mode in [ThemeMode.light, ThemeMode.dark]) {
            await tester.pumpWidget(
              await buildApp(
                db: db,
                repo: repo,
                home: const AccountsScreen(),
                locale: locale,
                themeMode: mode,
              ),
            );
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);

            // Verifikasi judul AppBar tidak terpotong elipsis
            final appBarTitle = locale.languageCode == 'en'
                ? 'Accounts'
                : 'Dompet & Akun';
            final titleFinder = find.descendant(
              of: find.byType(AppBar),
              matching: find.text(appBarTitle),
            );
            expect(titleFinder, findsOneWidget);
            final titleWidget = tester.widget<Text>(titleFinder);
            final titlePainter = TextPainter(
              text: TextSpan(
                text: titleWidget.data,
                style: DefaultTextStyle.of(tester.element(titleFinder))
                    .style
                    .merge(titleWidget.style),
              ),
              maxLines: 1,
              textDirection: TextDirection.ltr,
            )..layout(maxWidth: tester.getSize(titleFinder).width + 1);
            expect(titlePainter.didExceedMaxLines, isFalse);

            // Buka AccountFormBottomSheet (Create) -> 0 overflow
            await tester.tap(find.byKey(const Key('btn_add_account')));
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
            await tester.tap(
              find.byTooltip(locale.languageCode == 'en' ? 'Close' : 'Tutup'),
            );
            await tester.pumpAndSettle();

            // Buka ReconcileAccountSheet -> 0 overflow
            await tester.tap(
              find.byKey(const Key('btn_reconcile_account_account_bank_jago')),
            );
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
            await tester.tap(
              find.byTooltip(locale.languageCode == 'en' ? 'Close' : 'Tutup'),
            );
            await tester.pumpAndSettle();
          }
        }

        await db.close();
      },
    );
  });
}
