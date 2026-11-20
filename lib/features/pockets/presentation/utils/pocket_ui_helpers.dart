import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/app_strings.dart';
import '../../../../core/models/pocket_model.dart';
import '../../../../core/theme/app_colors.dart';

class PocketIconOption {
  final String key;
  final String label;
  final IconData icon;

  const PocketIconOption({
    required this.key,
    required this.label,
    required this.icon,
  });
}

class PocketChoiceOption {
  final String value;
  final String label;
  final String description;

  const PocketChoiceOption({
    required this.value,
    required this.label,
    required this.description,
  });
}

class PocketBehaviorBadgeStyle {
  final String? badgeLabel;
  final Color iconBackgroundColor;
  final Color iconColor;
  final Color badgeBackgroundColor;
  final Color badgeTextColor;
  final Color amountColor;

  const PocketBehaviorBadgeStyle({
    this.badgeLabel,
    required this.iconBackgroundColor,
    required this.iconColor,
    required this.badgeBackgroundColor,
    required this.badgeTextColor,
    required this.amountColor,
  });
}

class PocketUiHelpers {
  const PocketUiHelpers._();

  static const List<PocketIconOption> iconOptions = [
    PocketIconOption(
      key: 'family_restroom',
      label: 'Keluarga',
      icon: Icons.family_restroom_rounded,
    ),
    PocketIconOption(
      key: 'credit_card',
      label: 'PayLater',
      icon: Icons.credit_card_rounded,
    ),
    PocketIconOption(
      key: 'savings',
      label: 'Tabungan',
      icon: Icons.savings_rounded,
    ),
    PocketIconOption(
      key: 'build',
      label: 'Servis',
      icon: Icons.build_rounded,
    ),
    PocketIconOption(
      key: 'home',
      label: 'Kos/Rumah',
      icon: Icons.home_rounded,
    ),
    PocketIconOption(
      key: 'flight',
      label: 'Liburan',
      icon: Icons.flight_takeoff_rounded,
    ),
    PocketIconOption(
      key: 'school',
      label: 'Belajar',
      icon: Icons.school_rounded,
    ),
    PocketIconOption(
      key: 'handshake',
      label: 'Pinjaman',
      icon: Icons.handshake_rounded,
    ),
    PocketIconOption(
      key: 'wallet',
      label: 'Lainnya',
      icon: Icons.wallet_rounded,
    ),
  ];

  static const List<PocketChoiceOption> behaviorOptions = [
    PocketChoiceOption(
      value: PocketModel.behaviorFixedCommitment,
      label: 'Kewajiban Tetap',
      description: 'Kirim keluarga, kos, tagihan rutin bulanan.',
    ),
    PocketChoiceOption(
      value: PocketModel.behaviorInstallmentReserve,
      label: 'Cadangan PayLater',
      description: 'Mengunci dana tunai otomatis saat belanja PayLater.',
    ),
    PocketChoiceOption(
      value: PocketModel.behaviorSinkingFund,
      label: 'Dana Tujuan',
      description: 'Tabungan servis, darurat, atau target tertentu.',
    ),
    PocketChoiceOption(
      value: PocketModel.behaviorSpendingCap,
      label: 'Batas Jajan',
      description: 'Amplop batas khusus untuk pengeluaran tertentu.',
    ),
    PocketChoiceOption(
      value: PocketModel.behaviorDebtPayable,
      label: 'Hutangku',
      description: 'Pinjaman/hutang ke orang lain yang harus dilunasi.',
    ),
    PocketChoiceOption(
      value: PocketModel.behaviorDebtReceivable,
      label: 'Piutang Teman',
      description: 'Dana talangan / hutang teman yang akan diganti.',
    ),
  ];

  static const List<PocketChoiceOption> allocationRuleOptions = [
    PocketChoiceOption(
      value: 'AUTO_BY_CYCLE',
      label: 'Otomatis Siklus',
      description: 'Dipotong proporsional mengikuti durasi siklus aktif.',
    ),
    PocketChoiceOption(
      value: 'CUSTOM_PERCENTAGE',
      label: 'Persen Kustom',
      description: 'Potong persentase tertentu (1–100%) dari target per pemasukan.',
    ),
    PocketChoiceOption(
      value: 'FIXED_PER_INCOME',
      label: 'Nominal Tetap',
      description: 'Potong nominal Rupiah tetap setiap pemasukan utama.',
    ),
  ];

  static IconData getIconData(String iconName) {
    for (final option in iconOptions) {
      if (option.key == iconName) {
        return option.icon;
      }
    }
    return Icons.wallet_rounded;
  }

  static PocketBehaviorBadgeStyle getBehaviorStyle(
    String behaviorType, {
    AppPalette palette = AppPalette.light,
    AppStrings strings = AppStrings.id,
  }) {
    switch (behaviorType) {
      case PocketModel.behaviorInstallmentReserve:
        return PocketBehaviorBadgeStyle(
          badgeLabel: strings.badgeAccrual,
          iconBackgroundColor: palette.warningBackground,
          iconColor: palette.warningIndicator,
          badgeBackgroundColor: palette.warningBackground,
          badgeTextColor: palette.warningText,
          amountColor: palette.primaryAction,
        );
      case PocketModel.behaviorDebtPayable:
        return PocketBehaviorBadgeStyle(
          badgeLabel: strings.badgeMyDebt,
          iconBackgroundColor: palette.deficitBackground,
          iconColor: palette.deficitAlert,
          badgeBackgroundColor: palette.deficitBackground,
          badgeTextColor: palette.deficitAlert,
          amountColor: palette.deficitAlert,
        );
      case PocketModel.behaviorDebtReceivable:
        return PocketBehaviorBadgeStyle(
          badgeLabel: strings.badgeReceivable,
          iconBackgroundColor: palette.positiveBackground,
          iconColor: palette.positiveIndicator,
          badgeBackgroundColor: palette.positiveBackground,
          badgeTextColor: palette.positiveIndicator,
          amountColor: palette.positiveIndicator,
        );
      default:
        return PocketBehaviorBadgeStyle(
          badgeLabel: null,
          iconBackgroundColor: palette.softContainer,
          iconColor: palette.softContainerText,
          badgeBackgroundColor: palette.softContainer,
          badgeTextColor: palette.softContainerText,
          amountColor: palette.primaryAction,
        );
    }
  }
}
