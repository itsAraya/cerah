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
    r'(\b(kembalian|kembali|change|uang\s+kembali|ppn|dpp|pajak|tax|npwp|no\.?\s*ref|ref\s*id|reference\s+details?|order\s+sn|id\s+transaksi|no\.?\s*rek|rekening|bank\s+tujuan|no\.?\s*struk|telp|telepon|sms\/wa|whatsapp|kasir|cashier|sale\s+time|completed\s+time|transaction\s+time|kode\s+pos|total\s+poin|total\s+point|poin|points|point\s+reward|dapat\s+koin|saldo|balance|anda\s+hemat|total\s+hemat|total\s+item|total\s+items|total\s+qty|total\s+disc\.?|total\s+diskon|admin\s+fee|biaya\s+admin|voucher|potongan|gratis|free)\b|(?:\bdisc\.?(?:\s*%)?|\bdiskon|\bdiscount)\b)',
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

  /// Blacklist keras label non-merchant (exact / label-only) termasuk nama bank/e-wallet yang berdiri sendiri.
  static final RegExp _blacklistedMerchantExactRegex = RegExp(
    r'^(transfer\s+from|transfer\s+to|transfer\s+details|transaction\s+status|transaction\s+time|sent\s+to\s+bank|received\s+by\s+recipient|aplikasi\s+shopeepay|kirim\s+uang|source\s+of\s+fund|sumber\s+dana|subtotal|sub\s+total|grand\s+total|total\s+belanja|total\s+amount\s+to\s+pay|total\s+bayar|total\s+pembayaran|total\s+transaksi|total\s+item|total\s+qty|total\s+disc\.?|total\s+diskon|total\s+hemat|disc\.?|disc%|disc%\s+member|diskon|discount|admin\s+fee|biaya\s+admin|reference\s+details?|order\s+sn|successful|transaksi\s+berhasil|pembayaran\s+berhasil|transfer\s+berhasil|berhasil|completed\s+time|kembalian|kembali|kartu\s+debit|kartu\s+kredit|ppn|dpp|ref|served\s+by|qris|bca|bri|bni|mandiri|bsi|btn|cimb|cimb\s+niaga|permata|danamon|seabank|jago|bank\s+jago|bank\s+bca|bank\s+bri|bank\s+bni|bank\s+mandiri|bank\s+bsi|bank\s+btn|bank\s+cimb|bank\s+permata|bank\s+danamon|bank\s+seabank|gopay|go-pay|dana|ovo|shopeepay|shopeepay\s+balance|linkaja|flip|download|app\s+store|google\s+play|rincian\s+pembayaran|rincian\s+transaksi|detail\s+transaksi|bukti\s+transaksi|struk|terima\s+kasih)$',
    caseSensitive: false,
  );

  /// Pola baris yang hanya berisi kode bank + nomor rekening (misal: `BCA: 2670416910`, `Bank Mandiri: 1140032530217`, `Bank Jago: 101428955249`).
  static final RegExp _bankAccountLineRegex = RegExp(
    r'^(?:bank\s+)?(?:bca|bri|brimo|bni|mandiri|bsi|byond(?:\s+by\s+bsi)?|btn|cimb(?:\s+niaga)?|permata|danamon|seabank|jago|gopay|go-pay|dana|ovo|shopeepay|linkaja|grab(?:pay)?|flip)\b\s*[:\-]?\s*[\d*\s\-]{4,}$',
    caseSensitive: false,
  );

  /// Pola umum baris rekening tujuan `<Nama Bank>: <6+ digit>` untuk menyaring baris tujuan transfer pada deteksi sumber dana.
  static final RegExp _genericAccountNumberLineRegex = RegExp(
    r'^(?:bank\s+)?[a-z][a-z\s\-]{1,24}:\s*[\d*\s\-]{6,}$',
    caseSensitive: false,
  );

  /// Baris banner promo / nama brand e-wallet yang TIDAK PERNAH boleh menjadi merchant,
  /// termasuk variasi yang diawali 1 huruf/simbol ikon OCR (`S ShopeePay`, `O ShopeePay`, `© ShopeePay`).
  static final RegExp _promoOrWalletBannerMerchantRegex = RegExp(
    r'(\b(shopeepay|kirim\s+uang|dapat\s+koin|aplikasi|sesama\s+shopeepay|reward\s+claimed|get\s+reward)\b|ke\s+bank\s*,\s*e-?wallet)',
    caseSensitive: false,
  );

  /// Pola prefix logo/nama bank di depan nama penerima pada baris `Transfer To` (misal: `[logo BCA] YOGGY EFANI`, `• BCA YOGGY EFANI`, `BCA YOGGY EFANI`).
  static final RegExp _leadingBankLogoPrefixRegex = RegExp(
    r'^(?:(?:\[\s*(?:logo\s+)?[a-z0-9\s]+\s*\]|\(\s*(?:logo\s+)?[a-z0-9\s]+\s*\)|[:\-•*#|]+)\s*)*(?:(?:logo\s+)?(?:bank\s+)?(?:bca|bri|brimo|bni|mandiri|bsi|byond|btn|cimb(?:\s+niaga)?|permata|danamon|seabank|jago|gopay|go-pay|dana|ovo|shopeepay|linkaja|grab|flip)\b[\s:•\-|]+)?',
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
        String? firstRecipientPart =
            _cleanRecipientCandidate(match.group(2) ?? '');
        int nameLineIdx = i;

        // Jika di baris yang sama kosong atau hanya berisi nama bank (`Transfer To BCA`),
        // cari baris pertama nama penerima yang valid hingga 3 baris ke bawah.
        if (firstRecipientPart == null) {
          for (var offset = 1;
              offset <= 3 && (i + offset) < lines.length;
              offset++) {
            final candidateLine = lines[i + offset];
            // Berhenti jika sudah menabrak label struktural lain
            if (_isStructuralReceiptFieldLine(candidateLine)) {
              break;
            }
            final cleanedNext = _cleanRecipientCandidate(candidateLine);
            if (cleanedNext != null) {
              firstRecipientPart = cleanedNext;
              nameLineIdx = i + offset;
              break;
            }
          }
        }

        if (firstRecipientPart != null) {
          // Cek tepat 1 baris di bawah baris tempat nama pertama ditemukan (nameLineIdx + 1)
          // untuk penggabungan nama penerima multi-baris (2 baris, misal YOGGY EFANI + YANCANDRA).
          final nextIdx = nameLineIdx + 1;
          if (nextIdx < lines.length &&
              _isValidRecipientContinuationLine(lines[nextIdx])) {
            final secondPart = _cleanRecipientCandidate(lines[nextIdx]);
            if (secondPart != null) {
              final combined = _cleanMerchantText(
                '$firstRecipientPart $secondPart',
              );
              if (combined != null) {
                return combined;
              }
            }
          }
          return firstRecipientPart;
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

  /// Membersihkan kandidat penerima di kanan/bawah label `Transfer To` / `Penerima`:
  /// - Menghapus prefix logo/nama bank (`[logo BCA]`, `[BCA]`, `• BCA`, `BCA `) di depan nama orang.
  /// - Menghapus awalan 1 karakter/simbol ikon OCR logo bank tanpa titik (misal `J ARYA ANDREAN PRATAMA`,
  ///   `3 ARYA ANDREAN PRATAMA`, `• J ARYA ANDREAN PRATAMA`) sambil menjaga inisial bertitik (`M. Rizki Pratama`).
  /// - Menolak baris yang hanya berisi kode bank atau format nomor rekening (`BCA: 2670416910`, `Bank Jago: 101428955249`).
  static String? _cleanRecipientCandidate(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;
    if (_bankAccountLineRegex.hasMatch(trimmed) ||
        _genericAccountNumberLineRegex.hasMatch(trimmed)) {
      return null;
    }

    var stripped = trimmed;
    // 1. Hapus tag kurung siku/bulat logo bank di awal seperti `[logo BCA]` atau `[BCA]`
    stripped = stripped
        .replaceFirst(
          RegExp(
            r'^(?:[:\-•·●○◦▪▫■□◆◇★☆©®™@#*|]+\s*)*(?:\[\s*(?:logo\s+)?[a-z0-9\s]+\s*\]|\(\s*(?:logo\s+)?[a-z0-9\s]+\s*\))\s*',
            caseSensitive: false,
          ),
          '',
        )
        .trim();

    if (_bankAccountLineRegex.hasMatch(stripped) ||
        _genericAccountNumberLineRegex.hasMatch(stripped)) {
      return null;
    }

    // 2. Hapus simbol/bullet dekoratif OCR di awal (`• `, `© `, `- `, dll.)
    stripped = stripped
        .replaceFirst(RegExp(r'^[•·●○◦▪▫■□◆◇★☆©®™@#*\-|:\s]+'), '')
        .trim();

    if (_bankAccountLineRegex.hasMatch(stripped) ||
        _genericAccountNumberLineRegex.hasMatch(stripped)) {
      return null;
    }

    // 3. Jika diawali kode bank pendek diikuti nama penerima alfabetis (misal `BCA YOGGY EFANI` atau `Bank Jago ARYA`),
    // hapus prefix bank tersebut agar tersisa nama penerima.
    final bankPrefixMatch = _leadingBankLogoPrefixRegex.firstMatch(stripped);
    if (bankPrefixMatch != null &&
        bankPrefixMatch.end > 0 &&
        bankPrefixMatch.end < stripped.length) {
      final remainder = stripped.substring(bankPrefixMatch.end).trim();
      if (RegExp(r'^[A-Za-z]{2,}').hasMatch(remainder) &&
          !RegExp(r'^\d').hasMatch(remainder)) {
        stripped = remainder;
      }
    }

    // 4. Hapus awalan 1 karakter tunggal hasil bacaan ikon logo bank (tanpa diakhiri titik `.`)
    // yang diikuti nama alfabetis valid (`J ARYA ANDREAN PRATAMA`, `3 ARYA ANDREAN PRATAMA`),
    // tanpa merusak inisial bertitik seperti `M. Rizki Pratama`.
    final singleIconPrefixMatch =
        RegExp(r'^([^\s.])\s+([A-Za-z]{2,}.*)$').firstMatch(stripped);
    if (singleIconPrefixMatch != null) {
      final remainder = singleIconPrefixMatch.group(2)!.trim();
      if (!RegExp(r'^\d').hasMatch(remainder)) {
        stripped = remainder;
      }
    }

    if (_bankAccountLineRegex.hasMatch(stripped) ||
        _genericAccountNumberLineRegex.hasMatch(stripped)) {
      return null;
    }
    return _cleanMerchantText(stripped);
  }

  /// Mengecek apakah suatu baris adalah label struktural bukti transfer (sehingga pencarian penerima harus berhenti).
  static bool _isStructuralReceiptFieldLine(String line) {
    final trimmed = line.trim();
    if (trimmed.isEmpty) return false;
    return RegExp(
      r'^(transaction\s+time|completed\s+time|sale\s+time|total\s+amount|grand\s+total|total\s+bayar|total\s+pembayaran|total\s+transaksi|nominal|amount|source\s+of\s+fund|sumber\s+dana|admin\s+fee|biaya\s+admin|reference\s+details?|no\.?\s*ref|ref\s*id|order\s+sn|id\s+transaksi|transaction\s+status|transfer\s+details|transfer\s+from|metode\s+pembayaran)\b',
      caseSensitive: false,
    ).hasMatch(trimmed);
  }

  /// Mengecek apakah baris `lines[nameLineIdx + 1]` adalah lanjutan nama penerima baris ke-2 yang sah
  /// (misal `YANCANDRA` di bawah `YOGGY EFANI`).
  static bool _isValidRecipientContinuationLine(String line) {
    final trimmed = line.trim();
    if (trimmed.length < 2 || trimmed.length > 35) return false;

    // Tolak jika mengandung angka atau titik dua (rekening bank, tanggal, jam, nominal)
    if (RegExp(r'[\d:]').hasMatch(trimmed)) return false;

    // Wajib murni huruf alfabet (beserta spasi, titik, apostrof, atau tanda hubung)
    if (!RegExp(r"^[A-Za-z][A-Za-z .'\-]*[A-Za-z]$").hasMatch(trimmed)) {
      return false;
    }

    // Tolak jika diawali atau mengandung label struktural, nama bank/e-wallet, Virtual Account, atau No. Rek
    if (RegExp(
      r'^(bank\b|virtual\s+account\b|no\.?\s*rek\b|rekening\b|transfer\b|transaction\b|total\b|amount\b|nominal\b|source\s+of\s+fund\b|sumber\s+dana\b|admin\s+fee\b|biaya\b|reference\b|ref\b|order\s+sn\b|completed\b|time\b|waktu\b|tanggal\b|status\b|sent\s+to\b|received\s+by\b|penerima\b|pengirim\b|tujuan\b|metode\b|catatan\b|keterangan\b)',
      caseSensitive: false,
    ).hasMatch(trimmed)) {
      return false;
    }

    if (RegExp(
      r'\b(bca|bri|bni|mandiri|bsi|btn|cimb|permata|danamon|seabank|jago|gopay|go-pay|dana|ovo|shopeepay|linkaja|flip|qris|rp|idr|free|gratis|berhasil|successful|balance|saldo)\b',
      caseSensitive: false,
    ).hasMatch(trimmed)) {
      return false;
    }

    return _cleanMerchantText(trimmed) != null;
  }

  static bool _isBoilerplateOrMetadataHeaderLine(String line) {
    final trimmed = line.trim();
    if (trimmed.isEmpty) return true;
    final lower = trimmed.toLowerCase();

    // Lewati garis pemisah atau baris tanpa cukup huruf
    if (!RegExp(r'[a-zA-Z]{3,}').hasMatch(trimmed)) return true;

    // Blokir baris banner promo / brand e-wallet (termasuk `Aplikasi S ShopeePay`, `S ShopeePay`, `O ShopeePay`, `© ShopeePay`)
    if (_promoOrWalletBannerMerchantRegex.hasMatch(trimmed)) return true;

    // Lewati baris label pengirim / sumber dana / metadata perusahaan & alamat / banner aplikasi
    final metadataPrefixRegex = RegExp(
      r'^(pt\.?\s|cv\.?\s|jl\.?\s|jalan\s|npwp\b|telp\b|telepon\b|sms\/wa\b|wa\b|bon\b|kasir\b|cashier\b|sale\s+time\b|completed\s+time\b|transaction\s+time\b|transaction\s+status\b|transfer\s+details\b|aplikasi\s+shopeepay\b|kirim\s+uang\b|customer\b|tgl\b|tanggal\b|waktu\b|transfer\s+from\b|source\s+of\s+fund\b|sumber\s+dana\b|bank\s+jago\b|jago\b|gopay\b|go-pay\b|shopeepay\b|shopee\s*paylater\b|spaylater\b|served\s+by\b|order\s+sn\b|reference\s+details?\b|no\.?\s*ref\b|id\s+transaksi\b|struk\b|bukti\s+transaksi\b|transaksi\s+berhasil\b|pembayaran\s+berhasil\b|transfer\s+berhasil\b|berhasil\b|successful\b|rincian\s+pembayaran\b|rincian\s+transaksi\b|detail\s+transaksi\b|terima\s+kasih\b|download\b|app\s+store\b|google\s+play\b)',
      caseSensitive: false,
    );
    if (metadataPrefixRegex.hasMatch(lower)) return true;

    // Lewati baris yang memuat tanggal, jam, atau metadata kasir/telepon/alamat/banner promo
    if (RegExp(
      r'(\b\d{1,4}[/-]\d{1,2}[/-]\d{1,4}\b|\b\d{1,2}:\d{2}\b|\b(kasir|cashier|telp|telepon|sms\/wa|npwp|no\.?\s*struk|no\.?\s*ref|id\s+transaksi|order\s+sn|dapat\s+koin|sent\s+to\s+bank|received\s+by\s+recipient)\b)',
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
    final trimmedRaw = raw.trim();
    if (_bankAccountLineRegex.hasMatch(trimmedRaw) ||
        _genericAccountNumberLineRegex.hasMatch(trimmedRaw) ||
        _promoOrWalletBannerMerchantRegex.hasMatch(trimmedRaw)) {
      return null;
    }

    var cleaned = trimmedRaw
        // Hapus nomor rekening panjang (>= 8 digit) atau tanda bintang masking `*******`
        .replaceAll(RegExp(r'\b\d{8,}\b'), '')
        .replaceAll(RegExp(r'\*{3,}'), '')
        .replaceAll(RegExp(r'^[:\-•*#\s]+|[:\-•*#\s]+$'), '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();

    if (cleaned.length < 2) return null;
    if (!RegExp(r'[a-zA-Z]{2,}').hasMatch(cleaned)) return null;

    // Blokir banner promo / e-wallet termasuk variasi berawalan ikon OCR 1 karakter (`S ShopeePay`, `O ShopeePay`, `© ShopeePay`)
    if (_promoOrWalletBannerMerchantRegex.hasMatch(cleaned)) {
      return null;
    }

    // Blacklist keras label non-merchant & nama bank/e-wallet standalone
    if (_blacklistedMerchantExactRegex.hasMatch(cleaned)) {
      return null;
    }

    // Tolak teks yang hanya berupa label diskon / potongan / nominal / rekening
    if (RegExp(
      r'^(disc\.?|disc%|diskon|discount|subtotal|grand\s+total|total\s+belanja|total\s+item|total\s+disc\.?|admin\s+fee|kembalian|ppn|dpp|kartu\s+debit|bank\s+tujuan|virtual\s+account|no\.?\s*rek)\b',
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

  /// Mendeteksi sumber pembayaran & memetakan ke seluruh 10 ID akun di `DatabaseSeeder`.
  ///
  /// Menyaring baris tujuan transfer (`Transfer To`, `Penerima`, `Bank Tujuan`, serta baris rekening
  /// `<Bank>: <6+ digit>` seperti `Bank Jago: 101428955249` / `Bank Mandiri: 1140032530217`) agar
  /// bank tujuan tidak tertukar dengan sumber dana sebenarnya (misal ShopeePay).
  static _PaymentHint? _detectPaymentHint(String fullText) {
    final destinationLineRegex = RegExp(
      r'^\s*(?:bank\s+tujuan|transfer\s+to|penerima|nama\s+penerima|tujuan|dikirim\s+ke|recipient)\b',
      caseSensitive: false,
    );

    final sourceContextLines = fullText
        .split('\n')
        .map((l) => l.trim())
        .where((l) {
          if (l.isEmpty) return false;
          if (destinationLineRegex.hasMatch(l)) return false;
          if (_bankAccountLineRegex.hasMatch(l)) return false;
          if (_genericAccountNumberLineRegex.hasMatch(l)) return false;
          return true;
        })
        .join('\n')
        .toLowerCase();

    if (RegExp(r'\b(shopee\s*paylater|spaylater)\b')
        .hasMatch(sourceContextLines)) {
      return const _PaymentHint(
        accountId: 'account_shopee_paylater',
        accountLabel: 'Shopee PayLater',
        paymentSourceLabel: 'SPayLater',
      );
    }

    if (RegExp(r'\bshopeepay\b').hasMatch(sourceContextLines)) {
      return const _PaymentHint(
        accountId: 'account_shopeepay',
        accountLabel: 'ShopeePay',
        paymentSourceLabel: 'ShopeePay',
      );
    }

    if (RegExp(r'\b(gopay|go-pay)\b').hasMatch(sourceContextLines)) {
      return const _PaymentHint(
        accountId: 'account_gopay',
        accountLabel: 'GoPay',
        paymentSourceLabel: 'GoPay',
      );
    }

    if (RegExp(r'\b(bank\s+jago|kantong\s+.*jago|jago)\b')
        .hasMatch(sourceContextLines)) {
      return const _PaymentHint(
        accountId: 'account_bank_jago',
        accountLabel: 'Bank Jago',
        paymentSourceLabel: 'Bank Jago',
      );
    }

    final withoutSumberDana =
        sourceContextLines.replaceAll(RegExp(r'\bsumber\s+dana\b'), ' ');
    if (RegExp(r'\bdana\b').hasMatch(withoutSumberDana)) {
      return const _PaymentHint(
        accountId: 'account_dana',
        accountLabel: 'DANA',
        paymentSourceLabel: 'DANA',
      );
    }

    if (RegExp(r'\b(brimo|bri)\b').hasMatch(sourceContextLines)) {
      return const _PaymentHint(
        accountId: 'account_brimo',
        accountLabel: 'BRImo BRI',
        paymentSourceLabel: 'BRImo BRI',
      );
    }

    if (RegExp(r'\b(byond|bsi)\b').hasMatch(sourceContextLines)) {
      return const _PaymentHint(
        accountId: 'account_bsi',
        accountLabel: 'BYOND by BSI',
        paymentSourceLabel: 'BYOND by BSI',
      );
    }

    if (RegExp(r'\b(grabpay|grabfood|grab)\b').hasMatch(sourceContextLines)) {
      return const _PaymentHint(
        accountId: 'account_grab',
        accountLabel: 'Grab',
        paymentSourceLabel: 'Grab',
      );
    }

    if (RegExp(r'\bflip\b').hasMatch(sourceContextLines)) {
      return const _PaymentHint(
        accountId: 'account_flip',
        accountLabel: 'Flip',
        paymentSourceLabel: 'Flip',
      );
    }

    if (RegExp(r'\bkartu\s+debit\b').hasMatch(sourceContextLines)) {
      return const _PaymentHint(
        accountId: null,
        accountLabel: 'Kartu Debit',
        paymentSourceLabel: 'Kartu Debit',
      );
    }

    if (RegExp(r'\b(tunai|cash)\b').hasMatch(sourceContextLines)) {
      return const _PaymentHint(
        accountId: 'account_tunai',
        accountLabel: 'Tunai',
        paymentSourceLabel: 'Tunai',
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
