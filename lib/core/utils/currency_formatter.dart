import 'package:flutter/services.dart';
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

  /// Format angka bulat tanpa prefix "Rp " (e.g. "285.000") untuk input field.
  static String formatPlainNumber(int amount) {
    return _decimalFormat.format(amount.abs());
  }

  /// Parse teks nominal (misal "285.000" atau "Rp 285.000") menjadi [int] murni.
  /// Mengembalikan 0 jika kosong atau tidak valid.
  static int parseRupiah(String text) {
    final digitsOnly = text.replaceAll(RegExp(r'[^0-9]'), '');
    if (digitsOnly.isEmpty) return 0;
    final clamped = digitsOnly.length > RupiahInputFormatter.maxDigits
        ? digitsOnly.substring(0, RupiahInputFormatter.maxDigits)
        : digitsOnly;
    return int.tryParse(clamped) ?? 0;
  }
}

/// Formatter input angka Rupiah murni [int] dengan pemisah ribuan otomatis
/// dan batas maksimal 12 digit (hingga Rp 999.999.999.999) untuk mencegah overflow.
class RupiahInputFormatter extends TextInputFormatter {
  static const int maxDigits = 12;

  const RupiahInputFormatter();

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final digitsOnly = newValue.text.replaceAll(RegExp(r'[^0-9]'), '');
    if (digitsOnly.isEmpty) {
      return const TextEditingValue(
        text: '',
        selection: TextSelection.collapsed(offset: 0),
      );
    }

    final limitedDigits = digitsOnly.length > maxDigits
        ? digitsOnly.substring(0, maxDigits)
        : digitsOnly;
    final parsed = int.tryParse(limitedDigits) ?? 0;
    final formatted = CurrencyFormatter.formatPlainNumber(parsed);

    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }
}
