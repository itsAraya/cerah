import 'package:cerah/core/database/app_database.dart';
import 'package:cerah/core/engine/recalculation_engine.dart';
import 'package:cerah/core/localization/app_strings.dart';
import 'package:cerah/core/models/account_model.dart';
import 'package:cerah/core/models/category_model.dart';
import 'package:cerah/core/models/cycle_settings_model.dart';
import 'package:cerah/core/models/receivable_participant_model.dart';
import 'package:cerah/core/models/transaction_model.dart';
import 'package:cerah/core/preferences/app_preferences_provider.dart';
import 'package:cerah/core/providers/finance_providers.dart';
import 'package:cerah/core/repositories/finance_repository.dart';
import 'package:cerah/core/theme/app_theme.dart';
import 'package:cerah/core/utils/transaction_time_formatter.dart';
import 'package:cerah/features/home/presentation/home_screen.dart';
import 'package:cerah/features/transactions/domain/transaction_history_filter.dart';
import 'package:cerah/features/transactions/presentation/transaction_history_screen.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  // 23 Nov 2026 14:30 lokal
  final fixedNow = DateTime(2026, 11, 23, 14, 30).millisecondsSinceEpoch;
  final yesterdayTs = DateTime(2026, 11, 22, 10, 15).millisecondsSinceEpoch;
  final olderSameMonthTs = DateTime(2026, 11, 10, 8, 0).millisecondsSinceEpoch;
  final prevMonthTs = DateTime(2026, 10, 20, 19, 45).millisecondsSinceEpoch;

  Future<Widget> buildApp({
    required AppDatabase db,
    required FinanceRepository repo,
    required int nowMs,
    ThemeMode themeMode = ThemeMode.light,
    Locale locale = const Locale('id'),
    Widget home = const HomeScreen(),
  }) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final notifier = AppPreferencesNotifier(
      initialState: AppPreferencesState(themeMode: themeMode, locale: locale),
      prefs: prefs,
    );

    return ProviderScope(
      key: UniqueKey(),
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        recalculationEngineProvider.overrideWithValue(repo.engine),
        financeRepositoryProvider.overrideWithValue(repo),
        appPreferencesProvider.overrideWith((_) => notifier),
        transactionClockProvider.overrideWithValue(() => nowMs),
        currentTimeProvider.overrideWithValue(nowMs),
      ],
      child: MaterialApp(
        theme: AppTheme.lightTheme,
        darkTheme: AppTheme.darkTheme,
        themeMode: themeMode,
        locale: locale,
        supportedLocales: AppStrings.supportedLocales,
        localizationsDelegates: AppStrings.localizationsDelegates,
        home: home,
      ),
    );
  }

  group('TransactionHistoryHelper & TimeFormatter Unit Tests', () {
    test('computeSummary excludes TRANSFER from totalIncome & totalExpense', () {
      final txs = [
        TransactionModel(
          id: '1',
          type: 'INCOME',
          amount: 1000000,
          accountId: 'acc_jago',
          categoryId: 'cat_gaji',
          timestamp: fixedNow,
        ),
        TransactionModel(
          id: '2',
          type: 'EXPENSE',
          amount: 150000,
          accountId: 'acc_jago',
          categoryId: 'cat_makan',
          timestamp: fixedNow - 1000,
        ),
        TransactionModel(
          id: '3',
          type: 'TRANSFER',
          amount: 400000,
          accountId: 'acc_jago',
          destinationAccountId: 'acc_gopay',
          categoryId: 'cat_cicilan',
          timestamp: fixedNow - 2000,
        ),
      ];

      final summary = TransactionHistoryHelper.computeSummary(txs);
      expect(summary.count, equals(3));
      expect(summary.totalIncome, equals(1000000));
      expect(summary.totalExpense, equals(150000));
    });

    test('filterTransactions matches destinationAccountId, custom range, and date headers', () {
      final accounts = const [
        AccountModel(
          id: 'acc_jago',
          name: 'Bank Jago',
          type: 'LIQUID',
          balance: 500000,
        ),
        AccountModel(
          id: 'acc_gopay',
          name: 'GoPay',
          type: 'LIQUID',
          balance: 200000,
        ),
      ];
      final categories = const [
        CategoryModel(
          id: 'cat_makan',
          name: 'Makan & Jajan',
          type: 'EXPENSE',
          icon: 'restaurant',
        ),
        CategoryModel(
          id: 'cat_cicilan',
          name: 'Cicilan',
          type: 'EXPENSE',
          icon: 'receipt_long',
        ),
      ];
      final cycle = CycleSettingsModel(
        id: 1,
        cycleDurationDays: 14,
        triggerMode: 'EVENT_DRIVEN',
        activeCycleStart: DateTime(2026, 11, 15).millisecondsSinceEpoch,
        activeCycleEnd: DateTime(2026, 11, 29).millisecondsSinceEpoch,
      );

      final txs = [
        TransactionModel(
          id: 't_today',
          type: 'TRANSFER',
          amount: 100000,
          accountId: 'acc_jago',
          destinationAccountId: 'acc_gopay',
          categoryId: 'cat_cicilan',
          merchantOrNote: 'Isi GoPay',
          timestamp: fixedNow,
        ),
        TransactionModel(
          id: 't_yesterday',
          type: 'EXPENSE',
          amount: 25000,
          accountId: 'acc_jago',
          categoryId: 'cat_makan',
          merchantOrNote: 'Sate Ayam',
          timestamp: yesterdayTs,
        ),
        TransactionModel(
          id: 't_prev_month',
          type: 'EXPENSE',
          amount: 40000,
          accountId: 'acc_jago',
          categoryId: 'cat_makan',
          merchantOrNote: 'Kopi Oktober',
          timestamp: prevMonthTs,
        ),
      ];

      // Filter accountId = acc_gopay tetap menangkap transfer tujuan GoPay
      final byDest = TransactionHistoryHelper.filterTransactions(
        transactions: txs,
        filter: const TransactionHistoryFilter(accountId: 'acc_gopay'),
        accounts: accounts,
        categories: categories,
        pockets: const [],
        nowTimestampMs: fixedNow,
        cycleSettings: cycle,
      );
      expect(byDest.map((e) => e.id), equals(['t_today']));

      // Filter custom range 19–21 Okt 2026
      final byCustom = TransactionHistoryHelper.filterTransactions(
        transactions: txs,
        filter: TransactionHistoryFilter(
          period: TransactionDatePeriod.custom,
          customStartMs: DateTime(2026, 10, 19).millisecondsSinceEpoch,
          customEndMs: DateTime(2026, 10, 21).millisecondsSinceEpoch,
        ),
        accounts: accounts,
        categories: categories,
        pockets: const [],
        nowTimestampMs: fixedNow,
        cycleSettings: cycle,
      );
      expect(byCustom.map((e) => e.id), equals(['t_prev_month']));

      // Format header grup tanggal ID & EN
      expect(
        TransactionTimeFormatter.formatDateGroupHeader(
          timestampMs: fixedNow,
          nowTimestampMs: fixedNow,
          isEn: false,
        ),
        equals('Hari ini'),
      );
      expect(
        TransactionTimeFormatter.formatDateGroupHeader(
          timestampMs: yesterdayTs,
          nowTimestampMs: fixedNow,
          isEn: false,
        ),
        equals('Kemarin'),
      );
      expect(
        TransactionTimeFormatter.formatDateGroupHeader(
          timestampMs: olderSameMonthTs,
          nowTimestampMs: fixedNow,
          isEn: false,
        ),
        equals('10 Nov 2026'),
      );
      expect(
        TransactionTimeFormatter.formatDateGroupHeader(
          timestampMs: fixedNow,
          nowTimestampMs: fixedNow,
          isEn: true,
        ),
        equals('Today'),
      );
      expect(
        TransactionTimeFormatter.formatDateGroupHeader(
          timestampMs: yesterdayTs,
          nowTimestampMs: fixedNow,
          isEn: true,
        ),
        equals('Yesterday'),
      );
    });
  });

  group('TransactionHistoryScreen & Atomic Edit/Delete Widget Tests', () {
    testWidgets(
      'Navigate via See All, display grouped dates & transfer flow (A -> B), search, filter Type/Period/Account/Category, and summary excludes TRANSFER',
      (tester) async {
        final db = AppDatabase.forTesting(NativeDatabase.memory());
        const engine = RecalculationEngine();
        final repo = FinanceRepository(db: db, engine: engine);
        await repo.initialize(
          currentTimestamp: DateTime(2026, 11, 15).millisecondsSinceEpoch,
        );

        // 1. Gaji kemarin (dalam siklus)
        await repo.recordTransaction(
          TransactionModel(
            id: 'tx_gaji',
            type: 'INCOME',
            amount: 2000000,
            accountId: 'account_bank_jago',
            categoryId: 'cat_gaji',
            merchantOrNote: 'Gaji November',
            isPrimaryIncome: false,
            timestamp: yesterdayTs,
          ),
        );
        // 2. Pengeluaran hari ini
        await repo.recordTransaction(
          TransactionModel(
            id: 'tx_kopi',
            type: 'EXPENSE',
            amount: 35000,
            accountId: 'account_bank_jago',
            categoryId: 'cat_makan',
            merchantOrNote: 'Kopi Susu',
            timestamp: fixedNow - 10000,
          ),
        );
        // 3. Transfer hari ini: Bank Jago -> GoPay
        await repo.recordTransaction(
          TransactionModel(
            id: 'tx_topup',
            type: 'TRANSFER',
            amount: 250000,
            accountId: 'account_bank_jago',
            categoryId: 'cat_cicilan',
            merchantOrNote: 'Topup GoPay',
            timestamp: fixedNow,
          ),
          destinationAccountId: 'account_gopay',
        );
        // 4. Pengeluaran bulan lalu (di luar Bulan Ini & Siklus Ini)
        await repo.recordTransaction(
          TransactionModel(
            id: 'tx_okt',
            type: 'EXPENSE',
            amount: 80000,
            accountId: 'account_dana',
            categoryId: 'cat_transport',
            merchantOrNote: 'Kereta Oktober',
            timestamp: prevMonthTs,
          ),
        );

        await tester.pumpWidget(
          await buildApp(db: db, repo: repo, nowMs: fixedNow),
        );
        await tester.pumpAndSettle();

        // Tap "Lihat Semua" pada HomeScreen
        final seeAllBtn = find.byKey(const Key('btn_see_all_transactions'));
        await tester.ensureVisible(seeAllBtn);
        await tester.tap(seeAllBtn);
        await tester.pumpAndSettle();

        expect(find.byType(TransactionHistoryScreen), findsOneWidget);
        expect(find.text('Hari ini'), findsOneWidget);
        expect(find.text('Kemarin'), findsOneWidget);
        expect(find.text('Bank Jago → GoPay'), findsOneWidget);

        // Ringkasan: Masuk = +Rp 2.000.000, Keluar = -Rp 115.000 (TRANSFER 250k dikecualikan!)
        expect(
          find.descendant(
            of: find.byKey(const Key('history_summary_card')),
            matching: find.text('+Rp 2.000.000'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byKey(const Key('history_summary_card')),
            matching: find.text('-Rp 115.000'),
          ),
          findsOneWidget,
        );

        // Scroll ke bawah untuk memastikan grup tanggal lengkap (20 Okt 2026) ter-render
        final historyScrollable = find.descendant(
          of: find.byKey(const Key('transaction_history_list')),
          matching: find.byType(Scrollable),
        );
        await tester.scrollUntilVisible(
          find.text('20 Okt 2026'),
          200,
          scrollable: historyScrollable,
          maxScrolls: 10,
        );
        expect(find.text('20 Okt 2026'), findsOneWidget);

        // Pencarian real-time berdasarkan nama akun tujuan ("GoPay")
        await tester.enterText(
          find.byKey(const Key('input_search_transactions')),
          'GoPay',
        );
        await tester.pumpAndSettle();
        expect(find.text('Topup GoPay'), findsOneWidget);
        expect(find.text('Kopi Susu'), findsNothing);

        // Clear search
        await tester.tap(find.byKey(const Key('btn_clear_search')));
        await tester.pumpAndSettle();
        expect(find.text('Kopi Susu'), findsOneWidget);

        // Filter Tipe: Transfer
        await tester.tap(find.byKey(const Key('filter_type_TRANSFER')));
        await tester.pumpAndSettle();
        expect(find.text('Topup GoPay'), findsOneWidget);
        expect(find.text('Kopi Susu'), findsNothing);
        expect(find.text('Gaji November'), findsNothing);

        // Kembalikan tipe ke Semua & filter Bulan Ini -> tx_okt harus tersembunyi
        await tester.tap(find.byKey(const Key('filter_type_all')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('filter_period_thisMonth')));
        await tester.pumpAndSettle();
        expect(find.text('Kopi Susu'), findsOneWidget);
        expect(find.text('Kereta Oktober'), findsNothing);

        // Filter Akun: DANA (reset period ke Semua dulu)
        await tester.tap(find.byKey(const Key('filter_period_all')));
        await tester.pumpAndSettle();
        final accountChip = find.byKey(const Key('filter_account_chip'));
        await tester.ensureVisible(accountChip);
        await tester.tap(accountChip);
        await tester.pumpAndSettle();
        final danaOption =
            find.byKey(const Key('account_filter_option_account_dana'));
        await tester.scrollUntilVisible(
          danaOption,
          150,
          scrollable: find.descendant(
            of: find.byKey(const Key('account_filter_list')),
            matching: find.byType(Scrollable),
          ),
          maxScrolls: 10,
        );
        await tester.tap(danaOption);
        await tester.pumpAndSettle();
        expect(find.text('Kereta Oktober'), findsOneWidget);
        expect(find.text('Kopi Susu'), findsNothing);

        // Filter Kategori: Transportasi (cocok dengan tx_okt)
        final categoryChip = find.byKey(const Key('filter_category_chip'));
        await tester.ensureVisible(categoryChip);
        await tester.tap(categoryChip);
        await tester.pumpAndSettle();
        final transportOption =
            find.byKey(const Key('category_filter_option_cat_transport'));
        await tester.scrollUntilVisible(
          transportOption,
          150,
          scrollable: find.descendant(
            of: find.byKey(const Key('category_filter_list')),
            matching: find.byType(Scrollable),
          ),
          maxScrolls: 10,
        );
        await tester.tap(transportOption);
        await tester.pumpAndSettle();
        expect(find.text('Kereta Oktober'), findsOneWidget);

        // Reset semua filter
        await tester.tap(find.byKey(const Key('btn_reset_history_filters')));
        await tester.pumpAndSettle();
        expect(find.text('Kopi Susu'), findsOneWidget);
        await tester.scrollUntilVisible(
          find.text('Kereta Oktober'),
          200,
          scrollable: historyScrollable,
          maxScrolls: 10,
        );
        expect(find.text('Kereta Oktober'), findsOneWidget);
        await db.close();
      },
    );

    testWidgets(
      'Edit transaction updates HeroSafeToSpendCard reactively while preserving original timestamp & isPrimaryIncome (Guardrail 4), and Delete with confirmation reverts balances',
      (tester) async {
        final db = AppDatabase.forTesting(NativeDatabase.memory());
        const engine = RecalculationEngine();
        final repo = FinanceRepository(db: db, engine: engine);
        await repo.initialize(currentTimestamp: olderSameMonthTs);

        // Saldo awal 500.000 (non-primary)
        await repo.recordTransaction(
          TransactionModel(
            id: 'tx_modal',
            type: 'INCOME',
            amount: 500000,
            accountId: 'account_bank_jago',
            categoryId: 'cat_gaji',
            merchantOrNote: 'Modal Awal',
            isPrimaryIncome: false,
            timestamp: olderSameMonthTs,
          ),
        );
        // Pengeluaran kemarin Rp 50.000 -> Safe-to-Spend = Rp 450.000
        await repo.recordTransaction(
          TransactionModel(
            id: 'tx_bakso',
            type: 'EXPENSE',
            amount: 50000,
            accountId: 'account_bank_jago',
            categoryId: 'cat_makan',
            merchantOrNote: 'Bakso Malang',
            timestamp: yesterdayTs,
          ),
        );

        await tester.pumpWidget(
          await buildApp(db: db, repo: repo, nowMs: fixedNow),
        );
        await tester.pumpAndSettle();
        expect(find.text('Rp 450.000'), findsOneWidget);

        // Tap item "Bakso Malang" langsung dari HomeScreen -> Detail -> Edit
        await tester.ensureVisible(find.byKey(const Key('tx_tile_tx_bakso')));
        await tester.tap(find.byKey(const Key('tx_tile_tx_bakso')));
        await tester.pumpAndSettle();

        expect(find.text('Detail Transaksi'), findsOneWidget);
        await tester.tap(find.byKey(const Key('btn_edit_transaction')));
        await tester.pumpAndSettle();

        expect(find.text('Edit Transaksi'), findsOneWidget);
        // Ubah nominal dari 50.000 -> 100.000 tanpa menyentuh waktu
        await tester.enterText(
          find.byKey(const Key('quick_add_amount_field')),
          '100000',
        );
        await tester.pumpAndSettle();
        await tester.ensureVisible(
          find.byKey(const Key('btn_submit_transaction')),
        );
        await tester.tap(find.byKey(const Key('btn_submit_transaction')));
        await tester.pumpAndSettle();

        // Hero Card di HomeScreen harus langsung ter-update ke Rp 400.000!
        expect(find.text('Rp 400.000'), findsOneWidget);

        // Guardrail 4: Timestamp asli kemarin HARUS tetap lestari (tidak jadi fixedNow)
        final updatedTx = (await repo.getTransactions())
            .firstWhere((t) => t.id == 'tx_bakso');
        expect(updatedTx.amount, equals(100000));
        expect(updatedTx.timestamp, equals(yesterdayTs));

        // Guardrail 4: Edit INCOME non-utama -> switch isPrimaryIncome harus false (bukan default true)
        await tester.ensureVisible(find.byKey(const Key('tx_tile_tx_modal')));
        await tester.tap(find.byKey(const Key('tx_tile_tx_modal')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('btn_edit_transaction')));
        await tester.pumpAndSettle();
        final primarySwitch = tester.widget<SwitchListTile>(
          find.byKey(const Key('switch_primary_income')),
        );
        expect(primarySwitch.value, isFalse);
        await tester.tap(find.byIcon(Icons.close_rounded));
        await tester.pumpAndSettle();

        // Hapus transaksi "Bakso Malang" dengan dialog konfirmasi -> Hero Card balik ke Rp 500.000
        await tester.ensureVisible(find.byKey(const Key('tx_tile_tx_bakso')));
        await tester.tap(find.byKey(const Key('tx_tile_tx_bakso')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('btn_delete_transaction')));
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('dialog_confirm_delete_transaction')),
          findsOneWidget,
        );
        await tester.tap(
          find.byKey(const Key('btn_confirm_delete_transaction')),
        );
        await tester.pumpAndSettle();

        expect(find.text('Bakso Malang'), findsNothing);
        expect(find.text('Rp 500.000'), findsOneWidget);
        await db.close();
      },
    );

    testWidgets(
      'Guardrail 1 & 3: Legacy TRANSFER edit locks null destination without double-credit & Split Bill receivable tx shows participant notice',
      (tester) async {
        final db = AppDatabase.forTesting(NativeDatabase.memory());
        const engine = RecalculationEngine();
        final repo = FinanceRepository(db: db, engine: engine);
        await repo.initialize(currentTimestamp: olderSameMonthTs);

        // Seed saldo Rp 500.000
        await repo.recordTransaction(
          TransactionModel(
            id: 'tx_seed',
            type: 'INCOME',
            amount: 500000,
            accountId: 'account_bank_jago',
            categoryId: 'cat_gaji',
            isPrimaryIncome: false,
            timestamp: olderSameMonthTs,
          ),
        );

        // 1. Insert legacy TRANSFER (destinationAccountId == null)
        await db.into(db.transactions).insert(
              TransactionsCompanion.insert(
                id: 'tx_legacy_trf',
                type: 'TRANSFER',
                amount: 100000,
                accountId: 'account_bank_jago',
                destinationAccountId: const Value(null),
                categoryId: 'cat_cicilan',
                merchantOrNote: const Value('Transfer Lawas'),
                timestamp: fixedNow - 5000,
              ),
            );
        await (db.update(db.accounts)
              ..where((a) => a.id.equals('account_bank_jago')))
            .write(const AccountsCompanion(balance: Value(400000)));

        // 2. Buat Split Bill dengan receivable_participants
        await repo.saveSplitBillReceivable(
          title: 'Makan Bareng',
          participants: [
            ReceivableParticipantModel(
              id: 'rp_me',
              pocketId: '',
              name: 'Saya',
              shareAmount: 30000,
              paidAmount: 30000,
              isMe: true,
              createdAt: fixedNow,
            ),
            ReceivableParticipantModel(
              id: 'rp_andi',
              pocketId: '',
              name: 'Andi',
              shareAmount: 30000,
              paidAmount: 0,
              isMe: false,
              createdAt: fixedNow,
            ),
          ],
          recordExpenseNow: true,
          paymentAccountId: 'account_bank_jago',
          totalBillAmount: 60000,
          timestamp: fixedNow,
        );

        await tester.pumpWidget(
          await buildApp(
            db: db,
            repo: repo,
            nowMs: fixedNow,
            home: const TransactionHistoryScreen(),
          ),
        );
        await tester.pumpAndSettle();

        // Uji Guardrail 1 pada Legacy TRANSFER
        await tester.tap(find.byKey(const Key('tx_tile_tx_legacy_trf')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('detail_notice_legacy_transfer')),
          findsOneWidget,
        );
        await tester.tap(find.byKey(const Key('btn_edit_transaction')));
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('legacy_transfer_locked_dest')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('banner_edit_legacy_transfer_notice')),
          findsOneWidget,
        );

        // Edit nominal transfer lawas jadi 120.000 -> simpan -> GoPay tetap 0 (anti-double-credit!)
        await tester.enterText(
          find.byKey(const Key('quick_add_amount_field')),
          '120000',
        );
        await tester.pumpAndSettle();
        await tester.ensureVisible(
          find.byKey(const Key('btn_submit_transaction')),
        );
        await tester.tap(find.byKey(const Key('btn_submit_transaction')));
        await tester.pumpAndSettle();

        final afterLegacyEdit = (await repo.getTransactions())
            .firstWhere((t) => t.id == 'tx_legacy_trf');
        expect(afterLegacyEdit.destinationAccountId, isNull);
        expect(afterLegacyEdit.amount, equals(120000));
        expect(
          (await repo.getAccounts())
              .firstWhere((a) => a.id == 'account_gopay')
              .balance,
          equals(0),
        );

        // Uji Guardrail 3 pada transaksi Split Bill
        final splitTx = (await repo.getTransactions())
            .firstWhere((t) => t.merchantOrNote == 'Makan Bareng');
        await tester.tap(find.byKey(Key('tx_tile_${splitTx.id}')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('detail_notice_split_bill')),
          findsOneWidget,
        );
        // Cek juga muncul di dialog konfirmasi hapus
        await tester.tap(find.byKey(const Key('btn_delete_transaction')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('dialog_notice_split_bill')),
          findsOneWidget,
        );
        await db.close();
      },
    );

    testWidgets(
      'Regression 360x800: 0 overflow & 0 AppBar ellipsis in ID/EN & Light/Dark for HomeScreen, TransactionHistoryScreen, DetailSheet, and EditSheet',
      (tester) async {
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        for (final locale in const [Locale('id'), Locale('en')]) {
          for (final themeMode in const [ThemeMode.light, ThemeMode.dark]) {
            final db = AppDatabase.forTesting(NativeDatabase.memory());
            const engine = RecalculationEngine();
            final repo = FinanceRepository(db: db, engine: engine);
            await repo.initialize(currentTimestamp: olderSameMonthTs);

            await repo.recordTransaction(
              TransactionModel(
                id: 'tx_primary',
                type: 'INCOME',
                amount: 12345678,
                accountId: 'account_bank_jago',
                categoryId: 'cat_gaji',
                merchantOrNote: 'Gaji Bulanan Utama Sangat Panjang Sekali',
                isPrimaryIncome: true,
                timestamp: yesterdayTs,
              ),
            );
            await repo.recordTransaction(
              TransactionModel(
                id: 'tx_trf',
                type: 'TRANSFER',
                amount: 500000,
                accountId: 'account_bank_jago',
                categoryId: 'cat_cicilan',
                merchantOrNote: 'Pelunasan Shopee PayLater',
                timestamp: fixedNow,
              ),
              destinationAccountId: 'account_shopee_paylater',
            );

            await tester.pumpWidget(
              await buildApp(
                db: db,
                repo: repo,
                nowMs: fixedNow,
                themeMode: themeMode,
                locale: locale,
              ),
            );
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);

            // Navigasi ke TransactionHistoryScreen
            final seeAll = find.byKey(const Key('btn_see_all_transactions'));
            await tester.ensureVisible(seeAll);
            await tester.tap(seeAll);
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);

            // Pastikan AppBar title 0 elipsis pada 360x800
            final expectedTitle =
                locale.languageCode == 'en' ? 'History' : 'Riwayat';
            final titleFinder = find.descendant(
              of: find.byType(AppBar),
              matching: find.text(expectedTitle),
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

            // Buka TransactionDetailSheet -> EditSheet -> pastikan 0 overflow
            await tester.tap(find.byKey(const Key('tx_tile_tx_trf')));
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);

            await tester.tap(find.byKey(const Key('btn_edit_transaction')));
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);

            await db.close();
          }
        }
      },
    );
  });
}
