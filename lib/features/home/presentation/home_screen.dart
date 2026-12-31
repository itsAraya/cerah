import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/localization/app_strings.dart';
import '../../../core/preferences/app_preferences_provider.dart';
import '../../../core/providers/finance_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/cerah_snackbar.dart';
import '../../notifications/data/notification_listener_service.dart';
import '../../scanner/data/share_intake_service.dart';
import '../../transactions/presentation/widgets/quick_add_transaction_sheet.dart';
import '../../updates/presentation/update_available_sheet.dart';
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

class _HomeScreenState extends ConsumerState<HomeScreen>
    with WidgetsBindingObserver {
  late final ShareIntakeService _shareIntakeService;
  late final NotificationListenerService _notificationListenerService;
  bool _isProcessingSharedIntake = false;
  bool _isIntakeSheetOpen = false;
  bool _isCheckingUpdateSilently = false;

  bool get _isCurrentRoute =>
      mounted && (ModalRoute.of(context)?.isCurrent ?? false);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _shareIntakeService = ref.read(shareIntakeServiceProvider);
    _notificationListenerService = ref.read(notificationListenerServiceProvider);

    _shareIntakeService.listenForSharedPayloads(_handleIncomingSharedPayload);
    _notificationListenerService
        .listenForDetectedTransactions(_handleDetectedTransactionTap);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(_processDuePocketItemsSafely());
      _checkInitialExternalIntakes();
    });
  }

  Future<void> _processDuePocketItemsSafely() async {
    if (!mounted) return;
    try {
      final nowMs = ref.read(transactionClockProvider)();
      await ref
          .read(financeRepositoryProvider)
          .processDuePocketItems(nowTimestamp: nowMs);
    } catch (_) {
      // Abaikan tanpa crash jika DB belum siap/sudah ditutup pada teardown test
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      ref.read(appClockProvider.notifier).refresh();
      unawaited(_processDuePocketItemsSafely());
      if (_isCurrentRoute) {
        unawaited(_checkForAppUpdateSilently());
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _shareIntakeService.clearListener();
    _notificationListenerService.clearListener();
    super.dispose();
  }

  /// Menjalankan pengecekan Cold Start Share Intake dan Notification Tap secara
  /// berurutan agar tidak pernah saling balapan membuka dua modal sekaligus.
  /// Jika tidak ada intake eksternal, jalankan silent auto-check pembaruan aplikasi
  /// di latar belakang (dibatasi maksimal 1x/24 jam, 100% offline-safe).
  Future<void> _checkInitialExternalIntakes() async {
    if (!mounted) return;
    final initialPayload = await _shareIntakeService.getInitialSharedPayload();
    if (!mounted) return;
    if (initialPayload != null) {
      await _handleIncomingSharedPayload(initialPayload);
      return;
    }

    final initialDetectedTx =
        await _notificationListenerService.getInitialDetectedTransaction();
    if (!mounted) return;
    if (initialDetectedTx != null) {
      await _handleDetectedTransactionTap(initialDetectedTx);
      return;
    }

    unawaited(_checkForAppUpdateSilently());
  }

  Future<void> _checkForAppUpdateSilently() async {
    if (!mounted ||
        _isCheckingUpdateSilently ||
        _isProcessingSharedIntake ||
        _isIntakeSheetOpen ||
        !_isCurrentRoute) {
      return;
    }

    _isCheckingUpdateSilently = true;
    try {
      final updateService = ref.read(appUpdateServiceProvider);
      final result = await updateService.checkForUpdate(isManual: false);
      if (!mounted ||
          _isProcessingSharedIntake ||
          _isIntakeSheetOpen ||
          !_isCurrentRoute) {
        return;
      }
      if (!result.hasAvailableUpdate || result.release == null) return;

      _isIntakeSheetOpen = true;
      try {
        await showUpdateAvailableSheet(
          context,
          currentVersion: result.currentVersion,
          release: result.release!,
        );
      } finally {
        _isIntakeSheetOpen = false;
      }
    } finally {
      _isCheckingUpdateSilently = false;
    }
  }

  Future<void> _handleDetectedTransactionTap(
    DetectedTransactionPayload payload,
  ) async {
    if (!mounted) return;
    if (_isProcessingSharedIntake || _isIntakeSheetOpen) return;

    _isIntakeSheetOpen = true;
    try {
      await showQuickAddTransactionSheet(
        context,
        initialAmount: payload.amount,
        initialMerchantOrNote: payload.merchantOrNote,
        initialAccountId: payload.accountId,
        initialType: payload.type,
      );
    } finally {
      _isIntakeSheetOpen = false;
    }
  }

  Future<void> _handleIncomingSharedPayload(SharedPayload payload) async {
    if (!mounted) return;
    // Cegah pemrosesan ganda atau tumpukan bottom sheet saat proses intake masih berjalan
    if (_isProcessingSharedIntake || _isIntakeSheetOpen) return;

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
      _isIntakeSheetOpen = true;
      try {
        await showQuickAddTransactionSheet(
          context,
          initialAmount: ocrResult.amount,
          initialMerchantOrNote: ocrResult.merchantOrNote,
          initialAccountId: ocrResult.suggestedAccountId,
          initialType: 'EXPENSE',
        );
      } finally {
        _isIntakeSheetOpen = false;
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
    showCerahSnackBar(
      context,
      message: message,
      tone: CerahSnackBarTone.error,
      duration: const Duration(seconds: 3),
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
            ref.read(appClockProvider.notifier).refresh();
            await _processDuePocketItemsSafely();
            ref.invalidate(accountsStreamProvider);
            ref.invalidate(pocketsStreamProvider);
            ref.invalidate(allPocketItemsStreamProvider);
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
