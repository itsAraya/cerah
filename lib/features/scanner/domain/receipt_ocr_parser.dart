/// Hasil ekstraksi murni (Pure Dart) dari teks OCR struk kasir atau bukti transfer.
///
/// Seluruh nominal wajib bertipe [int] Rupiah murni (tanpa [double]/[float]).
class ReceiptOcrResult {
  final int? amount;
  final String? merchantOrNote;
  final String? suggestedAccountId;
  final String? detectedAccountLabel;
  final String? detectedPaymentSource;
  final List<int> candidateAmounts;

  const ReceiptOcrResult({
    this.amount,
    this.merchantOrNote,
    this.suggestedAccountId,
    this.detectedAccountLabel,
    this.detectedPaymentSource,
    this.candidateAmounts = const [],
  });

  bool get hasAmount => amount != null && amount! > 0;

  bool get hasMerchant =>
      merchantOrNote != null && merchantOrNote!.trim().isNotEmpty;
}

/// Parser teks OCR struk belanja & bukti transfer 100% Pure Dart (bebas dependensi UI/ML Kit).
///
/// Menerapkan hierarki prioritas ketat (Anti-Subtotal / Anti-Largest-Number),
/// blacklist label non-merchant, dan deteksi sumber pembayaran.
class ReceiptOcrParser {
  const ReceiptOcrParser._();

  static const int _maxRupiahAmount = 999999999999; // Maksimal 12 digit

  /// Baris pengecualian keras yang TIDAK PERNAH boleh dianggap sebagai nominal total akhir.
  static final RegExp _hardExclusionAmountLineRegex = RegExp(
    r'(\b(kembalian|kembali|change|uang\s+kembali|ppn|dpp|pajak|tax|npwp|no\.?\s*ref|ref\s*id|reference\s+details?|order\s+sn|id\s+transaksi|no\.?\s*rek|rekening|bank\s+tujuan|no\.?\s*struk|telp|telepon|sms\/wa|whatsapp|kasir|cashier|sale\s+time|completed\s+time|kode\s+pos|total\s+poin|total\s+point|poin|points|point\s+reward|saldo|balance|anda\s+hemat|total\s+hemat|total\s+item|total\s+items|total\s+qty|total\s+disc\.?|total\s+diskon|admin\s+fee|biaya\s+admin|voucher|potongan|gratis|free)\b|(?:\bdisc\.?(?:\s*%)?|\bdiskon|\bdiscount)\b)',
    caseSensitive: false,
  );

  /// Prioritas 1 (Tertinggi): Final Grand Total / Total Bayar Akhir.
  static final RegExp _priority1GrandTotalRegex = RegExp(
    r'\b(grand\s+total|total\s+belanja|total\s+amount\s+to\s+pay|total\s+bayar|total\s+pembayaran|total\s+tagihan|total\s+transaksi|jumlah\s+bayar|amount\s+paid|net\s+total)\b',
    caseSensitive: false,
  );

  /// Prioritas 2A: Metode pembayaran non-tunai / e-wallet / kartu / transfer aktual.
  static final RegExp _priority2ExactPaymentRegex = RegExp(
    r'\b(kartu\s+debit|debit|kartu\s+kredit|qris|shopeepay|gopay|go-pay|dana|ovo|transfer\s+amount|nominal\s+transfer)\b',
    caseSensitive: false,
  );

  /// Prioritas 2B: Pembayaran tunai (kalah dari `TOTAL` jika struk punya baris `TOTAL` atau `KEMBALI`).
  static final RegExp _cashTenderRegex = RegExp(
    r'\b(tunai|cash|bayar\s+tunai|uang\s+tunai|dibayar)\b',
    caseSensitive: false,
  );

  /// Prioritas 3: Kata kunci `total` umum / `nominal` / `sebesar` (bukan subtotal/item/disc).
  static final RegExp _priority3GeneralTotalRegex = RegExp(
    r'\b(total|nominal|sebesar|amount)\b',
    caseSensitive: false,
  );

  /// Kata kunci baris subtotal (bukan total akhir; hanya disimpan sebagai alternatif kandidat).
  static final RegExp _subtotalLineRegex = RegExp(
    r'\b(subtotal|sub\s+total|harga\s+jual)\b',
    caseSensitive: false,
  );

  /// Kata kunci pengecualian khusus pada baris yang juga menyebut `total`.
  static final RegExp _excludedTotalKeywordRegex = RegExp(
    r'\b(subtotal|sub\s+total|total\s+item|total\s+items|total\s+qty|total\s+disc\.?|total\s+diskon|total\s+hemat|total\s+poin)\b',
    caseSensitive: false,
  );

  /// Blacklist keras label non-merchant (exact / label-only).
  static final RegExp _blacklistedMerchantExactRegex = RegExp(
    r'^(transfer\s+from|transfer\s+to|source\s+of\s+fund|sumber\s+dana|subtotal|sub\s+total|grand\s+total|total\s+belanja|total\s+amount\s+to\s+pay|total\s+bayar|total\s+pembayaran|total\s+transaksi|total\s+item|total\s+qty|total\s+disc\.?|total\s+diskon|total\s+hemat|disc\.?|disc%|disc%\s+member|diskon|discount|admin\s+fee|biaya\s+admin|reference\s+details?|order\s+sn|successful|transaksi\s+berhasil|pembayaran\s+berhasil|transfer\s+berhasil|berhasil|completed\s+time|kembalian|kembali|kartu\s+debit|kartu\s+kredit|ppn|dpp|ref|served\s+by|qris|shopeepay|shopeepay\s+balance|download|app\s+store|google\s+play|rincian\s+pembayaran|rincian\s+transaksi|detail\s+transaksi|bukti\s+transaksi|struk|terima\s+kasih)$',
    caseSensitive: false,
  );

  /// Mengekstrak [ReceiptOcrResult] dari teks mentah / rekonstruksi baris visual di RAM.
  static ReceiptOcrResult parse(String rawText) {
    final normalized = rawText.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
    final lines = normalized
        .split('\n')
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .toList();

    if (lines.isEmpty) {
      return const ReceiptOcrResult();
    }

    final amountExtraction = _extractTotalAndCandidates(lines);
    final merchant = _extractMerchantOrDestination(lines);
    final paymentHint = _detectPaymentHint(normalized);

    return ReceiptOcrResult(
      amount: amountExtraction.primaryAmount,
      merchantOrNote: merchant,
      suggestedAccountId: paymentHint?.accountId,
      detectedAccountLabel: paymentHint?.accountLabel,
      detectedPaymentSource: paymentHint?.paymentSourceLabel,
      candidateAmounts: amountExtraction.candidateAmounts,
    );
  }

  /// Ekstraksi nominal total transaksi + daftar kandidat alternatif (100% `int` murni).
  static _AmountExtraction _extractTotalAndCandidates(List<String> lines) {
    final priorityCandidates = <_AmountCandidate>[];
    final auxiliaryCandidates = <int>[];

    final hasAnyTotalLine = lines.any(
      (l) =>
          !_hardExclusionAmountLineRegex.hasMatch(l) &&
          !_excludedTotalKeywordRegex.hasMatch(l) &&
          (_priority1GrandTotalRegex.hasMatch(l) ||
              _priority3GeneralTotalRegex.hasMatch(l)),
    );

    final hasPositiveChange = lines.any((l) {
      if (!RegExp(r'\b(kembalian|kembali|change|uang\s+kembali)\b',
              caseSensitive: false)
          .hasMatch(l)) {
        return false;
      }
      final vals = _extractRupiahAmountsFromLine(l, hasKeywordContext: true);
      return vals.any((v) => v > 0);
    });

    for (var i = 0; i < lines.length; i++) {
      final line = lines[i];

      // Tangkap angka dari baris subtotal sebagai kandidat alternatif saja (bukan pemenang Prioritas 1-3)
      if (_subtotalLineRegex.hasMatch(line) &&
          !_priority1GrandTotalRegex.hasMatch(line)) {
        final subAmounts = _extractRupiahAmountsFromLine(
          line,
          hasKeywordContext: true,
        );
        auxiliaryCandidates.addAll(subAmounts);
        continue;
      }

      // Lewati baris pengecualian keras (diskon, admin fee, free, kembalian, ppn/dpp, total item, dll.)
      if (_hardExclusionAmountLineRegex.hasMatch(line) ||
          _excludedTotalKeywordRegex.hasMatch(line)) {
        continue;
      }

      final priority = _classifyLinePriority(
        line,
        hasAnyTotalLine: hasAnyTotalLine,
        hasPositiveChange: hasPositiveChange,
      );

      final lineAmounts = _extractRupiahAmountsFromLine(
        line,
        hasKeywordContext: priority >= 70,
        requireCurrencyPrefixForFallback: priority == 40,
      );

      if (lineAmounts.isNotEmpty) {
        final chosenAmount = lineAmounts.last;
        if (chosenAmount > 0) {
          priorityCandidates.add(
            _AmountCandidate(
              amount: chosenAmount,
              priorityScore: priority,
              lineIndex: i,
            ),
          );
          auxiliaryCandidates.addAll(lineAmounts);
        }
      } else if (priority >= 70 && i + 1 < lines.length) {
        // Kasus 2-baris: baris N = "Total Transaksi" / "Total Pembayaran", baris N+1 = "Rp125,000.00"
        final nextLine = lines[i + 1];
        if (!_hardExclusionAmountLineRegex.hasMatch(nextLine) &&
            !_excludedTotalKeywordRegex.hasMatch(nextLine) &&
            !_subtotalLineRegex.hasMatch(nextLine) &&
            _classifyLinePriority(
                  nextLine,
                  hasAnyTotalLine: hasAnyTotalLine,
                  hasPositiveChange: hasPositiveChange,
                ) <
                70) {
          final nextAmounts = _extractRupiahAmountsFromLine(
            nextLine,
            hasKeywordContext: true,
          );
          if (nextAmounts.isNotEmpty && nextAmounts.last > 0) {
            priorityCandidates.add(
              _AmountCandidate(
                amount: nextAmounts.last,
                priorityScore: priority,
                lineIndex: i + 1,
              ),
            );
            auxiliaryCandidates.addAll(nextAmounts);
          }
        }
      } else if (priority == 40) {
        // Kumpulkan harga item tanpa prefix Rp sebagai kandidat alternatif bila user ingin memilih manual
        final itemAmounts = _extractRupiahAmountsFromLine(
          line,
          hasKeywordContext: false,
          requireCurrencyPrefixForFallback: false,
        );
        auxiliaryCandidates.addAll(itemAmounts);
      }
    }

    int? primaryAmount;
    if (priorityCandidates.isNotEmpty) {
      // Berhenti di level prioritas tertinggi; jika ada beberapa di level sama,
      // pilih yang posisinya paling bawah pada struk (lineIndex terbesar).
      priorityCandidates.sort((a, b) {
        if (b.priorityScore != a.priorityScore) {
          return b.priorityScore.compareTo(a.priorityScore);
        }
        return b.lineIndex.compareTo(a.lineIndex);
      });
      primaryAmount = priorityCandidates.first.amount;
    }

    // Susun daftar kandidat nominal unik (utama di urutan pertama, diikuti alternatif lain)
    final uniqueCandidates = <int>[];
    void addUnique(int value) {
      if (value >= 100 &&
          value <= _maxRupiahAmount &&
          !uniqueCandidates.contains(value)) {
        uniqueCandidates.add(value);
      }
    }

    if (primaryAmount != null) {
      addUnique(primaryAmount);
    }
    for (final c in priorityCandidates) {
      addUnique(c.amount);
    }
    for (final aux in auxiliaryCandidates) {
      addUnique(aux);
    }

    return _AmountExtraction(
      primaryAmount: primaryAmount,
      candidateAmounts: uniqueCandidates.take(6).toList(growable: false),
    );
  }

  /// Menentukan skor prioritas baris sesuai hierarki 4-level ketat:
  /// - `100` (Prioritas 1): `grand total`, `total belanja`, `total amount to pay`, `total bayar`, dll.
  /// - `85`  (Prioritas 2): metode pembayaran aktual (`kartu debit`, `qris`, `shopeepay`, `gopay`, dll.;
  ///         `tunai`/`cash` hanya mendapat 85 bila tidak ada baris `TOTAL` dan tidak ada `KEMBALI > 0`).
  /// - `70`  (Prioritas 3): `total` umum / `nominal` / `sebesar` / `amount`.
  /// - `55`  (Cash Tender): `tunai`/`cash` ketika struk memiliki `TOTAL` / `KEMBALI > 0`.
  /// - `40`  (Prioritas 4): fallback baris nominal bertanda `Rp`/`IDR`.
  static int _classifyLinePriority(
    String line, {
    required bool hasAnyTotalLine,
    required bool hasPositiveChange,
  }) {
    if (_priority1GrandTotalRegex.hasMatch(line)) {
      return 100;
    }
    if (_priority2ExactPaymentRegex.hasMatch(line)) {
      return 85;
    }
    if (_cashTenderRegex.hasMatch(line) &&
        !_priority3GeneralTotalRegex.hasMatch(line)) {
      return (!hasAnyTotalLine && !hasPositiveChange) ? 85 : 55;
    }
    if (_priority3GeneralTotalRegex.hasMatch(line)) {
      return 70;
    }
    return 40;
  }

  /// Mengekstrak daftar nominal Rupiah [int] positif yang valid dari satu baris teks.
  /// Nominal negatif (seperti `-1.550`, `-800`, `-Rp 1.550`) selalu diabaikan.
  static List<int> _extractRupiahAmountsFromLine(
    String line, {
    required bool hasKeywordContext,
    bool requireCurrencyPrefixForFallback = false,
  }) {
    // Abaikan tanggal (19/11/2026) dan jam (15:42:10)
    var cleaned = line
        .replaceAll(RegExp(r'\b\d{1,4}[/-]\d{1,2}[/-]\d{1,4}\b'), ' ')
        .replaceAll(RegExp(r'\b\d{1,2}:\d{2}(:\d{2})?\b'), ' ')
        .replaceAll(
          RegExp(r'\b\d{1,2}\.\d{2}\s*(wib|wita|wit)\b', caseSensitive: false),
          ' ',
        );

    // Abaikan token kuantitas item seperti "2X", "1x", "3 pcs", "1KG"
    cleaned = cleaned.replaceAll(
      RegExp(
        r'\b\d+\s*[xX]\b|\b\d+\s*(pcs|item|buah|bks|kg|gr|g|ml|l)\b',
        caseSensitive: false,
      ),
      ' ',
    );

    // Tangkap opsional tanda minus sebelum prefix Rp/IDR atau angka agar angka negatif diskon diabaikan
    final tokenRegex = RegExp(
      r'(-)?\s*(?:(Rp|IDR)\.?\s*)?(\d[\d.,]*)(?:\s*(?:,-|\.-|,-\s*|\.-))?',
      caseSensitive: false,
    );

    final results = <int>[];
    for (final match in tokenRegex.allMatches(cleaned)) {
      final isNegative = match.group(1) != null;
      if (isNegative) continue;

      final hasCurrencyPrefix = match.group(2) != null;
      if (requireCurrencyPrefixForFallback && !hasCurrencyPrefix) {
        continue;
      }

      final rawNumberToken = match.group(3) ?? '';
      if (rawNumberToken.isEmpty) continue;

      final parsed = _parseIndonesianAmountToken(
        rawNumberToken,
        hasCurrencyPrefix: hasCurrencyPrefix,
        hasKeywordContext: hasKeywordContext,
      );
      if (parsed != null && parsed > 0 && parsed <= _maxRupiahAmount) {
        results.add(parsed);
      }
    }

    return results;
  }

  /// Mengonversi token angka struk/transfer Indonesia menjadi [int] murni tanpa [double].
  static int? _parseIndonesianAmountToken(
    String token, {
    required bool hasCurrencyPrefix,
    required bool hasKeywordContext,
  }) {
    var working = token.trim();

    // 1. Bersihkan akhiran khas Indonesia `,-` atau `.-` atau `-`
    working = working.replaceAll(RegExp(r'([.,]-|-)+$'), '');
    working = working.replaceAll(RegExp(r'[.,]+$'), '');

    if (working.isEmpty) return null;

    // 2. Tangani desimal sen 2 digit di akhir (`.00` atau `,00`)
    final decimalCentsMatch = RegExp(r'^(.+)[.,](\d{2})$').firstMatch(working);
    if (decimalCentsMatch != null) {
      working = decimalCentsMatch.group(1)!;
    }

    // 3. Cek format pemisah ribuan yang sah (`11,400`, `29.450`, `1.250.000`)
    final hasThousandGrouping =
        RegExp(r'^\d{1,3}([.,]\d{3})+$').hasMatch(working);

    final digitsOnly = working.replaceAll(RegExp(r'[^0-9]'), '');
    if (digitsOnly.isEmpty) return null;

    // 4. Tolak angka > 12 digit (nomor referensi / rekening / virtual account)
    if (digitsOnly.length > 12) return null;

    // 5. Tolak nomor telepon Indonesia (08... atau 628...)
    if ((digitsOnly.startsWith('08') || digitsOnly.startsWith('628')) &&
        digitsOnly.length >= 10) {
      return null;
    }

    // 6. Tolak angka polos panjang (>= 8 digit) tanpa pemisah ribuan & tanpa prefix Rp
    if (!hasThousandGrouping &&
        !hasCurrencyPrefix &&
        digitsOnly.length >= 8) {
      return null;
    }

    // 7. Abaikan angka qty/nomor kecil tanpa prefix Rp dan tanpa pemisah ribuan
    if (!hasCurrencyPrefix && !hasThousandGrouping && !hasKeywordContext) {
      return null;
    }

    final value = int.tryParse(digitsOnly);
    if (value == null || value <= 0 || value > _maxRupiahAmount) {
      return null;
    }

    // 8. Minimal Rp 100 agar qty "1", "2", "4" tidak tertangkap
    if (value < 100) {
      return null;
    }

    return value;
  }

  /// Mengekstrak nama merchant atau penerima transfer dengan blacklist keras label non-merchant.
  static String? _extractMerchantOrDestination(List<String> lines) {
    // 1. Bukti Transfer: cari label penerima eksplisit (`Transfer To`, `Penerima`, `Tujuan`, `Dikirim ke`, `Kepada`, `Recipient`, `Merchant`)
    final explicitRecipientRegex = RegExp(
      r'^(transfer\s+to|penerima|nama\s+penerima|tujuan|dikirim\s+ke|transfer\s+ke|bayar\s+ke|kepada|recipient|merchant|nama\s+merchant)\b\s*(?::|-)?\s*(.*)$',
      caseSensitive: false,
    );

    for (var i = 0; i < lines.length; i++) {
      final line = lines[i];
      if (RegExp(r'^(bank\s+tujuan|transfer\s+from)\b', caseSensitive: false)
          .hasMatch(line)) {
        continue;
      }

      final match = explicitRecipientRegex.firstMatch(line);
      if (match != null) {
        final sameLineValue = _cleanMerchantText(match.group(2) ?? '');
        if (sameLineValue != null) {
          return sameLineValue;
        }
        // Periksa 1 baris di bawahnya
        if (i + 1 < lines.length) {
          final nextLineValue = _cleanMerchantText(lines[i + 1]);
          if (nextLineValue != null) {
            return nextLineValue;
          }
        }
      }
    }

    // 2. Struk Belanja Fisik: prioritaskan 1–3 baris header teratas (hingga 5 baris jika ada metadata PT/alamat di atas)
    final maxHeaderLines = lines.length < 5 ? lines.length : 5;
    for (var i = 0; i < maxHeaderLines; i++) {
      final line = lines[i];
      if (_isBoilerplateOrMetadataHeaderLine(line)) continue;

      final cleaned = _cleanMerchantText(line);
      if (cleaned != null) {
        return cleaned;
      }
    }

    return null;
  }

  static bool _isBoilerplateOrMetadataHeaderLine(String line) {
    final trimmed = line.trim();
    if (trimmed.isEmpty) return true;
    final lower = trimmed.toLowerCase();

    // Lewati garis pemisah atau baris tanpa cukup huruf
    if (!RegExp(r'[a-zA-Z]{3,}').hasMatch(trimmed)) return true;

    // Lewati baris label pengirim / sumber dana / metadata perusahaan & alamat
    final metadataPrefixRegex = RegExp(
      r'^(pt\.?\s|cv\.?\s|jl\.?\s|jalan\s|npwp\b|telp\b|telepon\b|sms\/wa\b|wa\b|bon\b|kasir\b|cashier\b|sale\s+time\b|completed\s+time\b|customer\b|tgl\b|tanggal\b|waktu\b|transfer\s+from\b|source\s+of\s+fund\b|sumber\s+dana\b|bank\s+jago\b|jago\b|gopay\b|go-pay\b|shopeepay\b|shopee\s*paylater\b|spaylater\b|served\s+by\b|order\s+sn\b|reference\s+details?\b|no\.?\s*ref\b|id\s+transaksi\b|struk\b|bukti\s+transaksi\b|transaksi\s+berhasil\b|pembayaran\s+berhasil\b|transfer\s+berhasil\b|berhasil\b|successful\b|rincian\s+pembayaran\b|rincian\s+transaksi\b|detail\s+transaksi\b|terima\s+kasih\b|download\b|app\s+store\b|google\s+play\b)',
      caseSensitive: false,
    );
    if (metadataPrefixRegex.hasMatch(lower)) return true;

    // Lewati baris yang memuat tanggal, jam, atau metadata kasir/telepon/alamat
    if (RegExp(
      r'(\b\d{1,4}[/-]\d{1,2}[/-]\d{1,4}\b|\b\d{1,2}:\d{2}\b|\b(kasir|cashier|telp|telepon|sms\/wa|npwp|no\.?\s*struk|no\.?\s*ref|id\s+transaksi|order\s+sn)\b)',
      caseSensitive: false,
    ).hasMatch(lower)) {
      return true;
    }

    // Lewati baris total / diskon / subtotal / pembayaran / harga ber-Rp
    if (_priority1GrandTotalRegex.hasMatch(lower) ||
        _priority3GeneralTotalRegex.hasMatch(lower) ||
        _subtotalLineRegex.hasMatch(lower) ||
        _excludedTotalKeywordRegex.hasMatch(lower) ||
        RegExp(
          r'\b(disc\.?|disc%|diskon|discount|admin\s+fee|biaya\s+admin|kembalian|ppn|dpp|kartu\s+debit|tunai|cash|rp|idr)\b',
          caseSensitive: false,
        ).hasMatch(lower)) {
      return true;
    }

    return false;
  }

  static String? _cleanMerchantText(String raw) {
    var cleaned = raw
        // Hapus nomor rekening panjang (>= 8 digit) atau tanda bintang masking `*******`
        .replaceAll(RegExp(r'\b\d{8,}\b'), '')
        .replaceAll(RegExp(r'\*{3,}'), '')
        .replaceAll(RegExp(r'^[:\-•*#\s]+|[:\-•*#\s]+$'), '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();

    if (cleaned.length < 2) return null;
    if (!RegExp(r'[a-zA-Z]{2,}').hasMatch(cleaned)) return null;

    // Blacklist keras label non-merchant
    if (_blacklistedMerchantExactRegex.hasMatch(cleaned)) {
      return null;
    }

    // Tolak teks yang hanya berupa label diskon / potongan / nominal
    if (RegExp(
      r'^(disc\.?|disc%|diskon|discount|subtotal|grand\s+total|total\s+belanja|total\s+item|total\s+disc\.?|admin\s+fee|kembalian|ppn|dpp|kartu\s+debit)\b',
      caseSensitive: false,
    ).hasMatch(cleaned)) {
      return null;
    }

    // Jika teks seluruhnya HURUF KAPITAL (seperti INDOMARET POINT SUDIRMAN), ubah ke Title Case rapi
    if (cleaned == cleaned.toUpperCase() && cleaned != cleaned.toLowerCase()) {
      cleaned = cleaned
          .split(' ')
          .map((word) {
            if (word.isEmpty) return word;
            return word[0].toUpperCase() + word.substring(1).toLowerCase();
          })
          .join(' ');
    }

    if (cleaned.length > 50) {
      cleaned = cleaned.substring(0, 50).trim();
    }

    return cleaned;
  }

  /// Mendeteksi sumber pembayaran & memetakan ke ID akun di `DatabaseSeeder` jika cocok.
  static _PaymentHint? _detectPaymentHint(String fullText) {
    final lower = fullText.toLowerCase();

    if (RegExp(r'\b(shopee\s*paylater|spaylater)\b').hasMatch(lower)) {
      return const _PaymentHint(
        accountId: 'account_shopee_paylater',
        accountLabel: 'Shopee PayLater',
        paymentSourceLabel: 'SPayLater',
      );
    }

    if (RegExp(r'\bshopeepay\b').hasMatch(lower)) {
      return const _PaymentHint(
        accountId: null,
        accountLabel: 'ShopeePay',
        paymentSourceLabel: 'ShopeePay',
      );
    }

    if (RegExp(r'\b(bank\s+jago|kantong\s+.*jago|jago)\b').hasMatch(lower)) {
      return const _PaymentHint(
        accountId: 'account_bank_jago',
        accountLabel: 'Bank Jago',
        paymentSourceLabel: 'Bank Jago',
      );
    }

    if (RegExp(r'\b(gopay|go-pay)\b').hasMatch(lower)) {
      return const _PaymentHint(
        accountId: 'account_gopay',
        accountLabel: 'GoPay',
        paymentSourceLabel: 'GoPay',
      );
    }

    if (RegExp(r'\bdana\b').hasMatch(lower) &&
        !RegExp(r'\bsumber\s+dana\b').hasMatch(lower)) {
      return const _PaymentHint(
        accountId: null,
        accountLabel: 'DANA',
        paymentSourceLabel: 'DANA',
      );
    }

    if (RegExp(r'\bkartu\s+debit\b').hasMatch(lower)) {
      return const _PaymentHint(
        accountId: null,
        accountLabel: 'Kartu Debit',
        paymentSourceLabel: 'Kartu Debit',
      );
    }

    if (RegExp(r'\b(tunai|cash)\b').hasMatch(lower)) {
      return const _PaymentHint(
        accountId: 'account_tunai',
        accountLabel: 'Tunai',
        paymentSourceLabel: 'Tunai',
      );
    }

    // Bank sumber dana (hindari salah tangkap "Bank Tujuan: BCA" / rekening penerima)
    final sourceContextLines = fullText
        .split('\n')
        .where((l) => !RegExp(r'\b(bank\s+tujuan|transfer\s+to|penerima)\b',
                caseSensitive: false)
            .hasMatch(l))
        .join('\n')
        .toLowerCase();

    if (RegExp(r'\b(bri|brimo)\b').hasMatch(sourceContextLines)) {
      return const _PaymentHint(
        accountId: null,
        accountLabel: 'BRI',
        paymentSourceLabel: 'BRI',
      );
    }
    if (RegExp(r'\bbca\b').hasMatch(sourceContextLines)) {
      return const _PaymentHint(
        accountId: null,
        accountLabel: 'BCA',
        paymentSourceLabel: 'BCA',
      );
    }
    if (RegExp(r'\bmandiri\b').hasMatch(sourceContextLines)) {
      return const _PaymentHint(
        accountId: null,
        accountLabel: 'Mandiri',
        paymentSourceLabel: 'Mandiri',
      );
    }
    if (RegExp(r'\bbni\b').hasMatch(sourceContextLines)) {
      return const _PaymentHint(
        accountId: null,
        accountLabel: 'BNI',
        paymentSourceLabel: 'BNI',
      );
    }

    return null;
  }
}

class _AmountExtraction {
  final int? primaryAmount;
  final List<int> candidateAmounts;

  const _AmountExtraction({
    required this.primaryAmount,
    required this.candidateAmounts,
  });
}

class _AmountCandidate {
  final int amount;
  final int priorityScore;
  final int lineIndex;

  const _AmountCandidate({
    required this.amount,
    required this.priorityScore,
    required this.lineIndex,
  });
}

class _PaymentHint {
  final String? accountId;
  final String accountLabel;
  final String paymentSourceLabel;

  const _PaymentHint({
    required this.accountId,
    required this.accountLabel,
    required this.paymentSourceLabel,
  });
}
