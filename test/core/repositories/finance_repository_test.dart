import 'package:cerah/core/database/app_database.dart';
import 'package:cerah/core/engine/recalculation_engine.dart';
import 'package:cerah/core/models/category_model.dart';
import 'package:cerah/core/models/pocket_model.dart';
import 'package:cerah/core/models/receivable_participant_model.dart';
import 'package:cerah/core/models/transaction_model.dart';
import 'package:cerah/core/repositories/finance_repository.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase db;
  late RecalculationEngine engine;
  late FinanceRepository repository;

  const sampleKirimKakakPocket = PocketModel(
    id: 'pocket_kirim_kakak',
    name: 'Kirim Kakak',
    icon: 'family_restroom',
    behaviorType: 'FIXED_COMMITMENT',
    targetAmount: 200000,
    allocatedAmount: 0,
    allocationRule: 'AUTO_BY_CYCLE',
    customSplitValue: 0,
    isActive: true,
  );

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    engine = const RecalculationEngine();
    repository = FinanceRepository(db: db, engine: engine);
  });

  tearDown(() async {
    await db.close();
  });

  group('FinanceRepository Seeding & Initialization', () {
    test('initialize seeds 10 accounts, 16 categories, cycle settings, and 0 pockets', () async {
      await repository.initialize(currentTimestamp: 1700000000000);

      final cycleSettings = await repository.getCycleSettings();
      expect(cycleSettings.cycleDurationDays, equals(14));
      expect(cycleSettings.triggerMode, equals('EVENT_DRIVEN'));
      expect(cycleSettings.activeCycleStart, equals(1700000000000));
      expect(cycleSettings.activeCycleEnd, equals(1700000000000 + (14 * 86400000)));

      final accounts = await repository.getAccounts();
      expect(accounts.length, equals(10));
      expect(accounts.any((a) => a.id == 'account_bank_jago' && a.name == 'Bank Jago' && a.type == 'LIQUID' && a.isDefaultPayment), isTrue);
      expect(accounts.any((a) => a.id == 'account_gopay' && a.name == 'GoPay' && a.type == 'LIQUID'), isTrue);
      expect(accounts.any((a) => a.id == 'account_tunai' && a.name == 'Tunai' && a.type == 'LIQUID'), isTrue);
      expect(accounts.any((a) => a.id == 'account_shopee_paylater' && a.name == 'Shopee PayLater' && a.type == 'LIABILITY'), isTrue);
      expect(accounts.any((a) => a.id == 'account_shopeepay' && a.name == 'ShopeePay' && a.type == 'LIQUID'), isTrue);
      expect(accounts.any((a) => a.id == 'account_dana' && a.name == 'DANA' && a.type == 'LIQUID'), isTrue);
      expect(accounts.any((a) => a.id == 'account_brimo' && a.name == 'BRImo BRI' && a.type == 'LIQUID'), isTrue);
      expect(accounts.any((a) => a.id == 'account_grab' && a.name == 'Grab' && a.type == 'LIQUID'), isTrue);
      expect(accounts.any((a) => a.id == 'account_bsi' && a.name == 'BYOND by BSI' && a.type == 'LIQUID'), isTrue);
      expect(accounts.any((a) => a.id == 'account_flip' && a.name == 'Flip' && a.type == 'LIQUID'), isTrue);

      final pockets = await repository.getPockets();
      expect(pockets, isEmpty);

      final categories = await repository.getCategories();
      expect(categories.length, equals(16));
      expect(categories.any((c) => c.name == 'Gaji / Kiriman' && c.type == 'INCOME'), isTrue);
      expect(categories.any((c) => c.name == 'Makan & Jajan' && c.type == 'EXPENSE'), isTrue);
      expect(categories.any((c) => c.id == 'cat_olahraga' && c.icon == 'sports_tennis' && c.type == 'EXPENSE'), isTrue);
      expect(categories.any((c) => c.id == 'cat_bonus' && c.icon == 'card_giftcard' && c.type == 'INCOME'), isTrue);
    });

    test('initialize is idempotent and backfills 6 new accounts & 10 new categories via INSERT OR IGNORE for existing users without overwriting balances', () async {
      // Simulasi user lama yang sudah punya cycleSettings, 4 akun awal (dengan saldo eksisting), dan 1 kategori awal
      await db.into(db.cycleSettings).insert(
            CycleSettingsCompanion.insert(
              id: const Value(1),
              cycleDurationDays: const Value(14),
              triggerMode: const Value('EVENT_DRIVEN'),
              activeCycleStart: 1700000000000,
              activeCycleEnd: 1700000000000 + (14 * 86400000),
            ),
          );
      await db.batch((batch) {
        batch.insertAll(db.accounts, [
          const AccountsCompanion(
            id: Value('account_bank_jago'),
            name: Value('Bank Jago'),
            type: Value('LIQUID'),
            balance: Value(750000),
            isDefaultPayment: Value(true),
          ),
          const AccountsCompanion(
            id: Value('account_gopay'),
            name: Value('GoPay'),
            type: Value('LIQUID'),
            balance: Value(125000),
            isDefaultPayment: Value(false),
          ),
          const AccountsCompanion(
            id: Value('account_tunai'),
            name: Value('Tunai'),
            type: Value('LIQUID'),
            balance: Value(50000),
            isDefaultPayment: Value(false),
          ),
          const AccountsCompanion(
            id: Value('account_shopee_paylater'),
            name: Value('Shopee PayLater'),
            type: Value('LIABILITY'),
            balance: Value(200000),
            isDefaultPayment: Value(false),
          ),
        ]);
      });
      await db.into(db.categories).insert(
            CategoriesCompanion.insert(
              id: 'cat_makan',
              name: 'Makan & Jajan',
              type: 'EXPENSE',
              icon: 'restaurant',
            ),
          );

      final seededFresh = await repository.initialize();
      expect(seededFresh, isFalse, reason: 'Existing DB returns false for fresh seed');

      final accounts = await repository.getAccounts();
      expect(accounts.length, equals(10), reason: 'All 10 default accounts are ensured via INSERT OR IGNORE');
      expect(accounts.firstWhere((a) => a.id == 'account_bank_jago').balance, equals(750000), reason: 'Existing balance must remain untouched');
      expect(accounts.firstWhere((a) => a.id == 'account_shopee_paylater').balance, equals(200000), reason: 'Existing liability balance must remain untouched');
      expect(accounts.any((a) => a.id == 'account_shopeepay' && a.balance == 0), isTrue);
      expect(accounts.any((a) => a.id == 'account_dana' && a.balance == 0), isTrue);
      expect(accounts.any((a) => a.id == 'account_brimo' && a.balance == 0), isTrue);
      expect(accounts.any((a) => a.id == 'account_grab' && a.balance == 0), isTrue);
      expect(accounts.any((a) => a.id == 'account_bsi' && a.balance == 0), isTrue);
      expect(accounts.any((a) => a.id == 'account_flip' && a.balance == 0), isTrue);

      final categories = await repository.getCategories();
      expect(categories.length, equals(16), reason: 'All 16 default categories are ensured via INSERT OR IGNORE');

      // Panggil sekali lagi -> tetap 10 akun & 16 kategori tanpa duplikasi
      await repository.initialize();
      expect((await repository.getAccounts()).length, equals(10));
      expect((await repository.getCategories()).length, equals(16));
    });
  });

  group('FinanceRepository Transactions', () {
    setUp(() async {
      await repository.initialize(currentTimestamp: 1700000000000);
    });

    test('primary income resets cycle and cuts 50% for Kirim Kakak pocket', () async {
      await repository.createPocket(sampleKirimKakakPocket);

      final txTime = 1700000500000;
      final incomeTx = TransactionModel(
        id: 'tx_income_1',
        type: 'INCOME',
        amount: 2500000,
        accountId: 'account_bank_jago',
        categoryId: 'cat_gaji',
        isPrimaryIncome: true,
        timestamp: txTime,
      );

      await repository.recordTransaction(incomeTx);

      final accounts = await repository.getAccounts();
      final jago = accounts.firstWhere((a) => a.id == 'account_bank_jago');
      expect(jago.balance, equals(2500000));

      final pockets = await repository.getPockets();
      final kakak = pockets.firstWhere((p) => p.id == 'pocket_kirim_kakak');
      expect(kakak.allocatedAmount, equals(100000)); // 50% dari 200.000 (siklus 14 hari)

      final cycle = await repository.getCycleSettings();
      expect(cycle.activeCycleStart, equals(txTime));
      expect(cycle.activeCycleEnd, equals(txTime + (14 * 86400000)));

      final txList = await repository.getTransactions();
      expect(txList.length, equals(1));
      expect(txList.first.id, equals('tx_income_1'));
    });

    test('daily expense from liquid account reduces balance without touching pockets', () async {
      await repository.createPocket(sampleKirimKakakPocket);

      await repository.recordTransaction(
        TransactionModel(
          id: 'tx_income_1',
          type: 'INCOME',
          amount: 2500000,
          accountId: 'account_bank_jago',
          categoryId: 'cat_gaji',
          isPrimaryIncome: true,
          timestamp: 1700000500000,
        ),
      );

      await repository.recordTransaction(
        TransactionModel(
          id: 'tx_expense_1',
          type: 'EXPENSE',
          amount: 35000,
          accountId: 'account_bank_jago',
          categoryId: 'cat_makan',
          pocketId: null,
          timestamp: 1700000600000,
        ),
      );

      final accounts = await repository.getAccounts();
      final jago = accounts.firstWhere((a) => a.id == 'account_bank_jago');
      expect(jago.balance, equals(2500000 - 35000));

      final pockets = await repository.getPockets();
      final kakak = pockets.firstWhere((p) => p.id == 'pocket_kirim_kakak');
      expect(kakak.allocatedAmount, equals(100000));
    });

    test('expense with pocketId reduces pocket allocated amount', () async {
      await repository.createPocket(sampleKirimKakakPocket);

      await repository.recordTransaction(
        TransactionModel(
          id: 'tx_inc',
          type: 'INCOME',
          amount: 2500000,
          accountId: 'account_bank_jago',
          categoryId: 'cat_gaji',
          isPrimaryIncome: true,
          timestamp: 1700000500000,
        ),
      );

      await repository.recordTransaction(
        TransactionModel(
          id: 'tx_kirim_kakak',
          type: 'EXPENSE',
          amount: 50000,
          accountId: 'account_bank_jago',
          categoryId: 'cat_keluarga',
          pocketId: 'pocket_kirim_kakak',
          timestamp: 1700000700000,
        ),
      );

      final accounts = await repository.getAccounts();
      final jago = accounts.firstWhere((a) => a.id == 'account_bank_jago');
      expect(jago.balance, equals(2450000));

      final pockets = await repository.getPockets();
      final kakak = pockets.firstWhere((p) => p.id == 'pocket_kirim_kakak');
      expect(kakak.allocatedAmount, equals(50000));
    });

    test('liability expense auto-creates Cadangan PayLater pocket when empty and locks cash (EC-07)', () async {
      // Pastikan awal benar-benar 0 pocket
      expect(await repository.getPockets(), isEmpty);

      await repository.recordTransaction(
        TransactionModel(
          id: 'tx_paylater_1',
          type: 'EXPENSE',
          amount: 150000,
          accountId: 'account_shopee_paylater',
          categoryId: 'cat_belanja',
          timestamp: 1700000800000,
        ),
      );

      final accounts = await repository.getAccounts();
      final paylater = accounts.firstWhere((a) => a.id == 'account_shopee_paylater');
      expect(paylater.balance, equals(150000));

      final pockets = await repository.getPockets();
      expect(pockets.length, equals(1));
      final cadangan = pockets.firstWhere((p) => p.behaviorType == 'INSTALLMENT_RESERVE');
      expect(cadangan.id, equals('pocket_cadangan_paylater'));
      expect(cadangan.name, equals('Cadangan PayLater'));
      expect(cadangan.isActive, isTrue);
      expect(cadangan.allocatedAmount, equals(150000));
    });

    test('paying PayLater bill via TRANSFER decreases liquid, liability, and auto-created pocket reserve', () async {
      await repository.recordTransaction(
        TransactionModel(
          id: 'tx_inc',
          type: 'INCOME',
          amount: 2500000,
          accountId: 'account_bank_jago',
          categoryId: 'cat_gaji',
          isPrimaryIncome: true,
          timestamp: 1700000100000,
        ),
      );
      await repository.recordTransaction(
        TransactionModel(
          id: 'tx_pl_spend',
          type: 'EXPENSE',
          amount: 150000,
          accountId: 'account_shopee_paylater',
          categoryId: 'cat_belanja',
          timestamp: 1700000200000,
        ),
      );

      await repository.recordTransaction(
        TransactionModel(
          id: 'tx_pl_pay',
          type: 'TRANSFER',
          amount: 150000,
          accountId: 'account_bank_jago',
          pocketId: 'pocket_cadangan_paylater',
          categoryId: 'cat_cicilan',
          timestamp: 1700000300000,
        ),
        destinationAccountId: 'account_shopee_paylater',
      );

      final accounts = await repository.getAccounts();
      final jago = accounts.firstWhere((a) => a.id == 'account_bank_jago');
      final paylater = accounts.firstWhere((a) => a.id == 'account_shopee_paylater');
      expect(jago.balance, equals(2500000 - 150000));
      expect(paylater.balance, equals(0));

      final pockets = await repository.getPockets();
      final cadangan = pockets.firstWhere((p) => p.id == 'pocket_cadangan_paylater');
      expect(cadangan.allocatedAmount, equals(0));
    });
  });

  group('FinanceRepository Pocket & Cycle Management', () {
    setUp(() async {
      await repository.initialize(currentTimestamp: 1700000000000);
    });

    test('can create, update, and deactivate custom dynamic pocket mid-cycle', () async {
      final customPocket = PocketModel(
        id: 'pocket_darurat',
        name: 'Dana Darurat',
        icon: 'savings',
        behaviorType: 'SINKING_FUND',
        targetAmount: 500000,
        allocatedAmount: 100000,
        allocationRule: 'AUTO_BY_CYCLE',
        isActive: true,
      );

      await repository.createPocket(customPocket);

      var pockets = await repository.getPockets();
      expect(pockets.any((p) => p.id == 'pocket_darurat'), isTrue);

      await repository.updatePocket(customPocket.copyWith(name: 'Dana Darurat Update', targetAmount: 600000));
      pockets = await repository.getPockets();
      final updated = pockets.firstWhere((p) => p.id == 'pocket_darurat');
      expect(updated.name, equals('Dana Darurat Update'));
      expect(updated.targetAmount, equals(600000));

      await repository.setPocketActive('pocket_darurat', false);
      pockets = await repository.getPockets();
      final deactivated = pockets.firstWhere((p) => p.id == 'pocket_darurat');
      expect(deactivated.isActive, isFalse);
    });

    test('can change cycle duration to 23 days mid-cycle', () async {
      await repository.updateCycleDuration(23);

      final cycle = await repository.getCycleSettings();
      expect(cycle.cycleDurationDays, equals(23));
      expect(cycle.activeCycleEnd, equals(cycle.activeCycleStart + (23 * 86400000)));
    });
  });

  group('FinanceRepository — Debt Payable & Friend Receivable (Tiket 3.5)', () {
    setUp(() async {
      await repository.initialize(currentTimestamp: 1700000000000);
    });

    test('Nalangin teman (EXPENSE) & teman bayar hutang (INCOME) pada pocket DEBT_RECEIVABLE tidak me-reset siklus', () async {
      await repository.createPocket(sampleKirimKakakPocket);
      const receivablePocket = PocketModel(
        id: 'pocket_talangan_andi',
        name: 'Talangan Andi',
        icon: 'wallet',
        behaviorType: PocketModel.behaviorDebtReceivable,
        targetAmount: 0,
        allocatedAmount: 0,
        isActive: true,
      );
      await repository.createPocket(receivablePocket);

      // Saldo awal via pemasukan utama
      const tStart = 1700000100000;
      await repository.recordTransaction(
        const TransactionModel(
          id: 'tx_gaji_awal',
          type: 'INCOME',
          amount: 1000000,
          accountId: 'account_bank_jago',
          categoryId: 'cat_gaji',
          isPrimaryIncome: true,
          timestamp: tStart,
        ),
      );

      // 1. Nalangin Andi Rp 150.000
      await repository.recordTransaction(
        const TransactionModel(
          id: 'tx_nalangin_andi',
          type: 'EXPENSE',
          amount: 150000,
          accountId: 'account_bank_jago',
          pocketId: 'pocket_talangan_andi',
          categoryId: 'cat_makan',
          merchantOrNote: 'Nalangin makan Andi',
          timestamp: tStart + 10000,
        ),
      );

      var accounts = await repository.getAccounts();
      var pockets = await repository.getPockets();
      expect(accounts.firstWhere((a) => a.id == 'account_bank_jago').balance, equals(850000));
      expect(pockets.firstWhere((p) => p.id == 'pocket_talangan_andi').allocatedAmount, equals(150000));
      expect(engine.calculateMainSafeToSpend(accounts: accounts, pockets: pockets), equals(750000)); // 850k - 100k kakak
      expect(engine.calculateTotalReceivables(pockets), equals(150000));
      expect(engine.calculateEffectiveMainWithReceivables(accounts: accounts, pockets: pockets), equals(900000));

      // 2. Andi membayar Rp 100.000 (walau isPrimaryIncome dikirim true, repository wajib memaksa false)
      await repository.recordTransaction(
        const TransactionModel(
          id: 'tx_andi_bayar_1',
          type: 'INCOME',
          amount: 100000,
          accountId: 'account_bank_jago',
          pocketId: 'pocket_talangan_andi',
          categoryId: 'cat_gaji',
          merchantOrNote: 'Cicil talangan Andi',
          isPrimaryIncome: true,
          timestamp: tStart + (3 * 86400000),
        ),
      );

      accounts = await repository.getAccounts();
      pockets = await repository.getPockets();
      final cycle = await repository.getCycleSettings();
      final savedTx = (await repository.getTransactions()).firstWhere((t) => t.id == 'tx_andi_bayar_1');

      expect(savedTx.isPrimaryIncome, isFalse, reason: 'Baris transaksi di DB wajib tersimpan isPrimaryIncome = false');
      expect(cycle.activeCycleStart, equals(tStart), reason: 'Siklus aktif tidak boleh bergeser');
      expect(pockets.firstWhere((p) => p.id == 'pocket_kirim_kakak').allocatedAmount, equals(100000), reason: 'Kirim Kakak tidak boleh terpotong lagi');
      expect(accounts.firstWhere((a) => a.id == 'account_bank_jago').balance, equals(950000));
      expect(pockets.firstWhere((p) => p.id == 'pocket_talangan_andi').allocatedAmount, equals(50000));
      expect(engine.calculateMainSafeToSpend(accounts: accounts, pockets: pockets), equals(850000));
      expect(engine.calculateEffectiveMainWithReceivables(accounts: accounts, pockets: pockets), equals(900000));
    });

    test('Membayar Hutangku (EXPENSE pada pocket DEBT_PAYABLE) mengurangi allocated_amount dan target_amount di DB', () async {
      const debtPocket = PocketModel(
        id: 'pocket_hutang_budi',
        name: 'Hutang Budi',
        icon: 'wallet',
        behaviorType: PocketModel.behaviorDebtPayable,
        targetAmount: 300000,
        allocatedAmount: 300000,
        allocationRule: 'AUTO_BY_CYCLE',
        isActive: true,
      );
      await repository.createPocket(debtPocket);

      await repository.recordTransaction(
        const TransactionModel(
          id: 'tx_saldo_awal',
          type: 'INCOME',
          amount: 1000000,
          accountId: 'account_bank_jago',
          categoryId: 'cat_gaji',
          isPrimaryIncome: false,
          timestamp: 1700000100000,
        ),
      );

      // Bayar sebagian Rp 120.000
      await repository.recordTransaction(
        const TransactionModel(
          id: 'tx_bayar_budi_1',
          type: 'EXPENSE',
          amount: 120000,
          accountId: 'account_bank_jago',
          pocketId: 'pocket_hutang_budi',
          categoryId: 'cat_cicilan',
          timestamp: 1700000200000,
        ),
      );

      var pockets = await repository.getPockets();
      var budi = pockets.firstWhere((p) => p.id == 'pocket_hutang_budi');
      expect(budi.allocatedAmount, equals(180000));
      expect(budi.targetAmount, equals(180000));

      // Pemasukan utama berikutnya tidak memotong lagi karena allocatedAmount == targetAmount (180.000)
      await repository.recordTransaction(
        const TransactionModel(
          id: 'tx_gaji_berikutnya',
          type: 'INCOME',
          amount: 1000000,
          accountId: 'account_bank_jago',
          categoryId: 'cat_gaji',
          isPrimaryIncome: true,
          timestamp: 1700000300000,
        ),
      );

      pockets = await repository.getPockets();
      budi = pockets.firstWhere((p) => p.id == 'pocket_hutang_budi');
      expect(budi.allocatedAmount, equals(180000));
      expect(budi.targetAmount, equals(180000));
    });

    test('saveSplitBillReceivable atomik (myShare vs totalReceivable), pelunasan per teman tanpa reset siklus, & deletePocket aman FK', () async {
      // Saldo awal Rp 500.000 melalui pemasukan utama
      const tStart = 1700000100000;
      await repository.recordTransaction(
        const TransactionModel(
          id: 'tx_gaji_split',
          type: 'INCOME',
          amount: 500000,
          accountId: 'account_bank_jago',
          categoryId: 'cat_gaji',
          isPrimaryIncome: true,
          timestamp: tStart,
        ),
      );

      // Simpan split bill Lapangan Futsal Rp 105.000 untuk 10 orang (Aku + 9 teman)
      final participants = [
        const ReceivableParticipantModel(
          id: 'rp_me',
          pocketId: '',
          name: 'Aku',
          shareAmount: 10500,
          isMe: true,
          createdAt: tStart + 1000,
        ),
        for (var i = 1; i <= 9; i++)
          ReceivableParticipantModel(
            id: 'rp_friend_$i',
            pocketId: '',
            name: 'Teman $i',
            shareAmount: 10500,
            isMe: false,
            createdAt: tStart + 1000 + i,
          ),
      ];

      final pocketId = await repository.saveSplitBillReceivable(
        title: 'Lapangan Futsal',
        participants: participants,
        recordExpenseNow: true,
        paymentAccountId: 'account_bank_jago',
        expenseCategoryId: 'cat_belanja',
        totalBillAmount: 105000,
        timestamp: tStart + 5000,
      );

      var accounts = await repository.getAccounts();
      var pockets = await repository.getPockets();
      var futsalPocket = pockets.firstWhere((p) => p.id == pocketId);
      final savedParticipants =
          await repository.getReceivableParticipants(pocketId);

      // Saldo Bank Jago berkurang total bayar 105.000 -> 395.000
      expect(
        accounts.firstWhere((a) => a.id == 'account_bank_jago').balance,
        equals(395000),
      );
      // Pocket piutang HANYA berisi bagian teman (9 x 10.500 = 94.500), bukan 105.000!
      expect(futsalPocket.behaviorType, equals(PocketModel.behaviorDebtReceivable));
      expect(futsalPocket.allocatedAmount, equals(94500));
      expect(savedParticipants.length, equals(10));

      // Verifikasi invarian EffectiveMainWithReceivables = 395.000 + 94.500 = 489.500 (500.000 - 10.500 bagianku)
      expect(
        engine.calculateMainSafeToSpend(accounts: accounts, pockets: pockets),
        equals(395000),
      );
      expect(engine.calculateTotalReceivables(pockets), equals(94500));
      expect(
        engine.calculateEffectiveMainWithReceivables(
          accounts: accounts,
          pockets: pockets,
        ),
        equals(489500),
      );

      // Pelunasan Teman 1 penuh (Rp 10.500) ke GoPay, 2 hari kemudian -> siklus TIDAK boleh reset
      final paid1 = await repository.settleReceivableParticipant(
        participantId: 'rp_friend_1',
        paymentAmount: 10500,
        destinationAccountId: 'account_gopay',
        timestamp: tStart + (2 * 86400000),
      );
      expect(paid1, equals(10500));

      // Pelunasan Teman 2 sebagian (Rp 5.000) ke Bank Jago
      final paid2 = await repository.settleReceivableParticipant(
        participantId: 'rp_friend_2',
        paymentAmount: 5000,
        destinationAccountId: 'account_bank_jago',
        timestamp: tStart + (3 * 86400000),
      );
      expect(paid2, equals(5000));

      accounts = await repository.getAccounts();
      pockets = await repository.getPockets();
      futsalPocket = pockets.firstWhere((p) => p.id == pocketId);
      final cycle = await repository.getCycleSettings();
      final updatedParticipants =
          await repository.getReceivableParticipants(pocketId);
      final txs = await repository.getTransactions();

      expect(cycle.activeCycleStart, equals(tStart), reason: 'Pelunasan teman tidak boleh mereset siklus');
      expect(
        accounts.firstWhere((a) => a.id == 'account_gopay').balance,
        equals(10500),
      );
      expect(
        accounts.firstWhere((a) => a.id == 'account_bank_jago').balance,
        equals(400000),
      );
      expect(futsalPocket.allocatedAmount, equals(94500 - 10500 - 5000)); // 79.000
      expect(
        updatedParticipants.firstWhere((p) => p.id == 'rp_friend_1').isSettled,
        isTrue,
      );
      expect(
        updatedParticipants.firstWhere((p) => p.id == 'rp_friend_2').remainingAmount,
        equals(5500),
      );
      expect(
        txs.where((t) => t.type == 'INCOME' && t.pocketId == pocketId).every(
              (t) => !t.isPrimaryIncome,
            ),
        isTrue,
      );
      // EffectiveMainWithReceivables tetap 489.500 (410.500 liquid + 79.000 sisa piutang)
      expect(
        engine.calculateEffectiveMainWithReceivables(
          accounts: accounts,
          pockets: pockets,
        ),
        equals(489500),
      );

      // Hapus pocket -> receivable_participants harus ikut terhapus tanpa error FK
      await repository.deletePocket(pocketId);
      expect(await repository.getReceivableParticipants(pocketId), isEmpty);
      expect(
        (await repository.getPockets()).any((p) => p.id == pocketId),
        isFalse,
      );
    });

    test(
      'Custom Category creation, Editable Active Cycle Start, and Mark as Done vs Reset Current Period',
      () async {
        // 1. Buat kategori kustom
        const customCat = CategoryModel(
          id: 'cat_custom_badminton',
          name: 'Sewa Lapangan Badminton',
          type: 'EXPENSE',
          icon: 'sports_tennis',
        );
        await repository.createCategory(customCat);
        final categories = await repository.getCategories();
        expect(
          categories.any(
            (c) =>
                c.id == 'cat_custom_badminton' &&
                c.name == 'Sewa Lapangan Badminton',
          ),
          isTrue,
        );

        // 2. Edit activeCycleStart mundur 3 hari
        const nowMs = 1700500000000;
        const threeDaysAgo = nowMs - (3 * 86400000);
        await repository.saveCycleSettings(
          cycleDurationDays: 14,
          triggerMode: 'EVENT_DRIVEN',
          newActiveCycleStart: threeDaysAgo,
          referenceTimestamp: nowMs,
        );
        var cycle = await repository.getCycleSettings();
        expect(cycle.activeCycleStart, equals(threeDaysAgo));
        expect(cycle.activeCycleEnd, equals(threeDaysAgo + (14 * 86400000)));

        // Simpan ulang tanpa newActiveCycleStart (hanya ubah durasi ke 23 hari) -> start tetap threeDaysAgo
        await repository.saveCycleSettings(
          cycleDurationDays: 23,
          triggerMode: 'EVENT_DRIVEN',
          referenceTimestamp: nowMs,
        );
        cycle = await repository.getCycleSettings();
        expect(cycle.activeCycleStart, equals(threeDaysAgo));
        expect(cycle.activeCycleEnd, equals(threeDaysAgo + (23 * 86400000)));

        // 3. Mark as Done (Sekali Pakai) vs Reset Current Period (Wajib Berulang)
        await repository.recordTransaction(
          const TransactionModel(
            id: 'tx_modal',
            type: 'INCOME',
            amount: 500000,
            accountId: 'account_bank_jago',
            categoryId: 'cat_gaji',
            isPrimaryIncome: false,
            timestamp: nowMs,
          ),
        );

        const oneTimePocket = PocketModel(
          id: 'pocket_one_time_servis',
          name: 'Servis Laptop Sekali',
          icon: 'build',
          behaviorType: PocketModel.behaviorSinkingFund,
          targetAmount: 150000,
          allocatedAmount: 100000,
          isRecurring: false,
        );
        const recurringPocket = PocketModel(
          id: 'pocket_recurring_sabun',
          name: 'Sabun Bulanan',
          icon: 'shopping_bag',
          behaviorType: PocketModel.behaviorFixedCommitment,
          targetAmount: 30000,
          allocatedAmount: 30000,
          billingPeriodValue: 1,
          billingPeriodUnit: PocketModel.periodUnitMonth,
          isRecurring: true,
        );
        await repository.createPocket(oneTimePocket);
        await repository.createPocket(recurringPocket);

        var accounts = await repository.getAccounts();
        var pockets = await repository.getPockets();
        // Safe to spend awal: 500.000 - (100.000 + 30.000) = 370.000
        expect(
          engine.calculateMainSafeToSpend(accounts: accounts, pockets: pockets),
          equals(370000),
        );

        // Tandai Selesai (Done) pada pocket sekali pakai -> isActive=false & allocatedAmount=0
        await repository.markPocketDone('pocket_one_time_servis');
        pockets = await repository.getPockets();
        final donePocket =
            pockets.firstWhere((p) => p.id == 'pocket_one_time_servis');
        expect(donePocket.isActive, isFalse);
        expect(donePocket.allocatedAmount, equals(0));
        // Dana terkunci Rp 100.000 kembali ke Main Pocket -> Safe-to-Spend naik jadi 470.000
        expect(
          engine.calculateMainSafeToSpend(accounts: accounts, pockets: pockets),
          equals(470000),
        );

        // Reset Periode Ini pada pocket wajib berulang -> allocatedAmount=0, isActive=true, targetAmount tetap 30.000
        await repository.resetPocketPeriod('pocket_recurring_sabun');
        pockets = await repository.getPockets();
        final resetPocket =
            pockets.firstWhere((p) => p.id == 'pocket_recurring_sabun');
        expect(resetPocket.isActive, isTrue);
        expect(resetPocket.targetAmount, equals(30000));
        expect(resetPocket.allocatedAmount, equals(0));
        expect(
          engine.calculateMainSafeToSpend(accounts: accounts, pockets: pockets),
          equals(500000),
        );
      },
    );
  });

  group('Atomic deleteTransaction & updateTransaction (Tiket 5.2)', () {
    setUp(() async {
      await repository.initialize(currentTimestamp: 1700000000000);
    });

    test(
      'deleteTransaction rolls back EXPENSE (daily, normal pocket, DEBT_PAYABLE, DEBT_RECEIVABLE, and PayLater LIABILITY 1-to-1)',
      () async {
        await repository.createPocket(sampleKirimKakakPocket);
        const debtPayable = PocketModel(
          id: 'pocket_hutang_budi',
          name: 'Hutang Budi',
          icon: 'account_balance',
          behaviorType: PocketModel.behaviorDebtPayable,
          targetAmount: 300000,
          allocatedAmount: 150000,
        );
        const debtReceivable = PocketModel(
          id: 'pocket_talangan',
          name: 'Talangan Teman',
          icon: 'handshake',
          behaviorType: PocketModel.behaviorDebtReceivable,
          targetAmount: 0,
          allocatedAmount: 0,
        );
        const paylaterReserve1 = PocketModel(
          id: 'pocket_pl_1',
          name: 'Cadangan PayLater 1',
          icon: 'credit_card',
          behaviorType: PocketModel.behaviorInstallmentReserve,
          targetAmount: 0,
          allocatedAmount: 0,
        );
        const paylaterReserve2 = PocketModel(
          id: 'pocket_pl_2',
          name: 'Cadangan PayLater 2',
          icon: 'credit_card',
          behaviorType: PocketModel.behaviorInstallmentReserve,
          targetAmount: 0,
          allocatedAmount: 0,
        );
        await repository.createPocket(debtPayable);
        await repository.createPocket(debtReceivable);
        await repository.createPocket(paylaterReserve1);
        await repository.createPocket(paylaterReserve2);

        // Seed saldo awal Rp 1.000.000 (non-utama agar fokus ke EXPENSE)
        await repository.recordTransaction(
          const TransactionModel(
            id: 'tx_seed',
            type: 'INCOME',
            amount: 1000000,
            accountId: 'account_bank_jago',
            categoryId: 'cat_gaji',
            isPrimaryIncome: false,
            timestamp: 1700000100000,
          ),
        );
        await repository.updatePocket(
          sampleKirimKakakPocket.copyWith(allocatedAmount: 100000),
        );

        // 1. EXPENSE harian
        await repository.recordTransaction(
          const TransactionModel(
            id: 'tx_exp_daily',
            type: 'EXPENSE',
            amount: 35000,
            accountId: 'account_bank_jago',
            categoryId: 'cat_makan',
            timestamp: 1700000200000,
          ),
        );
        await repository.deleteTransaction('tx_exp_daily');
        expect(
          (await repository.getAccounts())
              .firstWhere((a) => a.id == 'account_bank_jago')
              .balance,
          equals(1000000),
        );

        // 2. EXPENSE pocket normal (FIXED_COMMITMENT)
        await repository.recordTransaction(
          const TransactionModel(
            id: 'tx_exp_pocket',
            type: 'EXPENSE',
            amount: 60000,
            accountId: 'account_bank_jago',
            pocketId: 'pocket_kirim_kakak',
            categoryId: 'cat_keluarga',
            timestamp: 1700000300000,
          ),
        );
        await repository.deleteTransaction('tx_exp_pocket');
        expect(
          (await repository.getAccounts())
              .firstWhere((a) => a.id == 'account_bank_jago')
              .balance,
          equals(1000000),
        );
        expect(
          (await repository.getPockets())
              .firstWhere((p) => p.id == 'pocket_kirim_kakak')
              .allocatedAmount,
          equals(100000),
        );

        // 3. EXPENSE DEBT_PAYABLE -> kembalikan allocatedAmount & targetAmount
        await repository.recordTransaction(
          const TransactionModel(
            id: 'tx_exp_debt_payable',
            type: 'EXPENSE',
            amount: 50000,
            accountId: 'account_bank_jago',
            pocketId: 'pocket_hutang_budi',
            categoryId: 'cat_cicilan',
            timestamp: 1700000400000,
          ),
        );
        var budi = (await repository.getPockets())
            .firstWhere((p) => p.id == 'pocket_hutang_budi');
        expect(budi.allocatedAmount, equals(100000));
        expect(budi.targetAmount, equals(250000));

        await repository.deleteTransaction('tx_exp_debt_payable');
        budi = (await repository.getPockets())
            .firstWhere((p) => p.id == 'pocket_hutang_budi');
        expect(budi.allocatedAmount, equals(150000));
        expect(budi.targetAmount, equals(300000));
        expect(
          (await repository.getAccounts())
              .firstWhere((a) => a.id == 'account_bank_jago')
              .balance,
          equals(1000000),
        );

        // 4. EXPENSE DEBT_RECEIVABLE (talangan) -> saldo balik, piutang berkurang min 0
        await repository.recordTransaction(
          const TransactionModel(
            id: 'tx_exp_receivable',
            type: 'EXPENSE',
            amount: 80000,
            accountId: 'account_bank_jago',
            pocketId: 'pocket_talangan',
            categoryId: 'cat_makan',
            timestamp: 1700000500000,
          ),
        );
        expect(
          (await repository.getPockets())
              .firstWhere((p) => p.id == 'pocket_talangan')
              .allocatedAmount,
          equals(80000),
        );
        await repository.deleteTransaction('tx_exp_receivable');
        expect(
          (await repository.getPockets())
              .firstWhere((p) => p.id == 'pocket_talangan')
              .allocatedAmount,
          equals(0),
        );
        expect(
          (await repository.getAccounts())
              .firstWhere((a) => a.id == 'account_bank_jago')
              .balance,
          equals(1000000),
        );

        // 5. EXPENSE LIABILITY (PayLater) -> cermin 1-to-1 ke seluruh pocket INSTALLMENT_RESERVE aktif
        await repository.recordTransaction(
          const TransactionModel(
            id: 'tx_exp_paylater',
            type: 'EXPENSE',
            amount: 120000,
            accountId: 'account_shopee_paylater',
            categoryId: 'cat_belanja',
            timestamp: 1700000600000,
          ),
        );
        expect(
          (await repository.getAccounts())
              .firstWhere((a) => a.id == 'account_shopee_paylater')
              .balance,
          equals(120000),
        );
        expect(
          (await repository.getPockets())
              .firstWhere((p) => p.id == 'pocket_pl_1')
              .allocatedAmount,
          equals(120000),
        );
        expect(
          (await repository.getPockets())
              .firstWhere((p) => p.id == 'pocket_pl_2')
              .allocatedAmount,
          equals(120000),
        );

        await repository.deleteTransaction('tx_exp_paylater');
        expect(
          (await repository.getAccounts())
              .firstWhere((a) => a.id == 'account_shopee_paylater')
              .balance,
          equals(0),
        );
        expect(
          (await repository.getPockets())
              .firstWhere((p) => p.id == 'pocket_pl_1')
              .allocatedAmount,
          equals(0),
        );
        expect(
          (await repository.getPockets())
              .firstWhere((p) => p.id == 'pocket_pl_2')
              .allocatedAmount,
          equals(0),
        );
      },
    );

    test(
      'deleteTransaction rolls back INCOME (regular, DEBT_RECEIVABLE repayment, and isPrimaryIncome safely)',
      () async {
        await repository.createPocket(sampleKirimKakakPocket);
        const receivablePocket = PocketModel(
          id: 'pocket_piutang_raka',
          name: 'Piutang Raka',
          icon: 'handshake',
          behaviorType: PocketModel.behaviorDebtReceivable,
          targetAmount: 0,
          allocatedAmount: 100000,
        );
        await repository.createPocket(receivablePocket);

        // 1. Primary income (potong 50% -> Kirim Kakak jadi 100.000 & update siklus)
        const primaryTime = 1700000500000;
        await repository.recordTransaction(
          const TransactionModel(
            id: 'tx_primary',
            type: 'INCOME',
            amount: 1000000,
            accountId: 'account_bank_jago',
            categoryId: 'cat_gaji',
            isPrimaryIncome: true,
            timestamp: primaryTime,
          ),
        );

        // 2. Regular income
        await repository.recordTransaction(
          const TransactionModel(
            id: 'tx_bonus',
            type: 'INCOME',
            amount: 200000,
            accountId: 'account_bank_jago',
            categoryId: 'cat_bonus',
            isPrimaryIncome: false,
            timestamp: 1700000600000,
          ),
        );

        // 3. Receivable repayment income
        await repository.recordTransaction(
          const TransactionModel(
            id: 'tx_repay',
            type: 'INCOME',
            amount: 40000,
            accountId: 'account_bank_jago',
            pocketId: 'pocket_piutang_raka',
            categoryId: 'cat_piutang_masuk',
            isPrimaryIncome: false,
            timestamp: 1700000700000,
          ),
        );
        expect(
          (await repository.getPockets())
              .firstWhere((p) => p.id == 'pocket_piutang_raka')
              .allocatedAmount,
          equals(60000),
        );

        // Delete regular income
        await repository.deleteTransaction('tx_bonus');
        expect(
          (await repository.getAccounts())
              .firstWhere((a) => a.id == 'account_bank_jago')
              .balance,
          equals(1040000),
        );

        // Delete receivable repayment -> saldo turun 40k & piutang kembali 100k
        await repository.deleteTransaction('tx_repay');
        expect(
          (await repository.getAccounts())
              .firstWhere((a) => a.id == 'account_bank_jago')
              .balance,
          equals(1000000),
        );
        expect(
          (await repository.getPockets())
              .firstWhere((p) => p.id == 'pocket_piutang_raka')
              .allocatedAmount,
          equals(100000),
        );

        // Delete primary income -> saldo turun 1jt, siklus & pocket Kirim Kakak tetap utuh
        final deleteRes = await repository.deleteTransaction('tx_primary');
        expect(deleteRes.wasPrimaryIncome, isTrue);
        expect(
          (await repository.getAccounts())
              .firstWhere((a) => a.id == 'account_bank_jago')
              .balance,
          equals(0),
        );
        expect(
          (await repository.getPockets())
              .firstWhere((p) => p.id == 'pocket_kirim_kakak')
              .allocatedAmount,
          equals(100000),
        );
        expect(
          (await repository.getCycleSettings()).activeCycleStart,
          equals(primaryTime),
        );
      },
    );

    test(
      'deleteTransaction rolls back TRANSFER (LIQUID->LIQUID, PayLater repayment, and legacy null destination safely)',
      () async {
        // Seed saldo Jago 1.000.000
        await repository.recordTransaction(
          const TransactionModel(
            id: 'tx_seed',
            type: 'INCOME',
            amount: 1000000,
            accountId: 'account_bank_jago',
            categoryId: 'cat_gaji',
            isPrimaryIncome: false,
            timestamp: 1700000100000,
          ),
        );

        // 1. Transfer LIQUID -> LIQUID menyimpan destinationAccountId
        await repository.recordTransaction(
          const TransactionModel(
            id: 'tx_trf_liquid',
            type: 'TRANSFER',
            amount: 250000,
            accountId: 'account_bank_jago',
            categoryId: 'cat_cicilan',
            timestamp: 1700000200000,
          ),
          destinationAccountId: 'account_gopay',
        );
        final savedTrf = (await repository.getTransactions())
            .firstWhere((t) => t.id == 'tx_trf_liquid');
        expect(savedTrf.destinationAccountId, equals('account_gopay'));

        // Proteksi FK deleteAccount untuk akun tujuan transfer
        await expectLater(
          () => repository.deleteAccount('account_gopay'),
          throwsA(
            isA<AccountDeleteBlockedException>().having(
              (e) => e.reason,
              'reason',
              AccountDeleteBlockReason.hasTransactions,
            ),
          ),
        );

        await repository.deleteTransaction('tx_trf_liquid');
        var accounts = await repository.getAccounts();
        expect(
          accounts.firstWhere((a) => a.id == 'account_bank_jago').balance,
          equals(1000000),
        );
        expect(
          accounts.firstWhere((a) => a.id == 'account_gopay').balance,
          equals(0),
        );

        // 2. Belanja PayLater + Pelunasan via TRANSFER -> delete pelunasan
        await repository.recordTransaction(
          const TransactionModel(
            id: 'tx_pl_spend',
            type: 'EXPENSE',
            amount: 150000,
            accountId: 'account_shopee_paylater',
            categoryId: 'cat_belanja',
            timestamp: 1700000300000,
          ),
        );
        await repository.recordTransaction(
          const TransactionModel(
            id: 'tx_pl_pay',
            type: 'TRANSFER',
            amount: 150000,
            accountId: 'account_bank_jago',
            pocketId: 'pocket_cadangan_paylater',
            categoryId: 'cat_cicilan',
            timestamp: 1700000400000,
          ),
          destinationAccountId: 'account_shopee_paylater',
        );
        await repository.deleteTransaction('tx_pl_pay');
        accounts = await repository.getAccounts();
        expect(
          accounts.firstWhere((a) => a.id == 'account_bank_jago').balance,
          equals(1000000),
        );
        expect(
          accounts.firstWhere((a) => a.id == 'account_shopee_paylater').balance,
          equals(150000),
        );
        expect(
          (await repository.getPockets())
              .firstWhere((p) => p.id == 'pocket_cadangan_paylater')
              .allocatedAmount,
          equals(150000),
        );

        // 3. Simulasi TRANSFER lawas v3 (destinationAccountId == null)
        await db.into(db.transactions).insert(
              TransactionsCompanion.insert(
                id: 'tx_legacy_trf',
                type: 'TRANSFER',
                amount: 75000,
                accountId: 'account_bank_jago',
                destinationAccountId: const Value(null),
                categoryId: 'cat_cicilan',
                merchantOrNote: const Value('Transfer Lama v3'),
                timestamp: 1700000500000,
              ),
            );
        await (db.update(db.accounts)
              ..where((a) => a.id.equals('account_bank_jago')))
            .write(const AccountsCompanion(balance: Value(925000)));

        final legacyRes = await repository.deleteTransaction('tx_legacy_trf');
        expect(legacyRes.wasLegacyTransferWithoutDestination, isTrue);
        expect(
          (await repository.getAccounts())
              .firstWhere((a) => a.id == 'account_bank_jago')
              .balance,
          equals(1000000),
        );
      },
    );

    test(
      'updateTransaction atomically updates EXPENSE, primary INCOME (anti-double-cut), TRANSFER, legacy TRANSFER (anti-double-credit), and rolls back on failure',
      () async {
        await repository.createPocket(sampleKirimKakakPocket);

        // 1. Primary income Rp 1.000.000 -> potong Kirim Kakak 100.000 (50%)
        const primaryTs = 1700000100000;
        await repository.recordTransaction(
          const TransactionModel(
            id: 'tx_primary',
            type: 'INCOME',
            amount: 1000000,
            accountId: 'account_bank_jago',
            categoryId: 'cat_gaji',
            merchantOrNote: 'Gaji Awal',
            isPrimaryIncome: true,
            timestamp: primaryTs,
          ),
        );
        expect(
          (await repository.getPockets())
              .firstWhere((p) => p.id == 'pocket_kirim_kakak')
              .allocatedAmount,
          equals(100000),
        );

        // Edit nominal primary income jadi Rp 1.200.000 -> Kirim Kakak WAJIB tetap 100.000 (anti-double-cut!)
        await repository.updateTransaction(
          const TransactionModel(
            id: 'tx_primary',
            type: 'INCOME',
            amount: 1200000,
            accountId: 'account_bank_jago',
            categoryId: 'cat_gaji',
            merchantOrNote: 'Gaji Revisi',
            isPrimaryIncome: true,
            timestamp: primaryTs,
          ),
        );
        expect(
          (await repository.getAccounts())
              .firstWhere((a) => a.id == 'account_bank_jago')
              .balance,
          equals(1200000),
        );
        expect(
          (await repository.getPockets())
              .firstWhere((p) => p.id == 'pocket_kirim_kakak')
              .allocatedAmount,
          equals(100000),
        );

        // 2. Edit EXPENSE (ganti nominal & akun dari Jago ke GoPay)
        await repository.recordTransaction(
          const TransactionModel(
            id: 'tx_exp',
            type: 'EXPENSE',
            amount: 50000,
            accountId: 'account_bank_jago',
            categoryId: 'cat_makan',
            merchantOrNote: 'Bakso',
            timestamp: 1700000200000,
          ),
        );
        await repository.updateTransaction(
          const TransactionModel(
            id: 'tx_exp',
            type: 'EXPENSE',
            amount: 75000,
            accountId: 'account_gopay',
            categoryId: 'cat_transport',
            merchantOrNote: 'Ojek',
            timestamp: 1700000200000,
          ),
        );
        var accounts = await repository.getAccounts();
        expect(
          accounts.firstWhere((a) => a.id == 'account_bank_jago').balance,
          equals(1200000),
        );
        expect(
          accounts.firstWhere((a) => a.id == 'account_gopay').balance,
          equals(-75000),
        );

        // 3. Edit TRANSFER normal (ganti nominal & tujuan GoPay -> DANA)
        await repository.recordTransaction(
          const TransactionModel(
            id: 'tx_trf',
            type: 'TRANSFER',
            amount: 200000,
            accountId: 'account_bank_jago',
            categoryId: 'cat_cicilan',
            timestamp: 1700000300000,
          ),
          destinationAccountId: 'account_gopay',
        );
        await repository.updateTransaction(
          const TransactionModel(
            id: 'tx_trf',
            type: 'TRANSFER',
            amount: 300000,
            accountId: 'account_bank_jago',
            destinationAccountId: 'account_dana',
            categoryId: 'cat_cicilan',
            timestamp: 1700000300000,
          ),
          destinationAccountId: 'account_dana',
        );
        accounts = await repository.getAccounts();
        expect(
          accounts.firstWhere((a) => a.id == 'account_bank_jago').balance,
          equals(900000),
        );
        expect(
          accounts.firstWhere((a) => a.id == 'account_gopay').balance,
          equals(-75000),
        );
        expect(
          accounts.firstWhere((a) => a.id == 'account_dana').balance,
          equals(300000),
        );

        // 4. Edit TRANSFER lawas (destinationAccountId == null) -> tetap null (anti-double-credit!)
        await db.into(db.transactions).insert(
              TransactionsCompanion.insert(
                id: 'tx_legacy_edit',
                type: 'TRANSFER',
                amount: 100000,
                accountId: 'account_bank_jago',
                destinationAccountId: const Value(null),
                categoryId: 'cat_cicilan',
                merchantOrNote: const Value('Transfer Lawas'),
                timestamp: 1700000400000,
              ),
            );
        await (db.update(db.accounts)
              ..where((a) => a.id.equals('account_bank_jago')))
            .write(const AccountsCompanion(balance: Value(800000)));

        await repository.updateTransaction(
          const TransactionModel(
            id: 'tx_legacy_edit',
            type: 'TRANSFER',
            amount: 120000,
            accountId: 'account_bank_jago',
            destinationAccountId: null,
            categoryId: 'cat_cicilan',
            merchantOrNote: 'Transfer Lawas Revisi',
            timestamp: 1700000400000,
          ),
        );
        accounts = await repository.getAccounts();
        expect(
          accounts.firstWhere((a) => a.id == 'account_bank_jago').balance,
          equals(780000),
        );
        expect(
          accounts.firstWhere((a) => a.id == 'account_dana').balance,
          equals(300000),
        );
        final editedLegacy = (await repository.getTransactions())
            .firstWhere((t) => t.id == 'tx_legacy_edit');
        expect(editedLegacy.destinationAccountId, isNull);
        expect(editedLegacy.amount, equals(120000));

        // 5. Atomisitas saat gagal di tengah updateTransaction & deleteTransaction
        await expectLater(
          () => repository.updateTransaction(
            const TransactionModel(
              id: 'tx_exp',
              type: 'EXPENSE',
              amount: 999999,
              accountId: 'account_bank_jago',
              categoryId: 'cat_makan',
              timestamp: 1700000200000,
            ),
            onBeforeApplyInTx: () async =>
                throw StateError('Simulated mid-update failure'),
          ),
          throwsA(isA<StateError>()),
        );
        // Saldo dan baris tx_exp harus 100% utuh seperti sebelum gagal!
        accounts = await repository.getAccounts();
        expect(
          accounts.firstWhere((a) => a.id == 'account_bank_jago').balance,
          equals(780000),
        );
        expect(
          accounts.firstWhere((a) => a.id == 'account_gopay').balance,
          equals(-75000),
        );
        final intactExp = (await repository.getTransactions())
            .firstWhere((t) => t.id == 'tx_exp');
        expect(intactExp.amount, equals(75000));

        await expectLater(
          () => repository.deleteTransaction(
            'tx_exp',
            onBeforeDeleteRowInTx: () async =>
                throw StateError('Simulated mid-delete failure'),
          ),
          throwsA(isA<StateError>()),
        );
        expect(
          (await repository.getAccounts())
              .firstWhere((a) => a.id == 'account_gopay')
              .balance,
          equals(-75000),
        );
        expect(
          (await repository.getTransactions()).any((t) => t.id == 'tx_exp'),
          isTrue,
        );

        // 6. Guardrail 1: recordTransaction menolak TRANSFER baru tanpa destinationAccountId atau self-transfer
        await expectLater(
          () => repository.recordTransaction(
            const TransactionModel(
              id: 'tx_trf_null_dest',
              type: 'TRANSFER',
              amount: 10000,
              accountId: 'account_bank_jago',
              categoryId: 'cat_cicilan',
              timestamp: 1700000500000,
            ),
          ),
          throwsA(isA<ArgumentError>()),
        );
        await expectLater(
          () => repository.recordTransaction(
            const TransactionModel(
              id: 'tx_trf_self',
              type: 'TRANSFER',
              amount: 10000,
              accountId: 'account_bank_jago',
              categoryId: 'cat_cicilan',
              timestamp: 1700000500000,
            ),
            destinationAccountId: 'account_bank_jago',
          ),
          throwsA(isA<ArgumentError>()),
        );
      },
    );
  });

  group('FinanceRepository Pocket Privacy & Lifecycle (Tiket 6.1)', () {
    setUp(() async {
      await repository.initialize(currentTimestamp: 1700000000000);
    });

    test(
      'Hidden active pocket tetap mengunci Main_Safe_To_Spend, dihitung di total terkunci, dan tetap menerima potongan siklus otomatis',
      () async {
        await repository.createPocket(
          const PocketModel(
            id: 'p_hidden_oblig',
            name: 'Dana Rahasia',
            icon: 'savings',
            behaviorType: PocketModel.behaviorFixedCommitment,
            targetAmount: 400000,
            allocatedAmount: 100000,
            allocationRule: 'AUTO_BY_CYCLE',
            isActive: true,
            isHidden: true,
          ),
        );
        await repository.createPocket(
          const PocketModel(
            id: 'p_hidden_receivable',
            name: 'Piutang Rahasia',
            icon: 'handshake',
            behaviorType: PocketModel.behaviorDebtReceivable,
            allocatedAmount: 75000,
            isActive: true,
            isHidden: true,
          ),
        );

        // Saldo awal Bank Jago 1.000.000 via rekonsiliasi
        await repository.reconcileAccountBalance(
          accountId: 'account_bank_jago',
          actualBalance: 1000000,
          recordAdjustmentTransaction: false,
          timestamp: 1700000100000,
        );

        var accounts = await repository.getAccounts();
        var pockets = await repository.getPockets();

        // 1. Sebelum pemasukan utama: locked = 100.000 -> Safe-to-Spend = 900.000, receivables = 75.000
        expect(engine.calculateTotalLockedPockets(pockets), equals(100000));
        expect(
          engine.calculateMainSafeToSpend(accounts: accounts, pockets: pockets),
          equals(900000),
        );
        expect(engine.calculateTotalReceivables(pockets), equals(75000));

        // 2. Simulasi potongan siklus juga menyertakan pocket aktif tersembunyi
        final sims = engine.simulateObligationCuts(
          pockets: pockets,
          cycleDurationDays: 14,
        );
        expect(sims.any((s) => s.pocket.id == 'p_hidden_oblig' && s.actualNextCut == 200000), isTrue);

        // 3. Pemasukan utama Rp 1.000.000 (siklus 14 hari -> 50% dari 400.000 = +200.000)
        await repository.recordTransaction(
          const TransactionModel(
            id: 'tx_primary_hidden_test',
            type: 'INCOME',
            amount: 1000000,
            accountId: 'account_bank_jago',
            categoryId: 'cat_gaji',
            isPrimaryIncome: true,
            timestamp: 1700000200000,
          ),
        );

        accounts = await repository.getAccounts();
        pockets = await repository.getPockets();
        final updatedHidden =
            pockets.firstWhere((p) => p.id == 'p_hidden_oblig');
        expect(updatedHidden.isActive, isTrue);
        expect(updatedHidden.isHidden, isTrue);
        expect(updatedHidden.allocatedAmount, equals(300000));
        // Saldo Jago 2.000.000 - terkunci 300.000 = 1.700.000
        expect(
          engine.calculateMainSafeToSpend(accounts: accounts, pockets: pockets),
          equals(1700000),
        );
      },
    );

    test(
      'closePocketReleaseFunds, closePocketWithFinalExpense, setPocketActive, dan restorePocket bekerja atomik 100% int murni',
      () async {
        await repository.reconcileAccountBalance(
          accountId: 'account_bank_jago',
          actualBalance: 2000000,
          recordAdjustmentTransaction: false,
          timestamp: 1700000100000,
        );
        await repository.reconcileAccountBalance(
          accountId: 'account_gopay',
          actualBalance: 500000,
          recordAdjustmentTransaction: false,
          timestamp: 1700000100000,
        );

        await repository.createPocket(
          const PocketModel(
            id: 'p_release',
            name: 'Kirim Kakak',
            icon: 'family_restroom',
            behaviorType: PocketModel.behaviorFixedCommitment,
            targetAmount: 300000,
            allocatedAmount: 150000,
            isActive: true,
            isRecurring: true,
          ),
        );
        await repository.createPocket(
          const PocketModel(
            id: 'p_expense_close',
            name: 'Tabungan HP',
            icon: 'savings',
            behaviorType: PocketModel.behaviorSinkingFund,
            targetAmount: 400000,
            allocatedAmount: 400000,
            isActive: true,
            isRecurring: false,
          ),
        );
        await repository.createPocket(
          const PocketModel(
            id: 'p_debt_close',
            name: 'Hutang Budi',
            icon: 'handshake',
            behaviorType: PocketModel.behaviorDebtPayable,
            targetAmount: 200000,
            allocatedAmount: 200000,
            isActive: true,
          ),
        );
        await repository.createPocket(
          const PocketModel(
            id: 'p_zero_close',
            name: 'Batas Jajan',
            icon: 'wallet',
            behaviorType: PocketModel.behaviorSpendingCap,
            targetAmount: 100000,
            allocatedAmount: 0,
            isActive: true,
          ),
        );
        await repository.createPocket(
          const PocketModel(
            id: 'p_receivable_close',
            name: 'Piutang Andi',
            icon: 'handshake',
            behaviorType: PocketModel.behaviorDebtReceivable,
            allocatedAmount: 50000,
            isActive: true,
          ),
        );

        // Total Liquid = 2.500.000, Locked = 150.000 + 400.000 + 200.000 = 750.000 -> Safe = 1.750.000
        expect(
          engine.calculateMainSafeToSpend(
            accounts: await repository.getAccounts(),
            pockets: await repository.getPockets(),
          ),
          equals(1750000),
        );

        // 1. closePocketReleaseFunds pada FIXED_COMMITMENT (recurring) -> lepas 150.000 ke Safe-to-Spend
        await repository.closePocketReleaseFunds('p_release');
        var pRelease = (await repository.getPockets())
            .firstWhere((p) => p.id == 'p_release');
        expect(pRelease.isActive, isFalse);
        expect(pRelease.isCompleted, isTrue);
        expect(pRelease.allocatedAmount, equals(0));
        expect(
          engine.calculateMainSafeToSpend(
            accounts: await repository.getAccounts(),
            pockets: await repository.getPockets(),
          ),
          equals(1900000),
        );

        // 2. closePocketWithFinalExpense pada SINKING_FUND (400.000 via GoPay)
        final closingTxId = await repository.closePocketWithFinalExpense(
          pocketId: 'p_expense_close',
          accountId: 'account_gopay',
          timestamp: 1700000300000,
          note: 'Beli HP Baru',
        );
        expect(closingTxId, isNotNull);

        final gopay = (await repository.getAccounts())
            .firstWhere((a) => a.id == 'account_gopay');
        expect(gopay.balance, equals(100000)); // 500.000 - 400.000
        final pExp = (await repository.getPockets())
            .firstWhere((p) => p.id == 'p_expense_close');
        expect(pExp.isActive, isFalse);
        expect(pExp.isCompleted, isTrue);
        expect(pExp.allocatedAmount, equals(0));
        final closingTx = (await repository.getTransactions())
            .firstWhere((t) => t.id == closingTxId);
        expect(closingTx.type, equals('EXPENSE'));
        expect(closingTx.amount, equals(400000));
        expect(closingTx.accountId, equals('account_gopay'));
        expect(closingTx.pocketId, equals('p_expense_close'));
        expect(closingTx.merchantOrNote, equals('Beli HP Baru'));
        // Safe-to-Spend tetap 1.900.000 karena uang keluar dari GoPay 400.000 & cadangan terkunci turun 400.000!
        expect(
          engine.calculateMainSafeToSpend(
            accounts: await repository.getAccounts(),
            pockets: await repository.getPockets(),
          ),
          equals(1900000),
        );

        // 3. closePocketWithFinalExpense pada DEBT_PAYABLE -> kurangi targetAmount & saldo Bank Jago
        final debtTxId = await repository.closePocketWithFinalExpense(
          pocketId: 'p_debt_close',
          accountId: 'account_bank_jago',
          timestamp: 1700000400000,
        );
        expect(debtTxId, isNotNull);
        final pDebt = (await repository.getPockets())
            .firstWhere((p) => p.id == 'p_debt_close');
        expect(pDebt.isActive, isFalse);
        expect(pDebt.isCompleted, isTrue);
        expect(pDebt.allocatedAmount, equals(0));
        expect(pDebt.targetAmount, equals(0));

        // 4. closePocketWithFinalExpense pada pocket allocatedAmount == 0 -> tutup tanpa transaksi Rp 0
        final zeroTxId = await repository.closePocketWithFinalExpense(
          pocketId: 'p_zero_close',
          accountId: 'account_bank_jago',
          timestamp: 1700000500000,
        );
        expect(zeroTxId, isNull);
        final pZero = (await repository.getPockets())
            .firstWhere((p) => p.id == 'p_zero_close');
        expect(pZero.isActive, isFalse);
        expect(pZero.isCompleted, isTrue);

        // 5. closePocketWithFinalExpense menolak DEBT_RECEIVABLE & akun LIABILITY
        await expectLater(
          () => repository.closePocketWithFinalExpense(
            pocketId: 'p_receivable_close',
            accountId: 'account_bank_jago',
            timestamp: 1700000600000,
          ),
          throwsA(isA<ArgumentError>()),
        );
        await repository.restorePocket('p_release');
        await repository.updatePocket(
          pRelease.copyWith(isActive: true, isCompleted: false, allocatedAmount: 50000),
        );
        await expectLater(
          () => repository.closePocketWithFinalExpense(
            pocketId: 'p_release',
            accountId: 'account_shopee_paylater',
            timestamp: 1700000600000,
          ),
          throwsA(isA<ArgumentError>()),
        );

        // 6. setPocketActive(false) menandai Dijeda (isCompleted=false), restorePocket mereset isCompleted=false & isActive=true
        await repository.setPocketActive('p_release', false);
        pRelease = (await repository.getPockets())
            .firstWhere((p) => p.id == 'p_release');
        expect(pRelease.isActive, isFalse);
        expect(pRelease.isCompleted, isFalse);

        await repository.restorePocket('p_expense_close');
        final restoredExp = (await repository.getPockets())
            .firstWhere((p) => p.id == 'p_expense_close');
        expect(restoredExp.isActive, isTrue);
        expect(restoredExp.isCompleted, isFalse);
      },
    );
  });
}
