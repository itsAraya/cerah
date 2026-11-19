import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../scanner/presentation/receipt_scanner_screen.dart';
import '../../../transactions/presentation/widgets/quick_add_transaction_sheet.dart';

class BottomActionDock extends StatelessWidget {
  const BottomActionDock({super.key});

  void _openReceiptScanner(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const ReceiptScannerScreen(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.surfaceCard,
        border: Border(
          top: BorderSide(color: AppColors.surfaceBorder, width: 1),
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
                    label: const Text('Catat'),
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
                  tooltip: 'Scan Struk',
                  style: IconButton.styleFrom(
                    backgroundColor: AppColors.softContainer,
                    foregroundColor: AppColors.softContainerText,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppRadii.control),
                      side: const BorderSide(color: AppColors.surfaceBorder),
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
