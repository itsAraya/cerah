import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/providers/finance_providers.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../analytics/presentation/analytics_dashboard_screen.dart';
import '../../../cycle_settings/presentation/cycle_settings_screen.dart';

class HomeHeader extends ConsumerWidget {
  const HomeHeader({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cycleStatusAsync = ref.watch(activeCycleStatusProvider);
    final now = ref.watch(currentTimeProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: AppColors.softContainer,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Icon(
                      Icons.wb_sunny_rounded,
                      color: AppColors.primaryAction,
                      size: 24,
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Cerah',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimary,
                            letterSpacing: -0.5,
                          ),
                        ),
                        Text(
                          'Bebas phantom balance',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            IconButton(
              key: const Key('btn_analytics_dashboard'),
              visualDensity: VisualDensity.compact,
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const AnalyticsDashboardScreen(),
                  ),
                );
              },
              tooltip: 'Analitik & Proyeksi',
              style: IconButton.styleFrom(
                backgroundColor: AppColors.surfaceCard,
                foregroundColor: AppColors.textPrimary,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppRadii.control),
                  side: const BorderSide(color: AppColors.surfaceBorder),
                ),
              ),
              icon: const Icon(Icons.insights_rounded, size: 20),
            ),
            const SizedBox(width: 6),
            IconButton(
              key: const Key('btn_cycle_settings'),
              visualDensity: VisualDensity.compact,
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const CycleSettingsScreen(),
                  ),
                );
              },
              tooltip: 'Pengaturan Siklus',
              style: IconButton.styleFrom(
                backgroundColor: AppColors.surfaceCard,
                foregroundColor: AppColors.textPrimary,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppRadii.control),
                  side: const BorderSide(color: AppColors.surfaceBorder),
                ),
              ),
              icon: const Icon(Icons.tune_rounded, size: 20),
            ),
          ],
        ),
        const SizedBox(height: 12),
        cycleStatusAsync.when(
          data: (cycle) {
            final safeDuration = max(1, cycle.cycleDurationDays);
            final elapsedMs = now - cycle.activeCycleStart;
            final elapsedDays = elapsedMs <= 0 ? 1 : (elapsedMs ~/ 86400000) + 1;
            final currentDay = elapsedDays.clamp(1, safeDuration);

            return Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: cycle.isOverdue
                    ? const Color(0xFFFEF3C7)
                    : AppColors.softContainer,
                borderRadius: BorderRadius.circular(100),
                border: Border.all(
                  color: cycle.isOverdue
                      ? AppColors.warningIndicator.withValues(alpha: 0.35)
                      : AppColors.surfaceBorder,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.timelapse_rounded,
                    size: 14,
                    color: cycle.isOverdue
                        ? AppColors.warningIndicator
                        : AppColors.softContainerText,
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      'Hari ke-$currentDay dari $safeDuration • Sisa ${cycle.remainingDays} hari',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: cycle.isOverdue
                            ? AppColors.warningIndicator
                            : AppColors.softContainerText,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            );
          },
          loading: () => const SizedBox(
            height: 24,
            width: 24,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
          error: (error, stack) => const SizedBox.shrink(),
        ),
      ],
    );
  }
}
