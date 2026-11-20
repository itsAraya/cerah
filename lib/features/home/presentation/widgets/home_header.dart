import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/app_strings.dart';
import '../../../../core/preferences/app_preferences_provider.dart';
import '../../../../core/providers/finance_providers.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/cerah_logo_theme_switch.dart';
import '../../../analytics/presentation/analytics_dashboard_screen.dart';
import '../../../cycle_settings/presentation/cycle_settings_screen.dart';
import '../../../qris/presentation/my_qris_sheet.dart';

class HomeHeader extends ConsumerWidget {
  const HomeHeader({super.key});

  void _openSettings(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const CycleSettingsScreen(),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(appPreferencesProvider);
    final strings = AppStrings.of(context);
    final palette = AppPalette.of(context);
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
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  CerahLogoThemeSwitch(
                    key: const Key('btn_logo_theme_toggle'),
                    size: 38,
                    tooltip: strings.isEn
                        ? 'Toggle Light / Dark Theme'
                        : 'Ganti Tema Terang / Gelap',
                    onToggle: () {
                      final isCurrentlyDark =
                          Theme.of(context).brightness == Brightness.dark;
                      ref
                          .read(appPreferencesProvider.notifier)
                          .toggleLightDark(
                            isCurrentlyDark: isCurrentlyDark,
                          );
                    },
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      strings.appName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w800,
                        color: palette.textPrimary,
                        letterSpacing: -0.5,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            IconButton(
              key: const Key('btn_my_qris'),
              visualDensity: VisualDensity.compact,
              onPressed: () => showMyQrisSheet(context),
              tooltip: strings.myQrisTooltip,
              style: IconButton.styleFrom(
                backgroundColor: palette.surfaceCard,
                foregroundColor: palette.textPrimary,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppRadii.control),
                  side: BorderSide(color: palette.surfaceBorder),
                ),
              ),
              icon: const Icon(Icons.qr_code_2_rounded, size: 20),
            ),
            const SizedBox(width: 6),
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
              tooltip: strings.analyticsTooltip,
              style: IconButton.styleFrom(
                backgroundColor: palette.surfaceCard,
                foregroundColor: palette.textPrimary,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppRadii.control),
                  side: BorderSide(color: palette.surfaceBorder),
                ),
              ),
              icon: const Icon(Icons.insights_rounded, size: 20),
            ),
            const SizedBox(width: 6),
            IconButton(
              key: const Key('btn_cycle_settings'),
              visualDensity: VisualDensity.compact,
              onPressed: () => _openSettings(context),
              tooltip: strings.cycleSettingsTooltip,
              style: IconButton.styleFrom(
                backgroundColor: palette.surfaceCard,
                foregroundColor: palette.textPrimary,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppRadii.control),
                  side: BorderSide(color: palette.surfaceBorder),
                ),
              ),
              icon: const Icon(Icons.tune_rounded, size: 20),
            ),
          ],
        ),
        const SizedBox(height: 12),
        cycleStatusAsync.when(
          data: (cycle) {
            final safeDuration = math.max(1, cycle.cycleDurationDays);
            final elapsedMs = now - cycle.activeCycleStart;
            final elapsedDays =
                elapsedMs <= 0 ? 1 : (elapsedMs ~/ 86400000) + 1;
            final currentDay = elapsedDays.clamp(1, safeDuration);

            return Material(
              color: Colors.transparent,
              child: InkWell(
                key: const Key('cycle_status_indicator'),
                onTap: () => _openSettings(context),
                borderRadius: BorderRadius.circular(12),
                child: Ink(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: palette.surfaceCard,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: palette.surfaceBorder,
                      width: 1,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      CycleProgressRing(
                        currentDay: currentDay,
                        cycleDurationDays: safeDuration,
                        size: 16,
                        strokeWidth: 2.2,
                        activeColor: palette.primaryAction,
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          strings.cycleDayPrimaryLabel(
                            currentDay,
                            safeDuration,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: palette.textPrimary,
                            fontFeatures: const [
                              FontFeature.tabularFigures(),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        width: 1,
                        height: 12,
                        color: palette.surfaceBorder,
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          strings.cycleRemainingSecondaryLabel(
                            cycle.remainingDays,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: palette.textSecondary,
                            fontFeatures: const [
                              FontFeature.tabularFigures(),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 3),
                      Icon(
                        Icons.chevron_right_rounded,
                        size: 15,
                        color: palette.textMuted,
                      ),
                    ],
                  ),
                ),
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

class CycleProgressRing extends StatelessWidget {
  final int currentDay;
  final int cycleDurationDays;
  final double size;
  final double strokeWidth;
  final Color? activeColor;
  final Color? trackColor;

  const CycleProgressRing({
    super.key,
    required this.currentDay,
    required this.cycleDurationDays,
    this.size = 16,
    this.strokeWidth = 2.2,
    this.activeColor,
    this.trackColor,
  });

  static double computeProgress(int currentDay, int cycleDurationDays) {
    final safeDuration = math.max(1, cycleDurationDays);
    return (currentDay / safeDuration).clamp(0.0, 1.0);
  }

  double get progress => computeProgress(currentDay, cycleDurationDays);

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final resolvedActive = activeColor ?? palette.primaryAction;
    final resolvedTrack = trackColor ??
        resolvedActive.withValues(alpha: palette.isDark ? 0.22 : 0.16);
    final targetProgress = progress;

    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: targetProgress, end: targetProgress),
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
      builder: (context, animatedProgress, _) {
        return CustomPaint(
          key: const Key('cycle_progress_ring_paint'),
          size: Size.square(size),
          painter: CycleProgressRingPainter(
            progress: animatedProgress,
            activeColor: resolvedActive,
            trackColor: resolvedTrack,
            strokeWidth: strokeWidth,
          ),
        );
      },
    );
  }
}

class CycleProgressRingPainter extends CustomPainter {
  final double progress;
  final Color activeColor;
  final Color trackColor;
  final double strokeWidth;

  const CycleProgressRingPainter({
    required this.progress,
    required this.activeColor,
    required this.trackColor,
    this.strokeWidth = 2.2,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;

    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.max(0.0, (math.min(size.width, size.height) - strokeWidth) / 2);

    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;

    canvas.drawCircle(center, radius, trackPaint);

    final clampedProgress = progress.clamp(0.0, 1.0);
    if (clampedProgress <= 0) return;

    final activePaint = Paint()
      ..color = activeColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    final sweepAngle = 2 * math.pi * clampedProgress;
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2,
      sweepAngle,
      false,
      activePaint,
    );
  }

  @override
  bool shouldRepaint(covariant CycleProgressRingPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.activeColor != activeColor ||
        oldDelegate.trackColor != trackColor ||
        oldDelegate.strokeWidth != strokeWidth;
  }
}
