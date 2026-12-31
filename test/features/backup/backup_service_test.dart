import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:cerah/core/database/app_database.dart';
import 'package:cerah/core/database/database_mappers.dart';
import 'package:cerah/core/engine/recalculation_engine.dart';
import 'package:cerah/core/models/account_model.dart';
import 'package:cerah/core/models/category_model.dart';
import 'package:cerah/core/models/cycle_settings_model.dart';
import 'package:cerah/core/models/pocket_model.dart';
import 'package:cerah/core/models/receivable_participant_model.dart';
import 'package:cerah/core/models/transaction_model.dart';
import 'package:cerah/features/backup/data/backup_file_handler.dart';
import 'package:cerah/features/backup/domain/backup_models.dart';
import 'package:cerah/features/backup/domain/backup_service.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void main() {
  setUpAll(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  final fixedNow = DateTime.utc(2026, 11, 23, 8, 30, 15).millisecondsSinceEpoch;
  final cycleStart = DateTime.utc(2026, 11, 15).millisecondsSinceEpoch;
  final cycleEnd = DateTime.utc(2026, 12, 8).millisecondsSinceEpoch;

  Future<void> seedRichSampleData(AppDatabase db) async {
    await db.into(db.cycleSettings).insert(
          CycleSettingsModel(
            id: 1,
            cycleDurationDays: 23,
            triggerMode: 'FIXED_DATE',
            fixedDayOfMonth: 25,
            activeCycleStart: cycleStart,
            activeCycleEnd: cycleEnd,
          ).toCompanion(),
        );

    final accounts = [
      const AccountModel(
        id: 'acc_jago',
        name: 'Bank Jago',
        type: 'LIQUID',
        balance: 1850000,
        isDefaultPayment: true,
      ),
      const AccountModel(
        id: 'acc_overdraft',
        name: 'Dompet Darurat',
        type: 'LIQUID',
        balance: -45000, // Negative balance explicitly allowed
        isDefaultPayment: false,
      ),
      const AccountModel(
        id: 'acc_spaylater',
        name: 'Shopee PayLater',
        type: 'LIABILITY',
        balance: 125000,
        isDefaultPayment: false,
      ),
    ];

    final categories = [
      const CategoryModel(
        id: 'cat_gaji',
        name: 'Gaji',
        type: 'INCOME',
        icon: 'payments',
      ),
      const CategoryModel(
        id: 'cat_makan',
        name: 'Makan & Jajan',
        type: 'EXPENSE',
        icon: 'restaurant',
      ),
      const CategoryModel(
        id: 'cat_keluarga',
        name: 'Keluarga',
        type: 'EXPENSE',
        icon: 'family_restroom',
      ),
    ];

    // Covers ALL 6 active pocket behavior types + v3 billing fields + inactive pocket
    final pockets = [
      const PocketModel(
        id: 'p_fixed',
        name: 'Kirim Kakak',
        icon: 'family_restroom',
        behaviorType: PocketModel.behaviorFixedCommitment,
        targetAmount: 400000,
        allocatedAmount: 200000,
        allocationRule: 'AUTO_BY_CYCLE',
        customSplitValue: 0,
        isActive: true,
        billingPeriodValue: 1,
        billingPeriodUnit: PocketModel.periodUnitMonth,
        isRecurring: true,
      ),
      const PocketModel(
        id: 'p_paylater',
        name: 'Cadangan PayLater',
        icon: 'credit_card',
        behaviorType: PocketModel.behaviorInstallmentReserve,
        targetAmount: 0,
        allocatedAmount: 125000,
        allocationRule: 'AUTO_BY_CYCLE',
        customSplitValue: 0,
        isActive: true,
        billingPeriodValue: 1,
        billingPeriodUnit: PocketModel.periodUnitMonth,
        isRecurring: true,
      ),
      const PocketModel(
        id: 'p_sinking',
        name: 'Servis Motor',
        icon: 'build',
        behaviorType: PocketModel.behaviorSinkingFund,
        targetAmount: 600000,
        allocatedAmount: 150000,
        allocationRule: 'CUSTOM_PERCENTAGE',
        customSplitValue: 25,
        isActive: true,
        billingPeriodValue: 6,
        billingPeriodUnit: PocketModel.periodUnitMonth,
        isRecurring: false,
        isHidden: true,
        isCompleted: false,
      ),
      const PocketModel(
        id: 'p_cap',
        name: 'Jajan Mingguan',
        icon: 'fastfood',
        behaviorType: PocketModel.behaviorSpendingCap,
        targetAmount: 250000,
        allocatedAmount: 80000,
        allocationRule: 'FIXED_PER_INCOME',
        customSplitValue: 80000,
        isActive: true,
        billingPeriodValue: 2,
        billingPeriodUnit: PocketModel.periodUnitWeek,
        isRecurring: true,
      ),
      const PocketModel(
        id: 'p_debt',
        name: 'Hutang Budi',
        icon: 'account_balance',
        behaviorType: PocketModel.behaviorDebtPayable,
        targetAmount: 300000,
        allocatedAmount: 100000,
        allocationRule: 'FIXED_PER_INCOME',
        customSplitValue: 50000,
        isActive: true,
        billingPeriodValue: 1,
        billingPeriodUnit: PocketModel.periodUnitYear,
        isRecurring: false,
      ),
      const PocketModel(
        id: 'p_receivable',
        name: 'Patungan Futsal',
        icon: 'handshake',
        behaviorType: PocketModel.behaviorDebtReceivable,
        targetAmount: 0,
        allocatedAmount: 70000,
        allocationRule: 'AUTO_BY_CYCLE',
        customSplitValue: 0,
        isActive: true,
        billingPeriodValue: 7,
        billingPeriodUnit: PocketModel.periodUnitDay,
        isRecurring: false,
      ),
      const PocketModel(
        id: 'p_done',
        name: 'Kado Selesai',
        icon: 'card_giftcard',
        behaviorType: PocketModel.behaviorSinkingFund,
        targetAmount: 100000,
        allocatedAmount: 0,
        allocationRule: 'AUTO_BY_CYCLE',
        customSplitValue: 0,
        isActive: false,
        billingPeriodValue: 1,
        billingPeriodUnit: PocketModel.periodUnitMonth,
        isRecurring: false,
        isHidden: false,
        isCompleted: true,
      ),
    ];

    final transactions = [
      TransactionModel(
        id: 'tx_1',
        type: 'INCOME',
        amount: 2000000,
        accountId: 'acc_jago',
        pocketId: null,
        categoryId: 'cat_gaji',
        merchantOrNote: 'Gaji Bulanan',
        isPrimaryIncome: true,
        timestamp: cycleStart,
      ),
      TransactionModel(
        id: 'tx_2',
        type: 'EXPENSE',
        amount: 35000,
        accountId: 'acc_jago',
        pocketId: null,
        categoryId: 'cat_makan',
        merchantOrNote: 'Tahu Walik',
        isPrimaryIncome: false,
        timestamp: cycleStart + 3600000,
      ),
      TransactionModel(
        id: 'tx_3',
        type: 'EXPENSE',
        amount: 125000,
        accountId: 'acc_spaylater',
        pocketId: 'p_paylater',
        categoryId: 'cat_makan',
        merchantOrNote: 'Belanja Shopee',
        isPrimaryIncome: false,
        timestamp: cycleStart + 7200000,
      ),
      TransactionModel(
        id: 'tx_4',
        type: 'TRANSFER',
        amount: 50000,
        accountId: 'acc_jago',
        destinationAccountId: 'acc_spaylater',
        pocketId: 'p_fixed',
        categoryId: 'cat_keluarga',
        merchantOrNote: null,
        isPrimaryIncome: false,
        timestamp: cycleStart + 10800000,
      ),
    ];

    final participants = [
      ReceivableParticipantModel(
        id: 'part_me',
        pocketId: 'p_receivable',
        name: 'Saya',
        shareAmount: 35000,
        paidAmount: 35000,
        isMe: true,
        itemSummary: 'Lapangan',
        createdAt: cycleStart + 1000,
      ),
      ReceivableParticipantModel(
        id: 'part_andi',
        pocketId: 'p_receivable',
        name: 'Andi',
        shareAmount: 35000,
        paidAmount: 10000,
        isMe: false,
        itemSummary: 'Lapangan + Minum',
        createdAt: cycleStart + 2000,
      ),
      ReceivableParticipantModel(
        id: 'part_budi',
        pocketId: 'p_receivable',
        name: 'Budi',
        shareAmount: 45000,
        paidAmount: 0,
        isMe: false,
        itemSummary: null,
        createdAt: cycleStart + 3000,
      ),
    ];

    await db.batch((b) {
      b.insertAll(db.accounts, accounts.map((e) => e.toCompanion()).toList());
      b.insertAll(
        db.categories,
        categories.map((e) => e.toCompanion()).toList(),
      );
      b.insertAll(db.pockets, pockets.map((e) => e.toCompanion()).toList());
      b.insertAll(
        db.transactions,
        transactions.map((e) => e.toCompanion()).toList(),
      );
      b.insertAll(
        db.receivableParticipants,
        participants.map((e) => e.toCompanion()).toList(),
      );
    });
  }

  Future<void> clearAllTables(AppDatabase db) async {
    await db.transaction(() async {
      await db.delete(db.receivableParticipants).go();
      await db.delete(db.transactions).go();
      await db.delete(db.pockets).go();
      await db.delete(db.categories).go();
      await db.delete(db.accounts).go();
      await db.delete(db.cycleSettings).go();
    });
  }

  group('BackupService round-trip & RecalculationEngine parity', () {
    test(
      'export -> clear DB -> restore preserves all 6 tables, strict int types, FK relations, and RecalculationEngine outputs 100% identically',
      () async {
        final db = AppDatabase.forTesting(NativeDatabase.memory());
        addTearDown(db.close);
        const engine = RecalculationEngine();
        final service = BackupService(db: db, clock: () => fixedNow);

        await seedRichSampleData(db);

        // Capture BEFORE state
        final beforeCycle =
            (await db.select(db.cycleSettings).get()).single.toModel();
        final beforeAccounts =
            (await db.select(db.accounts).get()).map((e) => e.toModel()).toList();
        final beforePockets =
            (await db.select(db.pockets).get()).map((e) => e.toModel()).toList();
        final beforeCategories = (await db.select(db.categories).get())
            .map((e) => e.toModel())
            .toList();
        final beforeTransactions = (await db.select(db.transactions).get())
            .map((e) => e.toModel())
            .toList();
        final beforeParticipants =
            (await db.select(db.receivableParticipants).get())
                .map((e) => e.toModel())
                .toList();

        final beforeSafe = engine.calculateMainSafeToSpend(
          accounts: beforeAccounts,
          pockets: beforePockets,
        );
        final beforeLocked = engine.calculateTotalLockedPockets(beforePockets);
        final beforeReceivables =
            engine.calculateTotalReceivables(beforePockets);
        final beforeEffective = engine.calculateEffectiveMainWithReceivables(
          accounts: beforeAccounts,
          pockets: beforePockets,
        );
        final beforeRemainingDays = engine.calculateRemainingDays(
          activeCycleEnd: beforeCycle.activeCycleEnd,
          nowTimestamp: fixedNow,
        );
        final beforeDailyLimit = engine.calculateDailySpendingLimit(
          mainSafeToSpend: beforeSafe,
          remainingDays: beforeRemainingDays,
        );

        // Export JSON & inspect structure + pure int types
        final jsonStr = await service.exportToJson(exportedAtMs: fixedNow);
        final decoded = jsonDecode(jsonStr) as Map<String, dynamic>;
        expect(decoded['app'], 'cerah');
        expect(decoded['formatVersion'], 1);
        expect(decoded['schemaVersion'], db.schemaVersion);
        expect((decoded['exportedAt'] as Map)['unixMs'], fixedNow);
        expect((decoded['exportedAt'] as Map)['iso8601'], isA<String>());

        final data = decoded['data'] as Map<String, dynamic>;
        for (final acc in data['accounts'] as List) {
          expect((acc as Map)['balance'], isA<int>());
        }
        for (final tx in data['transactions'] as List) {
          expect((tx as Map)['amount'], isA<int>());
          expect(tx['timestamp'], isA<int>());
        }

        // Validate preview
        final validation = service.validateBackupJson(jsonStr);
        expect(validation.isValid, isTrue);
        expect(validation.preview, isNotNull);
        expect(validation.preview!.accountCount, 3);
        expect(validation.preview!.pocketCount, 7);
        expect(validation.preview!.categoryCount, 3);
        expect(validation.preview!.transactionCount, 4);
        expect(validation.preview!.receivableParticipantCount, 3);

        // Wipe database completely
        await clearAllTables(db);
        expect(await db.select(db.accounts).get(), isEmpty);
        expect(await db.select(db.pockets).get(), isEmpty);
        expect(await db.select(db.transactions).get(), isEmpty);
        expect(await db.select(db.receivableParticipants).get(), isEmpty);

        // Restore atomically
        final preview = await service.restoreFromJson(jsonStr);
        expect(preview.transactionCount, 4);

        // Capture AFTER state
        final afterCycle =
            (await db.select(db.cycleSettings).get()).single.toModel();
        final afterAccounts =
            (await db.select(db.accounts).get()).map((e) => e.toModel()).toList();
        final afterPockets =
            (await db.select(db.pockets).get()).map((e) => e.toModel()).toList();
        final afterCategories = (await db.select(db.categories).get())
            .map((e) => e.toModel())
            .toList();
        final afterTransactions = (await db.select(db.transactions).get())
            .map((e) => e.toModel())
            .toList();
        final afterParticipants =
            (await db.select(db.receivableParticipants).get())
                .map((e) => e.toModel())
                .toList();

        expect(afterCycle, equals(beforeCycle));
        expect(afterAccounts, equals(beforeAccounts));
        expect(afterPockets, equals(beforePockets));
        expect(afterCategories, equals(beforeCategories));
        expect(afterTransactions, equals(beforeTransactions));
        expect(afterParticipants, equals(beforeParticipants));

        // RecalculationEngine parity check
        final afterSafe = engine.calculateMainSafeToSpend(
          accounts: afterAccounts,
          pockets: afterPockets,
        );
        final afterLocked = engine.calculateTotalLockedPockets(afterPockets);
        final afterReceivables = engine.calculateTotalReceivables(afterPockets);
        final afterEffective = engine.calculateEffectiveMainWithReceivables(
          accounts: afterAccounts,
          pockets: afterPockets,
        );
        final afterRemainingDays = engine.calculateRemainingDays(
          activeCycleEnd: afterCycle.activeCycleEnd,
          nowTimestamp: fixedNow,
        );
        final afterDailyLimit = engine.calculateDailySpendingLimit(
          mainSafeToSpend: afterSafe,
          remainingDays: afterRemainingDays,
        );

        expect(afterSafe, beforeSafe);
        expect(afterLocked, beforeLocked);
        expect(afterReceivables, beforeReceivables);
        expect(afterEffective, beforeEffective);
        expect(afterDailyLimit, beforeDailyLimit);
      },
    );

    test('buildBackupFileName formats cerah_backup_YYYYMMDD_HHMMSS.json', () {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final localTime = DateTime(2026, 3, 5, 9, 7, 4).millisecondsSinceEpoch;
      final service = BackupService(db: db, clock: () => localTime);
      expect(
        service.buildBackupFileName(),
        'cerah_backup_20260305_090704.json',
      );
    });
  });

  group('BackupService strict validation & backward compatibility', () {
    late AppDatabase db;
    late BackupService service;
    late Map<String, dynamic> validMap;

    setUp(() async {
      db = AppDatabase.forTesting(NativeDatabase.memory());
      service = BackupService(db: db, clock: () => fixedNow);
      await seedRichSampleData(db);
      final jsonStr = await service.exportToJson(exportedAtMs: fixedNow);
      validMap = jsonDecode(jsonStr) as Map<String, dynamic>;
    });

    tearDown(() async {
      await db.close();
    });

    test('rejects malformed/corrupt JSON without modifying existing DB',
        () async {
      final res = service.validateBackupJson('{not valid json');
      expect(res.isValid, isFalse);
      expect(res.errorCode, BackupValidationErrorCode.invalidJson);

      await expectLater(
        () => service.restoreFromJson('{not valid json'),
        throwsA(isA<BackupValidationException>()),
      );
      expect((await db.select(db.accounts).get()).length, 3);
    });

    test('rejects wrong app identifier', () {
      validMap['app'] = 'not_cerah';
      final res = service.validateBackupJson(jsonEncode(validMap));
      expect(res.isValid, isFalse);
      expect(res.errorCode, BackupValidationErrorCode.invalidApp);
    });

    test('rejects unsupported formatVersion and schemaVersion', () {
      final badFormat = Map<String, dynamic>.from(validMap)
        ..['formatVersion'] = 2;
      expect(
        service.validateBackupJson(jsonEncode(badFormat)).errorCode,
        BackupValidationErrorCode.unsupportedFormatVersion,
      );

      final badSchema = Map<String, dynamic>.from(validMap)
        ..['schemaVersion'] = 99;
      expect(
        service.validateBackupJson(jsonEncode(badSchema)).errorCode,
        BackupValidationErrorCode.unsupportedSchemaVersion,
      );
    });

    test('rejects missing required table', () {
      (validMap['data'] as Map<String, dynamic>).remove('transactions');
      final res = service.validateBackupJson(jsonEncode(validMap));
      expect(res.isValid, isFalse);
      expect(res.errorCode, BackupValidationErrorCode.missingTable);
    });

    test('enforces cycle_settings exactly 1 row, id == 1, end >= start', () {
      final data = validMap['data'] as Map<String, dynamic>;
      final cycleList = data['cycle_settings'] as List;

      // Empty
      data['cycle_settings'] = <dynamic>[];
      expect(
        service.validateBackupJson(jsonEncode(validMap)).errorCode,
        BackupValidationErrorCode.invalidFieldValue,
      );

      // 2 rows
      data['cycle_settings'] = [cycleList.first, cycleList.first];
      expect(
        service.validateBackupJson(jsonEncode(validMap)).errorCode,
        BackupValidationErrorCode.invalidFieldValue,
      );

      // active_cycle_end < active_cycle_start
      final brokenCycle =
          Map<String, dynamic>.from(cycleList.first as Map<String, dynamic>);
      brokenCycle['active_cycle_end'] =
          (brokenCycle['active_cycle_start'] as int) - 1;
      data['cycle_settings'] = [brokenCycle];
      expect(
        service.validateBackupJson(jsonEncode(validMap)).errorCode,
        BackupValidationErrorCode.invalidFieldValue,
      );
    });

    test('rejects non-integer (double or string) nominal values', () {
      // Double fractional
      final rawDouble =
          jsonEncode(validMap).replaceFirst('"amount":35000', '"amount":35000.5');
      expect(
        service.validateBackupJson(rawDouble).errorCode,
        BackupValidationErrorCode.invalidIntegerValue,
      );

      // Double .0 (JSON 35000.0 decodes as double in Dart)
      final rawDoubleZero =
          jsonEncode(validMap).replaceFirst('"balance":1850000', '"balance":1850000.0');
      expect(
        service.validateBackupJson(rawDoubleZero).errorCode,
        BackupValidationErrorCode.invalidIntegerValue,
      );

      // String instead of int
      final data = validMap['data'] as Map<String, dynamic>;
      ((data['pockets'] as List).first as Map<String, dynamic>)['target_amount'] =
          '400000';
      expect(
        service.validateBackupJson(jsonEncode(validMap)).errorCode,
        BackupValidationErrorCode.invalidIntegerValue,
      );
    });

    test('enforces domain bounds (tx amount > 0, target >= 0, strict bool, non-empty text)',
        () {
      // tx amount == 0 rejected
      final data = validMap['data'] as Map<String, dynamic>;
      ((data['transactions'] as List).first as Map<String, dynamic>)['amount'] =
          0;
      expect(
        service.validateBackupJson(jsonEncode(validMap)).errorCode,
        BackupValidationErrorCode.invalidFieldValue,
      );

      // Restore valid amount, test non-bool is_active
      ((data['transactions'] as List).first as Map<String, dynamic>)['amount'] =
          2000000;
      ((data['pockets'] as List).first as Map<String, dynamic>)['is_active'] = 1;
      expect(
        service.validateBackupJson(jsonEncode(validMap)).errorCode,
        BackupValidationErrorCode.invalidFieldValue,
      );

      // Restore valid is_active, test blank name
      ((data['pockets'] as List).first as Map<String, dynamic>)['is_active'] =
          true;
      ((data['accounts'] as List).first as Map<String, dynamic>)['name'] = '   ';
      expect(
        service.validateBackupJson(jsonEncode(validMap)).errorCode,
        BackupValidationErrorCode.invalidFieldValue,
      );
    });

    test('rejects broken foreign keys across transactions and participants', () {
      final data = validMap['data'] as Map<String, dynamic>;

      // Broken transaction.account_id
      final brokenAcc = jsonDecode(jsonEncode(validMap)) as Map<String, dynamic>;
      (((brokenAcc['data'] as Map)['transactions'] as List).first
          as Map)['account_id'] = 'acc_nonexistent';
      expect(
        service.validateBackupJson(jsonEncode(brokenAcc)).errorCode,
        BackupValidationErrorCode.brokenForeignKey,
      );

      // Broken transaction.category_id
      final brokenCat = jsonDecode(jsonEncode(validMap)) as Map<String, dynamic>;
      (((brokenCat['data'] as Map)['transactions'] as List).first
          as Map)['category_id'] = 'cat_nonexistent';
      expect(
        service.validateBackupJson(jsonEncode(brokenCat)).errorCode,
        BackupValidationErrorCode.brokenForeignKey,
      );

      // Broken transaction.pocket_id
      final brokenTxPocket =
          jsonDecode(jsonEncode(validMap)) as Map<String, dynamic>;
      (((brokenTxPocket['data'] as Map)['transactions'] as List)[2]
          as Map)['pocket_id'] = 'p_nonexistent';
      expect(
        service.validateBackupJson(jsonEncode(brokenTxPocket)).errorCode,
        BackupValidationErrorCode.brokenForeignKey,
      );

      // Broken receivable_participants.pocket_id
      ((data['receivable_participants'] as List).first as Map)['pocket_id'] =
          'p_missing';
      expect(
        service.validateBackupJson(jsonEncode(validMap)).errorCode,
        BackupValidationErrorCode.brokenForeignKey,
      );
    });

    test(
      'supports older schema v1 backup by applying safe defaults for optional columns',
      () async {
        final legacy = jsonDecode(jsonEncode(validMap)) as Map<String, dynamic>;
        legacy['schemaVersion'] = 1;
        final data = legacy['data'] as Map<String, dynamic>;
        data.remove('receivable_participants');
        for (final p in data['pockets'] as List) {
          (p as Map<String, dynamic>)
            ..remove('billing_period_value')
            ..remove('billing_period_unit')
            ..remove('is_recurring');
        }
        for (final tx in data['transactions'] as List) {
          (tx as Map<String, dynamic>).remove('is_primary_income');
        }

        final validation = service.validateBackupJson(jsonEncode(legacy));
        expect(validation.isValid, isTrue);
        expect(validation.payload!.receivableParticipants, isEmpty);
        expect(validation.payload!.pockets.first.billingPeriodValue, 1);
        expect(
          validation.payload!.pockets.first.billingPeriodUnit,
          PocketModel.periodUnitMonth,
        );
        expect(validation.payload!.pockets.first.isRecurring, isTrue);
        expect(validation.payload!.transactions.first.isPrimaryIncome, isFalse);

        await service.restoreFromBackup(validation.payload!);
        final restoredPockets = await db.select(db.pockets).get();
        expect(restoredPockets.first.billingPeriodValue, 1);
        expect(restoredPockets.first.billingPeriodUnit, 'MONTH');
        expect(restoredPockets.first.isRecurring, isTrue);
        expect(await db.select(db.receivableParticipants).get(), isEmpty);
      },
    );

    test(
      'supports schema v3 backup without destination_account_id (fallback null) and validates destination_account_id FK & non-self',
      () async {
        // 1. Legacy v3 JSON tanpa field destination_account_id -> fallback null
        final legacyV3 =
            jsonDecode(jsonEncode(validMap)) as Map<String, dynamic>;
        legacyV3['schemaVersion'] = 3;
        final legacyData = legacyV3['data'] as Map<String, dynamic>;
        for (final tx in legacyData['transactions'] as List) {
          (tx as Map<String, dynamic>).remove('destination_account_id');
        }
        final v3Validation = service.validateBackupJson(jsonEncode(legacyV3));
        expect(v3Validation.isValid, isTrue);
        final v3Transfer = v3Validation.payload!.transactions
            .firstWhere((t) => t.id == 'tx_4');
        expect(v3Transfer.destinationAccountId, isNull);

        await service.restoreFromBackup(v3Validation.payload!);
        final restoredV3Transfer = (await db.select(db.transactions).get())
            .firstWhere((t) => t.id == 'tx_4');
        expect(restoredV3Transfer.destinationAccountId, isNull);

        // 2. v4 JSON dengan destination_account_id tak dikenal -> brokenForeignKey
        final brokenDestFk =
            jsonDecode(jsonEncode(validMap)) as Map<String, dynamic>;
        ((brokenDestFk['data']['transactions'] as List).last
            as Map)['destination_account_id'] = 'acc_nonexistent';
        expect(
          service.validateBackupJson(jsonEncode(brokenDestFk)).errorCode,
          BackupValidationErrorCode.brokenForeignKey,
        );

        // 3. v4 JSON dengan destination_account_id == account_id -> invalidFieldValue
        final selfTransfer =
            jsonDecode(jsonEncode(validMap)) as Map<String, dynamic>;
        final txMap =
            (selfTransfer['data']['transactions'] as List).last as Map;
        txMap['destination_account_id'] = txMap['account_id'];
        expect(
          service.validateBackupJson(jsonEncode(selfTransfer)).errorCode,
          BackupValidationErrorCode.invalidFieldValue,
        );
      },
    );

    test(
      'atomic restore rolls back completely when an error happens mid-transaction after deletes',
      () async {
        final backupJson = await service.exportToJson(exportedAtMs: fixedNow);
        final originalAccountCount = (await db.select(db.accounts).get()).length;
        final originalTxCount = (await db.select(db.transactions).get()).length;

        // Modify one account in DB to act as a sentinel before failed restore
        await db.into(db.accounts).insert(
              const AccountModel(
                id: 'acc_sentinel',
                name: 'Sentinel Bank',
                type: 'LIQUID',
                balance: 999999,
              ).toCompanion(),
            );

        await expectLater(
          () => service.restoreFromJson(
            backupJson,
            onBeforeBatchInsert: () async {
              throw StateError('Simulated mid-transaction crash');
            },
          ),
          throwsA(isA<StateError>()),
        );

        // Existing data (including sentinel) MUST remain 100% intact after rollback!
        final afterAccounts = await db.select(db.accounts).get();
        final afterTx = await db.select(db.transactions).get();
        expect(afterAccounts.length, originalAccountCount + 1);
        expect(afterAccounts.any((a) => a.id == 'acc_sentinel'), isTrue);
        expect(afterTx.length, originalTxCount);
      },
    );

    test(
      'rejects backups with 0 LIQUID accounts or 0 categories, and normalizes single default LIQUID payment account',
      () async {
        // 1. accounts kosong -> invalidFieldValue
        final emptyAccounts =
            jsonDecode(jsonEncode(validMap)) as Map<String, dynamic>;
        (emptyAccounts['data'] as Map<String, dynamic>)['accounts'] = [];
        (emptyAccounts['data'] as Map<String, dynamic>)['transactions'] = [];
        expect(
          service.validateBackupJson(jsonEncode(emptyAccounts)).errorCode,
          BackupValidationErrorCode.invalidFieldValue,
        );

        // 2. hanya akun LIABILITY tanpa 1 pun LIQUID -> invalidFieldValue
        final onlyLiability =
            jsonDecode(jsonEncode(validMap)) as Map<String, dynamic>;
        (onlyLiability['data'] as Map<String, dynamic>)['accounts'] = [
          {
            'id': 'acc_spaylater',
            'name': 'Shopee PayLater',
            'type': 'LIABILITY',
            'balance': 100000,
            'is_default_payment': false,
          },
        ];
        (onlyLiability['data'] as Map<String, dynamic>)['transactions'] = [];
        expect(
          service.validateBackupJson(jsonEncode(onlyLiability)).errorCode,
          BackupValidationErrorCode.invalidFieldValue,
        );

        // 3. categories kosong -> invalidFieldValue
        final emptyCategories =
            jsonDecode(jsonEncode(validMap)) as Map<String, dynamic>;
        (emptyCategories['data'] as Map<String, dynamic>)['categories'] = [];
        (emptyCategories['data'] as Map<String, dynamic>)['transactions'] = [];
        expect(
          service.validateBackupJson(jsonEncode(emptyCategories)).errorCode,
          BackupValidationErrorCode.invalidFieldValue,
        );

        // 4. Tidak ada akun default (atau LIABILITY ditandai default) -> dinormalisasi tepat 1 LIQUID default
        final noDefault =
            jsonDecode(jsonEncode(validMap)) as Map<String, dynamic>;
        for (final acc in (noDefault['data']['accounts'] as List)) {
          final map = acc as Map<String, dynamic>;
          map['is_default_payment'] = map['type'] == 'LIABILITY';
        }
        final normValidation = service.validateBackupJson(jsonEncode(noDefault));
        expect(normValidation.isValid, isTrue);
        final normAccounts = normValidation.payload!.accounts;
        final defaults = normAccounts.where((a) => a.isDefaultPayment).toList();
        expect(defaults.length, equals(1));
        expect(defaults.first.type, equals('LIQUID'));
        expect(defaults.first.id, equals('acc_jago'));
      },
    );

    test(
      'preserves v5 is_hidden & is_completed on round-trip, falls back to false on v4 backups, and enforces strict bool',
      () async {
        // 1. Round-trip v6 (kompatibel v5): p_sinking (isHidden=true, isCompleted=false) & p_done (isActive=false, isCompleted=true)
        final exportedJson = await service.exportToJson(exportedAtMs: fixedNow);
        final decoded = jsonDecode(exportedJson) as Map<String, dynamic>;
        expect(decoded['schemaVersion'], equals(6));

        final targetDb = AppDatabase.forTesting(NativeDatabase.memory());
        addTearDown(() async => targetDb.close());
        final targetService = BackupService(db: targetDb, clock: () => fixedNow);
        await targetService.restoreFromJson(exportedJson);

        final restoredPockets =
            (await targetDb.select(targetDb.pockets).get())
                .map((r) => r.toModel())
                .toList();
        final restoredHidden =
            restoredPockets.firstWhere((p) => p.id == 'p_sinking');
        expect(restoredHidden.isActive, isTrue);
        expect(restoredHidden.isHidden, isTrue);
        expect(restoredHidden.isCompleted, isFalse);

        final restoredDone = restoredPockets.firstWhere((p) => p.id == 'p_done');
        expect(restoredDone.isActive, isFalse);
        expect(restoredDone.isHidden, isFalse);
        expect(restoredDone.isCompleted, isTrue);

        // 2. Backward compatibility v4 backup (tanpa kolom is_hidden & is_completed)
        final v4Map = jsonDecode(exportedJson) as Map<String, dynamic>;
        v4Map['schemaVersion'] = 4;
        for (final pocket in (v4Map['data']['pockets'] as List)) {
          final map = pocket as Map<String, dynamic>;
          map.remove('is_hidden');
          map.remove('is_completed');
        }
        final v4Validation = service.validateBackupJson(jsonEncode(v4Map));
        expect(v4Validation.isValid, isTrue);
        expect(
          v4Validation.payload!.pockets.every((p) => !p.isHidden && !p.isCompleted),
          isTrue,
        );

        final v4TargetDb = AppDatabase.forTesting(NativeDatabase.memory());
        addTearDown(() async => v4TargetDb.close());
        final v4Service = BackupService(db: v4TargetDb, clock: () => fixedNow);
        await v4Service.restoreFromJson(jsonEncode(v4Map));
        final v4Pockets = (await v4TargetDb.select(v4TargetDb.pockets).get())
            .map((r) => r.toModel())
            .toList();
        expect(v4Pockets.every((p) => !p.isHidden && !p.isCompleted), isTrue);

        // 3. Strict bool rejection pada is_hidden & is_completed
        final badHidden = jsonDecode(exportedJson) as Map<String, dynamic>;
        (badHidden['data']['pockets'][0] as Map<String, dynamic>)['is_hidden'] =
            1;
        expect(
          service.validateBackupJson(jsonEncode(badHidden)).errorCode,
          BackupValidationErrorCode.invalidFieldValue,
        );

        final badCompleted = jsonDecode(exportedJson) as Map<String, dynamic>;
        (badCompleted['data']['pockets'][0]
            as Map<String, dynamic>)['is_completed'] = 'true';
        expect(
          service.validateBackupJson(jsonEncode(badCompleted)).errorCode,
          BackupValidationErrorCode.invalidFieldValue,
        );
      },
    );
  });

  group('BackupFileHandler safety helpers', () {
    test('ensureJsonExtension appends .json only when missing', () {
      expect(
        BackupFileHandler.ensureJsonExtension('/tmp/my_backup'),
        '/tmp/my_backup.json',
      );
      expect(
        BackupFileHandler.ensureJsonExtension('/tmp/my_backup.json'),
        '/tmp/my_backup.json',
      );
      expect(
        BackupFileHandler.ensureJsonExtension('/tmp/my_backup.JSON'),
        '/tmp/my_backup.JSON',
      );
    });

    test('readXFileSafely rejects oversized files and non-UTF8 binary files',
        () async {
      final oversized = XFile.fromData(
        Uint8List(1024),
        name: 'huge.json',
      );
      await expectLater(
        () => BackupFileHandler.readXFileSafely(oversized, maxBytes: 100),
        throwsA(
          isA<BackupFileReadException>().having(
            (e) => e.code,
            'code',
            BackupFileReadErrorCode.fileTooLarge,
          ),
        ),
      );

      final invalidUtf8 = XFile.fromData(
        Uint8List.fromList([0xFF, 0xFE, 0x00, 0x80]),
        name: 'binary.json',
      );
      await expectLater(
        () => BackupFileHandler.readXFileSafely(invalidUtf8),
        throwsA(
          isA<BackupFileReadException>().having(
            (e) => e.code,
            'code',
            BackupFileReadErrorCode.invalidEncoding,
          ),
        ),
      );
    });

    test('cleanupOldTempBackups deletes only old cerah_backup_*.json files',
        () async {
      final tempDir = await Directory.systemTemp.createTemp('cerah_bk_test_');
      addTearDown(() async {
        if (await tempDir.exists()) {
          await tempDir.delete(recursive: true);
        }
      });

      final oldBackup = File(p.join(tempDir.path, 'cerah_backup_20260101_000000.json'));
      final otherFile = File(p.join(tempDir.path, 'unrelated_receipt.png'));
      await oldBackup.writeAsString('{}');
      await otherFile.writeAsString('img');

      await BackupFileHandler.cleanupOldTempBackups(tempDir);

      expect(await oldBackup.exists(), isFalse);
      expect(await otherFile.exists(), isTrue);
    });
  });
}
