import 'package:intl/intl.dart';

class CurrencyFormatter {
  const CurrencyFormatter._();

  static final NumberFormat _decimalFormat = NumberFormat.decimalPattern('id_ID');

  /// Format nominal integer Rupiah ke format Indonesia (e.g. "Rp 285.000" atau "-Rp 50.000").
  /// Murni menggunakan tipe [int] tanpa [double].
  static String formatRupiah(int amount) {
    final formattedAbs = _decimalFormat.format(amount.abs());
    if (amount < 0) {
      return '-Rp $formattedAbs';
    }
    return 'Rp $formattedAbs';
  }
}
