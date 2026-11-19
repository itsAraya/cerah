import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/providers/finance_providers.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/currency_formatter.dart';

class HeroSafeToSpendCard extends ConsumerWidget {
  const HeroSafeToSpendCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final safeToSpendAsync = ref.watch(mainSafeToSpendProvider);
    final dailyLimitAsync = ref.watch(dailySpendingLimitProvider);
    final totalReceivablesAsync = ref.watch(totalReceivablesProvider);
    final effectiveMainAsync = ref.watch(effectiveMainWithReceivablesProvider);
    final accountsAsync = ref.watch(accountsStreamProvider);
    final pocketsAsync = ref.watch(pocketsStreamProvider);
    final engine = ref.watch(recalculationEngineProvider);

    return safeToSpendAsync.when(
      data: (safeToSpend) {
        final isDeficit = safeToSpend < 0;

        final totalLiquid = accountsAsync.value
                ?.where((a) => a.type == 'LIQUID')
                .fold<int>(0, (sum, a) => sum + a.balance) ??
            0;

        final totalLocked = pocketsAsync.value != null
            ? engine.calculateTotalLockedPockets(pocketsAsync.value!)
            : 0;

        final totalReceivables = totalReceivablesAsync.value ?? 0;
        final effectiveMain =
            effectiveMainAsync.value ?? (safeToSpend + totalReceivables);

        final dailyLimit = dailyLimitAsync.value ?? 0;

        return Container(
          key: const Key('hero_safe_to_spend_card'),
          width: double.infinity,
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadii.hero),
            gradient: isDeficit
                ? null
                : const LinearGradient(
                    colors: [
                      AppColors.heroGradientStart,
                      AppColors.heroGradientEnd,
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
            color: isDeficit ? AppColors.deficitBackground : null,
            border: isDeficit
                ? Border.all(color: AppColors.deficitBorder, width: 1.5)
                : null,
            boxShadow: [
              BoxShadow(
                color: isDeficit
                    ? AppColors.deficitAlert.withValues(alpha: 0.08)
                    : AppColors.heroGradientStart.withValues(alpha: 0.22),
                blurRadius: 20,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Label Header
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        Icon(
                          isDeficit
                              ? Icons.warning_amber_rounded
                              : Icons.shield_outlined,
                          color: isDeficit
                              ? AppColors.deficitAlert
                              : Colors.white.withValues(alpha: 0.9),
                          size: 18,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            isDeficit ? 'DEFISIT ANGGARAN' : 'Uang Bebas Pakai',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: isDeficit
                                  ? AppColors.deficitAlert
                                  : Colors.white.withValues(alpha: 0.92),
                              letterSpacing: 0.3,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: isDeficit
                          ? AppColors.deficitAlert.withValues(alpha: 0.12)
                          : Colors.white.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      isDeficit ? 'PERIKSA POCKET' : 'AMAN',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        color: isDeficit ? AppColors.deficitAlert : Colors.white,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // Nominal Utama Safe-to-Spend (36sp, Bold, tabularFigures)
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  CurrencyFormatter.formatRupiah(safeToSpend),
                  style: TextStyle(
                    fontSize: 36,
                    fontWeight: FontWeight.w800,
                    color: isDeficit ? AppColors.deficitAlert : Colors.white,
                    letterSpacing: -1,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              const SizedBox(height: 14),

              // Kapsul Jatah Harian
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: isDeficit
                      ? Colors.white
                      : Colors.white.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: isDeficit
                        ? AppColors.deficitBorder
                        : Colors.white.withValues(alpha: 0.3),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.speed_rounded,
                      size: 16,
                      color: isDeficit ? AppColors.deficitAlert : Colors.white,
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        'Batas aman hari ini: ${CurrencyFormatter.formatRupiah(dailyLimit)} / hari',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: isDeficit ? AppColors.deficitAlert : Colors.white,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),

              // Kapsul/Panel Dana Transparan Piutang Teman (hanya tampil jika totalReceivables > 0)
              if (totalReceivables > 0) ...[
                const SizedBox(height: 12),
                Container(
                  key: const Key('hero_receivables_panel'),
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: isDeficit
                        ? Colors.white.withValues(alpha: 0.82)
                        : Colors.white.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: isDeficit
                          ? AppColors.deficitBorder
                          : Colors.white.withValues(alpha: 0.28),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.handshake_outlined,
                            size: 15,
                            color: isDeficit
                                ? AppColors.deficitAlert
                                : Colors.white.withValues(alpha: 0.95),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              'Dana talangan (piutang): +${CurrencyFormatter.formatRupiah(totalReceivables)}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: isDeficit
                                    ? AppColors.deficitAlert
                                    : Colors.white.withValues(alpha: 0.95),
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Total hak uangmu: ${CurrencyFormatter.formatRupiah(effectiveMain)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: isDeficit
                              ? AppColors.textPrimary
                              : Colors.white,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 16),

              // Sub-info: Total Saldo Bank & Terkunci di Pocket
              Container(
                width: double.infinity,
                padding: const EdgeInsets.only(top: 14),
                decoration: BoxDecoration(
                  border: Border(
                    top: BorderSide(
                      color: isDeficit
                          ? AppColors.deficitBorder.withValues(alpha: 0.5)
                          : Colors.white.withValues(alpha: 0.22),
                    ),
                  ),
                ),
                child: Wrap(
                  spacing: 12,
                  runSpacing: 6,
                  alignment: WrapAlignment.spaceBetween,
                  children: [
                    Text(
                      'Total Saldo Bank: ${CurrencyFormatter.formatRupiah(totalLiquid)}',
                      style: TextStyle(
                        fontSize: 11,
                        color: isDeficit
                            ? AppColors.textSecondary
                            : Colors.white.withValues(alpha: 0.88),
                        fontWeight: FontWeight.w600,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    Text(
                      'Terkunci di Pocket: ${CurrencyFormatter.formatRupiah(totalLocked)}',
                      style: TextStyle(
                        fontSize: 11,
                        color: isDeficit
                            ? AppColors.textSecondary
                            : Colors.white.withValues(alpha: 0.88),
                        fontWeight: FontWeight.w600,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
      loading: () => Container(
        height: 180,
        decoration: BoxDecoration(
          color: AppColors.softContainer,
          borderRadius: BorderRadius.circular(AppRadii.hero),
        ),
        alignment: Alignment.center,
        child: const CircularProgressIndicator(color: AppColors.primaryAction),
      ),
      error: (e, stack) => Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: AppColors.deficitBackground,
          borderRadius: BorderRadius.circular(AppRadii.hero),
        ),
        child: Text('Gagal memuat saldo: $e'),
      ),
    );
  }
}
