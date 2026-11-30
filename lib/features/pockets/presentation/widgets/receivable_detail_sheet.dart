import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/app_strings.dart';
import '../../../../core/models/account_model.dart';
import '../../../../core/models/pocket_model.dart';
import '../../../../core/models/receivable_participant_model.dart';
import '../../../../core/preferences/app_preferences_provider.dart';
import '../../../../core/providers/finance_providers.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../core/widgets/cerah_snackbar.dart';
import '../../../qris/presentation/my_qris_sheet.dart';
import '../split_bill_screen.dart';
import '../utils/pocket_ui_helpers.dart';
import 'close_pocket_dialog.dart';
import 'pocket_form_bottom_sheet.dart';

Future<void> showReceivableDetailSheet(
  BuildContext context, {
  required PocketModel pocket,
}) {
  final palette = AppPalette.of(context);
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: palette.surfaceCard,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadii.sheet)),
    ),
    builder: (context) => ReceivableDetailSheet(pocket: pocket),
  );
}

/// Menghasilkan teks rincian tagihan rapi siap salin ke grup WhatsApp.
String buildWhatsAppBillSummary({
  required PocketModel pocket,
  required List<ReceivableParticipantModel> participants,
  required AppStrings strings,
}) {
  final friends = participants.where((p) => !p.isMe).toList();
  final totalUnpaid =
      friends.fold<int>(0, (sum, p) => sum + p.remainingAmount);

  final buffer = StringBuffer();
  buffer.writeln(strings.waBillHeader(pocket.name));
  buffer.writeln('------------------------------');

  for (final p in friends) {
    final shareStr = CurrencyFormatter.formatRupiah(p.shareAmount);
    if (p.isSettled) {
      buffer.writeln('- ${p.name}: $shareStr [LUNAS]');
    } else if (p.isPartiallyPaid) {
      final remStr = CurrencyFormatter.formatRupiah(p.remainingAmount);
      buffer.writeln('- ${p.name}: $shareStr (${strings.receivableRemainingLabel(remStr)})');
    } else {
      buffer.writeln('- ${p.name}: $shareStr');
    }
    if (p.itemSummary != null && p.itemSummary!.trim().isNotEmpty) {
      buffer.writeln('  (${p.itemSummary!.trim()})');
    }
  }

  buffer.writeln('------------------------------');
  buffer.writeln(
    strings.waBillTotalUnpaid(CurrencyFormatter.formatRupiah(totalUnpaid)),
  );
  buffer.write(strings.waBillFooter());
  return buffer.toString();
}

class ReceivableDetailSheet extends ConsumerWidget {
  final PocketModel pocket;

  const ReceivableDetailSheet({
    super.key,
    required this.pocket,
  });

  Future<void> _copyBillSummary(
    BuildContext context, {
    required PocketModel currentPocket,
    required List<ReceivableParticipantModel> participants,
    required AppStrings strings,
  }) async {
    final text = buildWhatsAppBillSummary(
      pocket: currentPocket,
      participants: participants,
      strings: strings,
    );
    await Clipboard.setData(ClipboardData(text: text));
    if (!context.mounted) return;
    showCerahSnackBar(
      context,
      message: strings.billSummaryCopiedSnackbar,
      icon: Icons.copy_rounded,
    );
  }

  Future<void> _openSettleDialog(
    BuildContext context,
    WidgetRef ref, {
    required PocketModel currentPocket,
    required ReceivableParticipantModel participant,
    required bool isPartialMode,
    required List<AccountModel> liquidAccounts,
  }) async {
    if (liquidAccounts.isEmpty || participant.remainingAmount <= 0) return;

    final strings = AppStrings.of(context);

    final confirmed = await showDialog<({int amount, String accountId})>(
      context: context,
      builder: (_) => _SettleParticipantDialog(
        participant: participant,
        isPartialMode: isPartialMode,
        liquidAccounts: liquidAccounts,
        strings: strings,
      ),
    );

    if (confirmed == null || !context.mounted) return;

    final repo = ref.read(financeRepositoryProvider);
    final now = ref.read(transactionClockProvider)();
    final paid = await repo.settleReceivableParticipant(
      participantId: participant.id,
      paymentAmount: confirmed.amount,
      destinationAccountId: confirmed.accountId,
      timestamp: now,
    );

    if (!context.mounted) return;
    showCerahSnackBar(
      context,
      message: strings.settlementSavedSnackbar(
        participant.name,
        CurrencyFormatter.formatRupiah(paid),
      ),
    );

    // Auto-prompt ramah opsional bila seluruh peserta Split Bill kini sudah lunas
    if (currentPocket.isActive) {
      final updatedParticipants =
          await repo.getReceivableParticipants(currentPocket.id);
      final updatedFriends = updatedParticipants.where((p) => !p.isMe).toList();
      final allSettled = updatedFriends.isNotEmpty &&
          updatedFriends.every((p) => p.isSettled);
      if (allSettled && context.mounted) {
        final shouldClose = await showAutoCloseSettledPocketDialog(
          context,
          pocket: currentPocket,
          isReceivable: true,
        );
        if (shouldClose && context.mounted) {
          await repo.closePocketReleaseFunds(currentPocket.id);
          if (!context.mounted) return;
          final messenger = ScaffoldMessenger.maybeOf(context);
          Navigator.of(context).pop();
          showCerahSnackBar(
            context,
            messenger: messenger,
            message: strings.pocketClosedReleaseSnackbar(currentPocket.name),
            tone: CerahSnackBarTone.success,
            icon: Icons.check_circle_outline_rounded,
          );
        }
      }
    }
  }

  Future<void> _handleCloseReceivablePocket(
    BuildContext context,
    WidgetRef ref, {
    required PocketModel currentPocket,
    required List<AccountModel> liquidAccounts,
  }) async {
    final strings = AppStrings.of(context);
    final choice = await showClosePocketDialog(
      context,
      pocket: currentPocket,
      liquidAccounts: liquidAccounts,
    );
    if (choice == null || !context.mounted) return;

    await ref
        .read(financeRepositoryProvider)
        .closePocketReleaseFunds(currentPocket.id);
    if (!context.mounted) return;
    final messenger = ScaffoldMessenger.maybeOf(context);
    Navigator.of(context).pop();
    showCerahSnackBar(
      context,
      messenger: messenger,
      message: strings.pocketClosedReleaseSnackbar(currentPocket.name),
      tone: CerahSnackBarTone.success,
      icon: Icons.check_circle_outline_rounded,
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(appPreferencesProvider);
    final strings = AppStrings.of(context);
    final palette = AppPalette.of(context);

    final pockets = ref.watch(pocketsStreamProvider).value ?? const [];
    final currentPocket = pockets
            .where((p) => p.id == pocket.id)
            .firstOrNull ??
        pocket;

    final participantsAsync =
        ref.watch(receivableParticipantsByPocketProvider(currentPocket.id));
    final accounts = ref.watch(accountsStreamProvider).value ?? const [];
    final liquidAccounts = accounts.where((a) => a.type == 'LIQUID').toList();

    final badgeStyle = PocketUiHelpers.getBehaviorStyle(
      currentPocket.behaviorType,
      palette: palette,
      strings: strings,
    );

    final maxHeight = MediaQuery.sizeOf(context).height * 0.88;

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxHeight),
      child: participantsAsync.when(
        loading: () => const Padding(
          padding: EdgeInsets.all(32),
          child: Center(child: CircularProgressIndicator()),
        ),
        error: (e, _) => Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            '$e',
            style: TextStyle(color: palette.deficitAlert),
          ),
        ),
        data: (participants) {
          final friends = participants.where((p) => !p.isMe).toList();
          final meParticipants = participants.where((p) => p.isMe).toList();
          final settledFriendsCount =
              friends.where((p) => p.isSettled).length;
          final totalFriendsCount = friends.length;
          final progress = totalFriendsCount > 0
              ? (settledFriendsCount / totalFriendsCount).clamp(0.0, 1.0)
              : 0.0;

          final sortedFriends = [...friends]..sort((a, b) {
              if (a.isSettled != b.isSettled) {
                return a.isSettled ? 1 : -1;
              }
              return a.createdAt.compareTo(b.createdAt);
            });

          final orderedAll = [...sortedFriends, ...meParticipants];

          return Stack(
            children: [
              SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 96),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Drag Handle
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: palette.surfaceBorder,
                          borderRadius: BorderRadius.circular(100),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Header
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: badgeStyle.iconBackgroundColor,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Icon(
                            PocketUiHelpers.getIconData(currentPocket.icon),
                            size: 22,
                            color: badgeStyle.iconColor,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                currentPocket.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 19,
                                  fontWeight: FontWeight.w800,
                                  color: palette.textPrimary,
                                  letterSpacing: -0.3,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                strings.receivableDetailTitle,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: palette.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          onPressed: () => Navigator.of(context).pop(),
                          icon: Icon(
                            Icons.close_rounded,
                            color: palette.textSecondary,
                          ),
                          tooltip: strings.closeTooltip,
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    // Summary Banner
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: palette.backgroundCanvas,
                        borderRadius: BorderRadius.circular(AppRadii.card),
                        border: Border.all(color: palette.surfaceBorder),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Text(
                                  strings.currentReceivableLabel,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: palette.textSecondary,
                                  ),
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: palette.positiveBackground,
                                  borderRadius: BorderRadius.circular(100),
                                ),
                                child: Text(
                                  settledFriendsCount == totalFriendsCount &&
                                          totalFriendsCount > 0
                                      ? strings.receivableAllSettledBadge
                                      : strings.receivablePaidProgress(
                                          settledFriendsCount,
                                          totalFriendsCount,
                                        ),
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: palette.positiveIndicator,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(
                              CurrencyFormatter.formatRupiah(
                                currentPocket.allocatedAmount,
                              ),
                              key: const Key('receivable_detail_total'),
                              style: TextStyle(
                                fontSize: 28,
                                fontWeight: FontWeight.w800,
                                color: palette.positiveIndicator,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ),
                          if (totalFriendsCount > 0) ...[
                            const SizedBox(height: 10),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(100),
                              child: LinearProgressIndicator(
                                value: progress,
                                minHeight: 6,
                                backgroundColor: palette.surfaceBorder,
                                valueColor: AlwaysStoppedAnimation<Color>(
                                  palette.positiveIndicator,
                                ),
                              ),
                            ),
                          ],
                          if (meParticipants.isNotEmpty) ...[
                            const SizedBox(height: 10),
                            Text(
                              '${strings.splitMyShareLabel}: ${CurrencyFormatter.formatRupiah(meParticipants.first.shareAmount)}',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: palette.textSecondary,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Quick Management Chips (Edit Split & Edit/Delete Pocket)
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        ActionChip(
                          key: const Key('btn_edit_split_bill'),
                          side: BorderSide.none,
                          avatar: Icon(
                            Icons.call_split_rounded,
                            size: 16,
                            color: palette.softContainerText,
                          ),
                          label: Text(strings.editSplitBillButton),
                          onPressed: () {
                            Navigator.of(context).pop();
                            Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => SplitBillScreen(
                                  existingPocket: currentPocket,
                                ),
                              ),
                            );
                          },
                        ),
                        ActionChip(
                          key: const Key('btn_edit_receivable_pocket'),
                          side: BorderSide.none,
                          avatar: Icon(
                            Icons.edit_outlined,
                            size: 16,
                            color: palette.softContainerText,
                          ),
                          label: Text(strings.editOrDeletePocketButton),
                          onPressed: () {
                            Navigator.of(context).pop();
                            showPocketFormBottomSheet(
                              context,
                              pocket: currentPocket,
                            );
                          },
                        ),
                        if (currentPocket.isActive)
                          ActionChip(
                            key: const Key('btn_close_receivable_pocket'),
                            side: BorderSide.none,
                            backgroundColor: palette.positiveBackground,
                            avatar: Icon(
                              Icons.check_circle_outline_rounded,
                              size: 16,
                              color: palette.positiveIndicator,
                            ),
                            label: Text(
                              strings.closePocketButton,
                              style: TextStyle(
                                color: palette.positiveIndicator,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            onPressed: () => _handleCloseReceivablePocket(
                              context,
                              ref,
                              currentPocket: currentPocket,
                              liquidAccounts: liquidAccounts,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    // Participant Checklist
                    Text(
                      strings.splitParticipantsSectionTitle,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: palette.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 10),

                    ...orderedAll.map(
                      (p) => _ParticipantChecklistTile(
                        participant: p,
                        palette: palette,
                        strings: strings,
                        onMarkFullPaid: p.isMe || p.isSettled
                            ? null
                            : () => _openSettleDialog(
                                  context,
                                  ref,
                                  currentPocket: currentPocket,
                                  participant: p,
                                  isPartialMode: false,
                                  liquidAccounts: liquidAccounts,
                                ),
                        onPayPartial: p.isMe || p.isSettled
                            ? null
                            : () => _openSettleDialog(
                                  context,
                                  ref,
                                  currentPocket: currentPocket,
                                  participant: p,
                                  isPartialMode: true,
                                  liquidAccounts: liquidAccounts,
                                ),
                      ),
                    ),
                  ],
                ),
              ),

              // Sticky Bottom Copy Button with Soft Canvas Gradient Fade (No Blur)
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        palette.surfaceCard.withValues(alpha: 0.0),
                        palette.surfaceCard.withValues(alpha: 0.94),
                        palette.surfaceCard,
                      ],
                      stops: const [0.0, 0.35, 1.0],
                    ),
                  ),
                  child: SafeArea(
                    top: false,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 16, 20, 14),
                      child: Row(
                        children: [
                          Expanded(
                            child: SizedBox(
                              height: 50,
                              child: FilledButton.tonalIcon(
                                key: const Key(
                                  'btn_show_my_qris_from_receivable',
                                ),
                                style: FilledButton.styleFrom(
                                  backgroundColor: palette.softContainer,
                                  foregroundColor: palette.softContainerText,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 12,
                                  ),
                                ),
                                onPressed: () {
                                  final summaryText = buildWhatsAppBillSummary(
                                    pocket: currentPocket,
                                    participants: participants,
                                    strings: strings,
                                  );
                                  showMyQrisSheet(
                                    context,
                                    billTitle: currentPocket.name,
                                    billAmount: currentPocket.allocatedAmount,
                                    shareCaption: summaryText,
                                  );
                                },
                                icon: const Icon(
                                  Icons.qr_code_2_rounded,
                                  size: 18,
                                ),
                                label: Text(
                                  strings.showMyQrisButton,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: SizedBox(
                              height: 50,
                              child: FilledButton.icon(
                                key: const Key('btn_copy_split_summary'),
                                style: FilledButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 12,
                                  ),
                                ),
                                onPressed: () => _copyBillSummary(
                                  context,
                                  currentPocket: currentPocket,
                                  participants: participants,
                                  strings: strings,
                                ),
                                icon: const Icon(Icons.copy_rounded, size: 18),
                                label: Text(
                                  strings.copyBillSummaryButton,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _ParticipantChecklistTile extends StatelessWidget {
  final ReceivableParticipantModel participant;
  final AppPalette palette;
  final AppStrings strings;
  final VoidCallback? onMarkFullPaid;
  final VoidCallback? onPayPartial;

  const _ParticipantChecklistTile({
    required this.participant,
    required this.palette,
    required this.strings,
    this.onMarkFullPaid,
    this.onPayPartial,
  });

  @override
  Widget build(BuildContext context) {
    final isSettled = participant.isSettled;
    final isPartial = participant.isPartiallyPaid;

    final Color statusBg;
    final Color statusFg;
    final String statusText;

    if (participant.isMe) {
      statusBg = palette.softContainer;
      statusFg = palette.softContainerText;
      statusText = strings.receivableMyShareBadge;
    } else if (isSettled) {
      statusBg = palette.positiveBackground;
      statusFg = palette.positiveIndicator;
      statusText = strings.receivableStatusSettled;
    } else if (isPartial) {
      statusBg = palette.warningBackground;
      statusFg = palette.warningText;
      statusText = strings.receivableStatusPartial;
    } else {
      statusBg = palette.softContainer;
      statusFg = palette.softContainerText;
      statusText = strings.receivableStatusUnpaid;
    }

    return Container(
      key: Key('participant_tile_${participant.id}'),
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: palette.backgroundCanvas,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isSettled && !participant.isMe
              ? palette.positiveIndicator.withValues(alpha: 0.35)
              : palette.surfaceBorder,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                participant.isMe
                    ? Icons.person_rounded
                    : (isSettled
                        ? Icons.check_circle_rounded
                        : Icons.radio_button_unchecked_rounded),
                size: 20,
                color: participant.isMe
                    ? palette.primaryAction
                    : (isSettled
                        ? palette.positiveIndicator
                        : palette.textMuted),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            participant.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: palette.textPrimary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: statusBg,
                            borderRadius: BorderRadius.circular(100),
                          ),
                          child: Text(
                            statusText,
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: statusFg,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (participant.itemSummary != null &&
                        participant.itemSummary!.trim().isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        participant.itemSummary!,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11,
                          color: palette.textSecondary,
                        ),
                      ),
                    ],
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 10,
                      runSpacing: 4,
                      children: [
                        Text(
                          CurrencyFormatter.formatRupiah(
                            participant.shareAmount,
                          ),
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: participant.isMe
                                ? palette.textPrimary
                                : (isSettled
                                    ? palette.positiveIndicator
                                    : palette.primaryAction),
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                        if (!participant.isMe && isPartial)
                          Text(
                            '${strings.receivablePaidLabel(CurrencyFormatter.formatRupiah(participant.paidAmount))} • ${strings.receivableRemainingLabel(CurrencyFormatter.formatRupiah(participant.remainingAmount))}',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: palette.warningText,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (!participant.isMe && !isSettled) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: FilledButton.tonalIcon(
                    key: Key('btn_settle_full_${participant.id}'),
                    onPressed: onMarkFullPaid,
                    style: FilledButton.styleFrom(
                      backgroundColor: palette.positiveBackground,
                      foregroundColor: palette.positiveIndicator,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    icon: const Icon(Icons.check_rounded, size: 16),
                    label: Text(
                      strings.markAsPaidButton,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                OutlinedButton(
                  key: Key('btn_settle_partial_${participant.id}'),
                  onPressed: onPayPartial,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: palette.primaryAction,
                    side: BorderSide(color: palette.surfaceBorder),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: Text(
                    strings.payPartialButton,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _SettleParticipantDialog extends StatefulWidget {
  final ReceivableParticipantModel participant;
  final bool isPartialMode;
  final List<AccountModel> liquidAccounts;
  final AppStrings strings;

  const _SettleParticipantDialog({
    required this.participant,
    required this.isPartialMode,
    required this.liquidAccounts,
    required this.strings,
  });

  @override
  State<_SettleParticipantDialog> createState() =>
      _SettleParticipantDialogState();
}

class _SettleParticipantDialogState extends State<_SettleParticipantDialog> {
  late final TextEditingController _amountController;
  late String _selectedAccountId;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _selectedAccountId = widget.liquidAccounts
        .firstWhere(
          (a) => a.isDefaultPayment,
          orElse: () => widget.liquidAccounts.first,
        )
        .id;
    _amountController = TextEditingController(
      text: widget.isPartialMode
          ? ''
          : CurrencyFormatter.formatPlainNumber(
              widget.participant.remainingAmount,
            ),
    );
  }

  @override
  void dispose() {
    _amountController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final onPrimary = palette.isDark ? const Color(0xFF081E2E) : Colors.white;
    final strings = widget.strings;

    return AlertDialog(
      title: Text(strings.settleConfirmTitle(widget.participant.name)),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              strings.settleAmountLabel,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: palette.textSecondary,
              ),
            ),
            const SizedBox(height: 6),
            TextField(
              key: const Key('settle_amount_field'),
              controller: _amountController,
              readOnly: !widget.isPartialMode,
              autofocus: widget.isPartialMode,
              keyboardType: TextInputType.number,
              inputFormatters: const [RupiahInputFormatter()],
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: palette.positiveIndicator,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
              decoration: InputDecoration(
                prefixText: 'Rp ',
                hintText: CurrencyFormatter.formatPlainNumber(
                  widget.participant.remainingAmount,
                ),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              strings.settleDestinationAccountLabel,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: palette.textSecondary,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: widget.liquidAccounts.map((acc) {
                final selected = _selectedAccountId == acc.id;
                return ChoiceChip(
                  key: Key('settle_account_${acc.id}'),
                  visualDensity: VisualDensity.compact,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  side: BorderSide.none,
                  showCheckmark: false,
                  label: Text(acc.name),
                  selected: selected,
                  selectedColor: palette.primaryAction,
                  backgroundColor: palette.softContainer,
                  labelStyle: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: selected ? onPrimary : palette.softContainerText,
                  ),
                  onSelected: (_) =>
                      setState(() => _selectedAccountId = acc.id),
                );
              }).toList(),
            ),
            if (_errorText != null) ...[
              const SizedBox(height: 10),
              Text(
                _errorText!,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: palette.deficitAlert,
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(strings.cancelButton),
        ),
        FilledButton(
          key: const Key('btn_confirm_settle_participant'),
          onPressed: () {
            final parsedAmount =
                CurrencyFormatter.parseRupiah(_amountController.text);
            if (parsedAmount <= 0) {
              setState(() => _errorText = strings.settleAmountInvalidError);
              return;
            }
            Navigator.of(context).pop((
              amount: parsedAmount,
              accountId: _selectedAccountId,
            ));
          },
          child: Text(strings.confirmSettlementButton),
        ),
      ],
    );
  }
}
