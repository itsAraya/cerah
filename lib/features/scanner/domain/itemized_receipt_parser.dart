import 'dart:math';

import 'receipt_ocr_parser.dart';

/// Satu baris item pesanan hasil ekstraksi OCR struk makanan / delivery.
class ParsedReceiptItem {
  final String name;
  final int qty;

  /// Harga total baris dalam Rupiah murni `int` (misal `2x Es Teh Manis 10.000` -> `10000`).
  final int price;

  const ParsedReceiptItem({
    required this.name,
    required this.qty,
    required this.price,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ParsedReceiptItem &&
          runtimeType == other.runtimeType &&
          name == other.name &&
          qty == other.qty &&
          price == other.price;

  @override
  int get hashCode => name.hashCode ^ qty.hashCode ^ price.hashCode;
}

/// Hasil ekstraksi terstruktur dari struk makanan / online delivery (ShopeeFood, GoFood, GrabFood, resto).
///
/// Seluruh nominal wajib bertipe `int` Rupiah murni (tanpa `double`/`float`).
class ItemizedReceiptResult {
  final String? merchantName;
  final List<ParsedReceiptItem> items;
  final int deliveryFee;
  final int serviceFee;
  final int packagingFee;
  final int taxAmount;

  /// Total diskon/voucher disimpan sebagai bilangan positif `int`.
  final int discountAmount;
  final int? detectedGrandTotal;
  final String? suggestedAccountId;
  final String? detectedAccountLabel;

  const ItemizedReceiptResult({
    this.merchantName,
    this.items = const [],
    this.deliveryFee = 0,
    this.serviceFee = 0,
    this.packagingFee = 0,
    this.taxAmount = 0,
    this.discountAmount = 0,
    this.detectedGrandTotal,
    this.suggestedAccountId,
    this.detectedAccountLabel,
  });

  int get itemsSubtotal => items.fold<int>(0, (sum, item) => sum + item.price);

  int get totalFees => deliveryFee + serviceFee + packagingFee + taxAmount;

  int get computedGrandTotal =>
      max(0, itemsSubtotal + totalFees - discountAmount);

  bool get hasItems => items.isNotEmpty;
}

/// Pure Dart Parser struk pesanan makanan/online delivery (ShopeeFood, GoFood, GrabFood, resto).
///
/// - 100% Pure Dart & 100% `int` Rupiah murni.
/// - Zero logging (tidak pernah memanggil `print` / `debugPrint`).
class ItemizedReceiptParser {
  const ItemizedReceiptParser._();

  static const int _maxRupiahAmount = 999999999999;

  /// Contoh struk ShopeeFood untuk mode simulasi pada Linux Desktop & pengujian.
  static const String sampleShopeeFoodReceipt = '''
ShopeeFood
Rincian Pesanan
Ayam Geprek Bensu - Tebet
No. Pesanan: SPF261120998812
20 Nov 2026 12:15 WIB
--------------------------------
1x Ayam Geprek Sambal Matah      Rp 24.000
1x Ayam Geprek Keju Mozarella    Rp 29.000
1x Nasi Goreng Geprek Pedas      Rp 27.000
2x Es Teh Manis                  Rp 10.000
--------------------------------
Subtotal Pesanan                 Rp 90.000
Biaya Pengiriman                 Rp 12.000
Biaya Layanan                    Rp 4.000
Biaya Kemasan                    Rp 3.000
Diskon Makanan                  -Rp 18.000
Voucher ShopeeFood              -Rp 10.000
Diskon Ongkir                    -Rp 6.000
Total Pembayaran                 Rp 75.000
Metode Pembayaran: Bank Jago
''';

  static final RegExp _discountLineRegex = RegExp(
    r'\b(diskon|discount|voucher|potongan|promo|hemat|cashback|koin\s+shopee|shopee\s+coins|kupon)\b',
    caseSensitive: false,
  );

  static final RegExp _deliveryFeeLineRegex = RegExp(
    r'\b(biaya\s+pengiriman|biaya\s+antar|ongkos\s+kirim|ongkir|delivery\s+fee|shipping\s+fee|pengiriman)\b',
    caseSensitive: false,
  );

  static final RegExp _serviceFeeLineRegex = RegExp(
    r'\b(biaya\s+layanan|biaya\s+aplikasi|biaya\s+platform|biaya\s+penanganan|biaya\s+jasa|service\s+fee|platform\s+fee|app\s+fee|order\s+fee)\b',
    caseSensitive: false,
  );

  static final RegExp _packagingFeeLineRegex = RegExp(
    r'\b(biaya\s+kemasan|biaya\s+bungkus|biaya\s+restoran|biaya\s+kantong|packaging\s*fee|packaging|takeaway\s*fee|bungkus)\b',
    caseSensitive: false,
  );

  static final RegExp _taxLineRegex = RegExp(
    r'\b(pb1|pb\s*1|ppn|pajak|tax|vat)\b',
    caseSensitive: false,
  );

  static final RegExp _grandTotalLineRegex = RegExp(
    r'\b(total\s+pembayaran|total\s+bayar|grand\s+total|total\s+pesanan|total\s+tagihan|jumlah\s+bayar|total\s+belanja|total\s+transaksi)\b',
    caseSensitive: false,
  );

  static final RegExp _genericTotalLineRegex = RegExp(
    r'^(total)\b',
    caseSensitive: false,
  );

  static final RegExp _skipLineRegex = RegExp(
    r'\b(subtotal|sub\s+total|ringkasan\s+pembayaran|rincian\s+pembayaran|rincian\s+pesanan|detail\s+pesanan|metode\s+pembayaran|dibayar\s+dengan|tunai|cash|kembalian|kembali|change|no\.?\s*pesanan|no\.?\s*order|order\s*id|id\s+transaksi|no\.?\s*ref|kasir|driver|kurir|alamat|catatan|pesan\s+lagi|beri\s+nilai|lihat\s+struk|terima\s+kasih|estimasi|waktu\s+pemesanan|waktu\s+selesai|selesai|berhasil|shopee\s*food|gofood|go-food|grabfood|grab-food|gojek|grab|bank\s+jago|gopay|go-pay|shopeepay|spaylater|shopee\s*paylater)\b',
    caseSensitive: false,
  );

  /// Mengekstrak [ItemizedReceiptResult] secara pure Dart di memori (RAM).
  static ItemizedReceiptResult parse(String rawText) {
    final normalized = rawText.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
    final lines = normalized
        .split('\n')
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .toList();

    if (lines.isEmpty) {
      return const ItemizedReceiptResult();
    }

    final baseOcr = ReceiptOcrParser.parse(normalized);
    final merchantName = _extractDeliveryMerchantName(lines) ?? baseOcr.merchantOrNote;

    final items = <ParsedReceiptItem>[];
    var deliveryFee = 0;
    var serviceFee = 0;
    var packagingFee = 0;
    var taxAmount = 0;
    var discountAmount = 0;
    int? grandTotal;
    var grandTotalTier = 0;

    for (var i = 0; i < lines.length; i++) {
      final line = lines[i];

      // Lewati garis pemisah murni (misal "--------", "========")
      if (_isSeparatorLine(line)) continue;

      final lineAmounts = _extractSignedAmounts(line);

      // 1. Cek Diskon / Voucher terlebih dahulu (termasuk "Diskon Ongkir" agar tidak dianggap ongkir!)
      final isExplicitDiscount = _discountLineRegex.hasMatch(line);
      final hasNegativeAmount = lineAmounts.any((a) => a.isNegative);
      if (isExplicitDiscount || (hasNegativeAmount && !_isMetadataLine(line))) {
        final extracted = _resolveLineOrNextAmount(
          lines: lines,
          index: i,
          currentAmounts: lineAmounts,
        );
        if (extracted != null) {
          discountAmount += extracted.amount;
          i = extracted.consumedIndex;
          continue;
        }
      }

      // 2. Cek Biaya Tambahan (Ongkir, Layanan, Kemasan, Pajak)
      if (_deliveryFeeLineRegex.hasMatch(line)) {
        final extracted = _resolveLineOrNextAmount(
          lines: lines,
          index: i,
          currentAmounts: lineAmounts,
        );
        if (extracted != null) {
          deliveryFee += extracted.amount;
          i = extracted.consumedIndex;
        }
        continue;
      }

      if (_serviceFeeLineRegex.hasMatch(line)) {
        final extracted = _resolveLineOrNextAmount(
          lines: lines,
          index: i,
          currentAmounts: lineAmounts,
        );
        if (extracted != null) {
          serviceFee += extracted.amount;
          i = extracted.consumedIndex;
        }
        continue;
      }

      if (_packagingFeeLineRegex.hasMatch(line)) {
        final extracted = _resolveLineOrNextAmount(
          lines: lines,
          index: i,
          currentAmounts: lineAmounts,
        );
        if (extracted != null) {
          packagingFee += extracted.amount;
          i = extracted.consumedIndex;
        }
        continue;
      }

      if (_taxLineRegex.hasMatch(line)) {
        final extracted = _resolveLineOrNextAmount(
          lines: lines,
          index: i,
          currentAmounts: lineAmounts,
        );
        if (extracted != null) {
          taxAmount += extracted.amount;
          i = extracted.consumedIndex;
        }
        continue;
      }

      // 3. Cek Total Akhir Pembayaran
      if (_grandTotalLineRegex.hasMatch(line) ||
          _genericTotalLineRegex.hasMatch(line)) {
        final tier = _grandTotalLineRegex.hasMatch(line) ? 2 : 1;
        final extracted = _resolveLineOrNextAmount(
          lines: lines,
          index: i,
          currentAmounts: lineAmounts,
        );
        if (extracted != null && tier >= grandTotalTier) {
          grandTotal = extracted.amount;
          grandTotalTier = tier;
          i = extracted.consumedIndex;
        }
        continue;
      }

      // 4. Lewati baris metadata, subtotal, alamat, nomor order, timestamp, header platform
      if (_skipLineRegex.hasMatch(line) || _isMetadataLine(line)) {
        continue;
      }

      // 5. Coba parse sebagai baris Item Pesanan (single-line)
      final parsedSingle = _tryParseSingleLineItem(line);
      if (parsedSingle != null) {
        items.add(parsedSingle);
        continue;
      }

      // 6. Coba parse pola multi-line OCR wrap:
      // Baris i = "1x Ayam Geprek Sambal Matah" (tanpa harga)
      // Baris i+1 = "Rp 24.000" (standalone amount)
      if (lineAmounts.isEmpty && i + 1 < lines.length) {
        final nextLine = lines[i + 1];
        if (!_isSpecialKeywordLine(nextLine)) {
          final standalonePrice = _parseStandaloneAmountLine(nextLine);
          if (standalonePrice != null && standalonePrice > 0) {
            final qtyAndName = _extractQtyAndName(line);
            if (qtyAndName != null) {
              items.add(
                ParsedReceiptItem(
                  name: qtyAndName.name,
                  qty: qtyAndName.qty,
                  price: standalonePrice,
                ),
              );
              i = i + 1;
              continue;
            }
          }
        }
      }
    }

    return ItemizedReceiptResult(
      merchantName: merchantName,
      items: items,
      deliveryFee: deliveryFee,
      serviceFee: serviceFee,
      packagingFee: packagingFee,
      taxAmount: taxAmount,
      discountAmount: discountAmount,
      detectedGrandTotal: grandTotal ?? baseOcr.amount,
      suggestedAccountId: baseOcr.suggestedAccountId,
      detectedAccountLabel: baseOcr.detectedAccountLabel,
    );
  }

  static String? _extractDeliveryMerchantName(List<String> lines) {
    final maxLines = min(lines.length, 6);
    for (var i = 0; i < maxLines; i++) {
      final line = lines[i];
      if (_isSeparatorLine(line)) continue;
      if (_isSpecialKeywordLine(line)) continue;
      if (_skipLineRegex.hasMatch(line)) continue;
      if (_isMetadataLine(line)) continue;
      // Jangan ambil baris item (yang dimulai "1x ..." atau mengandung nominal Rupiah)
      if (RegExp(r'^\d+\s*[xX]\s+').hasMatch(line)) continue;
      if (_extractSignedAmounts(line).isNotEmpty) continue;
      if (!RegExp(r'[a-zA-Z]{3,}').hasMatch(line)) continue;

      var cleaned = line.replaceAll(RegExp(r'\s+'), ' ').trim();
      if (cleaned.length > 50) {
        cleaned = cleaned.substring(0, 50).trim();
      }
      if (cleaned.length >= 3) {
        return cleaned;
      }
    }
    return null;
  }

  static bool _isSeparatorLine(String line) {
    return !RegExp(r'[a-zA-Z0-9]').hasMatch(line);
  }

  static bool _isSpecialKeywordLine(String line) {
    return _discountLineRegex.hasMatch(line) ||
        _deliveryFeeLineRegex.hasMatch(line) ||
        _serviceFeeLineRegex.hasMatch(line) ||
        _packagingFeeLineRegex.hasMatch(line) ||
        _taxLineRegex.hasMatch(line) ||
        _grandTotalLineRegex.hasMatch(line) ||
        _genericTotalLineRegex.hasMatch(line);
  }

  static bool _isMetadataLine(String line) {
    if (RegExp(
      r'(\b\d{1,4}[/-]\d{1,2}[/-]\d{1,4}\b|\b\d{1,2}:\d{2}\b|\b(wib|wita|wit)\b|\bjl\.?\s|\bjalan\s|\btelp|\bnpwp|\bkasir\b)',
      caseSensitive: false,
    ).hasMatch(line)) {
      return true;
    }
    // Nomor telepon atau kode order panjang tanpa huruf spasi wajar
    if (RegExp(r'\b(08|628)\d{8,}\b').hasMatch(line)) return true;
    if (RegExp(r'\b[A-Z]{2,5}\d{6,}\b').hasMatch(line)) return true;
    return false;
  }

  static _ResolvedAmount? _resolveLineOrNextAmount({
    required List<String> lines,
    required int index,
    required List<_SignedAmount> currentAmounts,
  }) {
    if (currentAmounts.isNotEmpty) {
      return _ResolvedAmount(
        amount: currentAmounts.last.amount,
        consumedIndex: index,
      );
    }
    if (index + 1 < lines.length) {
      final nextLine = lines[index + 1];
      if (!_isSpecialKeywordLine(nextLine)) {
        final nextAmount = _parseStandaloneAmountLine(nextLine);
        if (nextAmount != null && nextAmount > 0) {
          return _ResolvedAmount(
            amount: nextAmount,
            consumedIndex: index + 1,
          );
        }
      }
    }
    return null;
  }

  static ParsedReceiptItem? _tryParseSingleLineItem(String line) {
    // Cari nominal harga di ujung kanan baris
    final trailingPriceRegex = RegExp(
      r'(?:(?:Rp|IDR)\.?\s*)?(\d{1,3}(?:[.,]\d{3})+(?:[.,]\d{2})?|\d{3,9})(?:\s*(?:,-|\.-))?\s*$',
      caseSensitive: false,
    );
    final match = trailingPriceRegex.firstMatch(line);
    if (match == null) return null;

    final rawPriceToken = match.group(1) ?? '';
    final fullMatched = match.group(0) ?? '';
    final hasCurrencyPrefix =
        RegExp(r'(Rp|IDR)', caseSensitive: false).hasMatch(fullMatched);

    final price = _parseAmountToken(
      rawPriceToken,
      hasCurrencyPrefix: hasCurrencyPrefix,
      allowPlainNumber: hasCurrencyPrefix,
    );
    if (price == null || price < 500) return null;

    var leftPart = line.substring(0, match.start).trim();
    if (leftPart.isEmpty) return null;

    // Bersihkan tanda pemisah di ujung kiri
    leftPart = leftPart.replaceAll(RegExp(r'[\s:\-•]+$'), '').trim();
    if (leftPart.isEmpty) return null;

    // Cek pola "Nasi Goreng  2" (qty di akhir bagian nama sebelum harga)
    var qty = 1;
    var namePart = leftPart;

    final leadingQtyMatch =
        RegExp(r'^(\d{1,2})\s*[xX×]\s+(.+)$').firstMatch(leftPart);
    if (leadingQtyMatch != null) {
      qty = int.tryParse(leadingQtyMatch.group(1)!) ?? 1;
      namePart = leadingQtyMatch.group(2)!.trim();
    } else {
      final trailingQtyMatch =
          RegExp(r'^(.+?)\s+(?:[xX×]\s*(\d{1,2})|(\d{1,2})\s*[xX×]|(\d{1,2}))$')
              .firstMatch(leftPart);
      if (trailingQtyMatch != null) {
        final candidateName = trailingQtyMatch.group(1)!.trim();
        final rawQty = trailingQtyMatch.group(2) ??
            trailingQtyMatch.group(3) ??
            trailingQtyMatch.group(4);
        final parsedQty = int.tryParse(rawQty ?? '') ?? 1;
        // Pastikan nama cukup bermakna dan angka bukan bagian nama seperti "Level 2"
        if (parsedQty >= 1 &&
            parsedQty <= 50 &&
            !RegExp(r'\b(level|lvl|no|paket|size|ukuran)\s*$',
                    caseSensitive: false)
                .hasMatch(candidateName)) {
          qty = parsedQty;
          namePart = candidateName;
        }
      }
    }

    final cleanedName = _cleanItemName(namePart);
    if (cleanedName == null) return null;

    return ParsedReceiptItem(
      name: cleanedName,
      qty: max(1, qty),
      price: price,
    );
  }

  static ({int qty, String name})? _extractQtyAndName(String line) {
    final trimmed = line.trim();
    if (trimmed.isEmpty) return null;

    final leadingQtyMatch =
        RegExp(r'^(\d{1,2})\s*[xX×]\s+(.+)$').firstMatch(trimmed);
    if (leadingQtyMatch != null) {
      final qty = int.tryParse(leadingQtyMatch.group(1)!) ?? 1;
      final cleaned = _cleanItemName(leadingQtyMatch.group(2)!);
      if (cleaned != null) {
        return (qty: max(1, qty), name: cleaned);
      }
      return null;
    }

    final cleaned = _cleanItemName(trimmed);
    if (cleaned == null) return null;
    return (qty: 1, name: cleaned);
  }

  static String? _cleanItemName(String raw) {
    var cleaned = raw
        .replaceAll(RegExp(r'^[:\-•*#\s]+|[:\-•*#\s]+$'), '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();

    if (cleaned.length < 2) return null;
    if (!RegExp(r'[a-zA-Z]{2,}').hasMatch(cleaned)) return null;
    if (_skipLineRegex.hasMatch(cleaned)) return null;
    if (_isSpecialKeywordLine(cleaned)) return null;

    if (cleaned.length > 60) {
      cleaned = cleaned.substring(0, 60).trim();
    }
    return cleaned;
  }

  static int? _parseStandaloneAmountLine(String line) {
    final trimmed = line.trim();
    // Hanya terima jika baris ini benar-benar hanya nominal (opsional tanda minus & Rp)
    final match = RegExp(
      r'^\s*(?:-|\()?\s*(?:(?:Rp|IDR)\.?\s*)?(\d[\d.,]*)(?:\s*(?:,-|\.-))?\s*\)?\s*$',
      caseSensitive: false,
    ).firstMatch(trimmed);
    if (match == null) return null;
    final hasCurrency =
        RegExp(r'(Rp|IDR)', caseSensitive: false).hasMatch(trimmed);
    return _parseAmountToken(
      match.group(1)!,
      hasCurrencyPrefix: hasCurrency,
      allowPlainNumber: hasCurrency,
    );
  }

  static List<_SignedAmount> _extractSignedAmounts(String line) {
    var cleaned = line
        .replaceAll(RegExp(r'\b\d{1,4}[/-]\d{1,2}[/-]\d{1,4}\b'), ' ')
        .replaceAll(RegExp(r'\b\d{1,2}:\d{2}(:\d{2})?\b'), ' ')
        .replaceAll(
          RegExp(r'\b\d{1,2}\.\d{2}\s*(wib|wita|wit)\b', caseSensitive: false),
          ' ',
        );

    cleaned = cleaned.replaceAll(
      RegExp(r'\b\d+\s*[xX×]\b', caseSensitive: false),
      ' ',
    );

    final tokenRegex = RegExp(
      r'(-)?\s*(?:(Rp|IDR)\.?\s*)?(-)?\s*(\d[\d.,]*)(?:\s*(?:,-|\.-))?',
      caseSensitive: false,
    );

    final results = <_SignedAmount>[];
    for (final match in tokenRegex.allMatches(cleaned)) {
      final isNeg = match.group(1) != null || match.group(3) != null;
      final hasCurrencyPrefix = match.group(2) != null;
      final rawToken = match.group(4) ?? '';
      if (rawToken.isEmpty) continue;

      final parsed = _parseAmountToken(
        rawToken,
        hasCurrencyPrefix: hasCurrencyPrefix,
        allowPlainNumber: hasCurrencyPrefix || isNeg,
      );
      if (parsed != null && parsed > 0) {
        results.add(_SignedAmount(amount: parsed, isNegative: isNeg));
      }
    }
    return results;
  }

  static int? _parseAmountToken(
    String token, {
    required bool hasCurrencyPrefix,
    required bool allowPlainNumber,
  }) {
    var working = token.trim();
    working = working.replaceAll(RegExp(r'([.,]-|-)+$'), '');
    working = working.replaceAll(RegExp(r'[.,]+$'), '');
    if (working.isEmpty) return null;

    // Buang desimal sen 2 digit (.00 / ,00)
    final decimalMatch = RegExp(r'^(.+)[.,](\d{2})$').firstMatch(working);
    if (decimalMatch != null) {
      working = decimalMatch.group(1)!;
    }

    final hasThousandGrouping =
        RegExp(r'^\d{1,3}([.,]\d{3})+$').hasMatch(working);
    final digitsOnly = working.replaceAll(RegExp(r'[^0-9]'), '');
    if (digitsOnly.isEmpty || digitsOnly.length > 12) return null;

    if ((digitsOnly.startsWith('08') || digitsOnly.startsWith('628')) &&
        digitsOnly.length >= 10) {
      return null;
    }

    if (!hasThousandGrouping && !hasCurrencyPrefix && digitsOnly.length >= 8) {
      return null;
    }

    if (!hasThousandGrouping && !allowPlainNumber) {
      return null;
    }

    final value = int.tryParse(digitsOnly);
    if (value == null || value < 100 || value > _maxRupiahAmount) return null;
    return value;
  }
}

class _SignedAmount {
  final int amount;
  final bool isNegative;

  const _SignedAmount({
    required this.amount,
    required this.isNegative,
  });
}

class _ResolvedAmount {
  final int amount;
  final int consumedIndex;

  const _ResolvedAmount({
    required this.amount,
    required this.consumedIndex,
  });
}
