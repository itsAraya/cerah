import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/models/pocket_model.dart';
import '../../../../core/providers/finance_providers.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../pockets/presentation/utils/pocket_ui_helpers.dart';
import '../../../pockets/presentation/widgets/pocket_form_bottom_sheet.dart';

class PocketsGridSection extends ConsumerWidget {
  const PocketsGridSection({super.key});

  void _openPocketForm(BuildContext context, {PocketModel? pocket}) {
    showPocketFormBottomSheet(context, pocket: pocket);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pocketsAsync = ref.watch(pocketsStreamProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Expanded(
              child: Text(
                'Amplop Anggaran (Pockets)',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                  letterSpacing: -0.3,
                ),
              ),
            ),
            const SizedBox(width: 8),
            pocketsAsync.when(
              data: (pockets) {
                final totalLocked = pockets
                    .where((p) => p.isActive)
                    .fold<int>(0, (sum, p) => sum + p.allocatedAmount);
                return Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppColors.softContainer,
                    borderRadius: BorderRadius.circular(100),
                  ),
                  child: Text(
                    CurrencyFormatter.formatRupiah(totalLocked),
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: AppColors.softContainerText,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                );
              },
              loading: () => const SizedBox.shrink(),
              error: (err, stack) => const SizedBox.shrink(),
            ),
          ],
        ),
        const SizedBox(height: 14),
        pocketsAsync.when(
          data: (pockets) {
            final activePockets = pockets.where((p) => p.isActive).toList();

            if (activePockets.isEmpty) {
              return _buildEmptyPocketsCard(context);
            }

            return GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                childAspectRatio: 1.05,
              ),
              itemCount: activePockets.length + 1, // +1 untuk + Tambah Pocket
              itemBuilder: (context, index) {
                if (index == activePockets.length) {
                  return _buildAddPocketCard(context);
                }
                final pocket = activePockets[index];
                return _buildPocketCard(context, pocket);
              },
            );
          },
          loading: () => const Center(
            child: Padding(
              padding: EdgeInsets.all(24.0),
              child: CircularProgressIndicator(),
            ),
          ),
          error: (e, stack) => Text('Gagal memuat pocket: $e'),
        ),
      ],
    );
  }

  Widget _buildEmptyPocketsCard(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.surfaceCard,
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: AppColors.surfaceBorder),
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.softContainer,
              borderRadius: BorderRadius.circular(16),
            ),
            child: const Icon(
              Icons.account_balance_wallet_outlined,
              size: 28,
              color: AppColors.softContainerText,
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            'Belum Ada Pocket Aktif',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Buat amplop anggaran untuk mengunci kewajiban rutin agar saldo bebas pakai selalu jujur.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 14),
          OutlinedButton.icon(
            key: const Key('btn_add_pocket_empty'),
            onPressed: () => _openPocketForm(context),
            icon: const Icon(Icons.add_rounded, size: 18),
            label: const Text('Tambah Pocket'),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.primaryAction,
              backgroundColor: AppColors.softContainer.withValues(alpha: 0.45),
              side: BorderSide(
                color: AppColors.primaryAction.withValues(alpha: 0.35),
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

  Widget _buildPocketCard(BuildContext context, PocketModel pocket) {
    final hasTarget = pocket.targetAmount > 0;
    final progress = hasTarget
        ? (pocket.allocatedAmount / pocket.targetAmount).clamp(0.0, 1.0)
        : 0.0;
    final isPayLaterReserve = pocket.behaviorType == 'INSTALLMENT_RESERVE';

    return InkWell(
      key: Key('pocket_card_${pocket.id}'),
      onTap: () => _openPocketForm(context, pocket: pocket),
      borderRadius: BorderRadius.circular(AppRadii.card),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.surfaceCard,
          borderRadius: BorderRadius.circular(AppRadii.card),
          border: Border.all(color: AppColors.surfaceBorder, width: 1),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.02),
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
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: isPayLaterReserve
                        ? const Color(0xFFFEF3C7)
                        : AppColors.softContainer,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    PocketUiHelpers.getIconData(pocket.icon),
                    size: 20,
                    color: isPayLaterReserve
                        ? AppColors.warningIndicator
                        : AppColors.softContainerText,
                  ),
                ),
              if (isPayLaterReserve)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEF3C7),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: const Text(
                    'Akrual',
                    style: TextStyle(
                      fontSize: 9,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFFB45309),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                pocket.name,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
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
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: AppColors.primaryAction,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              if (hasTarget) ...[
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(100),
                  child: LinearProgressIndicator(
                    value: progress,
                    minHeight: 5,
                    backgroundColor: AppColors.softContainer,
                    valueColor: const AlwaysStoppedAnimation<Color>(
                      AppColors.primaryAction,
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${CurrencyFormatter.formatRupiah(pocket.allocatedAmount)} / ${CurrencyFormatter.formatRupiah(pocket.targetAmount)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 10,
                    color: AppColors.textSecondary,
                    fontWeight: FontWeight.w500,
                    fontFeatures: [FontFeature.tabularFigures()],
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

  Widget _buildAddPocketCard(BuildContext context) {
    return InkWell(
      key: const Key('btn_add_pocket_grid'),
      onTap: () => _openPocketForm(context),
      borderRadius: BorderRadius.circular(AppRadii.card),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.softContainer.withValues(alpha: 0.35),
          borderRadius: BorderRadius.circular(AppRadii.card),
          border: Border.all(
            color: AppColors.primaryAction.withValues(alpha: 0.35),
            width: 1.5,
          ),
        ),
        child: const Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.add_circle_outline_rounded,
              color: AppColors.primaryAction,
              size: 28,
            ),
            SizedBox(height: 6),
            Text(
              'Tambah Pocket',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: AppColors.primaryAction,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
