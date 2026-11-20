import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';

enum CerahSnackBarTone {
  success,
  info,
  error,
}

/// Membangun [SnackBar] bergaya Blue Sky Expressive M3 yang adaptif Light & Dark Mode.
SnackBar buildCerahSnackBar(
  BuildContext context, {
  required String message,
  CerahSnackBarTone tone = CerahSnackBarTone.success,
  IconData? icon,
  Duration duration = const Duration(seconds: 2),
}) {
  final palette = AppPalette.of(context);

  final Color backgroundColor;
  final Color borderColor;
  final Color iconBgColor;
  final Color iconColor;
  final Color textColor;
  final IconData resolvedIcon;

  switch (tone) {
    case CerahSnackBarTone.success:
      backgroundColor = palette.surfaceCard;
      borderColor = palette.surfaceBorder;
      iconBgColor = palette.positiveBackground;
      iconColor = palette.positiveIndicator;
      textColor = palette.textPrimary;
      resolvedIcon = icon ?? Icons.check_circle_rounded;
      break;
    case CerahSnackBarTone.info:
      backgroundColor = palette.surfaceCard;
      borderColor = palette.surfaceBorder;
      iconBgColor = palette.softContainer;
      iconColor = palette.softContainerText;
      textColor = palette.textPrimary;
      resolvedIcon = icon ?? Icons.info_rounded;
      break;
    case CerahSnackBarTone.error:
      backgroundColor = palette.deficitBackground;
      borderColor = palette.deficitBorder;
      iconBgColor = palette.deficitAlert.withValues(alpha: 0.16);
      iconColor = palette.deficitAlert;
      textColor = palette.deficitAlert;
      resolvedIcon = icon ?? Icons.error_outline_rounded;
      break;
  }

  return SnackBar(
    behavior: SnackBarBehavior.floating,
    dismissDirection: DismissDirection.horizontal,
    elevation: palette.isDark ? 10 : 6,
    backgroundColor: backgroundColor,
    margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    duration: duration,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(18),
      side: BorderSide(color: borderColor, width: 1.2),
    ),
    content: Row(
      children: [
        Container(
          width: 30,
          height: 30,
          decoration: BoxDecoration(
            color: iconBgColor,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(
            resolvedIcon,
            size: 18,
            color: iconColor,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            message,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              height: 1.3,
              color: textColor,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ],
    ),
  );
}

/// Menampilkan notifikasi popup (toast/snackbar) konsisten bertema Cerah di seluruh layar.
void showCerahSnackBar(
  BuildContext context, {
  required String message,
  CerahSnackBarTone tone = CerahSnackBarTone.success,
  IconData? icon,
  Duration duration = const Duration(seconds: 2),
  ScaffoldMessengerState? messenger,
}) {
  final targetMessenger = messenger ?? ScaffoldMessenger.maybeOf(context);
  if (targetMessenger == null) return;

  targetMessenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      buildCerahSnackBar(
        context,
        message: message,
        tone: tone,
        icon: icon,
        duration: duration,
      ),
    );
}
