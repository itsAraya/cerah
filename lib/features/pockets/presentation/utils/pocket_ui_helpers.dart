import 'package:material_ui/material_ui.dart';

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
      key: 'wallet',
      label: 'Lainnya',
      icon: Icons.wallet_rounded,
    ),
  ];

  static const List<PocketChoiceOption> behaviorOptions = [
    PocketChoiceOption(
      value: 'FIXED_COMMITMENT',
      label: 'Kewajiban Tetap',
      description: 'Kirim keluarga, kos, tagihan rutin bulanan.',
    ),
    PocketChoiceOption(
      value: 'INSTALLMENT_RESERVE',
      label: 'Cadangan PayLater',
      description: 'Mengunci dana tunai otomatis saat belanja PayLater.',
    ),
    PocketChoiceOption(
      value: 'SINKING_FUND',
      label: 'Dana Tujuan',
      description: 'Tabungan servis, darurat, atau target tertentu.',
    ),
    PocketChoiceOption(
      value: 'SPENDING_CAP',
      label: 'Batas Jajan',
      description: 'Amplop batas khusus untuk pengeluaran tertentu.',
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
}
