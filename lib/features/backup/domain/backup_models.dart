import '../../../core/models/account_model.dart';
import '../../../core/models/category_model.dart';
import '../../../core/models/cycle_settings_model.dart';
import '../../../core/models/pocket_item_model.dart';
import '../../../core/models/pocket_model.dart';
import '../../../core/models/receivable_participant_model.dart';
import '../../../core/models/transaction_model.dart';

enum BackupValidationErrorCode {
  invalidJson,
  invalidApp,
  unsupportedFormatVersion,
  unsupportedSchemaVersion,
  invalidMetadata,
  missingTable,
  invalidRowStructure,
  invalidIntegerValue,
  invalidFieldValue,
  duplicateId,
  brokenForeignKey,
}

class BackupPreview {
  final int exportedAtMs;
  final String exportedAtIso;
  final int formatVersion;
  final int schemaVersion;
  final int accountCount;
  final int pocketCount;
  final int categoryCount;
  final int transactionCount;
  final int receivableParticipantCount;
  final int pocketItemCount;

  const BackupPreview({
    required this.exportedAtMs,
    required this.exportedAtIso,
    required this.formatVersion,
    required this.schemaVersion,
    required this.accountCount,
    required this.pocketCount,
    required this.categoryCount,
    required this.transactionCount,
    required this.receivableParticipantCount,
    this.pocketItemCount = 0,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is BackupPreview &&
          runtimeType == other.runtimeType &&
          exportedAtMs == other.exportedAtMs &&
          exportedAtIso == other.exportedAtIso &&
          formatVersion == other.formatVersion &&
          schemaVersion == other.schemaVersion &&
          accountCount == other.accountCount &&
          pocketCount == other.pocketCount &&
          categoryCount == other.categoryCount &&
          transactionCount == other.transactionCount &&
          receivableParticipantCount == other.receivableParticipantCount &&
          pocketItemCount == other.pocketItemCount;

  @override
  int get hashCode =>
      exportedAtMs.hashCode ^
      exportedAtIso.hashCode ^
      formatVersion.hashCode ^
      schemaVersion.hashCode ^
      accountCount.hashCode ^
      pocketCount.hashCode ^
      categoryCount.hashCode ^
      transactionCount.hashCode ^
      receivableParticipantCount.hashCode ^
      pocketItemCount.hashCode;
}

class BackupPayload {
  final int formatVersion;
  final int schemaVersion;
  final int exportedAtMs;
  final String exportedAtIso;
  final CycleSettingsModel cycleSettings;
  final List<AccountModel> accounts;
  final List<PocketModel> pockets;
  final List<CategoryModel> categories;
  final List<TransactionModel> transactions;
  final List<ReceivableParticipantModel> receivableParticipants;
  final List<PocketItemModel> pocketItems;

  const BackupPayload({
    required this.formatVersion,
    required this.schemaVersion,
    required this.exportedAtMs,
    required this.exportedAtIso,
    required this.cycleSettings,
    required this.accounts,
    required this.pockets,
    required this.categories,
    required this.transactions,
    required this.receivableParticipants,
    this.pocketItems = const [],
  });

  BackupPreview get preview => BackupPreview(
        exportedAtMs: exportedAtMs,
        exportedAtIso: exportedAtIso,
        formatVersion: formatVersion,
        schemaVersion: schemaVersion,
        accountCount: accounts.length,
        pocketCount: pockets.length,
        categoryCount: categories.length,
        transactionCount: transactions.length,
        receivableParticipantCount: receivableParticipants.length,
        pocketItemCount: pocketItems.length,
      );
}

class BackupValidationResult {
  final bool isValid;
  final BackupPayload? payload;
  final BackupPreview? preview;
  final BackupValidationErrorCode? errorCode;
  final String? errorDetail;

  const BackupValidationResult._({
    required this.isValid,
    this.payload,
    this.preview,
    this.errorCode,
    this.errorDetail,
  });

  factory BackupValidationResult.valid(BackupPayload payload) {
    return BackupValidationResult._(
      isValid: true,
      payload: payload,
      preview: payload.preview,
    );
  }

  factory BackupValidationResult.invalid(
    BackupValidationErrorCode errorCode,
    String errorDetail,
  ) {
    return BackupValidationResult._(
      isValid: false,
      errorCode: errorCode,
      errorDetail: errorDetail,
    );
  }
}

class BackupValidationException implements Exception {
  final BackupValidationErrorCode errorCode;
  final String detail;

  const BackupValidationException(this.errorCode, this.detail);

  @override
  String toString() => 'BackupValidationException($errorCode: $detail)';
}
