import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/database_mappers.dart';
import '../../../core/models/account_model.dart';
import '../../../core/models/category_model.dart';
import '../../../core/models/cycle_settings_model.dart';
import '../../../core/models/pocket_item_model.dart';
import '../../../core/models/pocket_model.dart';
import '../../../core/models/receivable_participant_model.dart';
import '../../../core/models/transaction_model.dart';
import 'backup_models.dart';

class BackupService {
  static const String appIdentifier = 'cerah';
  static const int currentFormatVersion = 1;

  static const Set<String> _validTriggerModes = {
    'EVENT_DRIVEN',
    'FIXED_DATE',
  };

  static const Set<String> _validAccountTypes = {
    'LIQUID',
    'LIABILITY',
  };

  static const Set<String> _validPocketBehaviorTypes = {
    PocketModel.behaviorFixedCommitment,
    PocketModel.behaviorInstallmentReserve,
    PocketModel.behaviorSinkingFund,
    PocketModel.behaviorSpendingCap,
    PocketModel.behaviorDebtPayable,
    PocketModel.behaviorDebtReceivable,
  };

  static const Set<String> _validAllocationRules = {
    'AUTO_BY_CYCLE',
    'CUSTOM_PERCENTAGE',
    'FIXED_PER_INCOME',
  };

  static const Set<String> _validBillingPeriodUnits = {
    PocketModel.periodUnitDay,
    PocketModel.periodUnitWeek,
    PocketModel.periodUnitMonth,
    PocketModel.periodUnitYear,
  };

  static const Set<String> _validCategoryTypes = {
    'INCOME',
    'EXPENSE',
  };

  static const Set<String> _validTransactionTypes = {
    'INCOME',
    'EXPENSE',
    'TRANSFER',
  };

  final AppDatabase db;
  final int Function() clock;

  BackupService({
    required this.db,
    int Function()? clock,
  }) : clock = clock ?? (() => DateTime.now().millisecondsSinceEpoch);

  /// Membuat nama file backup standar: `cerah_backup_YYYYMMDD_HHMMSS.json`.
  String buildBackupFileName({int? timestampMs}) {
    final dt = DateTime.fromMillisecondsSinceEpoch(timestampMs ?? clock());
    final yyyy = dt.year.toString().padLeft(4, '0');
    final mm = dt.month.toString().padLeft(2, '0');
    final dd = dt.day.toString().padLeft(2, '0');
    final hh = dt.hour.toString().padLeft(2, '0');
    final min = dt.minute.toString().padLeft(2, '0');
    final sec = dt.second.toString().padLeft(2, '0');
    return 'cerah_backup_$yyyy$mm${dd}_$hh$min$sec.json';
  }

  /// Mengekspor seluruh isi database lokal menjadi JSON string terstruktur
  /// dengan 100% nominal integer murni.
  Future<String> exportToJson({int? exportedAtMs}) async {
    final timestampMs = exportedAtMs ?? clock();
    final exportedAtIso =
        DateTime.fromMillisecondsSinceEpoch(timestampMs, isUtc: true)
            .toIso8601String();

    final snapshot = await db.transaction(() async {
      final cycleRows = await db.select(db.cycleSettings).get();
      final accountRows = await db.select(db.accounts).get();
      final pocketRows = await db.select(db.pockets).get();
      final categoryRows = await db.select(db.categories).get();
      final transactionRows = await db.select(db.transactions).get();
      final participantRows = await db.select(db.receivableParticipants).get();
      final pocketItemRows = await db.select(db.pocketItems).get();
      return (
        cycleRows: cycleRows,
        accountRows: accountRows,
        pocketRows: pocketRows,
        categoryRows: categoryRows,
        transactionRows: transactionRows,
        participantRows: participantRows,
        pocketItemRows: pocketItemRows,
      );
    });

    final cycleRows = snapshot.cycleRows;
    final accountRows = snapshot.accountRows;
    final pocketRows = snapshot.pocketRows;
    final categoryRows = snapshot.categoryRows;
    final transactionRows = snapshot.transactionRows;
    final participantRows = snapshot.participantRows;
    final pocketItemRows = snapshot.pocketItemRows;

    final payload = <String, dynamic>{
      'app': appIdentifier,
      'formatVersion': currentFormatVersion,
      'schemaVersion': db.schemaVersion,
      'exportedAt': <String, dynamic>{
        'unixMs': timestampMs,
        'iso8601': exportedAtIso,
      },
      'data': <String, dynamic>{
        'cycle_settings': cycleRows.map((row) {
          final model = row.toModel();
          return <String, dynamic>{
            'id': model.id,
            'cycle_duration_days': model.cycleDurationDays,
            'trigger_mode': model.triggerMode,
            'fixed_day_of_month': model.fixedDayOfMonth,
            'active_cycle_start': model.activeCycleStart,
            'active_cycle_end': model.activeCycleEnd,
          };
        }).toList(),
        'accounts': accountRows.map((row) {
          final model = row.toModel();
          return <String, dynamic>{
            'id': model.id,
            'name': model.name,
            'type': model.type,
            'balance': model.balance,
            'is_default_payment': model.isDefaultPayment,
          };
        }).toList(),
        'pockets': pocketRows.map((row) {
          final model = row.toModel();
          return <String, dynamic>{
            'id': model.id,
            'name': model.name,
            'icon': model.icon,
            'behavior_type': model.behaviorType,
            'target_amount': model.targetAmount,
            'allocated_amount': model.allocatedAmount,
            'allocation_rule': model.allocationRule,
            'custom_split_value': model.customSplitValue,
            'is_active': model.isActive,
            'billing_period_value': model.billingPeriodValue,
            'billing_period_unit': model.billingPeriodUnit,
            'is_recurring': model.isRecurring,
            'is_hidden': model.isHidden,
            'is_completed': model.isCompleted,
          };
        }).toList(),
        'categories': categoryRows.map((row) {
          final model = row.toModel();
          return <String, dynamic>{
            'id': model.id,
            'name': model.name,
            'type': model.type,
            'icon': model.icon,
          };
        }).toList(),
        'transactions': transactionRows.map((row) {
          final model = row.toModel();
          return <String, dynamic>{
            'id': model.id,
            'type': model.type,
            'amount': model.amount,
            'account_id': model.accountId,
            'destination_account_id': model.destinationAccountId,
            'pocket_id': model.pocketId,
            'category_id': model.categoryId,
            'merchant_or_note': model.merchantOrNote,
            'note': model.note,
            'location': model.location,
            'is_primary_income': model.isPrimaryIncome,
            'timestamp': model.timestamp,
          };
        }).toList(),
        'receivable_participants': participantRows.map((row) {
          final model = row.toModel();
          return <String, dynamic>{
            'id': model.id,
            'pocket_id': model.pocketId,
            'name': model.name,
            'share_amount': model.shareAmount,
            'paid_amount': model.paidAmount,
            'is_me': model.isMe,
            'item_summary': model.itemSummary,
            'created_at': model.createdAt,
          };
        }).toList(),
        'pocket_items': pocketItemRows.map((row) {
          final model = row.toModel();
          return <String, dynamic>{
            'id': model.id,
            'pocket_id': model.pocketId,
            'name': model.name,
            'amount': model.amount,
            'lifespan_value': model.lifespanValue,
            'lifespan_unit': model.lifespanUnit,
            'last_restocked_at': model.lastRestockedAt,
            'next_due_at': model.nextDueAt,
            'is_due_billed': model.isDueBilled,
            'created_at': model.createdAt,
          };
        }).toList(),
      },
    };

    const encoder = JsonEncoder.withIndent('  ');
    return encoder.convert(payload);
  }

  /// Memvalidasi isi JSON backup secara menyeluruh di memori sebelum
  /// menyentuh database lokal.
  BackupValidationResult validateBackupJson(String jsonString) {
    final dynamic decoded;
    try {
      decoded = jsonDecode(jsonString);
    } catch (_) {
      return BackupValidationResult.invalid(
        BackupValidationErrorCode.invalidJson,
        'File is not valid JSON.',
      );
    }

    if (decoded is! Map<String, dynamic>) {
      return BackupValidationResult.invalid(
        BackupValidationErrorCode.invalidJson,
        'Root JSON value must be an object.',
      );
    }

    try {
      // 1. Metadata validation
      final app = decoded['app'];
      if (app is! String || app != appIdentifier) {
        throw const BackupValidationException(
          BackupValidationErrorCode.invalidApp,
          'Backup app identifier must be "$appIdentifier".',
        );
      }

      final formatVersion = _requireStrictInt(
        decoded,
        'formatVersion',
        context: 'meta',
      );
      if (formatVersion != currentFormatVersion) {
        throw BackupValidationException(
          BackupValidationErrorCode.unsupportedFormatVersion,
          'Unsupported backup formatVersion: $formatVersion.',
        );
      }

      final schemaVersion = _requireStrictInt(
        decoded,
        'schemaVersion',
        context: 'meta',
      );
      if (schemaVersion < 1 || schemaVersion > db.schemaVersion) {
        throw BackupValidationException(
          BackupValidationErrorCode.unsupportedSchemaVersion,
          'Unsupported schemaVersion: $schemaVersion (max ${db.schemaVersion}).',
        );
      }

      final exportedAtRaw = decoded['exportedAt'];
      if (exportedAtRaw is! Map<String, dynamic>) {
        throw const BackupValidationException(
          BackupValidationErrorCode.invalidMetadata,
          'Missing or invalid exportedAt metadata object.',
        );
      }
      final exportedAtMs = _requireStrictInt(
        exportedAtRaw,
        'unixMs',
        context: 'exportedAt',
      );
      if (exportedAtMs <= 0) {
        throw const BackupValidationException(
          BackupValidationErrorCode.invalidMetadata,
          'exportedAt.unixMs must be positive.',
        );
      }
      final exportedAtIso = _requireNonEmptyString(
        exportedAtRaw,
        'iso8601',
        context: 'exportedAt',
      );
      if (DateTime.tryParse(exportedAtIso) == null) {
        throw const BackupValidationException(
          BackupValidationErrorCode.invalidMetadata,
          'exportedAt.iso8601 is not a valid ISO-8601 timestamp.',
        );
      }

      // 2. Data container validation
      final dataRaw = decoded['data'];
      if (dataRaw is! Map<String, dynamic>) {
        throw const BackupValidationException(
          BackupValidationErrorCode.missingTable,
          'Missing top-level data object.',
        );
      }

      final cycleList = _requireTableList(dataRaw, 'cycle_settings');
      final accountsList = _requireTableList(dataRaw, 'accounts');
      final pocketsList = _requireTableList(dataRaw, 'pockets');
      final categoriesList = _requireTableList(dataRaw, 'categories');
      final transactionsList = _requireTableList(dataRaw, 'transactions');

      final List<dynamic> participantsList;
      if (!dataRaw.containsKey('receivable_participants')) {
        participantsList = const <dynamic>[];
      } else {
        final rawParticipants = dataRaw['receivable_participants'];
        if (rawParticipants is! List<dynamic>) {
          throw const BackupValidationException(
            BackupValidationErrorCode.missingTable,
            'Table "receivable_participants" must be a JSON array.',
          );
        }
        participantsList = rawParticipants;
      }

      final List<dynamic> pocketItemsList;
      if (!dataRaw.containsKey('pocket_items')) {
        pocketItemsList = const <dynamic>[];
      } else {
        final rawPocketItems = dataRaw['pocket_items'];
        if (rawPocketItems is! List<dynamic>) {
          throw const BackupValidationException(
            BackupValidationErrorCode.missingTable,
            'Table "pocket_items" must be a JSON array.',
          );
        }
        pocketItemsList = rawPocketItems;
      }

      // 3. Parse & validate cycle_settings (exactly 1 row, id == 1)
      if (cycleList.length != 1) {
        throw BackupValidationException(
          BackupValidationErrorCode.invalidFieldValue,
          'cycle_settings must contain exactly 1 row (found ${cycleList.length}).',
        );
      }
      final cycleMap = _requireRowMap(cycleList.first, 'cycle_settings[0]');
      final cycleId = _requireStrictInt(cycleMap, 'id', context: 'cycle_settings');
      if (cycleId != 1) {
        throw const BackupValidationException(
          BackupValidationErrorCode.invalidFieldValue,
          'cycle_settings.id must be 1.',
        );
      }
      final cycleDurationDays = _requireStrictInt(
        cycleMap,
        'cycle_duration_days',
        context: 'cycle_settings',
      );
      if (cycleDurationDays < 1 || cycleDurationDays > 365) {
        throw const BackupValidationException(
          BackupValidationErrorCode.invalidFieldValue,
          'cycle_duration_days must be between 1 and 365.',
        );
      }
      final triggerMode = _requireEnumString(
        cycleMap,
        'trigger_mode',
        _validTriggerModes,
        context: 'cycle_settings',
      );
      final fixedDayOfMonth = _optionalNullableStrictInt(
        cycleMap,
        'fixed_day_of_month',
        context: 'cycle_settings',
      );
      if (fixedDayOfMonth != null &&
          (fixedDayOfMonth < 1 || fixedDayOfMonth > 31)) {
        throw const BackupValidationException(
          BackupValidationErrorCode.invalidFieldValue,
          'fixed_day_of_month must be between 1 and 31.',
        );
      }
      final activeCycleStart = _requireStrictInt(
        cycleMap,
        'active_cycle_start',
        context: 'cycle_settings',
      );
      final activeCycleEnd = _requireStrictInt(
        cycleMap,
        'active_cycle_end',
        context: 'cycle_settings',
      );
      if (activeCycleEnd < activeCycleStart) {
        throw const BackupValidationException(
          BackupValidationErrorCode.invalidFieldValue,
          'active_cycle_end must be >= active_cycle_start.',
        );
      }

      final cycleSettings = CycleSettingsModel(
        id: cycleId,
        cycleDurationDays: cycleDurationDays,
        triggerMode: triggerMode,
        fixedDayOfMonth: fixedDayOfMonth,
        activeCycleStart: activeCycleStart,
        activeCycleEnd: activeCycleEnd,
      );

      // 4. Parse & validate accounts
      final accounts = <AccountModel>[];
      final accountIds = <String>{};
      for (var i = 0; i < accountsList.length; i++) {
        final ctx = 'accounts[$i]';
        final row = _requireRowMap(accountsList[i], ctx);
        final id = _requireNonEmptyString(row, 'id', context: ctx);
        if (!accountIds.add(id)) {
          throw BackupValidationException(
            BackupValidationErrorCode.duplicateId,
            'Duplicate account id: $id',
          );
        }
        final name = _requireNonEmptyString(row, 'name', context: ctx);
        final type = _requireEnumString(
          row,
          'type',
          _validAccountTypes,
          context: ctx,
        );
        // Accounts balance MAY be negative int (deficit / overdraft)
        final balance = _requireStrictInt(row, 'balance', context: ctx);
        final isDefaultPayment = _requireStrictBool(
          row,
          'is_default_payment',
          context: ctx,
        );
        accounts.add(
          AccountModel(
            id: id,
            name: name,
            type: type,
            balance: balance,
            isDefaultPayment: type == 'LIQUID' ? isDefaultPayment : false,
          ),
        );
      }

      final firstLiquidIndex = accounts.indexWhere((a) => a.type == 'LIQUID');
      if (firstLiquidIndex == -1) {
        throw const BackupValidationException(
          BackupValidationErrorCode.invalidFieldValue,
          'Backup must contain at least 1 LIQUID account.',
        );
      }

      // Pastikan tepat 1 akun LIQUID bertanda is_default_payment agar UI/CRUD
      // selalu memiliki akun pembayaran default yang valid pasca-restore.
      var defaultFound = false;
      for (var i = 0; i < accounts.length; i++) {
        if (accounts[i].type == 'LIQUID' && accounts[i].isDefaultPayment) {
          if (!defaultFound) {
            defaultFound = true;
          } else {
            accounts[i] = accounts[i].copyWith(isDefaultPayment: false);
          }
        }
      }
      if (!defaultFound) {
        accounts[firstLiquidIndex] =
            accounts[firstLiquidIndex].copyWith(isDefaultPayment: true);
      }

      // 5. Parse & validate pockets (including v3 fallback defaults)
      final pockets = <PocketModel>[];
      final pocketIds = <String>{};
      for (var i = 0; i < pocketsList.length; i++) {
        final ctx = 'pockets[$i]';
        final row = _requireRowMap(pocketsList[i], ctx);
        final id = _requireNonEmptyString(row, 'id', context: ctx);
        if (!pocketIds.add(id)) {
          throw BackupValidationException(
            BackupValidationErrorCode.duplicateId,
            'Duplicate pocket id: $id',
          );
        }
        final name = _requireNonEmptyString(row, 'name', context: ctx);
        final icon = _requireNonEmptyString(row, 'icon', context: ctx);
        final behaviorType = _requireEnumString(
          row,
          'behavior_type',
          _validPocketBehaviorTypes,
          context: ctx,
        );
        final targetAmount = _requireStrictInt(
          row,
          'target_amount',
          context: ctx,
          min: 0,
        );
        final allocatedAmount = _requireStrictInt(
          row,
          'allocated_amount',
          context: ctx,
          min: 0,
        );
        final allocationRule = _requireEnumString(
          row,
          'allocation_rule',
          _validAllocationRules,
          context: ctx,
        );
        final customSplitValue = _requireStrictInt(
          row,
          'custom_split_value',
          context: ctx,
          min: 0,
        );
        if (allocationRule == 'CUSTOM_PERCENTAGE' && customSplitValue > 100) {
          throw BackupValidationException(
            BackupValidationErrorCode.invalidFieldValue,
            '$ctx.custom_split_value cannot exceed 100 for CUSTOM_PERCENTAGE.',
          );
        }
        final isActive = _requireStrictBool(row, 'is_active', context: ctx);

        // Safe fallback defaults for v3 columns if missing in older backups
        final billingPeriodValue = _optionalStrictIntWithDefault(
          row,
          'billing_period_value',
          defaultValue: 1,
          context: ctx,
          min: 1,
        );
        final billingPeriodUnit = _optionalEnumStringWithDefault(
          row,
          'billing_period_unit',
          _validBillingPeriodUnits,
          defaultValue: PocketModel.periodUnitMonth,
          context: ctx,
        );
        final isRecurring = _optionalStrictBoolWithDefault(
          row,
          'is_recurring',
          defaultValue: true,
          context: ctx,
        );

        // Safe fallback defaults for v5 columns if missing in v1-v4 backups
        final isHidden = _optionalStrictBoolWithDefault(
          row,
          'is_hidden',
          defaultValue: false,
          context: ctx,
        );
        final isCompleted = _optionalStrictBoolWithDefault(
          row,
          'is_completed',
          defaultValue: false,
          context: ctx,
        );

        pockets.add(
          PocketModel(
            id: id,
            name: name,
            icon: icon,
            behaviorType: behaviorType,
            targetAmount: targetAmount,
            allocatedAmount: allocatedAmount,
            allocationRule: allocationRule,
            customSplitValue: customSplitValue,
            isActive: isActive,
            billingPeriodValue: billingPeriodValue,
            billingPeriodUnit: billingPeriodUnit,
            isRecurring: isRecurring,
            isHidden: isHidden,
            isCompleted: isCompleted,
          ),
        );
      }

      // 6. Parse & validate categories
      final categories = <CategoryModel>[];
      final categoryIds = <String>{};
      for (var i = 0; i < categoriesList.length; i++) {
        final ctx = 'categories[$i]';
        final row = _requireRowMap(categoriesList[i], ctx);
        final id = _requireNonEmptyString(row, 'id', context: ctx);
        if (!categoryIds.add(id)) {
          throw BackupValidationException(
            BackupValidationErrorCode.duplicateId,
            'Duplicate category id: $id',
          );
        }
        final name = _requireNonEmptyString(row, 'name', context: ctx);
        final type = _requireEnumString(
          row,
          'type',
          _validCategoryTypes,
          context: ctx,
        );
        final icon = _requireNonEmptyString(row, 'icon', context: ctx);
        categories.add(
          CategoryModel(
            id: id,
            name: name,
            type: type,
            icon: icon,
          ),
        );
      }

      if (categories.isEmpty) {
        throw const BackupValidationException(
          BackupValidationErrorCode.invalidFieldValue,
          'Backup must contain at least 1 category.',
        );
      }

      // 7. Parse & validate transactions + FK integrity
      final transactions = <TransactionModel>[];
      final transactionIds = <String>{};
      for (var i = 0; i < transactionsList.length; i++) {
        final ctx = 'transactions[$i]';
        final row = _requireRowMap(transactionsList[i], ctx);
        final id = _requireNonEmptyString(row, 'id', context: ctx);
        if (!transactionIds.add(id)) {
          throw BackupValidationException(
            BackupValidationErrorCode.duplicateId,
            'Duplicate transaction id: $id',
          );
        }
        final type = _requireEnumString(
          row,
          'type',
          _validTransactionTypes,
          context: ctx,
        );
        final amount = _requireStrictInt(
          row,
          'amount',
          context: ctx,
          min: 1,
        );
        final accountId =
            _requireNonEmptyString(row, 'account_id', context: ctx);
        if (!accountIds.contains(accountId)) {
          throw BackupValidationException(
            BackupValidationErrorCode.brokenForeignKey,
            '$ctx.account_id "$accountId" does not exist in accounts.',
          );
        }
        // Safe fallback to null for older v1-v3 backups without destination_account_id
        final destinationAccountId = _optionalNullableNonEmptyString(
          row,
          'destination_account_id',
          context: ctx,
        );
        if (destinationAccountId != null) {
          if (!accountIds.contains(destinationAccountId)) {
            throw BackupValidationException(
              BackupValidationErrorCode.brokenForeignKey,
              '$ctx.destination_account_id "$destinationAccountId" does not exist in accounts.',
            );
          }
          if (destinationAccountId == accountId) {
            throw BackupValidationException(
              BackupValidationErrorCode.invalidFieldValue,
              '$ctx.destination_account_id cannot equal account_id ("$accountId").',
            );
          }
        }
        final pocketId =
            _optionalNullableNonEmptyString(row, 'pocket_id', context: ctx);
        if (pocketId != null && !pocketIds.contains(pocketId)) {
          throw BackupValidationException(
            BackupValidationErrorCode.brokenForeignKey,
            '$ctx.pocket_id "$pocketId" does not exist in pockets.',
          );
        }
        final categoryId =
            _requireNonEmptyString(row, 'category_id', context: ctx);
        if (!categoryIds.contains(categoryId)) {
          throw BackupValidationException(
            BackupValidationErrorCode.brokenForeignKey,
            '$ctx.category_id "$categoryId" does not exist in categories.',
          );
        }
        final merchantOrNote =
            _optionalNullableString(row, 'merchant_or_note', context: ctx);
        final note = _optionalNullableString(row, 'note', context: ctx);
        final location = _optionalNullableString(row, 'location', context: ctx);
        final isPrimaryIncome = _optionalStrictBoolWithDefault(
          row,
          'is_primary_income',
          defaultValue: false,
          context: ctx,
        );
        final timestamp = _requireStrictInt(row, 'timestamp', context: ctx);

        transactions.add(
          TransactionModel(
            id: id,
            type: type,
            amount: amount,
            accountId: accountId,
            destinationAccountId: destinationAccountId,
            pocketId: pocketId,
            categoryId: categoryId,
            merchantOrNote: merchantOrNote,
            note: note,
            location: location,
            isPrimaryIncome: isPrimaryIncome,
            timestamp: timestamp,
          ),
        );
      }

      // 8. Parse & validate receivable_participants + FK integrity
      final participants = <ReceivableParticipantModel>[];
      final participantIds = <String>{};
      for (var i = 0; i < participantsList.length; i++) {
        final ctx = 'receivable_participants[$i]';
        final row = _requireRowMap(participantsList[i], ctx);
        final id = _requireNonEmptyString(row, 'id', context: ctx);
        if (!participantIds.add(id)) {
          throw BackupValidationException(
            BackupValidationErrorCode.duplicateId,
            'Duplicate receivable_participant id: $id',
          );
        }
        final pocketId = _requireNonEmptyString(row, 'pocket_id', context: ctx);
        if (!pocketIds.contains(pocketId)) {
          throw BackupValidationException(
            BackupValidationErrorCode.brokenForeignKey,
            '$ctx.pocket_id "$pocketId" does not exist in pockets.',
          );
        }
        final name = _requireNonEmptyString(row, 'name', context: ctx);
        final shareAmount = _requireStrictInt(
          row,
          'share_amount',
          context: ctx,
          min: 0,
        );
        final paidAmount = _optionalStrictIntWithDefault(
          row,
          'paid_amount',
          defaultValue: 0,
          context: ctx,
          min: 0,
        );
        final isMe = _optionalStrictBoolWithDefault(
          row,
          'is_me',
          defaultValue: false,
          context: ctx,
        );
        final itemSummary =
            _optionalNullableString(row, 'item_summary', context: ctx);
        final createdAt = _requireStrictInt(row, 'created_at', context: ctx);

        participants.add(
          ReceivableParticipantModel(
            id: id,
            pocketId: pocketId,
            name: name,
            shareAmount: shareAmount,
            paidAmount: paidAmount,
            isMe: isMe,
            itemSummary: itemSummary,
            createdAt: createdAt,
          ),
        );
      }

      // 9. Parse & validate pocket_items + FK integrity (v6, optional for v1-v5 backups)
      final pocketItems = <PocketItemModel>[];
      final pocketItemIds = <String>{};
      for (var i = 0; i < pocketItemsList.length; i++) {
        final ctx = 'pocket_items[$i]';
        final row = _requireRowMap(pocketItemsList[i], ctx);
        final id = _requireNonEmptyString(row, 'id', context: ctx);
        if (!pocketItemIds.add(id)) {
          throw BackupValidationException(
            BackupValidationErrorCode.duplicateId,
            'Duplicate pocket_item id: $id',
          );
        }
        final pocketId = _requireNonEmptyString(row, 'pocket_id', context: ctx);
        if (!pocketIds.contains(pocketId)) {
          throw BackupValidationException(
            BackupValidationErrorCode.brokenForeignKey,
            '$ctx.pocket_id "$pocketId" does not exist in pockets.',
          );
        }
        final name = _requireNonEmptyString(row, 'name', context: ctx);
        final amount = _requireStrictInt(
          row,
          'amount',
          context: ctx,
          min: 0,
        );
        final lifespanValue = _optionalStrictIntWithDefault(
          row,
          'lifespan_value',
          defaultValue: 1,
          context: ctx,
          min: 1,
        );
        final lifespanUnit = _optionalEnumStringWithDefault(
          row,
          'lifespan_unit',
          _validBillingPeriodUnits,
          defaultValue: PocketModel.periodUnitMonth,
          context: ctx,
        );
        final lastRestockedAt = _requireStrictInt(
          row,
          'last_restocked_at',
          context: ctx,
        );
        final nextDueAt = _requireStrictInt(
          row,
          'next_due_at',
          context: ctx,
        );
        final isDueBilled = _optionalStrictBoolWithDefault(
          row,
          'is_due_billed',
          defaultValue: false,
          context: ctx,
        );
        final createdAt = _requireStrictInt(
          row,
          'created_at',
          context: ctx,
        );

        pocketItems.add(
          PocketItemModel(
            id: id,
            pocketId: pocketId,
            name: name,
            amount: amount,
            lifespanValue: lifespanValue,
            lifespanUnit: lifespanUnit,
            lastRestockedAt: lastRestockedAt,
            nextDueAt: nextDueAt,
            isDueBilled: isDueBilled,
            createdAt: createdAt,
          ),
        );
      }

      final payload = BackupPayload(
        formatVersion: formatVersion,
        schemaVersion: schemaVersion,
        exportedAtMs: exportedAtMs,
        exportedAtIso: exportedAtIso,
        cycleSettings: cycleSettings,
        accounts: accounts,
        pockets: pockets,
        categories: categories,
        transactions: transactions,
        receivableParticipants: participants,
        pocketItems: pocketItems,
      );

      return BackupValidationResult.valid(payload);
    } on BackupValidationException catch (e) {
      return BackupValidationResult.invalid(e.errorCode, e.detail);
    }
  }

  /// Memvalidasi dan memulihkan JSON string backup secara atomik.
  Future<BackupPreview> restoreFromJson(
    String jsonString, {
    @visibleForTesting Future<void> Function()? onBeforeBatchInsert,
  }) async {
    final result = validateBackupJson(jsonString);
    if (!result.isValid || result.payload == null) {
      throw BackupValidationException(
        result.errorCode ?? BackupValidationErrorCode.invalidJson,
        result.errorDetail ?? 'Invalid backup file.',
      );
    }
    await restoreFromBackup(
      result.payload!,
      onBeforeBatchInsert: onBeforeBatchInsert,
    );
    return result.payload!.preview;
  }

  /// Menimpa seluruh tabel database secara atomik dalam satu `db.transaction(...)`
  /// dengan urutan aman terhadap `PRAGMA foreign_keys = ON` dan `db.batch(...)`.
  Future<void> restoreFromBackup(
    BackupPayload payload, {
    @visibleForTesting Future<void> Function()? onBeforeBatchInsert,
  }) async {
    await db.transaction(() async {
      // 1. Delete children -> parents (aman terhadap PRAGMA foreign_keys = ON)
      await db.delete(db.pocketItems).go();
      await db.delete(db.receivableParticipants).go();
      await db.delete(db.transactions).go();
      await db.delete(db.pockets).go();
      await db.delete(db.categories).go();
      await db.delete(db.accounts).go();
      await db.delete(db.cycleSettings).go();

      if (onBeforeBatchInsert != null) {
        await onBeforeBatchInsert();
      }

      // 2. Insert parents -> children menggunakan db.batch(...) untuk performa tinggi
      await db.batch((batch) {
        batch.insert(
          db.cycleSettings,
          payload.cycleSettings.toCompanion(),
        );
        if (payload.accounts.isNotEmpty) {
          batch.insertAll(
            db.accounts,
            payload.accounts.map((a) => a.toCompanion()).toList(),
          );
        }
        if (payload.categories.isNotEmpty) {
          batch.insertAll(
            db.categories,
            payload.categories.map((c) => c.toCompanion()).toList(),
          );
        }
        if (payload.pockets.isNotEmpty) {
          batch.insertAll(
            db.pockets,
            payload.pockets.map((p) => p.toCompanion()).toList(),
          );
        }
        if (payload.transactions.isNotEmpty) {
          batch.insertAll(
            db.transactions,
            payload.transactions.map((t) => t.toCompanion()).toList(),
          );
        }
        if (payload.receivableParticipants.isNotEmpty) {
          batch.insertAll(
            db.receivableParticipants,
            payload.receivableParticipants.map((r) => r.toCompanion()).toList(),
          );
        }
        if (payload.pocketItems.isNotEmpty) {
          batch.insertAll(
            db.pocketItems,
            payload.pocketItems.map((i) => i.toCompanion()).toList(),
          );
        }
      });
    });
  }

  // ===========================================================================
  // STRICT PARSING HELPERS
  // ===========================================================================

  List<dynamic> _requireTableList(Map<String, dynamic> data, String tableName) {
    if (!data.containsKey(tableName) || data[tableName] is! List<dynamic>) {
      throw BackupValidationException(
        BackupValidationErrorCode.missingTable,
        'Missing or invalid table array: "$tableName".',
      );
    }
    return data[tableName] as List<dynamic>;
  }

  Map<String, dynamic> _requireRowMap(dynamic raw, String context) {
    if (raw is! Map<String, dynamic>) {
      throw BackupValidationException(
        BackupValidationErrorCode.invalidRowStructure,
        '$context must be a JSON object.',
      );
    }
    return raw;
  }

  int _requireStrictInt(
    Map<String, dynamic> map,
    String key, {
    required String context,
    int? min,
  }) {
    final raw = map[key];
    if (raw is! int) {
      throw BackupValidationException(
        BackupValidationErrorCode.invalidIntegerValue,
        '$context.$key must be an integer (got ${raw.runtimeType}).',
      );
    }
    if (min != null && raw < min) {
      throw BackupValidationException(
        BackupValidationErrorCode.invalidFieldValue,
        '$context.$key must be >= $min (got $raw).',
      );
    }
    return raw;
  }

  int _optionalStrictIntWithDefault(
    Map<String, dynamic> map,
    String key, {
    required int defaultValue,
    required String context,
    int? min,
  }) {
    if (!map.containsKey(key)) return defaultValue;
    return _requireStrictInt(map, key, context: context, min: min);
  }

  int? _optionalNullableStrictInt(
    Map<String, dynamic> map,
    String key, {
    required String context,
  }) {
    if (!map.containsKey(key) || map[key] == null) return null;
    return _requireStrictInt(map, key, context: context);
  }

  bool _requireStrictBool(
    Map<String, dynamic> map,
    String key, {
    required String context,
  }) {
    final raw = map[key];
    if (raw is! bool) {
      throw BackupValidationException(
        BackupValidationErrorCode.invalidFieldValue,
        '$context.$key must be a boolean.',
      );
    }
    return raw;
  }

  bool _optionalStrictBoolWithDefault(
    Map<String, dynamic> map,
    String key, {
    required bool defaultValue,
    required String context,
  }) {
    if (!map.containsKey(key)) return defaultValue;
    return _requireStrictBool(map, key, context: context);
  }

  String _requireNonEmptyString(
    Map<String, dynamic> map,
    String key, {
    required String context,
  }) {
    final raw = map[key];
    if (raw is! String || raw.trim().isEmpty) {
      throw BackupValidationException(
        BackupValidationErrorCode.invalidFieldValue,
        '$context.$key must be a non-empty string.',
      );
    }
    return raw;
  }

  String _requireEnumString(
    Map<String, dynamic> map,
    String key,
    Set<String> allowedValues, {
    required String context,
  }) {
    final value = _requireNonEmptyString(map, key, context: context);
    if (!allowedValues.contains(value)) {
      throw BackupValidationException(
        BackupValidationErrorCode.invalidFieldValue,
        '$context.$key has unsupported value "$value".',
      );
    }
    return value;
  }

  String _optionalEnumStringWithDefault(
    Map<String, dynamic> map,
    String key,
    Set<String> allowedValues, {
    required String defaultValue,
    required String context,
  }) {
    if (!map.containsKey(key)) return defaultValue;
    return _requireEnumString(map, key, allowedValues, context: context);
  }

  String? _optionalNullableString(
    Map<String, dynamic> map,
    String key, {
    required String context,
  }) {
    if (!map.containsKey(key) || map[key] == null) return null;
    final raw = map[key];
    if (raw is! String) {
      throw BackupValidationException(
        BackupValidationErrorCode.invalidFieldValue,
        '$context.$key must be a string or null.',
      );
    }
    return raw;
  }

  String? _optionalNullableNonEmptyString(
    Map<String, dynamic> map,
    String key, {
    required String context,
  }) {
    final raw = _optionalNullableString(map, key, context: context);
    if (raw == null) return null;
    if (raw.trim().isEmpty) {
      throw BackupValidationException(
        BackupValidationErrorCode.invalidFieldValue,
        '$context.$key cannot be blank when non-null.',
      );
    }
    return raw;
  }
}
