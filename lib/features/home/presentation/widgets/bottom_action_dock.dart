import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';

class BottomActionDock extends StatelessWidget {
  const BottomActionDock({super.key});

  void _showPlaceholder(BuildContext context, String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          duration: const Duration(seconds: 2),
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
                    onPressed: () => _showPlaceholder(
                      context,
                      'Form Quick-Add akan hadir di Tiket 2.2',
                    ),
                    icon: const Icon(Icons.add_rounded, size: 22),
                    label: const Text('+ Catat'),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              SizedBox(
                height: 52,
                width: 56,
                child: IconButton(
                  key: const Key('btn_scan_qris'),
                  onPressed: () => _showPlaceholder(
                    context,
                    'Smart Scanner Struk & QRIS akan hadir di Phase 3',
                  ),
                  tooltip: 'Scan Struk / QRIS',
                  style: IconButton.styleFrom(
                    backgroundColor: AppColors.softContainer,
                    foregroundColor: AppColors.softContainerText,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppRadii.control),
                      side: const BorderSide(color: AppColors.surfaceBorder),
                    ),
                  ),
                  icon: const Icon(Icons.qr_code_scanner_rounded, size: 24),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
