import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/localization/app_strings.dart';
import '../../../core/preferences/app_preferences_provider.dart';
import '../../../core/providers/finance_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/cerah_snackbar.dart';
import '../domain/app_update_models.dart';
import '../domain/app_update_parser.dart';

Future<void> showUpdateAvailableSheet(
  BuildContext context, {
  required String currentVersion,
  required AppReleaseInfo release,
}) {
  final palette = AppPalette.of(context);
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: palette.surfaceCard,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadii.sheet)),
    ),
    builder: (context) => UpdateAvailableSheet(
      currentVersion: currentVersion,
      release: release,
    ),
  );
}

class UpdateAvailableSheet extends ConsumerStatefulWidget {
  final String currentVersion;
  final AppReleaseInfo release;

  const UpdateAvailableSheet({
    super.key,
    required this.currentVersion,
    required this.release,
  });

  @override
  ConsumerState<UpdateAvailableSheet> createState() =>
      _UpdateAvailableSheetState();
}

class _UpdateAvailableSheetState extends ConsumerState<UpdateAvailableSheet> {
  bool _isOpeningDownload = false;
  bool _isSkipping = false;

  String get _formattedCurrentVersion {
    final normalized =
        AppUpdateParser.normalizeVersionName(widget.currentVersion);
    return 'v$normalized';
  }

  String get _formattedLatestVersion {
    final normalized =
        AppUpdateParser.normalizeVersionName(widget.release.versionName);
    return 'v$normalized';
  }

  Future<void> _handleDownload() async {
    if (_isOpeningDownload || _isSkipping) return;
    setState(() => _isOpeningDownload = true);
    try {
      final service = ref.read(appUpdateServiceProvider);
      final opened = await service.openReleaseUrl(widget.release.downloadUrl);
      if (!mounted) return;
      if (opened) {
        Navigator.of(context).pop();
      } else {
        final strings = AppStrings.of(context);
        showCerahSnackBar(
          context,
          message: strings.updateOpenLinkFailedSnackbar,
          tone: CerahSnackBarTone.error,
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isOpeningDownload = false);
      }
    }
  }

  Future<void> _handleSkipVersion() async {
    if (_isSkipping || _isOpeningDownload) return;
    setState(() => _isSkipping = true);
    try {
      final service = ref.read(appUpdateServiceProvider);
      await service.skipReleaseTag(widget.release.tagName);
      if (!mounted) return;
      final strings = AppStrings.of(context);
      Navigator.of(context).pop();
      showCerahSnackBar(
        context,
        message: strings.updateSkippedSnackbar(widget.release.tagName),
        tone: CerahSnackBarTone.info,
        icon: Icons.notifications_paused_outlined,
      );
    } finally {
      if (mounted) {
        setState(() => _isSkipping = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(appPreferencesProvider);
    final palette = AppPalette.of(context);
    final strings = AppStrings.of(context);

    final publishedDate = AppUpdateParser.formatPublishedDate(
      widget.release.publishedAtIso,
      isEn: strings.isEn,
    );
    final changelogItems = widget.release.changelogLines.isNotEmpty
        ? widget.release.changelogLines
        : [strings.updateDefaultChangelogLine];

    final maxSheetHeight = MediaQuery.of(context).size.height * 0.85;

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxSheetHeight),
      child: SafeArea(
        top: false,
        child: Padding(
          key: const Key('update_available_sheet'),
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Drag handle
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: palette.surfaceBorder,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // Header
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.all(11),
                    decoration: BoxDecoration(
                      color: palette.softContainer,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Icon(
                      Icons.system_update_rounded,
                      color: palette.primaryAction,
                      size: 24,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          strings.updateAvailableSheetTitle,
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: palette.textPrimary,
                            letterSpacing: -0.3,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          widget.release.releaseTitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                            color: palette.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    key: const Key('btn_update_close'),
                    onPressed: () => Navigator.of(context).pop(),
                    icon: Icon(
                      Icons.close_rounded,
                      color: palette.textSecondary,
                    ),
                    tooltip: strings.closeTooltip,
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // Badge perbandingan versi + tanggal rilis
              Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Container(
                    key: const Key('badge_version_comparison'),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: palette.softContainer,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      '$_formattedCurrentVersion → $_formattedLatestVersion',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: palette.softContainerText,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                  if (publishedDate != null)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: palette.backgroundCanvas,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: palette.surfaceBorder),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.calendar_today_rounded,
                            size: 12,
                            color: palette.textSecondary,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            publishedDate,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: palette.textSecondary,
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
              const SizedBox(height: 16),

              // Daftar Apa yang Baru (scrollable jika panjang)
              Flexible(
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: palette.backgroundCanvas,
                    borderRadius: BorderRadius.circular(AppRadii.control),
                    border: Border.all(color: palette.surfaceBorder),
                  ),
                  child: SingleChildScrollView(
                    key: const Key('update_changelog_scroll'),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.new_releases_outlined,
                              size: 16,
                              color: palette.primaryAction,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              strings.updateWhatsNewHeader,
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w800,
                                color: palette.textPrimary,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        for (var i = 0; i < changelogItems.length; i++) ...[
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Padding(
                                padding: const EdgeInsets.only(top: 5),
                                child: Container(
                                  width: 6,
                                  height: 6,
                                  decoration: BoxDecoration(
                                    color: palette.primaryAction,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  changelogItems[i],
                                  style: TextStyle(
                                    fontSize: 13,
                                    height: 1.4,
                                    color: palette.textPrimary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          if (i != changelogItems.length - 1)
                            const SizedBox(height: 8),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // Catatan privasi singkat
              Row(
                children: [
                  Icon(
                    Icons.verified_user_outlined,
                    size: 14,
                    color: palette.textSecondary,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      strings.updatePrivacyCaption,
                      style: TextStyle(
                        fontSize: 11.5,
                        color: palette.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // Tombol utama: Unduh Update (APK)
              FilledButton.icon(
                key: const Key('btn_update_download'),
                onPressed: _isOpeningDownload ? null : _handleDownload,
                icon: _isOpeningDownload
                    ? SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: palette.isDark
                              ? const Color(0xFF081E2E)
                              : Colors.white,
                        ),
                      )
                    : const Icon(Icons.download_rounded, size: 20),
                label: Text(
                  widget.release.isDirectApkDownload
                      ? strings.updateDownloadApkButton
                      : strings.updateOpenReleasePageButton,
                ),
              ),
              const SizedBox(height: 10),

              // Baris tombol sekunder: Nanti & Lewati Versi Ini
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      key: const Key('btn_update_later'),
                      onPressed: (_isOpeningDownload || _isSkipping)
                          ? null
                          : () => Navigator.of(context).pop(),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 12,
                        ),
                      ),
                      child: Text(
                        strings.updateLaterButton,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextButton(
                      key: const Key('btn_update_skip'),
                      onPressed: (_isOpeningDownload || _isSkipping)
                          ? null
                          : _handleSkipVersion,
                      style: TextButton.styleFrom(
                        foregroundColor: palette.textSecondary,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 12,
                        ),
                      ),
                      child: Text(
                        strings.updateSkipVersionButton,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
