import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/localization/app_strings.dart';
import '../../../core/preferences/app_preferences_provider.dart';
import '../../../core/providers/finance_providers.dart';
import '../../../core/services/screen_brightness_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../core/widgets/cerah_snackbar.dart';
import '../data/my_qris_service.dart';

Future<void> showMyQrisSheet(
  BuildContext context, {
  String? billTitle,
  int? billAmount,
  String? shareCaption,
}) async {
  final palette = AppPalette.of(context);
  final brightnessService = ProviderScope.containerOf(
    context,
    listen: false,
  ).read(screenBrightnessServiceProvider);
  var brightnessRestored = false;

  void restoreBrightnessOnce() {
    if (brightnessRestored) return;
    brightnessRestored = true;
    unawaited(brightnessService.restoreBrightness());
  }

  try {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: palette.surfaceCard,
      shape: const RoundedRectangleBorder(
        borderRadius:
            BorderRadius.vertical(top: Radius.circular(AppRadii.sheet)),
      ),
      builder: (context) => MyQrisSheet(
        billTitle: billTitle,
        billAmount: billAmount,
        shareCaption: shareCaption,
        onRestoreBrightness: restoreBrightnessOnce,
      ),
    );
  } finally {
    restoreBrightnessOnce();
  }
}

class MyQrisSheet extends ConsumerStatefulWidget {
  final String? billTitle;
  final int? billAmount;
  final String? shareCaption;
  final VoidCallback? onRestoreBrightness;

  const MyQrisSheet({
    super.key,
    this.billTitle,
    this.billAmount,
    this.shareCaption,
    this.onRestoreBrightness,
  });

  @override
  ConsumerState<MyQrisSheet> createState() => _MyQrisSheetState();
}

class _MyQrisSheetState extends ConsumerState<MyQrisSheet> {
  late final ScreenBrightnessService _brightnessService;
  bool _brightnessRestored = false;
  MyQrisImageData? _qrisData;
  bool _isLoading = true;
  bool _isBusy = false;
  String? _loadError;

  @override
  void initState() {
    super.initState();
    _brightnessService = ref.read(screenBrightnessServiceProvider);
    unawaited(_brightnessService.boostForQris());
    _loadImage();
  }

  void _restoreBrightnessOnce() {
    if (_brightnessRestored) return;
    _brightnessRestored = true;
    if (widget.onRestoreBrightness != null) {
      widget.onRestoreBrightness!();
    } else {
      unawaited(_brightnessService.restoreBrightness());
    }
  }

  @override
  void dispose() {
    _restoreBrightnessOnce();
    super.dispose();
  }

  Future<void> _loadImage() async {
    setState(() {
      _isLoading = true;
      _loadError = null;
    });
    try {
      final data = await ref.read(myQrisServiceProvider).loadQrisImage();
      if (!mounted) return;
      setState(() {
        _qrisData = data;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadError = '$e';
        _isLoading = false;
      });
    }
  }

  String? _buildEffectiveShareCaption(AppStrings strings) {
    final explicit = widget.shareCaption?.trim();
    if (explicit != null && explicit.isNotEmpty) {
      return explicit;
    }
    final title = widget.billTitle?.trim();
    final amount = widget.billAmount;
    if ((title != null && title.isNotEmpty) || (amount != null && amount > 0)) {
      final formatted =
          (amount != null && amount > 0) ? CurrencyFormatter.formatRupiah(amount) : null;
      return strings.qrisBillHeader(title ?? strings.myQrisTitle, formatted);
    }
    return null;
  }

  Future<void> _handleShare() async {
    if (_isBusy || _qrisData == null) return;
    final strings = AppStrings.of(context);
    setState(() => _isBusy = true);
    try {
      await ref.read(myQrisServiceProvider).shareQris(
            imageData: _qrisData,
            caption: _buildEffectiveShareCaption(strings),
          );
    } catch (e) {
      if (!mounted) return;
      showCerahSnackBar(
        context,
        message: strings.qrisActionFailedSnackbar(e),
        tone: CerahSnackBarTone.error,
        duration: const Duration(seconds: 3),
      );
    } finally {
      if (mounted) {
        setState(() => _isBusy = false);
      }
    }
  }

  Future<void> _handleDownload() async {
    if (_isBusy || _qrisData == null) return;
    final strings = AppStrings.of(context);
    setState(() => _isBusy = true);
    try {
      final savedLocation = await ref
          .read(myQrisServiceProvider)
          .downloadQris(imageData: _qrisData);
      if (!mounted) return;
      showCerahSnackBar(
        context,
        message: strings.qrisDownloadedSnackbar(savedLocation),
        icon: Icons.download_done_rounded,
        duration: const Duration(seconds: 3),
      );
    } catch (e) {
      if (!mounted) return;
      showCerahSnackBar(
        context,
        message: strings.qrisActionFailedSnackbar(e),
        tone: CerahSnackBarTone.error,
        duration: const Duration(seconds: 3),
      );
    } finally {
      if (mounted) {
        setState(() => _isBusy = false);
      }
    }
  }

  Future<void> _handleChangeQris() async {
    if (_isBusy) return;
    final strings = AppStrings.of(context);
    setState(() => _isBusy = true);
    try {
      final updated =
          await ref.read(myQrisServiceProvider).pickAndSaveCustomQris();
      if (!mounted || updated == null) return;
      setState(() => _qrisData = updated);
      showCerahSnackBar(
        context,
        message: strings.qrisUpdatedSnackbar,
        icon: Icons.qr_code_2_rounded,
      );
    } catch (e) {
      if (!mounted) return;
      showCerahSnackBar(
        context,
        message: strings.qrisActionFailedSnackbar(e),
        tone: CerahSnackBarTone.error,
        duration: const Duration(seconds: 3),
      );
    } finally {
      if (mounted) {
        setState(() => _isBusy = false);
      }
    }
  }

  Future<void> _handleResetDefault() async {
    if (_isBusy) return;
    final strings = AppStrings.of(context);
    setState(() => _isBusy = true);
    try {
      final restored =
          await ref.read(myQrisServiceProvider).resetToDefaultQris();
      if (!mounted) return;
      setState(() => _qrisData = restored);
      showCerahSnackBar(
        context,
        message: strings.qrisRestoredSnackbar,
        tone: CerahSnackBarTone.info,
        icon: Icons.restore_rounded,
      );
    } catch (e) {
      if (!mounted) return;
      showCerahSnackBar(
        context,
        message: strings.qrisActionFailedSnackbar(e),
        tone: CerahSnackBarTone.error,
        duration: const Duration(seconds: 3),
      );
    } finally {
      if (mounted) {
        setState(() => _isBusy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(appPreferencesProvider);
    final palette = AppPalette.of(context);
    final strings = AppStrings.of(context);

    final hasBillContext = (widget.billTitle != null &&
            widget.billTitle!.trim().isNotEmpty) ||
        (widget.billAmount != null && widget.billAmount! > 0);
    final formattedAmount = (widget.billAmount != null && widget.billAmount! > 0)
        ? CurrencyFormatter.formatRupiah(widget.billAmount!)
        : null;

    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: palette.surfaceBorder,
                  borderRadius: BorderRadius.circular(100),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(9),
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
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        strings.myQrisTitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: palette.textPrimary,
                        ),
                      ),
                      if (_qrisData != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          _qrisData!.isCustom
                              ? strings.qrisCustomBadge
                              : strings.qrisDefaultBadge,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: palette.textSecondary,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  tooltip: strings.closeTooltip,
                  icon: Icon(Icons.close_rounded, color: palette.textSecondary),
                ),
              ],
            ),
            if (hasBillContext) ...[
              const SizedBox(height: 12),
              Container(
                key: const Key('my_qris_bill_header'),
                width: double.infinity,
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: palette.softContainer,
                  borderRadius: BorderRadius.circular(AppRadii.control),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.receipt_long_rounded,
                      size: 18,
                      color: palette.softContainerText,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        strings.qrisBillHeader(
                          widget.billTitle?.trim().isNotEmpty == true
                              ? widget.billTitle!.trim()
                              : strings.myQrisTitle,
                          formattedAmount,
                        ),
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          color: palette.softContainerText,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 16),

            // Kartu QRIS selalu berlatar putih murni (#FFFFFF) meski Dark Mode
            Container(
              key: const Key('my_qris_white_card'),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(24),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(
                      alpha: palette.isDark ? 0.35 : 0.08,
                    ),
                    blurRadius: 18,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: _isLoading
                  ? const SizedBox(
                      height: 260,
                      child: Center(child: CircularProgressIndicator()),
                    )
                  : _loadError != null || _qrisData == null
                      ? SizedBox(
                          height: 220,
                          child: Center(
                            child: Text(
                              _loadError ?? 'QRIS tidak tersedia',
                              style: const TextStyle(
                                color: AppColors.deficitAlert,
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                              textAlign: TextAlign.center,
                            ),
                          ),
                        )
                      : ConstrainedBox(
                          constraints: const BoxConstraints(maxHeight: 340),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(16),
                            child: Image.memory(
                              _qrisData!.bytes,
                              key: const Key('my_qris_image'),
                              fit: BoxFit.contain,
                            ),
                          ),
                        ),
            ),

            const SizedBox(height: 10),
            Text(
              strings.qrisScanHelperText,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12,
                color: palette.textSecondary,
                height: 1.35,
              ),
            ),
            const SizedBox(height: 16),

            // Tombol Utama: Bagikan QRIS
            SizedBox(
              width: double.infinity,
              height: 50,
              child: FilledButton.icon(
                key: const Key('btn_share_my_qris'),
                onPressed: (_isLoading || _isBusy || _qrisData == null)
                    ? null
                    : _handleShare,
                icon: const Icon(Icons.share_rounded, size: 18),
                label: Text(strings.shareQrisButton),
              ),
            ),
            const SizedBox(height: 10),

            // 2 Tombol Sekunder: Simpan/Download & Ganti QRIS (0 overflow di 360dp)
            Row(
              children: [
                Expanded(
                  child: FilledButton.tonalIcon(
                    key: const Key('btn_download_my_qris'),
                    onPressed: (_isLoading || _isBusy || _qrisData == null)
                        ? null
                        : _handleDownload,
                    style: FilledButton.styleFrom(
                      backgroundColor: palette.softContainer,
                      foregroundColor: palette.softContainerText,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 12,
                      ),
                    ),
                    icon: const Icon(Icons.download_rounded, size: 18),
                    label: Text(
                      strings.downloadQrisButton,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton.tonalIcon(
                    key: const Key('btn_change_my_qris'),
                    onPressed: (_isLoading || _isBusy) ? null : _handleChangeQris,
                    style: FilledButton.styleFrom(
                      backgroundColor: palette.backgroundCanvas,
                      foregroundColor: palette.textPrimary,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 12,
                      ),
                    ),
                    icon: const Icon(Icons.photo_library_outlined, size: 18),
                    label: Text(
                      strings.changeQrisButton,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              ],
            ),

            if (_qrisData?.isCustom == true) ...[
              const SizedBox(height: 6),
              Center(
                child: TextButton.icon(
                  key: const Key('btn_reset_my_qris'),
                  onPressed: _isBusy ? null : _handleResetDefault,
                  icon: const Icon(Icons.restore_rounded, size: 16),
                  label: Text(strings.restoreDefaultQrisButton),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
