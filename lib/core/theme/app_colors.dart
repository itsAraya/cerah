import 'package:material_ui/material_ui.dart';

class AppColors {
  const AppColors._();

  // ===========================================================================
  // LIGHT PALETTE (Blue Sky)
  // ===========================================================================
  static const Color backgroundCanvas = Color(0xFFF4F9FD);
  static const Color surfaceCard = Color(0xFFFFFFFF);
  static const Color surfaceBorder = Color(0xFFDCEEFB);

  static const Color heroGradientStart = Color(0xFF0284C7); // Sky 600
  static const Color heroGradientEnd = Color(0xFF38BDF8); // Sky 400

  static const Color softContainer = Color(0xFFE0F2FE); // Sky 100
  static const Color softContainerText = Color(0xFF0369A1); // Sky 700

  static const Color primaryAction = Color(0xFF0284C7); // Sky 600
  static const Color primaryActionLight = Color(0xFFBAE6FD); // Sky 200

  static const Color textPrimary = Color(0xFF0F172A); // Slate 900
  static const Color textSecondary = Color(0xFF475569); // Slate 600
  static const Color textMuted = Color(0xFF94A3B8); // Slate 400

  static const Color positiveIndicator = Color(0xFF059669); // Emerald 600
  static const Color positiveBackground = Color(0xFFD1FAE5); // Emerald 100
  static const Color warningIndicator = Color(0xFFD97706); // Amber 600
  static const Color warningBackground = Color(0xFFFEF3C7); // Amber 100
  static const Color warningText = Color(0xFFB45309); // Amber 700
  static const Color deficitAlert = Color(0xFFE11D48); // Rose 600
  static const Color deficitBackground = Color(0xFFFFE4E6); // Rose 100
  static const Color deficitBorder = Color(0xFFFDA4AF); // Rose 300

  // ===========================================================================
  // DARK PALETTE (Blue Sky Dark)
  // ===========================================================================
  static const Color darkBackgroundCanvas = Color(0xFF081E2E);
  static const Color darkSurfaceCard = Color(0xFF0F2D44);
  static const Color darkSurfaceBorder = Color(0xFF1E4968);

  static const Color darkHeroGradientStart = Color(0xFF0369A1); // Sky 700
  static const Color darkHeroGradientEnd = Color(0xFF0284C7); // Sky 600

  static const Color darkSoftContainer = Color(0xFF0C4A6E); // Sky 900
  static const Color darkSoftContainerText = Color(0xFF7DD3FC); // Sky 300

  static const Color darkPrimaryAction = Color(0xFF38BDF8); // Sky 400

  static const Color darkTextPrimary = Color(0xFFF0F9FF); // Sky 50
  static const Color darkTextSecondary = Color(0xFF94A3B8); // Slate 400
  static const Color darkTextMuted = Color(0xFF64748B); // Slate 500

  static const Color darkPositiveIndicator = Color(0xFF34D399); // Emerald 400
  static const Color darkPositiveBackground = Color(0xFF063B2B);
  static const Color darkWarningIndicator = Color(0xFFFBBF24); // Amber 400
  static const Color darkWarningBackground = Color(0xFF3B2506);
  static const Color darkWarningText = Color(0xFFFCD34D); // Amber 300
  static const Color darkDeficitAlert = Color(0xFFFB7185); // Rose 400
  static const Color darkDeficitBackground = Color(0xFF3B1220);
  static const Color darkDeficitBorder = Color(0xFF881337);

  static AppPalette of(BuildContext context) => AppPalette.of(context);
}

class AppPalette {
  final bool isDark;
  final Color backgroundCanvas;
  final Color surfaceCard;
  final Color surfaceBorder;
  final Color heroGradientStart;
  final Color heroGradientEnd;
  final Color softContainer;
  final Color softContainerText;
  final Color primaryAction;
  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;
  final Color positiveIndicator;
  final Color positiveBackground;
  final Color warningIndicator;
  final Color warningBackground;
  final Color warningText;
  final Color deficitAlert;
  final Color deficitBackground;
  final Color deficitBorder;

  const AppPalette({
    required this.isDark,
    required this.backgroundCanvas,
    required this.surfaceCard,
    required this.surfaceBorder,
    required this.heroGradientStart,
    required this.heroGradientEnd,
    required this.softContainer,
    required this.softContainerText,
    required this.primaryAction,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.positiveIndicator,
    required this.positiveBackground,
    required this.warningIndicator,
    required this.warningBackground,
    required this.warningText,
    required this.deficitAlert,
    required this.deficitBackground,
    required this.deficitBorder,
  });

  static const AppPalette light = AppPalette(
    isDark: false,
    backgroundCanvas: AppColors.backgroundCanvas,
    surfaceCard: AppColors.surfaceCard,
    surfaceBorder: AppColors.surfaceBorder,
    heroGradientStart: AppColors.heroGradientStart,
    heroGradientEnd: AppColors.heroGradientEnd,
    softContainer: AppColors.softContainer,
    softContainerText: AppColors.softContainerText,
    primaryAction: AppColors.primaryAction,
    textPrimary: AppColors.textPrimary,
    textSecondary: AppColors.textSecondary,
    textMuted: AppColors.textMuted,
    positiveIndicator: AppColors.positiveIndicator,
    positiveBackground: AppColors.positiveBackground,
    warningIndicator: AppColors.warningIndicator,
    warningBackground: AppColors.warningBackground,
    warningText: AppColors.warningText,
    deficitAlert: AppColors.deficitAlert,
    deficitBackground: AppColors.deficitBackground,
    deficitBorder: AppColors.deficitBorder,
  );

  static const AppPalette dark = AppPalette(
    isDark: true,
    backgroundCanvas: AppColors.darkBackgroundCanvas,
    surfaceCard: AppColors.darkSurfaceCard,
    surfaceBorder: AppColors.darkSurfaceBorder,
    heroGradientStart: AppColors.darkHeroGradientStart,
    heroGradientEnd: AppColors.darkHeroGradientEnd,
    softContainer: AppColors.darkSoftContainer,
    softContainerText: AppColors.darkSoftContainerText,
    primaryAction: AppColors.darkPrimaryAction,
    textPrimary: AppColors.darkTextPrimary,
    textSecondary: AppColors.darkTextSecondary,
    textMuted: AppColors.darkTextMuted,
    positiveIndicator: AppColors.darkPositiveIndicator,
    positiveBackground: AppColors.darkPositiveBackground,
    warningIndicator: AppColors.darkWarningIndicator,
    warningBackground: AppColors.darkWarningBackground,
    warningText: AppColors.darkWarningText,
    deficitAlert: AppColors.darkDeficitAlert,
    deficitBackground: AppColors.darkDeficitBackground,
    deficitBorder: AppColors.darkDeficitBorder,
  );

  static AppPalette of(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    return brightness == Brightness.dark ? dark : light;
  }

  static AppPalette fromBrightness(Brightness brightness) {
    return brightness == Brightness.dark ? dark : light;
  }
}
