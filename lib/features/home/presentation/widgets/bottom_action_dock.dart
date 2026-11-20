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

    return Container(
      decoration: BoxDecoration(
        color: palette.surfaceCard,
        border: Border(
          top: BorderSide(color: palette.surfaceBorder, width: 1),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
          child: Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 52,
                  child: FilledButton.icon(
                    key: const Key('btn_quick_add'),
                    onPressed: () => showQuickAddTransactionSheet(context),
                    icon: const Icon(Icons.add_rounded, size: 22),
                    label: Text(strings.recordButton),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              SizedBox(
                height: 52,
                width: 56,
                child: IconButton(
                  key: const Key('btn_scan_qris'),
                  onPressed: () => _openReceiptScanner(context),
                  tooltip: strings.scanReceiptTooltip,
                  style: IconButton.styleFrom(
                    backgroundColor: palette.softContainer,
                    foregroundColor: palette.softContainerText,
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
    );
  }
}
