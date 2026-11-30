import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/localization/app_strings.dart';
import '../../../core/preferences/app_preferences_provider.dart';
import '../../../core/providers/finance_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/cerah_snackbar.dart';
import '../../transactions/presentation/widgets/quick_add_transaction_sheet.dart';
import '../data/notification_listener_service.dart';
import '../domain/bank_notification_parser.dart';

class NotificationSettingsScreen extends ConsumerStatefulWidget {
  const NotificationSettingsScreen({super.key});

  @override
  ConsumerState<NotificationSettingsScreen> createState() =>
      _NotificationSettingsScreenState();
}

class _NotificationSettingsScreenState
    extends ConsumerState<NotificationSettingsScreen>
    with WidgetsBindingObserver {
  bool _isLoadingAndroidState = true;
  bool _isNotificationAccessGranted = false;
  bool _isPostNotificationGranted = false;
  bool _isListenerServiceConnected = false;
  bool _isRebindingListener = false;
  Set<String> _whitelistedPackages =
      Set<String>.from(BankNotificationParser.defaultWhitelistedPackages);
  String? _lastRejectedSimulationMessage;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadAndroidState();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _loadAndroidState();
    }
  }

  Future<void> _loadAndroidState() async {
    final service = ref.read(notificationListenerServiceProvider);
    if (!service.isAndroidPlatform) {
      if (mounted) {
        setState(() => _isLoadingAndroidState = false);
      }
      return;
    }

    final accessGranted = await service.isNotificationAccessGranted();
    final postGranted = await service.isPostNotificationGranted();
    final serviceConnected = await service.isListenerServiceConnected();
    final packages = await service.getWhitelistedPackages();

    if (!mounted) return;
    setState(() {
      _isNotificationAccessGranted = accessGranted;
      _isPostNotificationGranted = postGranted;
      _isListenerServiceConnected = serviceConnected;
      _whitelistedPackages = packages.toSet();
      _isLoadingAndroidState = false;
    });
  }

  Future<void> _toggleWhitelistPackage(String packageName, bool enabled) async {
    final updated = Set<String>.from(_whitelistedPackages);
    if (enabled) {
      updated.add(packageName);
    } else {
      updated.remove(packageName);
    }

    setState(() => _whitelistedPackages = updated);
    final service = ref.read(notificationListenerServiceProvider);
    await service.setWhitelistedPackages(updated.toList());

    if (!mounted) return;
    final strings = AppStrings.of(context);
    showCerahSnackBar(
      context,
      message: strings.whitelistSavedSnackbar,
      tone: CerahSnackBarTone.info,
      icon: Icons.notifications_active_outlined,
    );
  }

  Future<void> _handleRequestPostNotification() async {
    final service = ref.read(notificationListenerServiceProvider);
    final granted = await service.requestPostNotificationPermission();
    if (!mounted) return;
    setState(() => _isPostNotificationGranted = granted);
  }

  Future<void> _handleForceRebind() async {
    if (_isRebindingListener) return;
    setState(() => _isRebindingListener = true);

    try {
      final service = ref.read(notificationListenerServiceProvider);
      final rebindOk = await service.forceRebindListenerService();
      final connected =
          rebindOk ? true : await service.isListenerServiceConnected();
      if (!mounted) return;

      setState(() => _isListenerServiceConnected = connected);

      final strings = AppStrings.of(context);
      if (connected) {
        showCerahSnackBar(
          context,
          message: strings.rebindSuccessSnackbar,
          tone: CerahSnackBarTone.success,
          icon: Icons.sync_rounded,
        );
      } else {
        showCerahSnackBar(
          context,
          message: strings.rebindPendingSnackbar,
          tone: CerahSnackBarTone.info,
          icon: Icons.info_outline_rounded,
          duration: const Duration(seconds: 4),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isRebindingListener = false);
      }
    }
  }

  Future<void> _handleSendTestNotification() async {
    final service = ref.read(notificationListenerServiceProvider);
    final sent = await service.sendTestDetectionNotification();
    final connected = await service.isListenerServiceConnected();
    if (!mounted) return;
    setState(() => _isListenerServiceConnected = connected);

    final strings = AppStrings.of(context);
    if (sent) {
      showCerahSnackBar(
        context,
        message: strings.testNotificationSentSnackbar,
        tone: CerahSnackBarTone.success,
        icon: Icons.notifications_active_rounded,
      );
    } else {
      showCerahSnackBar(
        context,
        message: strings.testNotificationPermissionMissingSnackbar,
        tone: CerahSnackBarTone.error,
        icon: Icons.warning_amber_rounded,
        duration: const Duration(seconds: 3),
      );
    }
  }

  Future<void> _runDesktopSimulation({
    required String packageName,
    required String title,
    required String body,
  }) async {
    final result = BankNotificationParser.parse(
      packageName: packageName,
      title: title,
      body: body,
    );

    if (!mounted) return;
    final strings = AppStrings.of(context);

    if (result == null) {
      final isOtpRejected = RegExp(
        r'\b(otp|kode\s+verifikasi|verification\s+code|kode\s+rahasia|pin|password)\b',
        caseSensitive: false,
      ).hasMatch('$title\n$body');

      final message = isOtpRejected
          ? strings.simOtpRejectedFeedback
          : strings.simUnrecognizedFeedback;

      setState(() => _lastRejectedSimulationMessage = message);
      showCerahSnackBar(
        context,
        message: message,
        tone: CerahSnackBarTone.error,
        icon: Icons.shield_outlined,
        duration: const Duration(seconds: 3),
      );
      return;
    }

    setState(() => _lastRejectedSimulationMessage = null);

    await showQuickAddTransactionSheet(
      context,
      initialAmount: result.amount,
      initialMerchantOrNote: result.merchantOrNote,
      initialAccountId: result.suggestedAccountId,
      initialType: result.type,
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(appPreferencesProvider);
    final palette = AppPalette.of(context);
    final strings = AppStrings.of(context);
    final service = ref.watch(notificationListenerServiceProvider);
    final isAndroid = service.isAndroidPlatform;

    return Scaffold(
      backgroundColor: palette.backgroundCanvas,
      appBar: AppBar(
        title: Text(
          strings.notificationSettingsTitle,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
      body: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildPrivacyBanner(palette, strings),
              const SizedBox(height: 16),
              if (isAndroid) ...[
                _buildAndroidPermissionsCard(palette, strings, service),
                const SizedBox(height: 16),
                _buildWhitelistCard(palette, strings),
              ] else ...[
                _buildDesktopFallbackCard(palette, strings),
                const SizedBox(height: 16),
                _buildDesktopSimulatorCard(palette, strings),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPrivacyBanner(AppPalette palette, AppStrings strings) {
    return Container(
      key: const Key('notification_privacy_banner'),
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: palette.softContainer,
        borderRadius: BorderRadius.circular(AppRadii.card),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: palette.surfaceCard.withValues(alpha: 0.72),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(
              Icons.verified_user_outlined,
              color: palette.softContainerText,
              size: 22,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  strings.notificationPrivacyBannerTitle,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: palette.softContainerText,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  strings.notificationPrivacyBannerBody,
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.4,
                    color: palette.softContainerText,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDesktopFallbackCard(AppPalette palette, AppStrings strings) {
    return Container(
      key: const Key('desktop_notif_status_card'),
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: palette.surfaceCard,
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: palette.surfaceBorder),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: palette.warningBackground,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(
              Icons.desktop_windows_rounded,
              color: palette.warningText,
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  strings.desktopNotificationStatusTitle,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: palette.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  strings.desktopNotificationStatusBody,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: palette.warningText,
                    height: 1.35,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  strings.desktopNotificationStatusHint,
                  style: TextStyle(
                    fontSize: 12,
                    color: palette.textSecondary,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDesktopSimulatorCard(AppPalette palette, AppStrings strings) {
    return Container(
      key: const Key('desktop_notif_simulator_card'),
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: palette.surfaceCard,
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: palette.surfaceBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: palette.softContainer,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  Icons.notifications_active_outlined,
                  color: palette.softContainerText,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      strings.simulatorSectionTitle,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: palette.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      strings.simulatorSectionSubtitle,
                      style: TextStyle(
                        fontSize: 12,
                        color: palette.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (_lastRejectedSimulationMessage != null) ...[
            const SizedBox(height: 14),
            Container(
              key: const Key('sim_rejected_banner'),
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: palette.deficitBackground,
                borderRadius: BorderRadius.circular(AppRadii.control),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.shield_outlined,
                    size: 18,
                    color: palette.deficitAlert,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _lastRejectedSimulationMessage!,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: palette.deficitAlert,
                        height: 1.35,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 14),
          _SimulationPresetTile(
            key: const Key('sim_preset_jago_en'),
            icon: Icons.translate_rounded,
            title: strings.simPresetJagoEnLabel,
            subtitle: strings.simPresetJagoEnDesc,
            badgeText: strings.simTestBadge,
            isRejectionTest: false,
            palette: palette,
            onTap: () => _runDesktopSimulation(
              packageName: 'com.jago.digitalBanking',
              title: 'Jago',
              body:
                  'You have paid Rp 5.000 to ANEKA GOREN- GAN PUTRA TASI. Need help? Contact Tanya Jago at 1500 746.',
            ),
          ),
          const SizedBox(height: 10),
          _SimulationPresetTile(
            key: const Key('sim_preset_jago_qris'),
            icon: Icons.qr_code_2_rounded,
            title: strings.simPresetJagoLabel,
            subtitle: strings.simPresetJagoDesc,
            badgeText: strings.simTestBadge,
            isRejectionTest: false,
            palette: palette,
            onTap: () => _runDesktopSimulation(
              packageName: 'com.jago.digitalBanking',
              title: 'Pembayaran QRIS Berhasil',
              body: 'Pembayaran QRIS Rp15.000 di Tahu Walik berhasil.',
            ),
          ),
          const SizedBox(height: 10),
          _SimulationPresetTile(
            key: const Key('sim_preset_gopay'),
            icon: Icons.account_balance_wallet_outlined,
            title: strings.simPresetGopayLabel,
            subtitle: strings.simPresetGopayDesc,
            badgeText: strings.simTestBadge,
            isRejectionTest: false,
            palette: palette,
            onTap: () => _runDesktopSimulation(
              packageName: 'com.gojek.app',
              title: 'GoPay',
              body: 'Kamu berhasil bayar Rp22.000 ke Kopi Susu dengan GoPay.',
            ),
          ),
          const SizedBox(height: 10),
          _SimulationPresetTile(
            key: const Key('sim_preset_spaylater'),
            icon: Icons.shopping_bag_outlined,
            title: strings.simPresetSpaylaterLabel,
            subtitle: strings.simPresetSpaylaterDesc,
            badgeText: strings.simTestBadge,
            isRejectionTest: false,
            palette: palette,
            onTap: () => _runDesktopSimulation(
              packageName: 'com.shopee.id',
              title: 'SPayLater',
              body:
                  'Pembayaran Rp120.000 di Toko Elektronik menggunakan SPayLater berhasil.',
            ),
          ),
          const SizedBox(height: 10),
          _SimulationPresetTile(
            key: const Key('sim_preset_otp_brimo'),
            icon: Icons.lock_outline_rounded,
            title: strings.simPresetOtpBrimoLabel,
            subtitle: strings.simPresetOtpBrimoDesc,
            badgeText: strings.simBlockedBadge,
            isRejectionTest: true,
            palette: palette,
            onTap: () => _runDesktopSimulation(
              packageName: 'id.co.bri.brimo',
              title: 'Kode Verifikasi BRImo',
              body:
                  'Jangan berikan kode OTP 482910 kepada siapa pun. Berlaku 5 menit.',
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAndroidPermissionsCard(
    AppPalette palette,
    AppStrings strings,
    NotificationListenerService service,
  ) {
    return Container(
      key: const Key('android_notif_permissions_card'),
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: palette.surfaceCard,
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: palette.surfaceBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            strings.androidPermissionsSectionTitle,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: palette.textPrimary,
            ),
          ),
          const SizedBox(height: 14),
          if (_isLoadingAndroidState)
            const Center(
              child: Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: CircularProgressIndicator(),
              ),
            )
          else ...[
            _PermissionRowCard(
              title: strings.notificationAccessTitle,
              description: _isNotificationAccessGranted
                  ? strings.notificationAccessGrantedDesc
                  : strings.notificationAccessMissingDesc,
              statusLabel: _isNotificationAccessGranted
                  ? strings.statusActiveBadge
                  : strings.statusInactiveBadge,
              isGranted: _isNotificationAccessGranted,
              actionLabel: strings.openNotificationAccessButton,
              actionKey: const Key('btn_open_notif_access_settings'),
              palette: palette,
              onPressed: service.openNotificationAccessSettings,
            ),
            const SizedBox(height: 12),
            _PermissionRowCard(
              title: strings.postNotificationTitle,
              description: _isPostNotificationGranted
                  ? strings.postNotificationGrantedDesc
                  : strings.postNotificationMissingDesc,
              statusLabel: _isPostNotificationGranted
                  ? strings.statusActiveBadge
                  : strings.statusInactiveBadge,
              isGranted: _isPostNotificationGranted,
              actionLabel: strings.grantPostNotificationButton,
              actionKey: const Key('btn_request_post_notifications'),
              palette: palette,
              onPressed: _handleRequestPostNotification,
            ),
            const SizedBox(height: 12),
            Container(
              key: const Key('listener_diagnostic_card'),
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: palette.backgroundCanvas,
                borderRadius: BorderRadius.circular(AppRadii.control),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          strings.listenerStatusTitle,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: palette.textPrimary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        key: const Key('listener_connection_status_badge'),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: _isListenerServiceConnected
                              ? palette.positiveBackground
                              : palette.warningBackground,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          _isListenerServiceConnected
                              ? strings.listenerConnectedBadge
                              : strings.listenerNeedsRebindBadge,
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            color: _isListenerServiceConnected
                                ? palette.positiveIndicator
                                : palette.warningText,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    _isListenerServiceConnected
                        ? strings.listenerConnectedDesc
                        : strings.listenerNeedsRebindDesc,
                    style: TextStyle(
                      fontSize: 12,
                      color: palette.textSecondary,
                      height: 1.35,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      if (_isNotificationAccessGranted)
                        _isListenerServiceConnected
                            ? FilledButton.tonalIcon(
                                key: const Key('btn_force_rebind_listener'),
                                onPressed: _isRebindingListener
                                    ? null
                                    : _handleForceRebind,
                                icon: _isRebindingListener
                                    ? SizedBox(
                                        key: const Key(
                                          'rebind_loading_indicator',
                                        ),
                                        width: 16,
                                        height: 16,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: palette.softContainerText,
                                        ),
                                      )
                                    : const Icon(Icons.sync_rounded, size: 18),
                                label: Text(
                                  _isRebindingListener
                                      ? strings.rebindingButtonLabel
                                      : strings.forceRebindButton,
                                ),
                                style: FilledButton.styleFrom(
                                  backgroundColor: palette.softContainer,
                                  foregroundColor: palette.softContainerText,
                                ),
                              )
                            : FilledButton.icon(
                                key: const Key('btn_force_rebind_listener'),
                                onPressed: _isRebindingListener
                                    ? null
                                    : _handleForceRebind,
                                icon: _isRebindingListener
                                    ? SizedBox(
                                        key: const Key(
                                          'rebind_loading_indicator',
                                        ),
                                        width: 16,
                                        height: 16,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: palette.isDark
                                              ? const Color(0xFF081E2E)
                                              : Colors.white,
                                        ),
                                      )
                                    : const Icon(Icons.sync_rounded, size: 18),
                                label: Text(
                                  _isRebindingListener
                                      ? strings.rebindingButtonLabel
                                      : strings.forceRebindButton,
                                ),
                                style: FilledButton.styleFrom(
                                  backgroundColor: palette.primaryAction,
                                  foregroundColor: palette.isDark
                                      ? const Color(0xFF081E2E)
                                      : Colors.white,
                                ),
                              ),
                      FilledButton.tonalIcon(
                        key: const Key('btn_send_test_notification'),
                        onPressed: _handleSendTestNotification,
                        icon: const Icon(
                          Icons.notifications_active_outlined,
                          size: 18,
                        ),
                        label: Text(strings.sendTestNotificationButton),
                        style: FilledButton.styleFrom(
                          backgroundColor: palette.softContainer,
                          foregroundColor: palette.softContainerText,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: palette.backgroundCanvas,
                borderRadius: BorderRadius.circular(AppRadii.control),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    strings.batteryOptimizationTitle,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: palette.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    strings.batteryOptimizationDesc,
                    style: TextStyle(
                      fontSize: 12,
                      color: palette.textSecondary,
                      height: 1.35,
                    ),
                  ),
                  const SizedBox(height: 10),
                  FilledButton.tonal(
                    key: const Key('btn_open_battery_settings'),
                    onPressed: service.openBatteryOptimizationSettings,
                    style: FilledButton.styleFrom(
                      backgroundColor: palette.softContainer,
                      foregroundColor: palette.softContainerText,
                    ),
                    child: Text(strings.openBatterySettingsButton),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Container(
              key: const Key('autostart_settings_card'),
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: palette.backgroundCanvas,
                borderRadius: BorderRadius.circular(AppRadii.control),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    strings.autostartSettingsTitle,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: palette.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    strings.autostartSettingsDesc,
                    style: TextStyle(
                      fontSize: 12,
                      color: palette.textSecondary,
                      height: 1.35,
                    ),
                  ),
                  const SizedBox(height: 10),
                  FilledButton.tonalIcon(
                    key: const Key('btn_open_autostart_settings'),
                    onPressed: service.openAutostartSettings,
                    icon: const Icon(Icons.bolt_rounded, size: 18),
                    label: Text(strings.openAutostartSettingsButton),
                    style: FilledButton.styleFrom(
                      backgroundColor: palette.softContainer,
                      foregroundColor: palette.softContainerText,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildWhitelistCard(AppPalette palette, AppStrings strings) {
    return Container(
      key: const Key('android_whitelist_card'),
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: palette.surfaceCard,
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: palette.surfaceBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            strings.whitelistSectionTitle,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: palette.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            strings.whitelistSectionSubtitle,
            style: TextStyle(
              fontSize: 12,
              color: palette.textSecondary,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 14),
          for (var i = 0; i < kSupportedFinanceApps.length; i++) ...[
            if (i > 0) const SizedBox(height: 8),
            _buildWhitelistRow(
              app: kSupportedFinanceApps[i],
              palette: palette,
              strings: strings,
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildWhitelistRow({
    required WhitelistedFinanceApp app,
    required AppPalette palette,
    required AppStrings strings,
  }) {
    final isEnabled = _whitelistedPackages.contains(app.packageName);
    final accountBadgeText = app.packageName == 'com.shopee.id'
        ? strings.mappedAccountLabel('ShopeePay / Shopee PayLater')
        : switch (app.mappedAccountId) {
            'account_bank_jago' => strings.mappedAccountLabel('Bank Jago'),
            'account_gopay' => strings.mappedAccountLabel('GoPay'),
            'account_dana' => strings.mappedAccountLabel('DANA'),
            'account_shopeepay' => strings.mappedAccountLabel('ShopeePay'),
            'account_shopee_paylater' =>
              strings.mappedAccountLabel('Shopee PayLater'),
            'account_brimo' => strings.mappedAccountLabel('BRImo BRI'),
            'account_grab' => strings.mappedAccountLabel('Grab'),
            'account_bsi' => strings.mappedAccountLabel('BYOND by BSI'),
            'account_flip' => strings.mappedAccountLabel('Flip'),
            _ => strings.mappedDefaultAccountLabel,
          };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: palette.backgroundCanvas,
        borderRadius: BorderRadius.circular(AppRadii.control),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  app.displayName,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: palette.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  app.packageName,
                  style: TextStyle(
                    fontSize: 11,
                    color: palette.textSecondary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: palette.softContainer,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    accountBadgeText,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: palette.softContainerText,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Switch(
            key: Key('switch_whitelist_${app.packageName}'),
            value: isEnabled,
            onChanged: (value) =>
                _toggleWhitelistPackage(app.packageName, value),
          ),
        ],
      ),
    );
  }
}

class _PermissionRowCard extends StatelessWidget {
  final String title;
  final String description;
  final String statusLabel;
  final bool isGranted;
  final String actionLabel;
  final Key actionKey;
  final AppPalette palette;
  final VoidCallback onPressed;

  const _PermissionRowCard({
    required this.title,
    required this.description,
    required this.statusLabel,
    required this.isGranted,
    required this.actionLabel,
    required this.actionKey,
    required this.palette,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final badgeBg =
        isGranted ? palette.positiveBackground : palette.warningBackground;
    final badgeFg =
        isGranted ? palette.positiveIndicator : palette.warningText;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: palette.backgroundCanvas,
        borderRadius: BorderRadius.circular(AppRadii.control),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: palette.textPrimary,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: badgeBg,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  statusLabel,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    color: badgeFg,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            description,
            style: TextStyle(
              fontSize: 12,
              color: palette.textSecondary,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 10),
          FilledButton.tonal(
            key: actionKey,
            onPressed: onPressed,
            style: FilledButton.styleFrom(
              backgroundColor: palette.softContainer,
              foregroundColor: palette.softContainerText,
            ),
            child: Text(actionLabel),
          ),
        ],
      ),
    );
  }
}

class _SimulationPresetTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final String badgeText;
  final bool isRejectionTest;
  final AppPalette palette;
  final VoidCallback onTap;

  const _SimulationPresetTile({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.badgeText,
    required this.isRejectionTest,
    required this.palette,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final badgeBg =
        isRejectionTest ? palette.deficitBackground : palette.softContainer;
    final badgeFg =
        isRejectionTest ? palette.deficitAlert : palette.softContainerText;

    return Material(
      color: palette.backgroundCanvas,
      borderRadius: BorderRadius.circular(AppRadii.control),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadii.control),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: badgeBg,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  icon,
                  size: 18,
                  color: badgeFg,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            title,
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: palette.textPrimary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: badgeBg,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            badgeText,
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              color: badgeFg,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 12,
                        color: palette.textSecondary,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
