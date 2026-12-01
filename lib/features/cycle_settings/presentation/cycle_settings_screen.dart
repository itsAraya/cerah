import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/localization/app_strings.dart';
import '../../../core/models/cycle_settings_model.dart';
import '../../../core/preferences/app_preferences_provider.dart';
import '../../../core/providers/finance_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/cerah_snackbar.dart';
import '../../accounts/presentation/accounts_screen.dart';
import '../../backup/presentation/backup_restore_screen.dart';
import '../../notifications/presentation/notification_settings_screen.dart';
import '../../qris/presentation/my_qris_sheet.dart';
import '../../updates/data/app_update_service.dart';
import '../../updates/domain/app_update_models.dart';
import '../../updates/presentation/update_available_sheet.dart';
import 'widgets/live_simulation_preview_card.dart';

class CycleSettingsScreen extends ConsumerStatefulWidget {
  const CycleSettingsScreen({super.key});

  @override
  ConsumerState<CycleSettingsScreen> createState() =>
      _CycleSettingsScreenState();
}

class _CycleSettingsScreenState extends ConsumerState<CycleSettingsScreen> {
  final TextEditingController _durationController = TextEditingController();

  bool _initialized = false;
  bool _isSaving = false;
  bool _isCheckingUpdate = false;
  String? _installedVersion;
  int _lastValidDurationDays = 14;
  String _draftTriggerMode = 'EVENT_DRIVEN';
  int _draftFixedDay = 25;
  int? _draftActiveCycleStart;
  bool _hasEditedActiveCycleStart = false;
  int? _selectedDaysAgoPreset;

  @override
  void initState() {
    super.initState();
    _installedVersion = ref.read(appUpdateServiceProvider).currentVersion;
    unawaited(_loadInstalledVersion());
  }

  Future<void> _loadInstalledVersion() async {
    final resolved =
        await ref.read(appUpdateServiceProvider).resolveInstalledVersion();
    if (!mounted || resolved == _installedVersion) return;
    setState(() => _installedVersion = resolved);
  }

  @override
  void dispose() {
    _durationController.dispose();
    super.dispose();
  }

  void _initFromSettings(CycleSettingsModel settings) {
    if (_initialized) return;
    _initialized = true;
    _lastValidDurationDays = settings.cycleDurationDays.clamp(1, 365);
    _durationController.text = _lastValidDurationDays.toString();
    _draftTriggerMode = settings.triggerMode;
    _draftFixedDay = (settings.fixedDayOfMonth ?? 25).clamp(1, 31);
    _draftActiveCycleStart = settings.activeCycleStart;
    _hasEditedActiveCycleStart = false;
    _selectedDaysAgoPreset = null;
  }

  void _selectCycleStartDaysAgo(int daysAgo, int nowTimestamp) {
    setState(() {
      _selectedDaysAgoPreset = daysAgo;
      _draftActiveCycleStart = nowTimestamp - (daysAgo * 86400000);
      _hasEditedActiveCycleStart = true;
    });
  }

  Future<void> _pickCustomCycleStartDate(
    int currentStartMs,
    int nowTimestamp,
  ) async {
    final nowDate = DateTime.fromMillisecondsSinceEpoch(nowTimestamp);
    final lastDate = DateTime(nowDate.year, nowDate.month, nowDate.day);
    final firstDate = lastDate.subtract(const Duration(days: 365));
    final rawInitial = DateTime.fromMillisecondsSinceEpoch(currentStartMs);
    var initialDate =
        DateTime(rawInitial.year, rawInitial.month, rawInitial.day);
    if (initialDate.isAfter(lastDate)) {
      initialDate = lastDate;
    } else if (initialDate.isBefore(firstDate)) {
      initialDate = firstDate;
    }

    final picked = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: firstDate,
      lastDate: lastDate,
    );
    if (picked == null || !mounted) return;

    setState(() {
      _selectedDaysAgoPreset = null;
      _draftActiveCycleStart =
          DateTime(picked.year, picked.month, picked.day).millisecondsSinceEpoch;
      _hasEditedActiveCycleStart = true;
    });
  }

  String _formatShortDate(int timestampMs, {required bool isEn}) {
    final dt = DateTime.fromMillisecondsSinceEpoch(timestampMs);
    const idMonths = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'Mei',
      'Jun',
      'Jul',
      'Agu',
      'Sep',
      'Okt',
      'Nov',
      'Des',
    ];
    const enMonths = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    final monthLabel =
        isEn ? enMonths[dt.month - 1] : idMonths[dt.month - 1];
    final dayStr = dt.day.toString().padLeft(2, '0');
    return '$dayStr $monthLabel ${dt.year}';
  }

  int? get _parsedDuration {
    final text = _durationController.text.trim();
    if (text.isEmpty) return null;
    final parsed = int.tryParse(text);
    if (parsed == null || parsed < 1 || parsed > 365) return null;
    return parsed;
  }

  String? _durationErrorText(AppStrings strings) {
    final text = _durationController.text.trim();
    if (text.isEmpty) {
      return strings.durationEmptyError;
    }
    final parsed = int.tryParse(text);
    if (parsed == null || parsed < 1 || parsed > 365) {
      return strings.durationRangeError;
    }
    return null;
  }

  void _selectPreset(int days) {
    setState(() {
      _lastValidDurationDays = days;
      _durationController.text = days.toString();
      _durationController.selection = TextSelection.fromPosition(
        TextPosition(offset: _durationController.text.length),
      );
    });
  }

  Future<void> _handleSave() async {
    final validDuration = _parsedDuration;
    if (validDuration == null || _isSaving) return;

    final strings = AppStrings.of(context);

    setState(() => _isSaving = true);
    try {
      final repo = ref.read(financeRepositoryProvider);
      final now = ref.read(currentTimeProvider);

      await repo.saveCycleSettings(
        cycleDurationDays: validDuration,
        triggerMode: _draftTriggerMode,
        fixedDayOfMonth:
            _draftTriggerMode == 'FIXED_DATE' ? _draftFixedDay : null,
        newActiveCycleStart: (_draftTriggerMode == 'EVENT_DRIVEN' &&
                _hasEditedActiveCycleStart)
            ? _draftActiveCycleStart
            : null,
        referenceTimestamp: now,
      );

      if (!mounted) return;
      showCerahSnackBar(
        context,
        message: _draftTriggerMode == 'FIXED_DATE'
            ? strings.cycleSavedFixedSnackbar(
                validDuration,
                _draftFixedDay,
              )
            : strings.cycleSavedEventSnackbar(validDuration),
      );
      Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      showCerahSnackBar(
        context,
        message: strings.failedToSaveSettings(e),
        tone: CerahSnackBarTone.error,
        duration: const Duration(seconds: 3),
      );
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final prefs = ref.watch(appPreferencesProvider);
    final strings = AppStrings.of(context);
    final palette = AppPalette.of(context);

    final cycleAsync = ref.watch(cycleSettingsStreamProvider);
    final pocketsAsync = ref.watch(pocketsStreamProvider);
    final engine = ref.watch(recalculationEngineProvider);

    final settingsData = cycleAsync.valueOrNull;
    if (settingsData != null) {
      _initFromSettings(settingsData);
    }
    final isValid = _parsedDuration != null;

    return Scaffold(
      extendBody: true,
      backgroundColor: palette.backgroundCanvas,
      appBar: AppBar(
        title: Text(
          strings.isEn ? 'Settings' : 'Pengaturan',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
      body: cycleAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Text(
              strings.failedToLoadCycleSettings(err),
              style: TextStyle(color: palette.deficitAlert),
              textAlign: TextAlign.center,
            ),
          ),
        ),
        data: (settings) {
          _initFromSettings(settings);

          final parsed = _parsedDuration;
          final effectiveDuration = parsed ?? _lastValidDurationDays;
          final ratioDescription =
              engine.describeAutoCycleRatio(effectiveDuration);
          final pockets = pocketsAsync.valueOrNull ?? const [];
          final simulations = engine.simulateObligationCuts(
            pockets: pockets,
            cycleDurationDays: effectiveDuration,
          );

          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 100),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildAppearanceAndLanguageSection(
                  prefs: prefs,
                  palette: palette,
                  strings: strings,
                ),
                const SizedBox(height: 12),
                _buildAccountsEntryCard(
                  palette: palette,
                  strings: strings,
                ),
                const SizedBox(height: 12),
                _buildNotificationSettingsEntryCard(
                  palette: palette,
                  strings: strings,
                ),
                const SizedBox(height: 12),
                _buildMyQrisEntryCard(
                  palette: palette,
                  strings: strings,
                ),
                const SizedBox(height: 12),
                _buildBackupRestoreEntryCard(
                  palette: palette,
                  strings: strings,
                ),
                const SizedBox(height: 12),
                _buildAppUpdatesCard(
                  palette: palette,
                  strings: strings,
                ),
                const SizedBox(height: 16),
                Text(
                  strings.isEn ? 'Cycle Settings' : 'Pengaturan Siklus',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: palette.textPrimary,
                    letterSpacing: -0.2,
                  ),
                ),
                const SizedBox(height: 8),
                _buildDurationSection(
                  effectiveDuration: effectiveDuration,
                  ratioDescription: ratioDescription,
                  palette: palette,
                  strings: strings,
                ),
                if (_draftTriggerMode == 'EVENT_DRIVEN') ...[
                  const SizedBox(height: 20),
                  _buildActiveCycleStartSection(
                    settings: settings,
                    effectiveDuration: effectiveDuration,
                    engine: engine,
                    palette: palette,
                    strings: strings,
                  ),
                ],
                const SizedBox(height: 20),
                _buildTriggerModeSection(
                  palette: palette,
                  strings: strings,
                ),
                const SizedBox(height: 20),
                LiveSimulationPreviewCard(
                  cycleDurationDays: effectiveDuration,
                  simulations: simulations,
                ),
              ],
            ),
          );
        },
      ),
      bottomNavigationBar: settingsData == null
          ? null
          : ColoredBox(
              color: Colors.transparent,
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 6, 20, 10),
                  child: Container(
                    width: double.infinity,
                    height: 52,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(AppRadii.control),
                      boxShadow: [
                        if (isValid && !_isSaving)
                          BoxShadow(
                            color: palette.primaryAction.withValues(
                              alpha: palette.isDark ? 0.34 : 0.28,
                            ),
                            blurRadius: 18,
                            offset: const Offset(0, 8),
                          ),
                      ],
                    ),
                    child: FilledButton(
                      key: const Key('btn_save_cycle_settings'),
                      onPressed: (isValid && !_isSaving) ? _handleSave : null,
                      child: _isSaving
                          ? const SizedBox(
                              height: 20,
                              width: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : Text(strings.saveCycleSettingsButton),
                    ),
                  ),
                ),
              ),
            ),
    );
  }

  Widget _buildAppearanceAndLanguageSection({
    required AppPreferencesState prefs,
    required AppPalette palette,
    required AppStrings strings,
  }) {
    final notifier = ref.read(appPreferencesProvider.notifier);
    final onPrimary = palette.isDark ? const Color(0xFF081E2E) : Colors.white;
    final unselectedFill = palette.backgroundCanvas;

    return Container(
      key: const Key('appearance_and_language_card'),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: palette.surfaceCard,
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: palette.surfaceBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // TAMPILAN & TEMA
          Row(
            children: [
              Icon(
                palette.isDark
                    ? Icons.dark_mode_rounded
                    : Icons.light_mode_rounded,
                color: palette.softContainerText,
                size: 18,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  strings.appearanceSectionTitle,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: palette.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              ChoiceChip(
                key: const Key('theme_mode_light'),
                visualDensity: VisualDensity.compact,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                side: BorderSide.none,
                avatar: Icon(
                  Icons.wb_sunny_outlined,
                  size: 15,
                  color: prefs.themeMode == ThemeMode.light
                      ? onPrimary
                      : palette.textSecondary,
                ),
                label: Text(strings.themeLightLabel),
                selected: prefs.themeMode == ThemeMode.light,
                selectedColor: palette.primaryAction,
                backgroundColor: unselectedFill,
                showCheckmark: false,
                labelStyle: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: prefs.themeMode == ThemeMode.light
                      ? onPrimary
                      : palette.textPrimary,
                ),
                onSelected: (_) => notifier.setThemeMode(ThemeMode.light),
              ),
              ChoiceChip(
                key: const Key('theme_mode_dark'),
                visualDensity: VisualDensity.compact,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                side: BorderSide.none,
                avatar: Icon(
                  Icons.nights_stay_outlined,
                  size: 15,
                  color: prefs.themeMode == ThemeMode.dark
                      ? onPrimary
                      : palette.textSecondary,
                ),
                label: Text(strings.themeDarkLabel),
                selected: prefs.themeMode == ThemeMode.dark,
                selectedColor: palette.primaryAction,
                backgroundColor: unselectedFill,
                showCheckmark: false,
                labelStyle: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: prefs.themeMode == ThemeMode.dark
                      ? onPrimary
                      : palette.textPrimary,
                ),
                onSelected: (_) => notifier.setThemeMode(ThemeMode.dark),
              ),
              ChoiceChip(
                key: const Key('theme_mode_system'),
                visualDensity: VisualDensity.compact,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                side: BorderSide.none,
                avatar: Icon(
                  Icons.brightness_auto_rounded,
                  size: 15,
                  color: prefs.themeMode == ThemeMode.system
                      ? onPrimary
                      : palette.textSecondary,
                ),
                label: Text(strings.themeSystemLabel),
                selected: prefs.themeMode == ThemeMode.system,
                selectedColor: palette.primaryAction,
                backgroundColor: unselectedFill,
                showCheckmark: false,
                labelStyle: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: prefs.themeMode == ThemeMode.system
                      ? onPrimary
                      : palette.textPrimary,
                ),
                onSelected: (_) => notifier.setThemeMode(ThemeMode.system),
              ),
            ],
          ),
          const SizedBox(height: 8),

          // BAHASA (INDONESIA / ENGLISH)
          Row(
            children: [
              Icon(
                Icons.translate_rounded,
                color: palette.softContainerText,
                size: 18,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  strings.languageSectionTitle,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: palette.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              ChoiceChip(
                key: const Key('locale_id'),
                visualDensity: VisualDensity.compact,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                side: BorderSide.none,
                label: Text(strings.langIndonesianLabel),
                selected: !prefs.isEnglish,
                selectedColor: palette.primaryAction,
                backgroundColor: unselectedFill,
                showCheckmark: false,
                labelStyle: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: !prefs.isEnglish ? onPrimary : palette.textPrimary,
                ),
                onSelected: (_) => notifier.setLocale(const Locale('id')),
              ),
              ChoiceChip(
                key: const Key('locale_en'),
                visualDensity: VisualDensity.compact,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                side: BorderSide.none,
                label: Text(strings.langEnglishLabel),
                selected: prefs.isEnglish,
                selectedColor: palette.primaryAction,
                backgroundColor: unselectedFill,
                showCheckmark: false,
                labelStyle: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: prefs.isEnglish ? onPrimary : palette.textPrimary,
                ),
                onSelected: (_) => notifier.setLocale(const Locale('en')),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildAccountsEntryCard({
    required AppPalette palette,
    required AppStrings strings,
  }) {
    return Material(
      color: palette.surfaceCard,
      borderRadius: BorderRadius.circular(AppRadii.card),
      child: InkWell(
        key: const Key('btn_manage_accounts_settings'),
        borderRadius: BorderRadius.circular(AppRadii.card),
        onTap: () {
          Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => const AccountsScreen(),
            ),
          );
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadii.card),
            border: Border.all(color: palette.surfaceBorder),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: palette.softContainer,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  Icons.account_balance_wallet_outlined,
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
                      strings.manageAccountsSettingsTitle,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: palette.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      strings.manageAccountsSettingsSubtitle,
                      style: TextStyle(
                        fontSize: 12,
                        color: palette.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(
                Icons.chevron_right_rounded,
                color: palette.textSecondary,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildNotificationSettingsEntryCard({
    required AppPalette palette,
    required AppStrings strings,
  }) {
    return Material(
      color: palette.surfaceCard,
      borderRadius: BorderRadius.circular(AppRadii.card),
      child: InkWell(
        key: const Key('btn_notification_settings'),
        borderRadius: BorderRadius.circular(AppRadii.card),
        onTap: () {
          Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => const NotificationSettingsScreen(),
            ),
          );
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadii.card),
            border: Border.all(color: palette.surfaceBorder),
          ),
          child: Row(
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
                      strings.notificationSettingsTitle,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: palette.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      strings.notificationSettingsEntrySubtitle,
                      style: TextStyle(
                        fontSize: 12,
                        color: palette.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(
                Icons.chevron_right_rounded,
                color: palette.textSecondary,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMyQrisEntryCard({
    required AppPalette palette,
    required AppStrings strings,
  }) {
    return Material(
      color: palette.surfaceCard,
      borderRadius: BorderRadius.circular(AppRadii.card),
      child: InkWell(
        key: const Key('btn_settings_my_qris'),
        borderRadius: BorderRadius.circular(AppRadii.card),
        onTap: () => showMyQrisSheet(context),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadii.card),
            border: Border.all(color: palette.surfaceBorder),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: palette.softContainer,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  Icons.qr_code_2_rounded,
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
                      strings.myQrisTitle,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: palette.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      strings.myQrisSettingsSubtitle,
                      style: TextStyle(
                        fontSize: 12,
                        color: palette.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(
                Icons.chevron_right_rounded,
                color: palette.textSecondary,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _handleManualUpdateCheck() async {
    if (_isCheckingUpdate) return;
    setState(() => _isCheckingUpdate = true);

    final AppUpdateCheckResult result;
    try {
      final updateService = ref.read(appUpdateServiceProvider);
      result = await updateService.checkForUpdate(isManual: true);
    } finally {
      if (mounted) {
        setState(() => _isCheckingUpdate = false);
      }
    }

    if (!mounted) return;
    final strings = AppStrings.of(context);

    if (result.status == UpdateCheckStatus.updateAvailable &&
        result.release != null) {
      await showUpdateAvailableSheet(
        context,
        currentVersion: result.currentVersion,
        release: result.release!,
      );
    } else if (result.status == UpdateCheckStatus.upToDate) {
      showCerahSnackBar(
        context,
        message: strings.appAlreadyUpToDateSnackbar(
          'v${result.currentVersion}',
        ),
        tone: CerahSnackBarTone.success,
      );
    } else {
      showCerahSnackBar(
        context,
        message: strings.updateCheckOfflineSnackbar,
        tone: CerahSnackBarTone.info,
        icon: Icons.wifi_off_rounded,
      );
    }
  }

  Widget _buildAppUpdatesCard({
    required AppPalette palette,
    required AppStrings strings,
  }) {
    final updateService = ref.watch(appUpdateServiceProvider);
    final installedVersion = _installedVersion ?? updateService.currentVersion;
    final displayVersion = 'v$installedVersion';

    return Container(
      key: const Key('card_app_updates'),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: palette.surfaceCard,
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: palette.surfaceBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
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
                  Icons.system_update_rounded,
                  color: palette.softContainerText,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            strings.appUpdatesSettingsTitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: palette.textPrimary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          key: const Key('badge_installed_app_version'),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: palette.softContainer,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            displayVersion,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                              color: palette.softContainerText,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      strings.appUpdatesInstalledVersionSubtitle(
                        displayVersion,
                      ),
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
          const SizedBox(height: 12),
          FilledButton.tonalIcon(
            key: const Key('btn_check_for_updates'),
            onPressed: _isCheckingUpdate ? null : _handleManualUpdateCheck,
            style: FilledButton.styleFrom(
              backgroundColor: palette.softContainer,
              foregroundColor: palette.softContainerText,
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppRadii.control),
              ),
            ),
            icon: _isCheckingUpdate
                ? SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: palette.softContainerText,
                    ),
                  )
                : const Icon(Icons.refresh_rounded, size: 18),
            label: Text(
              _isCheckingUpdate
                  ? strings.checkingForUpdatesButton
                  : strings.checkForUpdatesButton,
              style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          if (!updateService.isAndroidPlatform) ...[
            const SizedBox(height: 8),
            OutlinedButton.icon(
              key: const Key('btn_preview_update_sheet'),
              onPressed: () {
                showUpdateAvailableSheet(
                  context,
                  currentVersion: installedVersion,
                  release: AppUpdateService.samplePreviewRelease(
                    isEn: strings.isEn,
                  ),
                );
              },
              style: OutlinedButton.styleFrom(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppRadii.control),
                ),
              ),
              icon: const Icon(Icons.preview_rounded, size: 17),
              label: Text(
                strings.previewUpdateSheetButton,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildBackupRestoreEntryCard({
    required AppPalette palette,
    required AppStrings strings,
  }) {
    return Material(
      color: palette.surfaceCard,
      borderRadius: BorderRadius.circular(AppRadii.card),
      child: InkWell(
        key: const Key('btn_backup_restore_settings'),
        borderRadius: BorderRadius.circular(AppRadii.card),
        onTap: () {
          Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => const BackupRestoreScreen(),
            ),
          );
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadii.card),
            border: Border.all(color: palette.surfaceBorder),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: palette.softContainer,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  Icons.settings_backup_restore_rounded,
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
                      strings.backupSettingsEntryTitle,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: palette.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      strings.backupSettingsEntrySubtitle,
                      style: TextStyle(
                        fontSize: 12,
                        color: palette.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(
                Icons.chevron_right_rounded,
                color: palette.textSecondary,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDurationSection({
    required int effectiveDuration,
    required String ratioDescription,
    required AppPalette palette,
    required AppStrings strings,
  }) {
    final parsed = _parsedDuration;

    return Container(
      padding: const EdgeInsets.all(20),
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
                  Icons.calendar_month_rounded,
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
                      strings.incomeCycleDurationTitle,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: palette.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      strings.incomeCycleDurationSubtitle,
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
          const SizedBox(height: 16),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              _DurationPresetChip(
                key: const Key('preset_14_days'),
                label: strings.preset14Days,
                sublabel: strings.preset14Sub,
                selected: parsed == 14,
                palette: palette,
                onTap: () => _selectPreset(14),
              ),
              _DurationPresetChip(
                key: const Key('preset_30_days'),
                label: strings.preset30Days,
                sublabel: strings.preset30Sub,
                selected: parsed == 30,
                palette: palette,
                onTap: () => _selectPreset(30),
              ),
            ],
          ),
          const SizedBox(height: 16),
          TextField(
            key: const Key('input_cycle_duration'),
            controller: _durationController,
            keyboardType: TextInputType.number,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(3),
            ],
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: palette.textPrimary,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
            decoration: InputDecoration(
              labelText: strings.customDurationLabel,
              hintText: strings.customDurationHint,
              suffixText: strings.daysUnit,
              errorText: _durationErrorText(strings),
            ),
            onChanged: (value) {
              setState(() {
                final next = int.tryParse(value.trim());
                if (next != null && next >= 1 && next <= 365) {
                  _lastValidDurationDays = next;
                }
              });
            },
          ),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: palette.softContainer.withValues(alpha: 0.65),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.info_outline_rounded,
                  size: 16,
                  color: palette.softContainerText,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    strings.activeAutoRatioInfo(
                      effectiveDuration,
                      ratioDescription,
                    ),
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: palette.softContainerText,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActiveCycleStartSection({
    required CycleSettingsModel settings,
    required int effectiveDuration,
    required dynamic engine,
    required AppPalette palette,
    required AppStrings strings,
  }) {
    final nowMs = ref.watch(currentTimeProvider);
    final effectiveStartMs =
        _hasEditedActiveCycleStart && _draftActiveCycleStart != null
            ? _draftActiveCycleStart!
            : settings.activeCycleStart;
    final effectiveEndMs = effectiveStartMs + (effectiveDuration * 86400000);
    final remainingDays = ref.read(recalculationEngineProvider).calculateRemainingDays(
          activeCycleEnd: effectiveEndMs,
          nowTimestamp: nowMs,
        );
    final elapsedMs = nowMs - effectiveStartMs;
    final elapsedDays = elapsedMs <= 0 ? 1 : (elapsedMs ~/ 86400000) + 1;
    final currentDay = elapsedDays.clamp(1, effectiveDuration);
    final onPrimary = palette.isDark ? const Color(0xFF081E2E) : Colors.white;

    return Container(
      key: const Key('active_cycle_start_section'),
      padding: const EdgeInsets.all(20),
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
                  Icons.history_toggle_off_rounded,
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
                      strings.activeCycleStartTitle,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: palette.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      strings.activeCycleStartSubtitle,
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
          const SizedBox(height: 14),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: palette.backgroundCanvas,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: palette.surfaceBorder),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            strings.cycleStartDateLabel,
                            style: TextStyle(
                              fontSize: 11,
                              color: palette.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            _formatShortDate(
                              effectiveStartMs,
                              isEn: strings.isEn,
                            ),
                            key: const Key('active_cycle_start_date_text'),
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: palette.textPrimary,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            strings.cycleEndDateLabel,
                            style: TextStyle(
                              fontSize: 11,
                              color: palette.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            _formatShortDate(
                              effectiveEndMs,
                              isEn: strings.isEn,
                            ),
                            key: const Key('active_cycle_end_date_text'),
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: palette.textPrimary,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: palette.softContainer,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    strings.cycleLiveStatusPreview(
                      currentDay,
                      effectiveDuration,
                      remainingDays,
                    ),
                    key: const Key('active_cycle_live_status_preview'),
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: palette.softContainerText,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final daysAgo in [0, 1, 2, 3])
                ChoiceChip(
                  key: Key('cycle_start_preset_$daysAgo'),
                  side: BorderSide.none,
                  showCheckmark: false,
                  label: Text(
                    daysAgo == 0
                        ? strings.presetTodayLabel
                        : strings.presetDaysAgoLabel(daysAgo),
                  ),
                  selected: _selectedDaysAgoPreset == daysAgo,
                  selectedColor: palette.primaryAction,
                  backgroundColor: palette.softContainer,
                  labelStyle: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: _selectedDaysAgoPreset == daysAgo
                        ? onPrimary
                        : palette.softContainerText,
                  ),
                  onSelected: (_) => _selectCycleStartDaysAgo(daysAgo, nowMs),
                ),
              ActionChip(
                key: const Key('btn_pick_cycle_start_date'),
                side: BorderSide.none,
                avatar: Icon(
                  Icons.date_range_rounded,
                  size: 16,
                  color: palette.primaryAction,
                ),
                backgroundColor: palette.softContainer.withValues(alpha: 0.7),
                label: Text(
                  strings.pickCycleStartDateButton,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: palette.primaryAction,
                  ),
                ),
                onPressed: () =>
                    _pickCustomCycleStartDate(effectiveStartMs, nowMs),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildTriggerModeSection({
    required AppPalette palette,
    required AppStrings strings,
  }) {
    return Container(
      padding: const EdgeInsets.all(20),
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
                  Icons.bolt_rounded,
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
                      strings.cycleTriggerModeTitle,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: palette.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      strings.cycleTriggerModeSubtitle,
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
          const SizedBox(height: 14),
          _TriggerModeOptionCard(
            key: const Key('mode_event_driven'),
            title: strings.eventDrivenTitle,
            subtitle: strings.eventDrivenSubtitle,
            selected: _draftTriggerMode == 'EVENT_DRIVEN',
            palette: palette,
            onTap: () {
              setState(() => _draftTriggerMode = 'EVENT_DRIVEN');
            },
          ),
          const SizedBox(height: 10),
          _TriggerModeOptionCard(
            key: const Key('mode_fixed_date'),
            title: strings.fixedDateTitle,
            subtitle: strings.fixedDateSubtitle,
            selected: _draftTriggerMode == 'FIXED_DATE',
            palette: palette,
            onTap: () {
              setState(() => _draftTriggerMode = 'FIXED_DATE');
            },
          ),
          if (_draftTriggerMode == 'FIXED_DATE') ...[
            const SizedBox(height: 14),
            DropdownButtonFormField<int>(
              key: const Key('fixed_day_picker'),
              initialValue: _draftFixedDay,
              dropdownColor: palette.surfaceCard,
              decoration: InputDecoration(
                labelText: strings.fixedDayPickerLabel,
                prefixIcon: Icon(
                  Icons.event_repeat_rounded,
                  color: palette.primaryAction,
                ),
              ),
              items: List.generate(
                31,
                (index) {
                  final day = index + 1;
                  return DropdownMenuItem<int>(
                    value: day,
                    child: Text(
                      strings.fixedDayItem(day),
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: palette.textPrimary,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  );
                },
              ),
              onChanged: (value) {
                if (value != null) {
                  setState(() => _draftFixedDay = value);
                }
              },
            ),
            if (_draftFixedDay >= 29) ...[
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: palette.warningBackground,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.tips_and_updates_outlined,
                      size: 16,
                      color: palette.warningIndicator,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        strings.shortMonthNote(_draftFixedDay),
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: palette.warningIndicator,
                          height: 1.35,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }
}

class _DurationPresetChip extends StatelessWidget {
  final String label;
  final String sublabel;
  final bool selected;
  final AppPalette palette;
  final VoidCallback onTap;

  const _DurationPresetChip({
    super.key,
    required this.label,
    required this.sublabel,
    required this.selected,
    required this.palette,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final onPrimary = palette.isDark ? const Color(0xFF081E2E) : Colors.white;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadii.control),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: selected ? palette.primaryAction : palette.backgroundCanvas,
          borderRadius: BorderRadius.circular(AppRadii.control),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w800,
                color: selected ? onPrimary : palette.textPrimary,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            const SizedBox(height: 2),
            Text(
              sublabel,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: selected
                    ? onPrimary.withValues(alpha: 0.85)
                    : palette.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TriggerModeOptionCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final bool selected;
  final AppPalette palette;
  final VoidCallback onTap;

  const _TriggerModeOptionCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.palette,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadii.control),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: selected
              ? palette.softContainer
              : palette.backgroundCanvas,
          borderRadius: BorderRadius.circular(AppRadii.control),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Icon(
                selected
                    ? Icons.radio_button_checked_rounded
                    : Icons.radio_button_off_rounded,
                size: 20,
                color: selected ? palette.primaryAction : palette.textMuted,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: selected
                          ? palette.softContainerText
                          : palette.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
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
      ),
    );
  }
}
