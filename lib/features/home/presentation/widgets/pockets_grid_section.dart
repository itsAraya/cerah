import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/app_strings.dart';
import '../../../../core/models/pocket_model.dart';
import '../../../../core/models/receivable_participant_model.dart';
import '../../../../core/preferences/app_preferences_provider.dart';
import '../../../../core/providers/finance_providers.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../pockets/presentation/utils/pocket_ui_helpers.dart';
import '../../../pockets/presentation/widgets/archived_pockets_sheet.dart';
import '../../../pockets/presentation/widgets/pocket_form_bottom_sheet.dart';
import '../../../pockets/presentation/widgets/receivable_detail_sheet.dart';

class PocketsGridSection extends ConsumerWidget {
  const PocketsGridSection({super.key});

  void _openPocketForm(BuildContext context, {PocketModel? pocket}) {
    showPocketFormBottomSheet(context, pocket: pocket);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(appPreferencesProvider);
    final strings = AppStrings.of(context);
    final palette = AppPalette.of(context);
    final pocketsAsync = ref.watch(pocketsStreamProvider);
    final archivedPockets =
        ref.watch(archivedPocketsProvider).valueOrNull ?? const [];
    final allParticipants =
        ref.watch(allReceivableParticipantsStreamProvider).value ?? const [];
    final participantsByPocket = <String, List<ReceivableParticipantModel>>{};
    for (final rp in allParticipants) {
      participantsByPocket.putIfAbsent(rp.pocketId, () => []).add(rp);
    }
    final engine = ref.watch(recalculationEngineProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Text(
                strings.pocketsSectionTitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: palette.textPrimary,
                  letterSpacing: -0.3,
                ),
              ),
            ),
            const SizedBox(width: 8),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 226),
              child: Wrap(
                spacing: 6,
                runSpacing: 6,
                alignment: WrapAlignment.end,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  if (archivedPockets.isNotEmpty)
                    Material(
                      color: palette.surfaceCard,
                      borderRadius: BorderRadius.circular(100),
                      child: InkWell(
                        key: const Key('btn_open_archived_pockets'),
                        onTap: () => showArchivedPocketsSheet(context),
                        borderRadius: BorderRadius.circular(100),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 4,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.inventory_2_outlined,
                                size: 13,
                                color: palette.textSecondary,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                strings.archivedPocketsChipLabel(
                                  archivedPockets.length,
                                ),
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: palette.textSecondary,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  pocketsAsync.when(
                    data: (pockets) {
                      final totalLocked =
                          engine.calculateTotalLockedPockets(pockets);
                      return Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: palette.softContainer,
                          borderRadius: BorderRadius.circular(100),
                        ),
                        child: Text(
                          CurrencyFormatter.formatRupiah(totalLocked),
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: palette.softContainerText,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      );
                    },
                    loading: () => const SizedBox.shrink(),
                    error: (err, stack) => const SizedBox.shrink(),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        pocketsAsync.when(
          data: (pockets) {
            final activePockets = pockets.where((p) => p.isActive).toList();

            if (activePockets.isEmpty) {
              return _buildEmptyPocketsCard(context, palette, strings);
            }

            return GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                mainAxisExtent: 158,
              ),
              itemCount: activePockets.length + 1, // +1 untuk + Tambah Pocket
              itemBuilder: (context, index) {
                if (index == activePockets.length) {
                  return _buildAddPocketCard(context, palette, strings);
                }
                final pocket = activePockets[index];
                final pocketParticipants =
                    participantsByPocket[pocket.id] ?? const [];
                return _buildPocketCard(
                  context,
                  pocket,
                  palette,
                  strings,
                  participants: pocketParticipants,
                );
              },
            );
          },
          loading: () => const Center(
            child: Padding(
              padding: EdgeInsets.all(24.0),
              child: CircularProgressIndicator(),
            ),
          ),
          error: (e, stack) => Text(
            strings.failedToLoadPockets(e),
            style: TextStyle(color: palette.deficitAlert),
          ),
        ),
      ],
    );
  }

  Widget _buildEmptyPocketsCard(
    BuildContext context,
    AppPalette palette,
    AppStrings strings,
  ) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: palette.surfaceCard,
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: palette.surfaceBorder),
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: palette.softContainer,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Icon(
              Icons.account_balance_wallet_outlined,
              size: 28,
              color: palette.softContainerText,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            strings.noActivePocketsTitle,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: palette.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            strings.noActivePocketsSubtitle,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12,
              color: palette.textSecondary,
            ),
          ),
          const SizedBox(height: 14),
          OutlinedButton.icon(
            key: const Key('btn_add_pocket_empty'),
            onPressed: () => _openPocketForm(context),
            icon: const Icon(Icons.add_rounded, size: 18),
            label: Text(strings.addPocketButton),
            style: OutlinedButton.styleFrom(
              foregroundColor: palette.primaryAction,
              backgroundColor: palette.softContainer.withValues(alpha: 0.45),
              side: BorderSide(
                color: palette.primaryAction.withValues(alpha: 0.35),
                width: 1.2,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppRadii.control),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPocketCard(
    BuildContext context,
    PocketModel pocket,
    AppPalette palette,
    AppStrings strings, {
    List<ReceivableParticipantModel> participants = const [],
  }) {
    final isDebtReceivable =
        pocket.behaviorType == PocketModel.behaviorDebtReceivable;
    final isDebtPayable =
        pocket.behaviorType == PocketModel.behaviorDebtPayable;
    final hasTarget = !isDebtReceivable && pocket.targetAmount > 0;
    final progress = hasTarget
        ? (pocket.allocatedAmount / pocket.targetAmount).clamp(0.0, 1.0)
        : 0.0;
    final badgeStyle = PocketUiHelpers.getBehaviorStyle(
      pocket.behaviorType,
      palette: palette,
      strings: strings,
    );
    final receivableFriends =
        participants.where((p) => !p.isMe).toList();
    final hasMultiParticipants =
        isDebtReceivable && participants.isNotEmpty;
    final settledFriendsCount =
        receivableFriends.where((p) => p.isSettled).length;

    return InkWell(
      key: Key('pocket_card_${pocket.id}'),
      onTap: () {
        if (hasMultiParticipants) {
          showReceivableDetailSheet(context, pocket: pocket);
        } else {
          _openPocketForm(context, pocket: pocket);
        }
      },
      borderRadius: BorderRadius.circular(AppRadii.card),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: palette.surfaceCard,
          borderRadius: BorderRadius.circular(AppRadii.card),
          border: Border.all(color: palette.surfaceBorder, width: 1),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: palette.isDark ? 0.14 : 0.02),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: badgeStyle.iconBackgroundColor,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    PocketUiHelpers.getIconData(pocket.icon),
                    size: 20,
                    color: badgeStyle.iconColor,
                  ),
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (badgeStyle.badgeLabel != null)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: badgeStyle.badgeBackgroundColor,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            badgeStyle.badgeLabel!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 9,
                              fontWeight: FontWeight.w700,
                              color: badgeStyle.badgeTextColor,
                            ),
                          ),
                        ),
                      if (!isDebtReceivable) ...[
                        if (badgeStyle.badgeLabel != null)
                          const SizedBox(height: 2),
                        Container(
                          key: Key('pocket_period_badge_${pocket.id}'),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: palette.softContainer,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            strings.pocketCardPeriodBadge(
                              value: pocket.billingPeriodValue,
                              unit: pocket.billingPeriodUnit,
                              isRecurring: pocket.isRecurring,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 9,
                              fontWeight: FontWeight.w700,
                              color: palette.softContainerText,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  pocket.name,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: palette.textPrimary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    CurrencyFormatter.formatRupiah(pocket.allocatedAmount),
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: badgeStyle.amountColor,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                if (isDebtReceivable) ...[
                  if (receivableFriends.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(100),
                      child: LinearProgressIndicator(
                        value: (settledFriendsCount / receivableFriends.length)
                            .clamp(0.0, 1.0),
                        minHeight: 5,
                        backgroundColor: palette.positiveBackground,
                        valueColor: AlwaysStoppedAnimation<Color>(
                          palette.positiveIndicator,
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      strings.receivablePaidProgress(
                        settledFriendsCount,
                        receivableFriends.length,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 10,
                        color: palette.positiveIndicator,
                        fontWeight: FontWeight.w700,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ] else ...[
                    const SizedBox(height: 6),
                    Text(
                      strings.activeReceivableStatus(
                        CurrencyFormatter.formatRupiah(pocket.allocatedAmount),
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 10,
                        color: palette.textSecondary,
                        fontWeight: FontWeight.w600,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ] else if (isDebtPayable) ...[
                  if (hasTarget) ...[
                    const SizedBox(height: 6),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(100),
                      child: LinearProgressIndicator(
                        value: progress,
                        minHeight: 5,
                        backgroundColor: palette.deficitBackground,
                        valueColor: AlwaysStoppedAnimation<Color>(
                          palette.deficitAlert,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 4),
                  Text(
                    strings.debtPayableStatus(
                      CurrencyFormatter.formatRupiah(pocket.allocatedAmount),
                      CurrencyFormatter.formatRupiah(pocket.targetAmount),
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 10,
                      color: palette.textSecondary,
                      fontWeight: FontWeight.w500,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ] else if (hasTarget) ...[
                  const SizedBox(height: 6),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(100),
                    child: LinearProgressIndicator(
                      value: progress,
                      minHeight: 5,
                      backgroundColor: palette.softContainer,
                      valueColor: AlwaysStoppedAnimation<Color>(
                        palette.primaryAction,
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${CurrencyFormatter.formatRupiah(pocket.allocatedAmount)} / ${CurrencyFormatter.formatRupiah(pocket.targetAmount)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 10,
                      color: palette.textSecondary,
                      fontWeight: FontWeight.w500,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAddPocketCard(
    BuildContext context,
    AppPalette palette,
    AppStrings strings,
  ) {
    return InkWell(
      key: const Key('btn_add_pocket_grid'),
      onTap: () => _openPocketForm(context),
      borderRadius: BorderRadius.circular(AppRadii.card),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: palette.softContainer.withValues(alpha: 0.35),
          borderRadius: BorderRadius.circular(AppRadii.card),
          border: Border.all(
            color: palette.primaryAction.withValues(alpha: 0.35),
            width: 1.5,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.add_circle_outline_rounded,
              color: palette.primaryAction,
              size: 28,
            ),
            const SizedBox(height: 6),
            Text(
              strings.addPocketButton,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: palette.primaryAction,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
