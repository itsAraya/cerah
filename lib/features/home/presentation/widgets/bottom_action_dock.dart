import 'dart:ui';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/app_strings.dart';
import '../../../../core/preferences/app_preferences_provider.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../scanner/presentation/receipt_scanner_screen.dart';
import '../../../transactions/presentation/widgets/quick_add_transaction_sheet.dart';

class BottomActionDock extends ConsumerWidget {
  const BottomActionDock({super.key});

  void _openReceiptScanner(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const ReceiptScannerScreen(),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(appPreferencesProvider);
    final strings = AppStrings.of(context);
    final palette = AppPalette.of(context);

    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
        child: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Colors.transparent,
                palette.backgroundCanvas.withValues(alpha: 0.55),
              ],
            ),
          ),
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 10),
              child: Row(
                children: [
                  Expanded(
                    child: Container(
                      height: 52,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(AppRadii.control),
                        boxShadow: [
                          BoxShadow(
                            color: palette.primaryAction.withValues(
                              alpha: palette.isDark ? 0.34 : 0.28,
                            ),
                            blurRadius: 18,
                            offset: const Offset(0, 8),
                          ),
                        ],
                      ),
                      child: FilledButton.icon(
                        key: const Key('btn_quick_add'),
                        onPressed: () => showQuickAddTransactionSheet(context),
                        icon: const Icon(Icons.add_rounded, size: 22),
                        label: Text(strings.recordButton),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Container(
                    height: 52,
                    width: 56,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(AppRadii.control),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(
                            alpha: palette.isDark ? 0.36 : 0.12,
                          ),
                          blurRadius: 16,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: IconButton(
                      key: const Key('btn_scan_qris'),
                      onPressed: () => _openReceiptScanner(context),
                      tooltip: strings.scanReceiptTooltip,
                      style: IconButton.styleFrom(
                        backgroundColor: palette.surfaceCard,
                        foregroundColor: palette.primaryAction,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(AppRadii.control),
                          side: BorderSide(color: palette.surfaceBorder),
                        ),
                      ),
                      icon: const Icon(Icons.document_scanner_rounded, size: 24),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
