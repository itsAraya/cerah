import 'dart:math';

import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:uuid/uuid.dart';

import '../database/app_database.dart';
import '../database/database_mappers.dart';
import '../database/database_seeder.dart';
import '../engine/recalculation_engine.dart';
import '../models/account_model.dart';
import '../models/category_model.dart';
import '../models/cycle_settings_model.dart';
import '../models/pocket_item_model.dart';
import '../models/pocket_model.dart';
import '../models/receivable_participant_model.dart';
import '../models/transaction_model.dart';

class AccountReconciliationResult {
  final AccountModel updatedAccount;
  final int previousBalance;
  final int actualBalance;
  final int delta;
  final bool recordedTransaction;
  final String? transactionId;
  final String? syncedPayLaterPocketId;

  const AccountReconciliationResult({
    required this.updatedAccount,
    required this.previousBalance,
    required this.actualBalance,
    required this.delta,
    required this.recordedTransaction,
    this.transactionId,
    this.syncedPayLaterPocketId,
  });
}

enum AccountDeleteBlockReason {
  hasTransactions,
  onlyLiquidAccount,
  isDefaultLiquidAccount,
}

class AccountDeleteBlockedException implements Exception {
  final AccountDeleteBlockReason reason;
  final int transactionCount;

  const AccountDeleteBlockedException({
    required this.reason,
    this.transactionCount = 0,
  });

  @override
  String toString() =>
      'AccountDeleteBlockedException(reason: $reason, transactionCount: $transactionCount)';
}

class TransactionDeleteResult {
  final TransactionModel deletedTransaction;
  final bool wasLegacyTransferWithoutDestination;
  final bool wasPrimaryIncome;

  const TransactionDeleteResult({
    required this.deletedTransaction,
    required this.wasLegacyTransferWithoutDestination,
    required this.wasPrimaryIncome,
  });
}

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
    List<String> restockPocketItemIds = const [],
    List<String> settleReceivableParticipantIds = const [],
  }) async {
    if (transaction.amount <= 0) {
      throw ArgumentError('Nominal transaksi harus lebih besar dari 0');
    }

    await db.transaction(() async {
      var effectiveTransaction = await _normalizeTransactionInTx(
        transaction,
        destinationAccountIdOverride: destinationAccountId,
        allowNullTransferDestination: false,
      );

      // Pastikan transaksi EXPENSE pada akun LIABILITY selalu tertaut ke pocket
      // INSTALLMENT_RESERVE aktif (auto-buat Cadangan PayLater bila belum ada)
      // agar riwayat belanja PayLater tampil lengkap pada detail pocket PayLater.
      if (effectiveTransaction.type == 'EXPENSE') {
        final sourceAccount = await (db.select(db.accounts)
              ..where((a) => a.id.equals(effectiveTransaction.accountId)))
            .getSingleOrNull();
        if (sourceAccount != null && sourceAccount.type == 'LIABILITY') {
          final reservePocket = await _ensureActivePayLaterPocketInTx();
          if (effectiveTransaction.pocketId == null) {
            effectiveTransaction = effectiveTransaction.copyWith(
              pocketId: reservePocket.id,
            );
          }
        }
      }

      // 1. Simpan baris transaksi ke tabel database
      await db.into(db.transactions).insert(effectiveTransaction.toCompanion());

      // 2. Terapkan dampak saldo akun, alokasi pocket, dan siklus
      await _applyTransactionEffectsInTx(effectiveTransaction);

      // 3. Jika user memilih item rincian pocket yang dibeli pada transaksi EXPENSE ini,
      // otomatis tandai Sudah Dibeli (reset masa pakai & kurangi tagihan jatuh tempo
      // pada target_amount + lepaskan selisih hemat dari allocated_amount tanpa double-deduction).
      if (effectiveTransaction.type == 'EXPENSE' &&
          effectiveTransaction.pocketId != null &&
          restockPocketItemIds.isNotEmpty) {
        final targetPocketId = effectiveTransaction.pocketId!;
        var totalBilledRestocked = 0;

        for (final itemId in restockPocketItemIds.toSet()) {
          final itemRow = await (db.select(db.pocketItems)
                ..where((pi) => pi.id.equals(itemId)))
              .getSingleOrNull();
          if (itemRow == null || itemRow.pocketId != targetPocketId) continue;
          final item = itemRow.toModel();

          final nextDue = PocketItemModel.computeNextDueAt(
            fromTimestampMs: effectiveTransaction.timestamp,
            lifespanValue: item.lifespanValue,
            lifespanUnit: item.lifespanUnit,
          );
          await (db.update(db.pocketItems)
                ..where((pi) => pi.id.equals(item.id)))
              .write(
            PocketItemsCompanion(
              lastRestockedAt: Value(effectiveTransaction.timestamp),
              nextDueAt: Value(nextDue),
              isDueBilled: const Value(false),
            ),
          );
          if (item.isDueBilled && item.amount > 0) {
            totalBilledRestocked += item.amount;
          }
        }

        if (totalBilledRestocked > 0) {
          final pocketRow = await (db.select(db.pockets)
                ..where((p) => p.id.equals(targetPocketId)))
              .getSingleOrNull();
          if (pocketRow != null) {
            // allocatedAmount sudah dikurangi sebesar effectiveTransaction.amount
            // pada langkah 2; jika estimasi item jatuh tempo lebih besar dari harga beli
            // aktual, lepaskan selisih hematnya agar saldo terkunci tetap akurat.
            final surplusLocked =
                max(0, totalBilledRestocked - effectiveTransaction.amount);
            await (db.update(db.pockets)
                  ..where((p) => p.id.equals(pocketRow.id)))
                .write(
              PocketsCompanion(
                targetAmount: Value(
                  max(0, pocketRow.targetAmount - totalBilledRestocked),
                ),
                allocatedAmount: Value(
                  max(0, pocketRow.allocatedAmount - surplusLocked),
                ),
              ),
            );
          }
        }
      }

      // 4. Jika user mencatat INCOME pelunasan piutang Split Bill dan memilih
      // anggota yang membayar, distribusikan nominal pemasukan ke `paid_amount`
      // peserta terpilih secara atomik (tanpa double-deduction pada pocket/akun).
      if (effectiveTransaction.type == 'INCOME' &&
          effectiveTransaction.pocketId != null &&
          settleReceivableParticipantIds.isNotEmpty) {
        final targetPocketId = effectiveTransaction.pocketId!;
        var remainingPayment = effectiveTransaction.amount;
        for (final participantId in settleReceivableParticipantIds.toSet()) {
          if (remainingPayment <= 0) break;
          final row = await (db.select(db.receivableParticipants)
                ..where((rp) => rp.id.equals(participantId)))
              .getSingleOrNull();
          if (row == null || row.pocketId != targetPocketId || row.isMe) {
            continue;
          }
          final participant = row.toModel();
          final owed = participant.remainingAmount;
          if (owed <= 0) continue;
          final applied = min(remainingPayment, owed);
          await (db.update(db.receivableParticipants)
                ..where((rp) => rp.id.equals(participant.id)))
              .write(
            ReceivableParticipantsCompanion(
              paidAmount: Value(participant.paidAmount + applied),
            ),
          );
          remainingPayment -= applied;
        }
      }
    });
  }

  /// Menghapus transaksi secara atomik dan me-rollback seluruh dampaknya pada
  /// saldo akun & alokasi pocket (100% `int` murni).
  Future<TransactionDeleteResult> deleteTransaction(
    String transactionId, {
    @visibleForTesting Future<void> Function()? onBeforeDeleteRowInTx,
  }) async {
    return await db.transaction<TransactionDeleteResult>(() async {
      final existingRow = await (db.select(db.transactions)
            ..where((t) => t.id.equals(transactionId)))
          .getSingleOrNull();
      if (existingRow == null) {
        throw StateError('Transaksi $transactionId tidak ditemukan');
      }
      final existing = existingRow.toModel();

      await _rollbackTransactionInTx(existing);

      if (onBeforeDeleteRowInTx != null) {
        await onBeforeDeleteRowInTx();
      }

      await (db.delete(db.transactions)
            ..where((t) => t.id.equals(transactionId)))
          .go();

      return TransactionDeleteResult(
        deletedTransaction: existing,
        wasLegacyTransferWithoutDestination:
            existing.type == 'TRANSFER' &&
            existing.destinationAccountId == null &&
            !existing.isBalanceAdjustment,
        wasPrimaryIncome: existing.isPrimaryIncome,
      );
    });
  }

  /// Memperbarui transaksi secara atomik (rollback transaksi lama + terapkan
  /// transaksi baru dalam satu `db.transaction`, 100% `int` murni).
  Future<void> updateTransaction(
    TransactionModel updatedTransaction, {
    String? destinationAccountId,
    @visibleForTesting Future<void> Function()? onBeforeApplyInTx,
  }) async {
    if (updatedTransaction.amount <= 0) {
      throw ArgumentError('Nominal transaksi harus lebih besar dari 0');
    }

    await db.transaction(() async {
      final existingRow = await (db.select(db.transactions)
            ..where((t) => t.id.equals(updatedTransaction.id)))
          .getSingleOrNull();
      if (existingRow == null) {
        throw StateError('Transaksi ${updatedTransaction.id} tidak ditemukan');
      }
      final existing = existingRow.toModel();

      final isNullDestinationTransfer =
          existing.type == 'TRANSFER' && existing.destinationAccountId == null;

      final effectiveUpdated = await _normalizeTransactionInTx(
        updatedTransaction,
        destinationAccountIdOverride: destinationAccountId,
        allowNullTransferDestination: isNullDestinationTransfer,
      );

      // 1. Rollback penuh efek transaksi lama
      await _rollbackTransactionInTx(existing);

      if (onBeforeApplyInTx != null) {
        await onBeforeApplyInTx();
      }

      // 2. Terapkan efek transaksi baru:
      // Anti-Double-Cut: jika transaksi lama adalah Pemasukan Utama dan tetap
      // menjadi Pemasukan Utama setelah diedit, perbarui saldo akun tujuan saja
      // tanpa memicu ulang calculateObligationCuts ataupun me-reset siklus.
      final preservePrimaryIncomeWithoutRecut =
          existing.isPrimaryIncome &&
          effectiveUpdated.type == 'INCOME' &&
          effectiveUpdated.isPrimaryIncome;

      if (preservePrimaryIncomeWithoutRecut) {
        final targetAccountRow = await (db.select(db.accounts)
              ..where((a) => a.id.equals(effectiveUpdated.accountId)))
            .getSingleOrNull();
        if (targetAccountRow == null) {
          throw StateError(
            'Account ${effectiveUpdated.accountId} tidak ditemukan',
          );
        }
        if (targetAccountRow.type != 'LIQUID') {
          throw ArgumentError(
            'Pemasukan harus menggunakan akun bertipe LIQUID (${effectiveUpdated.accountId})',
          );
        }
        await (db.update(db.accounts)
              ..where((a) => a.id.equals(targetAccountRow.id)))
            .write(
          AccountsCompanion(
            balance: Value(targetAccountRow.balance + effectiveUpdated.amount),
          ),
        );
      } else if (existing.isBalanceAdjustment &&
          await _tryApplyLiabilityAdjustmentInTx(effectiveUpdated)) {
        // Transaksi penyesuaian saldo akun LIABILITY (EXPENSE naik utang /
        // TRANSFER tanpa tujuan turun utang) memperbarui saldo utang saja tanpa
        // memutasi pocket INSTALLMENT_RESERVE.
      } else {
        await _applyTransactionEffectsInTx(effectiveUpdated);
      }

      // 3. Perbarui baris transaksi pada tabel transactions
      await (db.update(db.transactions)
            ..where((t) => t.id.equals(existing.id)))
          .write(effectiveUpdated.toCompanion());
    });
  }

  /// Menerapkan transaksi penyesuaian saldo khusus akun `LIABILITY` secara simetris
  /// dengan `reconcileAccountBalance`. Bila transaksi tertaut ke pocket
  /// `INSTALLMENT_RESERVE` (`tx.pocketId != null`), ikut memutasi `allocatedAmount`
  /// pocket tersebut; jika `pocketId == null`, hanya mengubah `accounts.balance`.
  Future<bool> _tryApplyLiabilityAdjustmentInTx(
    TransactionModel tx,
  ) async {
    final targetAccountRow = await (db.select(db.accounts)
          ..where((a) => a.id.equals(tx.accountId)))
        .getSingleOrNull();
    if (targetAccountRow == null || targetAccountRow.type != 'LIABILITY') {
      return false;
    }

    if (tx.type == 'EXPENSE') {
      await (db.update(db.accounts)
            ..where((a) => a.id.equals(targetAccountRow.id)))
          .write(
        AccountsCompanion(
          balance: Value(targetAccountRow.balance + tx.amount),
        ),
      );
      if (tx.pocketId != null) {
        final pocketRow = await (db.select(db.pockets)
              ..where((p) => p.id.equals(tx.pocketId!)))
            .getSingleOrNull();
        if (pocketRow != null &&
            pocketRow.behaviorType == PocketModel.behaviorInstallmentReserve) {
          await (db.update(db.pockets)
                ..where((p) => p.id.equals(pocketRow.id)))
              .write(
            PocketsCompanion(
              allocatedAmount: Value(pocketRow.allocatedAmount + tx.amount),
            ),
          );
        }
      }
      return true;
    }

    if (tx.type == 'TRANSFER' && tx.destinationAccountId == null) {
      await (db.update(db.accounts)
            ..where((a) => a.id.equals(targetAccountRow.id)))
          .write(
        AccountsCompanion(
          balance: Value(max(0, targetAccountRow.balance - tx.amount)),
        ),
      );
      if (tx.pocketId != null) {
        final pocketRow = await (db.select(db.pockets)
              ..where((p) => p.id.equals(tx.pocketId!)))
            .getSingleOrNull();
        if (pocketRow != null &&
            pocketRow.behaviorType == PocketModel.behaviorInstallmentReserve) {
          await (db.update(db.pockets)
                ..where((p) => p.id.equals(pocketRow.id)))
              .write(
            PocketsCompanion(
              allocatedAmount: Value(
                max(0, pocketRow.allocatedAmount - tx.amount),
              ),
            ),
          );
        }
      }
      return true;
    }

    return false;
  }

  /// Memastikan terdapat minimal 1 pocket aktif bertipe `INSTALLMENT_RESERVE`.
  /// Jika belum ada, mengaktifkan kembali `pocket_cadangan_paylater` (jika ada)
  /// atau membuatnya otomatis di dalam transaksi aktif.
  Future<PocketModel> _ensureActivePayLaterPocketInTx() async {
    final allPockets =
        (await db.select(db.pockets).get()).map((p) => p.toModel()).toList();
    for (final p in allPockets) {
      if (p.isActive && p.behaviorType == PocketModel.behaviorInstallmentReserve) {
        return p;
      }
    }

    const fallbackId = 'pocket_cadangan_paylater';
    for (final p in allPockets) {
      if (p.id == fallbackId) {
        final reactivated = p.copyWith(isActive: true, isCompleted: false);
        await (db.update(db.pockets)..where((row) => row.id.equals(fallbackId)))
            .write(reactivated.toCompanion());
        return reactivated;
      }
    }

    const newReservePocket = PocketModel(
      id: fallbackId,
      name: 'Cadangan PayLater',
      icon: 'credit_card',
      behaviorType: PocketModel.behaviorInstallmentReserve,
      targetAmount: 0,
      allocatedAmount: 0,
      allocationRule: 'AUTO_BY_CYCLE',
      customSplitValue: 0,
      isActive: true,
    );
    await db.into(db.pockets).insert(newReservePocket.toCompanion());
    return newReservePocket;
  }

  Future<TransactionModel> _normalizeTransactionInTx(
    TransactionModel transaction, {
    String? destinationAccountIdOverride,
    required bool allowNullTransferDestination,
  }) async {
    if (transaction.type == 'TRANSFER') {
      final rawDest =
          destinationAccountIdOverride ?? transaction.destinationAccountId;
      final trimmedDest = rawDest?.trim();
      final resolvedDestId =
          (trimmedDest != null && trimmedDest.isNotEmpty) ? trimmedDest : null;

      if (resolvedDestId == null && !allowNullTransferDestination) {
        throw ArgumentError(
          'Transaksi TRANSFER wajib memiliki akun tujuan (destinationAccountId)',
        );
      }
      if (resolvedDestId != null && resolvedDestId == transaction.accountId) {
        throw ArgumentError(
          'Akun asal dan akun tujuan transfer tidak boleh sama',
        );
      }

      return transaction.copyWith(
        destinationAccountId: resolvedDestId,
        clearDestinationAccountId: resolvedDestId == null,
        isPrimaryIncome: false,
      );
    }

    var normalized = transaction.copyWith(clearDestinationAccountId: true);
    if (normalized.type == 'INCOME' && normalized.pocketId != null) {
      final pocketRow = await (db.select(db.pockets)
            ..where((p) => p.id.equals(normalized.pocketId!)))
          .getSingleOrNull();
      if (pocketRow != null &&
          pocketRow.behaviorType == PocketModel.behaviorDebtReceivable &&
          normalized.isPrimaryIncome) {
        normalized = normalized.copyWith(isPrimaryIncome: false);
      }
    }
    return normalized;
  }

  Future<void> _applyTransactionEffectsInTx(
    TransactionModel effectiveTransaction,
  ) async {
    if (effectiveTransaction.type == 'TRANSFER') {
      // Transaksi Transfer: dari akun sumber (liquid) ke tujuan (liquid / liability)
      final sourceRow = await (db.select(db.accounts)
            ..where((a) => a.id.equals(effectiveTransaction.accountId)))
          .getSingle();
      final source = sourceRow.toModel();
      final updatedSourceBalance = source.type == 'LIABILITY'
          ? max(0, source.balance - effectiveTransaction.amount)
          : source.balance - effectiveTransaction.amount;
      await (db.update(db.accounts)..where((a) => a.id.equals(source.id)))
          .write(
        AccountsCompanion(
          balance: Value(updatedSourceBalance),
        ),
      );

      final destAccountId = effectiveTransaction.destinationAccountId;
      if (destAccountId != null) {
        final destRow = await (db.select(db.accounts)
              ..where((a) => a.id.equals(destAccountId)))
            .getSingle();
        final dest = destRow.toModel();
        if (dest.type == 'LIABILITY') {
          // Pelunasan utang: kurangi utang berjalan (clamp ke 0)
          await (db.update(db.accounts)..where((a) => a.id.equals(dest.id)))
              .write(
            AccountsCompanion(
              balance: Value(max(0, dest.balance - effectiveTransaction.amount)),
            ),
          );
        } else {
          // Transfer antar rekening liquid: tambah saldo tujuan
          await (db.update(db.accounts)..where((a) => a.id.equals(dest.id)))
              .write(
            AccountsCompanion(
              balance: Value(dest.balance + effectiveTransaction.amount),
            ),
          );
        }
      }

      // Jika pelunasan didanai dari pocket khusus (misal Cadangan PayLater)
      if (effectiveTransaction.pocketId != null) {
        final pocketRow = await (db.select(db.pockets)
              ..where((p) => p.id.equals(effectiveTransaction.pocketId!)))
            .getSingle();
        final pocket = pocketRow.toModel();
        await (db.update(db.pockets)..where((p) => p.id.equals(pocket.id)))
            .write(
          PocketsCompanion(
            allocatedAmount: Value(
              max(0, pocket.allocatedAmount - effectiveTransaction.amount),
            ),
          ),
        );
      }
      return;
    }

    // INCOME atau EXPENSE: delegasikan ke RecalculationEngine untuk akurasi invarian
    final currentAccounts =
        (await db.select(db.accounts).get()).map((a) => a.toModel()).toList();
    var currentPockets =
        (await db.select(db.pockets).get()).map((p) => p.toModel()).toList();
    final currentCycle =
        (await db.select(db.cycleSettings).get()).first.toModel();

    // Fallback PayLater (EC-07): jika pengeluaran memakai akun LIABILITY dan
    // belum ada pocket aktif bertipe INSTALLMENT_RESERVE, buat otomatis secara atomik.
    if (effectiveTransaction.type == 'EXPENSE') {
      final sourceAccount = currentAccounts.firstWhere(
        (a) => a.id == effectiveTransaction.accountId,
        orElse: () =>
            throw StateError('Account ${effectiveTransaction.accountId} not found'),
      );
      if (sourceAccount.type == 'LIABILITY') {
        final hasActiveReserve = currentPockets.any(
          (p) => p.isActive && p.behaviorType == 'INSTALLMENT_RESERVE',
        );
        if (!hasActiveReserve) {
          const fallbackId = 'pocket_cadangan_paylater';
          final existingIndex =
              currentPockets.indexWhere((p) => p.id == fallbackId);
          if (existingIndex != -1) {
            final reactivated = currentPockets[existingIndex].copyWith(
              isActive: true,
              isCompleted: false,
            );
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
      await (db.update(db.cycleSettings)
            ..where((c) => c.id.equals(result.cycleSettings.id)))
          .write(result.cycleSettings.toCompanion());
    }

    // Update accounts
    for (final acc in result.accounts) {
      await (db.update(db.accounts)..where((a) => a.id.equals(acc.id)))
          .write(acc.toCompanion());
    }

    // Update pockets
    for (final pock in result.pockets) {
      await (db.update(db.pockets)..where((p) => p.id.equals(pock.id)))
          .write(pock.toCompanion());
    }
  }

  /// Me-rollback dampak saldo akun & alokasi pocket dari [existing] secara
  /// atomik (wajib dipanggil di dalam `db.transaction`).
  Future<void> _rollbackTransactionInTx(TransactionModel existing) async {
    final sourceRow = await (db.select(db.accounts)
          ..where((a) => a.id.equals(existing.accountId)))
        .getSingleOrNull();
    if (sourceRow == null) {
      throw StateError('Account ${existing.accountId} tidak ditemukan');
    }
    final source = sourceRow.toModel();

    if (existing.type == 'EXPENSE') {
      if (source.type == 'LIQUID') {
        await (db.update(db.accounts)..where((a) => a.id.equals(source.id)))
            .write(
          AccountsCompanion(balance: Value(source.balance + existing.amount)),
        );

        if (existing.pocketId != null) {
          final pocketRow = await (db.select(db.pockets)
                ..where((p) => p.id.equals(existing.pocketId!)))
              .getSingleOrNull();
          if (pocketRow != null) {
            final pocket = pocketRow.toModel();
            if (pocket.behaviorType == PocketModel.behaviorDebtReceivable) {
              await (db.update(db.pockets)
                    ..where((p) => p.id.equals(pocket.id)))
                  .write(
                PocketsCompanion(
                  allocatedAmount: Value(
                    max(0, pocket.allocatedAmount - existing.amount),
                  ),
                ),
              );
            } else if (pocket.behaviorType == PocketModel.behaviorDebtPayable) {
              await (db.update(db.pockets)
                    ..where((p) => p.id.equals(pocket.id)))
                  .write(
                PocketsCompanion(
                  allocatedAmount: Value(
                    pocket.allocatedAmount + existing.amount,
                  ),
                  targetAmount: Value(pocket.targetAmount + existing.amount),
                ),
              );
            } else {
              await (db.update(db.pockets)
                    ..where((p) => p.id.equals(pocket.id)))
                  .write(
                PocketsCompanion(
                  allocatedAmount: Value(
                    pocket.allocatedAmount + existing.amount,
                  ),
                ),
              );
            }
          }
        }
      } else {
        // EXPENSE pada akun LIABILITY (PayLater):
        // Cermin 1-to-1 dari RecalculationEngine.processTransaction:
        // kurangi utang akun (min 0) & kurangi allocatedAmount seluruh pocket
        // INSTALLMENT_RESERVE aktif (min 0) — KECUALI untuk transaksi
        // penyesuaian saldo (tx_adj_...) yang memang tidak pernah menambah
        // pocket INSTALLMENT_RESERVE saat dibuat.
        await (db.update(db.accounts)..where((a) => a.id.equals(source.id)))
            .write(
          AccountsCompanion(
            balance: Value(max(0, source.balance - existing.amount)),
          ),
        );

        if (!existing.isBalanceAdjustment) {
          final activeReserveRows = await (db.select(db.pockets)
                ..where(
                  (p) =>
                      p.isActive.equals(true) &
                      p.behaviorType.equals(
                        PocketModel.behaviorInstallmentReserve,
                      ),
                ))
              .get();
          final rolledBackIds = <String>{};
          for (final row in activeReserveRows) {
            final pocket = row.toModel();
            rolledBackIds.add(pocket.id);
            await (db.update(db.pockets)..where((p) => p.id.equals(pocket.id)))
                .write(
              PocketsCompanion(
                allocatedAmount: Value(
                  max(0, pocket.allocatedAmount - existing.amount),
                ),
              ),
            );
          }

          if (existing.pocketId != null &&
              !rolledBackIds.contains(existing.pocketId)) {
            final explicitRow = await (db.select(db.pockets)
                  ..where((p) => p.id.equals(existing.pocketId!)))
                .getSingleOrNull();
            if (explicitRow != null &&
                explicitRow.behaviorType ==
                    PocketModel.behaviorInstallmentReserve) {
              await (db.update(db.pockets)
                    ..where((p) => p.id.equals(explicitRow.id)))
                  .write(
                PocketsCompanion(
                  allocatedAmount: Value(
                    max(0, explicitRow.allocatedAmount - existing.amount),
                  ),
                ),
              );
            }
          }
        } else if (existing.pocketId != null) {
          // Transaksi penyesuaian PayLater yang disinkronkan ke pocket
          // INSTALLMENT_RESERVE harus ikut di-rollback secara simetris.
          final syncedRow = await (db.select(db.pockets)
                ..where((p) => p.id.equals(existing.pocketId!)))
              .getSingleOrNull();
          if (syncedRow != null &&
              syncedRow.behaviorType ==
                  PocketModel.behaviorInstallmentReserve) {
            await (db.update(db.pockets)
                  ..where((p) => p.id.equals(syncedRow.id)))
                .write(
              PocketsCompanion(
                allocatedAmount: Value(
                  max(0, syncedRow.allocatedAmount - existing.amount),
                ),
              ),
            );
          }
        }
      }
      return;
    }

    if (existing.type == 'INCOME') {
      await (db.update(db.accounts)..where((a) => a.id.equals(source.id)))
          .write(
        AccountsCompanion(balance: Value(source.balance - existing.amount)),
      );

      if (existing.pocketId != null) {
        final pocketRow = await (db.select(db.pockets)
              ..where((p) => p.id.equals(existing.pocketId!)))
            .getSingleOrNull();
        if (pocketRow != null &&
            pocketRow.behaviorType == PocketModel.behaviorDebtReceivable) {
          await (db.update(db.pockets)
                ..where((p) => p.id.equals(pocketRow.id)))
              .write(
            PocketsCompanion(
              allocatedAmount: Value(
                pocketRow.allocatedAmount + existing.amount,
              ),
            ),
          );
        }
      }
      // Catatan: untuk isPrimaryIncome == true, cycle_settings dan potongan
      // pocket kewajiban otomatis tidak diubah secara liar agar tidak merusak
      // pocket yang mungkin telah dibelanjakan atau ter-cap sebelumnya.
      return;
    }

    if (existing.type == 'TRANSFER') {
      await (db.update(db.accounts)..where((a) => a.id.equals(source.id)))
          .write(
        AccountsCompanion(balance: Value(source.balance + existing.amount)),
      );

      if (existing.destinationAccountId != null) {
        final destRow = await (db.select(db.accounts)
              ..where((a) => a.id.equals(existing.destinationAccountId!)))
            .getSingleOrNull();
        if (destRow != null) {
          final dest = destRow.toModel();
          if (dest.type == 'LIABILITY') {
            await (db.update(db.accounts)..where((a) => a.id.equals(dest.id)))
                .write(
              AccountsCompanion(
                balance: Value(dest.balance + existing.amount),
              ),
            );
          } else {
            await (db.update(db.accounts)..where((a) => a.id.equals(dest.id)))
                .write(
              AccountsCompanion(
                balance: Value(dest.balance - existing.amount),
              ),
            );
          }
        }
      }

      if (existing.pocketId != null) {
        final pocketRow = await (db.select(db.pockets)
              ..where((p) => p.id.equals(existing.pocketId!)))
            .getSingleOrNull();
        if (pocketRow != null) {
          await (db.update(db.pockets)
                ..where((p) => p.id.equals(pocketRow.id)))
              .write(
            PocketsCompanion(
              allocatedAmount: Value(
                pocketRow.allocatedAmount + existing.amount,
              ),
            ),
          );
        }
      }
    }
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
      PocketsCompanion(
        isActive: Value(isActive),
        isCompleted: const Value(false),
      ),
    );
  }

  /// Menutup / menyelesaikan pocket secara atomik dengan melepas sisa dana
  /// terkunci kembali ke `Main_Safe_To_Spend`:
  /// menetapkan `isActive = false`, `isCompleted = true`, dan `allocatedAmount = 0`.
  Future<void> closePocketReleaseFunds(String pocketId) async {
    await db.transaction(() async {
      final existing = await (db.select(db.pockets)
            ..where((p) => p.id.equals(pocketId)))
          .getSingleOrNull();
      if (existing == null) {
        throw StateError('Pocket $pocketId tidak ditemukan');
      }
      await (db.update(db.pockets)..where((p) => p.id.equals(pocketId))).write(
        const PocketsCompanion(
          isActive: Value(false),
          isCompleted: Value(true),
          allocatedAmount: Value(0),
        ),
      );
    });
  }

  /// Menutup / menyelesaikan pocket secara atomik disertai pencatatan transaksi
  /// `EXPENSE` penutup sebesar `allocatedAmount` pada akun `LIQUID` terpilih
  /// (100% `int` murni).
  ///
  /// - Ditolak untuk `DEBT_RECEIVABLE` (piutang teman bukan pengeluaran).
  /// - Jika `allocatedAmount > 0`: mencatat transaksi `EXPENSE` terhubung ke
  ///   `pocketId`, mengurangi saldo akun `LIQUID`, mengurangi `targetAmount`
  ///   (khusus `DEBT_PAYABLE`), lalu set `allocatedAmount = 0`, `isActive = false`,
  ///   dan `isCompleted = true`.
  /// - Jika `allocatedAmount == 0`: langsung menutup pocket (`isActive = false`,
  ///   `isCompleted = true`) tanpa membuat transaksi Rp 0.
  ///
  /// Mengembalikan `transactionId` jika transaksi penutup dibuat, atau `null`.
  Future<String?> closePocketWithFinalExpense({
    required String pocketId,
    required String accountId,
    String? categoryId,
    required int timestamp,
    String? note,
  }) async {
    const uuid = Uuid();
    return await db.transaction<String?>(() async {
      final existingRow = await (db.select(db.pockets)
            ..where((p) => p.id.equals(pocketId)))
          .getSingleOrNull();
      if (existingRow == null) {
        throw StateError('Pocket $pocketId tidak ditemukan');
      }
      final pocket = existingRow.toModel();
      if (pocket.behaviorType == PocketModel.behaviorDebtReceivable) {
        throw ArgumentError(
          'Pocket piutang (DEBT_RECEIVABLE) tidak mendukung pengeluaran penutup',
        );
      }

      if (pocket.allocatedAmount <= 0) {
        await (db.update(db.pockets)..where((p) => p.id.equals(pocketId)))
            .write(
          const PocketsCompanion(
            allocatedAmount: Value(0),
            isActive: Value(false),
            isCompleted: Value(true),
          ),
        );
        return null;
      }

      final accountRow = await (db.select(db.accounts)
            ..where((a) => a.id.equals(accountId)))
          .getSingleOrNull();
      if (accountRow == null || accountRow.type != 'LIQUID') {
        throw ArgumentError(
          'Akun pengeluaran penutup harus bertipe LIQUID ($accountId)',
        );
      }
      final account = accountRow.toModel();

      final allCategories = (await db.select(db.categories).get())
          .map((c) => c.toModel())
          .toList();
      if (allCategories.isEmpty) {
        throw StateError(
          'Tidak ada kategori untuk mencatat transaksi pengeluaran penutup',
        );
      }
      final resolvedCategoryId = _resolveClosingExpenseCategoryId(
        allCategories,
        requestedCategoryId: categoryId,
        behaviorType: pocket.behaviorType,
      );

      final amount = pocket.allocatedAmount;
      final trimmedNote = note?.trim() ?? '';
      final txId = 'tx_${uuid.v4()}';
      final closingTx = TransactionModel(
        id: txId,
        type: 'EXPENSE',
        amount: amount,
        accountId: account.id,
        pocketId: pocket.id,
        categoryId: resolvedCategoryId,
        merchantOrNote: trimmedNote.isNotEmpty ? trimmedNote : pocket.name,
        isPrimaryIncome: false,
        timestamp: timestamp,
      );

      // 1. Catat transaksi EXPENSE penutup
      await db.into(db.transactions).insert(closingTx.toCompanion());

      // 2. Kurangi saldo akun LIQUID
      await (db.update(db.accounts)..where((a) => a.id.equals(account.id)))
          .write(
        AccountsCompanion(
          balance: Value(account.balance - amount),
        ),
      );

      // 3. Set allocatedAmount = 0, isActive = false, isCompleted = true
      final updatedTarget =
          pocket.behaviorType == PocketModel.behaviorDebtPayable
              ? max(0, pocket.targetAmount - amount)
              : pocket.targetAmount;
      await (db.update(db.pockets)..where((p) => p.id.equals(pocket.id))).write(
        PocketsCompanion(
          allocatedAmount: const Value(0),
          targetAmount: Value(updatedTarget),
          isActive: const Value(false),
          isCompleted: const Value(true),
        ),
      );

      return txId;
    });
  }

  String _resolveClosingExpenseCategoryId(
    List<CategoryModel> categories, {
    required String? requestedCategoryId,
    required String behaviorType,
  }) {
    if (requestedCategoryId != null &&
        categories.any((c) => c.id == requestedCategoryId)) {
      return requestedCategoryId;
    }
    final preferredIds = switch (behaviorType) {
      PocketModel.behaviorDebtPayable ||
      PocketModel.behaviorInstallmentReserve =>
        const ['cat_cicilan', 'cat_tagihan', 'cat_lainnya'],
      PocketModel.behaviorFixedCommitment => const [
          'cat_tagihan',
          'cat_keluarga',
          'cat_lainnya',
        ],
      PocketModel.behaviorSinkingFund => const [
          'cat_belanja',
          'cat_lainnya',
        ],
      _ => const ['cat_lainnya', 'cat_belanja'],
    };
    return _resolveAdjustmentCategoryId(
      categories,
      preferredIds: preferredIds,
      fallbackType: 'EXPENSE',
    );
  }

  /// Alias kompatibilitas mundur untuk [closePocketReleaseFunds].
  Future<void> markPocketDone(String pocketId) async {
    await closePocketReleaseFunds(pocketId);
  }

  /// Mereset periode pengumpulan pocket wajib berulang (`isRecurring == true`) secara atomik:
  /// mengembalikan `allocatedAmount = 0` sementara `targetAmount` & `isActive = true` tetap utuh.
  Future<void> resetPocketPeriod(String pocketId) async {
    await db.transaction(() async {
      await (db.update(db.pockets)..where((p) => p.id.equals(pocketId))).write(
        const PocketsCompanion(
          allocatedAmount: Value(0),
          isActive: Value(true),
          isCompleted: Value(false),
        ),
      );
    });
  }

  /// Mengaktifkan kembali pocket dari arsip secara atomik (`isActive = true`,
  /// `isCompleted = false`) tanpa merusak riwayat transaksi maupun peserta piutang terkait.
  Future<void> restorePocket(String pocketId) async {
    await db.transaction(() async {
      final existing = await (db.select(db.pockets)
            ..where((p) => p.id.equals(pocketId)))
          .getSingleOrNull();
      if (existing == null) {
        throw StateError('Pocket $pocketId tidak ditemukan');
      }
      await (db.update(db.pockets)..where((p) => p.id.equals(pocketId))).write(
        const PocketsCompanion(
          isActive: Value(true),
          isCompleted: Value(false),
        ),
      );
    });
  }

  Future<void> deletePocket(String pocketId) async {
    await db.transaction(() async {
      // Hapus daftar peserta piutang & rincian barang terkait terlebih dahulu
      // sebelum menghapus pocket agar tidak melanggar PRAGMA foreign_keys = ON.
      await (db.delete(db.receivableParticipants)
            ..where((rp) => rp.pocketId.equals(pocketId)))
          .go();
      await (db.delete(db.pocketItems)
            ..where((pi) => pi.pocketId.equals(pocketId)))
          .go();
      // Lepas referensi pocket pada riwayat transaksi sebelum menghapus pocket.
      await (db.update(db.transactions)..where((t) => t.pocketId.equals(pocketId))).write(
        const TransactionsCompanion(pocketId: Value(null)),
      );
      await (db.delete(db.pockets)..where((p) => p.id.equals(pocketId))).go();
    });
  }

  // ==========================================
  // POCKET LINE ITEMS & LIFESPAN BILLING
  // ==========================================

  /// Menambahkan item rincian barang baru ke dalam sebuah pocket.
  /// Jika [billImmediatelyIfDue] true dan item sudah melewati [nowTimestamp],
  /// langsung menandai `isDueBilled = true` dan menambah `pocket.targetAmount`.
  Future<void> createPocketItem(
    PocketItemModel item, {
    bool billImmediatelyIfDue = false,
    int? nowTimestamp,
  }) async {
    if (item.name.trim().isEmpty) {
      throw ArgumentError('Nama barang tidak boleh kosong');
    }
    if (item.amount < 0) {
      throw ArgumentError('Nominal barang tidak boleh negatif');
    }
    await db.transaction(() async {
      final pocketRow = await (db.select(db.pockets)
            ..where((p) => p.id.equals(item.pocketId)))
          .getSingleOrNull();
      if (pocketRow == null) {
        throw StateError('Pocket ${item.pocketId} tidak ditemukan');
      }

      final effectiveNow = nowTimestamp ?? item.createdAt;
      final shouldBillNow =
          billImmediatelyIfDue && !item.isDueBilled && item.nextDueAt <= effectiveNow;

      final normalizedItem = item.copyWith(
        name: item.name.trim(),
        lifespanValue: max(1, item.lifespanValue),
        isDueBilled: item.isDueBilled || shouldBillNow,
      );

      await db.into(db.pocketItems).insert(normalizedItem.toCompanion());

      if (shouldBillNow && normalizedItem.amount > 0) {
        await (db.update(db.pockets)..where((p) => p.id.equals(pocketRow.id)))
            .write(
          PocketsCompanion(
            targetAmount: Value(pocketRow.targetAmount + normalizedItem.amount),
            allocatedAmount:
                Value(pocketRow.allocatedAmount + normalizedItem.amount),
          ),
        );
      }
    });
  }

  /// Memperbarui item rincian barang. Jika item sedang berstatus `isDueBilled`
  /// dan nominalnya berubah, otomatis menyinkronkan selisih ke `pocket.targetAmount`.
  Future<void> updatePocketItem(PocketItemModel item) async {
    if (item.name.trim().isEmpty) {
      throw ArgumentError('Nama barang tidak boleh kosong');
    }
    if (item.amount < 0) {
      throw ArgumentError('Nominal barang tidak boleh negatif');
    }
    await db.transaction(() async {
      final existingRow = await (db.select(db.pocketItems)
            ..where((pi) => pi.id.equals(item.id)))
          .getSingleOrNull();
      if (existingRow == null) {
        throw StateError('PocketItem ${item.id} tidak ditemukan');
      }
      final existing = existingRow.toModel();
      final normalized = item.copyWith(
        name: item.name.trim(),
        lifespanValue: max(1, item.lifespanValue),
      );

      await (db.update(db.pocketItems)..where((pi) => pi.id.equals(item.id)))
          .write(normalized.toCompanion());

      final oldBilled = existing.isDueBilled ? existing.amount : 0;
      final newBilled = normalized.isDueBilled ? normalized.amount : 0;
      final billedDelta = newBilled - oldBilled;
      if (billedDelta != 0) {
        final pocketRow = await (db.select(db.pockets)
              ..where((p) => p.id.equals(normalized.pocketId)))
            .getSingleOrNull();
        if (pocketRow != null) {
          await (db.update(db.pockets)
                ..where((p) => p.id.equals(pocketRow.id)))
              .write(
            PocketsCompanion(
              targetAmount: Value(max(0, pocketRow.targetAmount + billedDelta)),
              allocatedAmount:
                  Value(max(0, pocketRow.allocatedAmount + billedDelta)),
            ),
          );
        }
      }
    });
  }

  /// Menghapus item rincian barang. Jika item sedang berstatus `isDueBilled`,
  /// mengurangi kontribusi tagihannya dari `pocket.targetAmount` (clamp >= 0).
  Future<void> deletePocketItem(String itemId) async {
    await db.transaction(() async {
      final existingRow = await (db.select(db.pocketItems)
            ..where((pi) => pi.id.equals(itemId)))
          .getSingleOrNull();
      if (existingRow == null) return;
      final existing = existingRow.toModel();

      await (db.delete(db.pocketItems)..where((pi) => pi.id.equals(itemId)))
          .go();

      if (existing.isDueBilled && existing.amount > 0) {
        final pocketRow = await (db.select(db.pockets)
              ..where((p) => p.id.equals(existing.pocketId)))
            .getSingleOrNull();
        if (pocketRow != null) {
          await (db.update(db.pockets)
                ..where((p) => p.id.equals(pocketRow.id)))
              .write(
            PocketsCompanion(
              targetAmount: Value(
                max(0, pocketRow.targetAmount - existing.amount),
              ),
              allocatedAmount: Value(
                max(0, pocketRow.allocatedAmount - existing.amount),
              ),
            ),
          );
        }
      }
    });
  }

  /// Memeriksa seluruh item rincian barang pada pocket aktif yang masa pakainya
  /// sudah habis (`nextDueAt <= nowTimestamp` & `!isDueBilled`), lalu secara
  /// atomik menambah `pocket.targetAmount` sebesar `item.amount` dan menandai
  /// `isDueBilled = true` (idempotent, anti-double-billing).
  Future<int> processDuePocketItems({required int nowTimestamp}) async {
    return await db.transaction<int>(() async {
      final allItems = (await db.select(db.pocketItems).get())
          .map((row) => row.toModel())
          .toList();
      if (allItems.isEmpty) return 0;

      final allPockets = (await db.select(db.pockets).get())
          .map((row) => row.toModel())
          .toList();
      final activePocketsById = <String, PocketModel>{
        for (final p in allPockets)
          if (p.isActive &&
              p.behaviorType != PocketModel.behaviorDebtReceivable)
            p.id: p,
      };

      final targetDeltaByPocket = <String, int>{};
      var newlyBilledCount = 0;

      for (final item in allItems) {
        if (item.isDueBilled) continue;
        if (item.nextDueAt > nowTimestamp) continue;
        if (!activePocketsById.containsKey(item.pocketId)) continue;

        await (db.update(db.pocketItems)..where((pi) => pi.id.equals(item.id)))
            .write(const PocketItemsCompanion(isDueBilled: Value(true)));

        if (item.amount > 0) {
          targetDeltaByPocket[item.pocketId] =
              (targetDeltaByPocket[item.pocketId] ?? 0) + item.amount;
        }
        newlyBilledCount++;
      }

      for (final entry in targetDeltaByPocket.entries) {
        final pocket = activePocketsById[entry.key]!;
        await (db.update(db.pockets)..where((p) => p.id.equals(pocket.id)))
            .write(
          PocketsCompanion(
            targetAmount: Value(pocket.targetAmount + entry.value),
            allocatedAmount: Value(pocket.allocatedAmount + entry.value),
          ),
        );
      }

      return newlyBilledCount;
    });
  }

  /// Menandai barang sudah dibeli / restock secara atomik:
  /// - Memperbarui `lastRestockedAt = nowTimestamp`, menghitung `nextDueAt` baru,
  ///   dan mereset `isDueBilled = false`.
  /// - Jika sebelumnya berstatus `isDueBilled == true`, mengurangi tagihan
  ///   item tersebut dari `pocket.targetAmount` (clamp >= 0).
  /// - Jika [recordExpense] true dan [accountId] (LIQUID) diberikan serta
  ///   `item.amount > 0`, sekaligus mencatat transaksi `EXPENSE` tertaut ke
  ///   pocket terkait (mengurangi saldo akun LIQUID & `pocket.allocatedAmount`).
  Future<String?> restockPocketItem({
    required String itemId,
    required int nowTimestamp,
    bool recordExpense = false,
    String? accountId,
    String? categoryId,
    String? note,
    String? location,
  }) async {
    const uuid = Uuid();
    return await db.transaction<String?>(() async {
      final itemRow = await (db.select(db.pocketItems)
            ..where((pi) => pi.id.equals(itemId)))
          .getSingleOrNull();
      if (itemRow == null) {
        throw StateError('PocketItem $itemId tidak ditemukan');
      }
      final item = itemRow.toModel();

      final pocketRow = await (db.select(db.pockets)
            ..where((p) => p.id.equals(item.pocketId)))
          .getSingle();
      final pocket = pocketRow.toModel();

      final nextDue = PocketItemModel.computeNextDueAt(
        fromTimestampMs: nowTimestamp,
        lifespanValue: item.lifespanValue,
        lifespanUnit: item.lifespanUnit,
      );

      await (db.update(db.pocketItems)..where((pi) => pi.id.equals(item.id)))
          .write(
        PocketItemsCompanion(
          lastRestockedAt: Value(nowTimestamp),
          nextDueAt: Value(nextDue),
          isDueBilled: const Value(false),
        ),
      );

      var updatedTarget = pocket.targetAmount;
      var updatedAllocated = pocket.allocatedAmount;

      if (item.isDueBilled && item.amount > 0) {
        updatedTarget = max(0, updatedTarget - item.amount);
        // Kurangi dana terkunci tepat sekali (baik saat Restock Saja maupun saat
        // Restock + Catat Pengeluaran agar tidak pernah terjadi double-deduction).
        updatedAllocated = max(0, updatedAllocated - item.amount);
      }

      String? createdTxId;
      if (recordExpense && item.amount > 0 && accountId != null) {
        final accountRow = await (db.select(db.accounts)
              ..where((a) => a.id.equals(accountId)))
            .getSingleOrNull();
        if (accountRow == null || accountRow.type != 'LIQUID') {
          throw ArgumentError(
            'Akun restock harus bertipe LIQUID ($accountId)',
          );
        }
        final account = accountRow.toModel();

        final allCategories = (await db.select(db.categories).get())
            .map((c) => c.toModel())
            .toList();
        final resolvedCategoryId = _resolveClosingExpenseCategoryId(
          allCategories,
          requestedCategoryId: categoryId,
          behaviorType: pocket.behaviorType,
        );

        createdTxId = 'tx_${uuid.v4()}';
        final trimmedNote = note?.trim();
        final trimmedLocation = location?.trim();
        final tx = TransactionModel(
          id: createdTxId,
          type: 'EXPENSE',
          amount: item.amount,
          accountId: account.id,
          pocketId: pocket.id,
          categoryId: resolvedCategoryId,
          merchantOrNote: item.name,
          note: (trimmedNote != null && trimmedNote.isNotEmpty)
              ? trimmedNote
              : 'Restock ${pocket.name}',
          location: (trimmedLocation != null && trimmedLocation.isNotEmpty)
              ? trimmedLocation
              : null,
          isPrimaryIncome: false,
          timestamp: nowTimestamp,
        );

        await db.into(db.transactions).insert(tx.toCompanion());
        await (db.update(db.accounts)..where((a) => a.id.equals(account.id)))
            .write(
          AccountsCompanion(
            balance: Value(account.balance - item.amount),
          ),
        );
        // Jika item belum berstatus isDueBilled (restock lebih awal), kurangi
        // allocatedAmount sebesar harga barang sekarang.
        if (!item.isDueBilled) {
          updatedAllocated = max(0, updatedAllocated - item.amount);
        }
      }

      if (updatedTarget != pocket.targetAmount ||
          updatedAllocated != pocket.allocatedAmount) {
        await (db.update(db.pockets)..where((p) => p.id.equals(pocket.id)))
            .write(
          PocketsCompanion(
            targetAmount: Value(updatedTarget),
            allocatedAmount: Value(updatedAllocated),
          ),
        );
      }

      return createdTxId;
    });
  }

  // ==========================================
  // MULTI-PERSON RECEIVABLES & SPLIT BILL
  // ==========================================

  /// Menyimpan patungan / talangan multi-orang secara atomik di dalam `db.transaction`:
  /// - Membuat pocket `DEBT_RECEIVABLE` baru atau memperbarui pocket eksisting.
  /// - Menyimpan seluruh `receivable_participants` untuk pocket tersebut.
  /// - Menetapkan `pocket.allocated_amount = totalReceivableAmount` (hanya sisa bagian
  ///   peserta `!isMe`, TIDAK termasuk bagian `isMe`).
  /// - Jika [recordExpenseNow] aktif dan [totalBillAmount] > 0:
  ///   mencatat `EXPENSE` sebesar total bayar penuh pada akun `LIQUID` terpilih dan
  ///   mengurangi saldo akun `LIQUID` tersebut.
  ///
  /// Mengembalikan `pocketId` yang dibuat / diperbarui.
  Future<String> saveSplitBillReceivable({
    String? existingPocketId,
    required String title,
    String icon = 'handshake',
    required List<ReceivableParticipantModel> participants,
    required bool recordExpenseNow,
    String? paymentAccountId,
    String? expenseCategoryId,
    required int totalBillAmount,
    required int timestamp,
    String? note,
    String? location,
  }) async {
    const uuid = Uuid();
    final trimmedTitle = title.trim();
    if (trimmedTitle.isEmpty) {
      throw ArgumentError('Judul patungan tidak boleh kosong');
    }
    if (participants.isEmpty) {
      throw ArgumentError('Daftar peserta patungan tidak boleh kosong');
    }

    return await db.transaction<String>(() async {
      final pocketId = existingPocketId ?? 'pocket_${uuid.v4()}';

      // Normalisasi peserta dengan pocketId yang valid
      final normalizedParticipants = participants
          .map(
            (p) => p.copyWith(
              id: p.id.isEmpty ? 'rp_${uuid.v4()}' : p.id,
              pocketId: pocketId,
              createdAt: p.createdAt > 0 ? p.createdAt : timestamp,
            ),
          )
          .toList();

      // Hitung total piutang aktif murni dari teman (!isMe)
      final totalReceivableAmount = normalizedParticipants
          .where((p) => !p.isMe)
          .fold<int>(0, (sum, p) => sum + p.remainingAmount);

      final existingPocketRow = existingPocketId == null
          ? null
          : await (db.select(db.pockets)
                ..where((p) => p.id.equals(existingPocketId)))
              .getSingleOrNull();

      if (existingPocketRow == null) {
        final newPocket = PocketModel(
          id: pocketId,
          name: trimmedTitle,
          icon: icon,
          behaviorType: PocketModel.behaviorDebtReceivable,
          targetAmount: 0,
          allocatedAmount: totalReceivableAmount,
          allocationRule: 'AUTO_BY_CYCLE',
          customSplitValue: 0,
          isActive: true,
        );
        await db.into(db.pockets).insert(newPocket.toCompanion());
      } else {
        final updatedPocket = existingPocketRow.toModel().copyWith(
          name: trimmedTitle,
          icon: icon,
          behaviorType: PocketModel.behaviorDebtReceivable,
          targetAmount: 0,
          allocatedAmount: totalReceivableAmount,
          isActive: true,
          isCompleted: false,
        );
        await (db.update(db.pockets)..where((p) => p.id.equals(pocketId)))
            .write(updatedPocket.toCompanion());
        // Ganti daftar peserta lama pada pocket ini dengan susunan split terbaru
        await (db.delete(db.receivableParticipants)
              ..where((rp) => rp.pocketId.equals(pocketId)))
            .go();
      }

      // Simpan seluruh peserta patungan
      for (final participant in normalizedParticipants) {
        await db
            .into(db.receivableParticipants)
            .insert(participant.toCompanion());
      }

      // Jika user memilih mencatat pengeluaran sekarang dari akun LIQUID
      if (recordExpenseNow && totalBillAmount > 0) {
        final allAccounts =
            (await db.select(db.accounts).get()).map((a) => a.toModel()).toList();
        final liquidAccounts =
            allAccounts.where((a) => a.type == 'LIQUID').toList();
        if (liquidAccounts.isEmpty) {
          throw StateError('Tidak ada akun LIQUID untuk mencatat pengeluaran');
        }

        final targetAccount = paymentAccountId != null
            ? liquidAccounts.firstWhere(
                (a) => a.id == paymentAccountId,
                orElse: () => throw ArgumentError(
                  'Akun pembayaran harus bertipe LIQUID ($paymentAccountId)',
                ),
              )
            : liquidAccounts.firstWhere(
                (a) => a.isDefaultPayment,
                orElse: () => liquidAccounts.first,
              );

        final allCategories = (await db.select(db.categories).get())
            .map((c) => c.toModel())
            .toList();
        final expenseCategories =
            allCategories.where((c) => c.type == 'EXPENSE').toList();
        final resolvedCategoryId =
            (expenseCategoryId != null &&
                    expenseCategories.any((c) => c.id == expenseCategoryId))
                ? expenseCategoryId
                : (expenseCategories.isNotEmpty
                    ? expenseCategories.first.id
                    : allCategories.first.id);

        // Kurangi saldo akun LIQUID sebesar total bayar penuh
        await (db.update(db.accounts)
              ..where((a) => a.id.equals(targetAccount.id)))
            .write(
          AccountsCompanion(
            balance: Value(targetAccount.balance - totalBillAmount),
          ),
        );

        // Catat transaksi EXPENSE (pocket.allocated_amount sudah ditetapkan akurat = totalReceivableAmount)
        final trimmedNote = note?.trim();
        final trimmedLocation = location?.trim();
        final tx = TransactionModel(
          id: 'tx_${uuid.v4()}',
          type: 'EXPENSE',
          amount: totalBillAmount,
          accountId: targetAccount.id,
          pocketId: pocketId,
          categoryId: resolvedCategoryId,
          merchantOrNote: trimmedTitle,
          note: (trimmedNote != null && trimmedNote.isNotEmpty)
              ? trimmedNote
              : null,
          location: (trimmedLocation != null && trimmedLocation.isNotEmpty)
              ? trimmedLocation
              : null,
          isPrimaryIncome: false,
          timestamp: timestamp,
        );
        await db.into(db.transactions).insert(tx.toCompanion());
      }

      return pocketId;
    });
  }

  /// Mencatat pelunasan penuh atau sebagian untuk satu peserta piutang secara atomik:
  /// - Menambah `participant.paid_amount` (di-cap hingga `share_amount`).
  /// - Menambah saldo akun tujuan (`LIQUID`).
  /// - Mengurangi `pocket.allocated_amount` (clamp ke 0).
  /// - Mencatat transaksi `INCOME` dengan `isPrimaryIncome = false` (TIDAK pernah
  ///   me-reset siklus atau memotong pocket kewajiban).
  Future<int> settleReceivableParticipant({
    required String participantId,
    required int paymentAmount,
    required String destinationAccountId,
    required int timestamp,
    String? note,
  }) async {
    const uuid = Uuid();
    if (paymentAmount <= 0) {
      throw ArgumentError('Nominal pelunasan harus lebih besar dari 0');
    }

    return await db.transaction<int>(() async {
      final participantRow = await (db.select(db.receivableParticipants)
            ..where((rp) => rp.id.equals(participantId)))
          .getSingleOrNull();
      if (participantRow == null) {
        throw StateError('Peserta piutang $participantId tidak ditemukan');
      }
      final participant = participantRow.toModel();
      if (participant.isMe) {
        throw ArgumentError('Bagian diri sendiri tidak dapat ditandai sebagai pelunasan piutang');
      }

      final remaining = participant.remainingAmount;
      if (remaining <= 0) {
        return 0;
      }
      final effectivePayment = min(paymentAmount, remaining);

      final accountRow = await (db.select(db.accounts)
            ..where((a) => a.id.equals(destinationAccountId)))
          .getSingleOrNull();
      if (accountRow == null || accountRow.type != 'LIQUID') {
        throw ArgumentError(
          'Akun tujuan pelunasan harus bertipe LIQUID ($destinationAccountId)',
        );
      }
      final destAccount = accountRow.toModel();

      final pocketRow = await (db.select(db.pockets)
            ..where((p) => p.id.equals(participant.pocketId)))
          .getSingle();
      final pocket = pocketRow.toModel();

      final allCategories = (await db.select(db.categories).get())
          .map((c) => c.toModel())
          .toList();
      final incomeCategories =
          allCategories.where((c) => c.type == 'INCOME').toList();
      final incomeCategoryId = incomeCategories.isNotEmpty
          ? incomeCategories.first.id
          : allCategories.first.id;

      // 1. Update paid_amount pada peserta
      await (db.update(db.receivableParticipants)
            ..where((rp) => rp.id.equals(participant.id)))
          .write(
        ReceivableParticipantsCompanion(
          paidAmount: Value(participant.paidAmount + effectivePayment),
        ),
      );

      // 2. Tambah saldo akun LIQUID tujuan
      await (db.update(db.accounts)..where((a) => a.id.equals(destAccount.id)))
          .write(
        AccountsCompanion(
          balance: Value(destAccount.balance + effectivePayment),
        ),
      );

      // 3. Kurangi allocated_amount pada pocket piutang (clamp >= 0)
      await (db.update(db.pockets)..where((p) => p.id.equals(pocket.id))).write(
        PocketsCompanion(
          allocatedAmount: Value(max(0, pocket.allocatedAmount - effectivePayment)),
        ),
      );

      // 4. Catat transaksi INCOME non-utama (isPrimaryIncome = false, siklus tetap utuh)
      final tx = TransactionModel(
        id: 'tx_${uuid.v4()}',
        type: 'INCOME',
        amount: effectivePayment,
        accountId: destAccount.id,
        pocketId: pocket.id,
        categoryId: incomeCategoryId,
        merchantOrNote:
            (note != null && note.trim().isNotEmpty)
                ? note.trim()
                : 'Pelunasan ${participant.name} (${pocket.name})',
        isPrimaryIncome: false,
        timestamp: timestamp,
      );
      await db.into(db.transactions).insert(tx.toCompanion());

      return effectivePayment;
    });
  }

  // ==========================================
  // ACCOUNTS MANAGEMENT
  // ==========================================

  Future<void> createAccount(
    AccountModel account, {
    bool syncPayLaterPocket = false,
  }) async {
    final normalized = account.type == 'LIQUID'
        ? account
        : account.copyWith(isDefaultPayment: false);
    await db.transaction(() async {
      if (normalized.type == 'LIQUID' && normalized.isDefaultPayment) {
        await db.update(db.accounts).write(
              const AccountsCompanion(isDefaultPayment: Value(false)),
            );
      }
      await db.into(db.accounts).insert(normalized.toCompanion());
      if (normalized.type == 'LIABILITY' &&
          normalized.balance > 0 &&
          syncPayLaterPocket) {
        final reservePocket = await _ensureActivePayLaterPocketInTx();
        await (db.update(db.pockets)
              ..where((p) => p.id.equals(reservePocket.id)))
            .write(
          PocketsCompanion(
            allocatedAmount: Value(
              reservePocket.allocatedAmount + normalized.balance,
            ),
          ),
        );
      }
    });
  }

  Future<void> updateAccount(AccountModel account) async {
    await db.transaction(() async {
      final existingRow = await (db.select(db.accounts)
            ..where((a) => a.id.equals(account.id)))
          .getSingleOrNull();
      if (existingRow == null) {
        throw StateError('Account ${account.id} tidak ditemukan');
      }
      final existing = existingRow.toModel();

      var normalized = account.type == 'LIQUID'
          ? account
          : account.copyWith(isDefaultPayment: false);

      // Proteksi Akun Default Tunggal: cegah aplikasi kehilangan akun pembayaran
      // default ketika user menyimpan perubahan pada akun LIQUID default aktif.
      if (existing.type == 'LIQUID' &&
          existing.isDefaultPayment &&
          (!normalized.isDefaultPayment || normalized.type != 'LIQUID')) {
        final otherDefaults = await (db.select(db.accounts)
              ..where(
                (a) =>
                    a.id.isNotValue(existing.id) &
                    a.type.equals('LIQUID') &
                    a.isDefaultPayment.equals(true),
              ))
            .get();
        if (otherDefaults.isEmpty) {
          normalized = normalized.copyWith(
            type: 'LIQUID',
            isDefaultPayment: true,
          );
        }
      }

      if (normalized.type == 'LIQUID' && normalized.isDefaultPayment) {
        await (db.update(db.accounts)
              ..where((a) => a.id.isNotValue(normalized.id)))
            .write(const AccountsCompanion(isDefaultPayment: Value(false)));
      }

      await (db.update(db.accounts)..where((a) => a.id.equals(normalized.id)))
          .write(normalized.toCompanion());
    });
  }

  Future<void> setDefaultAccount(String accountId) async {
    await db.transaction(() async {
      final targetRow = await (db.select(db.accounts)
            ..where((a) => a.id.equals(accountId)))
          .getSingleOrNull();
      if (targetRow == null) {
        throw StateError('Account $accountId tidak ditemukan');
      }
      if (targetRow.type != 'LIQUID') {
        throw ArgumentError(
          'Hanya akun bertipe LIQUID yang dapat dijadikan akun pembayaran utama ($accountId)',
        );
      }
      await db.update(db.accounts).write(
            const AccountsCompanion(isDefaultPayment: Value(false)),
          );
      await (db.update(db.accounts)..where((a) => a.id.equals(accountId))).write(
            const AccountsCompanion(isDefaultPayment: Value(true)),
          );
    });
  }

  /// Menyesuaikan (reconcile) saldo akun secara atomik (100% `int` murni).
  ///
  /// - Menghitung `delta = actualBalance - previousBalance`.
  /// - Memperbarui `accounts.balance = actualBalance` secara langsung di dalam
  ///   `db.transaction(...)`.
  /// - Jika [recordAdjustmentTransaction] bernilai `false`, saldo dikoreksi
  ///   langsung tanpa mencatat transaksi agar grafik pengeluaran/Analitik bersih.
  /// - Jika [recordAdjustmentTransaction] bernilai `true` dan `delta != 0`,
  ///   menyisipkan baris transaksi penyesuaian langsung ke tabel `transactions`
  ///   (BUKAN memanggil `recordTransaction`) agar tidak terjadi mutasi ganda pada
  ///   saldo akun, tidak me-reset siklus, dan tidak mengubah `INSTALLMENT_RESERVE`.
  Future<AccountReconciliationResult> reconcileAccountBalance({
    required String accountId,
    required int actualBalance,
    required bool recordAdjustmentTransaction,
    bool syncPayLaterPocket = false,
    int? timestamp,
    String? merchant,
    String? note,
    String? location,
  }) async {
    const uuid = Uuid();
    return await db.transaction<AccountReconciliationResult>(() async {
      final accountRow = await (db.select(db.accounts)
            ..where((a) => a.id.equals(accountId)))
          .getSingleOrNull();
      if (accountRow == null) {
        throw StateError('Account $accountId tidak ditemukan');
      }
      final account = accountRow.toModel();
      if (account.type == 'LIABILITY' && actualBalance < 0) {
        throw ArgumentError(
          'Saldo utang akun LIABILITY tidak boleh bernilai negatif ($actualBalance)',
        );
      }

      final previousBalance = account.balance;
      final delta = actualBalance - previousBalance;
      if (delta == 0) {
        return AccountReconciliationResult(
          updatedAccount: account,
          previousBalance: previousBalance,
          actualBalance: actualBalance,
          delta: 0,
          recordedTransaction: false,
        );
      }

      final updatedAccount = account.copyWith(balance: actualBalance);
      await (db.update(db.accounts)..where((a) => a.id.equals(account.id)))
          .write(AccountsCompanion(balance: Value(actualBalance)));

      // Sinkronisasi opsional ke pocket INSTALLMENT_RESERVE (Cadangan PayLater)
      // agar penyesuaian utang PayLater langsung memotong/melepas Main_Safe_To_Spend.
      String? syncedPayLaterPocketId;
      if (account.type == 'LIABILITY' && syncPayLaterPocket) {
        if (delta > 0) {
          final reservePocket = await _ensureActivePayLaterPocketInTx();
          syncedPayLaterPocketId = reservePocket.id;
          await (db.update(db.pockets)
                ..where((p) => p.id.equals(reservePocket.id)))
              .write(
            PocketsCompanion(
              allocatedAmount: Value(reservePocket.allocatedAmount + delta),
            ),
          );
        } else {
          final activeReserves = await (db.select(db.pockets)
                ..where(
                  (p) =>
                      p.isActive.equals(true) &
                      p.behaviorType.equals(
                        PocketModel.behaviorInstallmentReserve,
                      ),
                ))
              .get();
          if (activeReserves.isNotEmpty) {
            final reservePocket = activeReserves.first.toModel();
            syncedPayLaterPocketId = reservePocket.id;
            await (db.update(db.pockets)
                  ..where((p) => p.id.equals(reservePocket.id)))
                .write(
              PocketsCompanion(
                allocatedAmount: Value(
                  max(0, reservePocket.allocatedAmount - delta.abs()),
                ),
              ),
            );
          }
        }
      }

      String? createdTxId;
      if (recordAdjustmentTransaction) {
        final allCategories = (await db.select(db.categories).get())
            .map((c) => c.toModel())
            .toList();
        if (allCategories.isEmpty) {
          throw StateError('Tidak ada kategori untuk mencatat transaksi penyesuaian');
        }

        final String txType;
        final String resolvedCategoryId;
        if (account.type == 'LIQUID') {
          if (delta > 0) {
            txType = 'INCOME';
            resolvedCategoryId = _resolveAdjustmentCategoryId(
              allCategories,
              preferredIds: const ['cat_income_lainnya'],
              fallbackType: 'INCOME',
            );
          } else {
            txType = 'EXPENSE';
            resolvedCategoryId = _resolveAdjustmentCategoryId(
              allCategories,
              preferredIds: const ['cat_lainnya'],
              fallbackType: 'EXPENSE',
            );
          }
        } else {
          // Akun LIABILITY: kenaikan utang dicatat sebagai EXPENSE; penurunan
          // utang dicatat sebagai TRANSFER agar tidak mencemari arus kas INCOME.
          txType = delta > 0 ? 'EXPENSE' : 'TRANSFER';
          resolvedCategoryId = _resolveAdjustmentCategoryId(
            allCategories,
            preferredIds: const ['cat_cicilan', 'cat_lainnya'],
            fallbackType: 'EXPENSE',
          );
        }

        final trimmedMerchant = merchant?.trim() ?? '';
        final trimmedNote = note?.trim() ?? '';
        final trimmedLocation = location?.trim() ?? '';
        final resolvedMerchantTitle = trimmedMerchant.isNotEmpty
            ? trimmedMerchant
            : (trimmedNote.isNotEmpty
                ? trimmedNote
                : 'Penyesuaian Saldo (${account.name})');
        final resolvedNoteBody =
            (trimmedMerchant.isNotEmpty && trimmedNote.isNotEmpty)
                ? trimmedNote
                : null;
        createdTxId =
            '${TransactionModel.balanceAdjustmentIdPrefix}${uuid.v4()}';
        final adjustmentTx = TransactionModel(
          id: createdTxId,
          type: txType,
          amount: delta.abs(),
          accountId: account.id,
          pocketId: syncedPayLaterPocketId,
          categoryId: resolvedCategoryId,
          merchantOrNote: resolvedMerchantTitle,
          note: resolvedNoteBody,
          location: trimmedLocation.isNotEmpty ? trimmedLocation : null,
          isPrimaryIncome: false,
          timestamp: timestamp ?? DateTime.now().millisecondsSinceEpoch,
        );
        await db.into(db.transactions).insert(adjustmentTx.toCompanion());
      }

      return AccountReconciliationResult(
        updatedAccount: updatedAccount,
        previousBalance: previousBalance,
        actualBalance: actualBalance,
        delta: delta,
        recordedTransaction: createdTxId != null,
        transactionId: createdTxId,
        syncedPayLaterPocketId: syncedPayLaterPocketId,
      );
    });
  }

  String _resolveAdjustmentCategoryId(
    List<CategoryModel> categories, {
    required List<String> preferredIds,
    required String fallbackType,
  }) {
    for (final preferredId in preferredIds) {
      for (final category in categories) {
        if (category.id == preferredId) {
          return category.id;
        }
      }
    }
    for (final category in categories) {
      if (category.type == fallbackType) {
        return category.id;
      }
    }
    return categories.first.id;
  }

  /// Menghapus akun secara atomik dengan proteksi integritas FK & akun default:
  /// - Ditolak jika akun masih dirujuk oleh minimal 1 transaksi.
  /// - Ditolak jika akun adalah satu-satunya akun `LIQUID`.
  /// - Ditolak jika akun `LIQUID` sedang menjadi akun pembayaran utama (`isDefaultPayment`).
  Future<void> deleteAccount(String accountId) async {
    await db.transaction(() async {
      final accountRow = await (db.select(db.accounts)
            ..where((a) => a.id.equals(accountId)))
          .getSingleOrNull();
      if (accountRow == null) {
        throw StateError('Account $accountId tidak ditemukan');
      }
      final account = accountRow.toModel();

      final referencedTxs = await (db.select(db.transactions)
            ..where(
              (t) =>
                  t.accountId.equals(accountId) |
                  t.destinationAccountId.equals(accountId),
            ))
          .get();
      if (referencedTxs.isNotEmpty) {
        throw AccountDeleteBlockedException(
          reason: AccountDeleteBlockReason.hasTransactions,
          transactionCount: referencedTxs.length,
        );
      }

      if (account.type == 'LIQUID') {
        final liquidAccounts = await (db.select(db.accounts)
              ..where((a) => a.type.equals('LIQUID')))
            .get();
        if (liquidAccounts.length <= 1) {
          throw const AccountDeleteBlockedException(
            reason: AccountDeleteBlockReason.onlyLiquidAccount,
          );
        }
        if (account.isDefaultPayment) {
          throw const AccountDeleteBlockedException(
            reason: AccountDeleteBlockReason.isDefaultLiquidAccount,
          );
        }
      }

      await (db.delete(db.accounts)..where((a) => a.id.equals(accountId))).go();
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

  /// Menyimpan konfigurasi siklus secara atomik (durasi, trigger_mode, fixed_day_of_month,
  /// serta opsional perubahan manual tanggal mulai siklus aktif `newActiveCycleStart`)
  /// dan menyinkronkan active_cycle_start serta active_cycle_end melalui RecalculationEngine.
  Future<void> saveCycleSettings({
    required int cycleDurationDays,
    required String triggerMode,
    int? fixedDayOfMonth,
    int? newActiveCycleStart,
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
        newActiveCycleStart: newActiveCycleStart,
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

  Stream<List<ReceivableParticipantModel>> watchReceivableParticipants(
    String pocketId,
  ) {
    final query = db.select(db.receivableParticipants)
      ..where((rp) => rp.pocketId.equals(pocketId))
      ..orderBy([
        (rp) => OrderingTerm.asc(rp.isMe),
        (rp) => OrderingTerm.asc(rp.createdAt),
      ]);
    return query.watch().map(
          (rows) => rows.map((r) => r.toModel()).toList(),
        );
  }

  Stream<List<ReceivableParticipantModel>> watchAllReceivableParticipants() {
    final query = db.select(db.receivableParticipants)
      ..orderBy([
        (rp) => OrderingTerm.asc(rp.isMe),
        (rp) => OrderingTerm.asc(rp.createdAt),
      ]);
    return query.watch().map(
          (rows) => rows.map((r) => r.toModel()).toList(),
        );
  }

  Future<List<ReceivableParticipantModel>> getReceivableParticipants(
    String pocketId,
  ) async {
    final query = db.select(db.receivableParticipants)
      ..where((rp) => rp.pocketId.equals(pocketId))
      ..orderBy([
        (rp) => OrderingTerm.asc(rp.isMe),
        (rp) => OrderingTerm.asc(rp.createdAt),
      ]);
    final rows = await query.get();
    return rows.map((r) => r.toModel()).toList();
  }

  Stream<List<PocketItemModel>> watchPocketItems(String pocketId) {
    final query = db.select(db.pocketItems)
      ..where((pi) => pi.pocketId.equals(pocketId))
      ..orderBy([
        (pi) => OrderingTerm.desc(pi.isDueBilled),
        (pi) => OrderingTerm.asc(pi.nextDueAt),
        (pi) => OrderingTerm.asc(pi.createdAt),
      ]);
    return query.watch().map(
          (rows) => rows.map((r) => r.toModel()).toList(),
        );
  }

  Stream<List<PocketItemModel>> watchAllPocketItems() {
    final query = db.select(db.pocketItems)
      ..orderBy([
        (pi) => OrderingTerm.desc(pi.isDueBilled),
        (pi) => OrderingTerm.asc(pi.nextDueAt),
        (pi) => OrderingTerm.asc(pi.createdAt),
      ]);
    return query.watch().map(
          (rows) => rows.map((r) => r.toModel()).toList(),
        );
  }

  Future<List<PocketItemModel>> getPocketItems(String pocketId) async {
    final query = db.select(db.pocketItems)
      ..where((pi) => pi.pocketId.equals(pocketId))
      ..orderBy([
        (pi) => OrderingTerm.desc(pi.isDueBilled),
        (pi) => OrderingTerm.asc(pi.nextDueAt),
        (pi) => OrderingTerm.asc(pi.createdAt),
      ]);
    final rows = await query.get();
    return rows.map((r) => r.toModel()).toList();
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
