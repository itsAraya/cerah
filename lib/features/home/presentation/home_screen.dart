import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/localization/app_strings.dart';
import '../../../core/preferences/app_preferences_provider.dart';
import '../../../core/providers/finance_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../scanner/data/share_intake_service.dart';
import '../../transactions/presentation/widgets/quick_add_transaction_sheet.dart';
import 'widgets/bottom_action_dock.dart';
import 'widgets/hero_safe_to_spend_card.dart';
import 'widgets/home_header.dart';
import 'widgets/pockets_grid_section.dart';
import 'widgets/recent_transactions_section.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  late final ShareIntakeService _shareIntakeService;
  bool _isProcessingSharedIntake = false;
  bool _isShareSheetOpen = false;

  @override
  void initState() {
    super.initState();
    _shareIntakeService = ref.read(shareIntakeServiceProvider);
    _shareIntakeService.listenForSharedPayloads(_handleIncomingSharedPayload);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkInitialSharedPayload();
    });
  }

  @override
  void dispose() {
    _shareIntakeService.clearListener();
    super.dispose();
  }

  Future<void> _checkInitialSharedPayload() async {
    if (!mounted) return;
    final initialPayload = await _shareIntakeService.getInitialSharedPayload();
    if (!mounted || initialPayload == null) return;
    await _handleIncomingSharedPayload(initialPayload);
  }

  Future<void> _handleIncomingSharedPayload(SharedPayload payload) async {
    if (!mounted) return;
    // Cegah pemrosesan ganda atau tumpukan bottom sheet saat proses share masih berjalan
    if (_isProcessingSharedIntake || _isShareSheetOpen) return;

    setState(() => _isProcessingSharedIntake = true);

    try {
      final ocrResult = await _shareIntakeService.processPayload(payload);
      if (!mounted) return;

      setState(() => _isProcessingSharedIntake = false);

      if (!ocrResult.hasAmount && !ocrResult.hasMerchant) {
        _showShareErrorSnackBar(
          AppStrings.of(context).sharedReceiptUnreadableError,
        );
        return;
      }

      if (!mounted) return;
      _isShareSheetOpen = true;
      try {
        await showQuickAddTransactionSheet(
          context,
          initialAmount: ocrResult.amount,
          initialMerchantOrNote: ocrResult.merchantOrNote,
          initialAccountId: ocrResult.suggestedAccountId,
          initialType: 'EXPENSE',
        );
      } finally {
        _isShareSheetOpen = false;
      }
    } on ShareIntakeException catch (e) {
      if (!mounted) return;
      setState(() => _isProcessingSharedIntake = false);
      _showShareErrorSnackBar(e.message);
    } catch (_) {
      if (!mounted) return;
      setState(() => _isProcessingSharedIntake = false);
      _showShareErrorSnackBar(
        AppStrings.of(context).sharedReceiptGenericError,
      );
    } finally {
      if (mounted && _isProcessingSharedIntake) {
        setState(() => _isProcessingSharedIntake = false);
      }
    }
  }

  void _showShareErrorSnackBar(String message) {
    if (!mounted) return;
    final palette = AppPalette.of(context);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: palette.deficitAlert,
        ),
      );
  }

  Widget _buildShareLoadingBanner(AppPalette palette, AppStrings strings) {
    return Container(
      key: const Key('share_intake_loading_banner'),
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: palette.softContainer,
        borderRadius: BorderRadius.circular(AppRadii.control),
        border: Border.all(color: palette.surfaceBorder),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(
              strokeWidth: 2.2,
              color: palette.primaryAction,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              strings.processingSharedReceipt,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: palette.softContainerText,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(appPreferencesProvider);
    final palette = AppPalette.of(context);
    final strings = AppStrings.of(context);

    return Scaffold(
      extendBody: true,
      backgroundColor: palette.backgroundCanvas,
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(accountsStreamProvider);
            ref.invalidate(pocketsStreamProvider);
            ref.invalidate(allReceivableParticipantsStreamProvider);
            ref.invalidate(cycleSettingsStreamProvider);
            ref.invalidate(recentTransactionsStreamProvider);
          },
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 104),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const HomeHeader(),
                const SizedBox(height: 20),
                if (_isProcessingSharedIntake)
                  _buildShareLoadingBanner(palette, strings),
                const HeroSafeToSpendCard(),
                const SizedBox(height: 20),
                const PocketsGridSection(),
                const SizedBox(height: 20),
                const RecentTransactionsSection(),
              ],
            ),
          ),
        ),
      ),
      bottomNavigationBar: const BottomActionDock(),
    );
  }
}
