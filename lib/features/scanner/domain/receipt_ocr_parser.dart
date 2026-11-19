/// Hasil ekstraksi murni (Pure Dart) dari teks OCR struk kasir atau bukti transfer.
///
/// Seluruh nominal wajib bertipe [int] Rupiah murni (tanpa [double]/[float]).
class ReceiptOcrResult {
  final int? amount;
  final String? merchantOrNote;
  final String? suggestedAccountId;
  final String? detectedAccountLabel;

  const ReceiptOcrResult({
    this.amount,
    this.merchantOrNote,
    this.suggestedAccountId,
    this.detectedAccountLabel,
  });

  bool get hasAmount => amount != null && amount! > 0;

  bool get hasMerchant =>
      merchantOrNote != null && merchantOrNote!.trim().isNotEmpty;
}

/// Parser teks OCR struk belanja & bukti transfer 100% Pure Dart (bebas dependensi UI/ML Kit).
class ReceiptOcrParser {
  const ReceiptOcrParser._();

  static const int _maxRupiahAmount = 999999999999; // Maksimal 12 digit

  /// Kata kunci baris yang WAJIB dievaluasi dan diabaikan terlebih dahulu
  /// sebelum pencocokan Tier 1–3 agar `TOTAL DISKON`, `TOTAL HEMAT`, `TOTAL ITEM`,
  /// `KEMBALIAN`, `PPN`, atau `SALDO` tidak pernah salah dianggap total belanja.
  static final RegExp _exclusionLineRegex = RegExp(
    r'\b(diskon|discount|hemat|potongan|voucher|kembalian|kembali|change|uang\s+kembali|ppn|pajak|tax|item|items|qty|pcs|poin|point|points|saldo|balance|biaya\s+admin|admin\s+fee)\b',
    caseSensitive: false,
  );

  /// Kata kunci baris metadata non-nominal (nomor referensi, rekening, telepon, NPWP, kasir, dll.).
  static final RegExp _metadataLineRegex = RegExp(
    r'\b(no\.?\s*ref|ref\s*id|id\s*transaksi|no\.?\s*rek|rekening|bank\s+tujuan|no\.?\s*struk|npwp|telp|telepon|hp|wa|whatsapp|kasir|tanggal|waktu|kode\s+pos)\b',
    caseSensitive: false,
  );

  /// Tier 1 (Prioritas Tertinggi): Kata kunci spesifik total akhir transaksi.
  static final RegExp _tier1TotalRegex = RegExp(
    r'\b(grand\s+total|total\s+bayar|total\s+belanja|total\s+pembayaran|total\s+transaksi|total\s+tagihan|jumlah\s+bayar|total\s+harga)\b',
    caseSensitive: false,
  );

  /// Tier 2: Kata kunci total/nominal umum.
  static final RegExp _tier2TotalRegex = RegExp(
    r'\b(total|nominal|jumlah|sebesar|amount)\b',
    caseSensitive: false,
  );

  /// Tier 3: Kata kunci subtotal / harga jual.
  static final RegExp _tier3SubtotalRegex = RegExp(
    r'\b(subtotal|sub\s+total|harga\s+jual|harga)\b',
    caseSensitive: false,
  );

  /// Baris uang yang dibayarkan kasir (`Tunai` / `Cash` / `Bayar Tunai`).
  /// Harus kalah prioritas terhadap `Total` jika keduanya ada di struk.
  static final RegExp _cashTenderLineRegex = RegExp(
    r'\b(tunai|cash|bayar\s+tunai|uang\s+tunai|dibayar)\b',
    caseSensitive: false,
  );

  /// Mengekstrak [ReceiptOcrResult] dari teks mentah hasil OCR di memori (RAM).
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

    final amount = _extractTotalAmount(lines);
    final merchant = _extractMerchantOrDestination(lines);
    final accountHint = _detectAccountHint(normalized);

    return ReceiptOcrResult(
      amount: amount,
      merchantOrNote: merchant,
      suggestedAccountId: accountHint?.$1,
      detectedAccountLabel: accountHint?.$2,
    );
  }

  /// Ekstraksi nominal total transaksi dalam [int] Rupiah murni (tanpa [double]).
  static int? _extractTotalAmount(List<String> lines) {
    final candidates = <_AmountCandidate>[];

    for (var i = 0; i < lines.length; i++) {
      final line = lines[i];

      // 1. Evaluasi Exclusion & Metadata terlebih dahulu!
      // Baris seperti "TOTAL ITEM 4", "TOTAL DISKON 2.500", "TOTAL HEMAT 5.000",
      // "KEMBALI 11.500", "PPN 3.850", atau "SALDO AKHIR 2.500.000" langsung dilewati.
      if (_exclusionLineRegex.hasMatch(line) ||
          _metadataLineRegex.hasMatch(line)) {
        continue;
      }

      final tier = _classifyLineTier(line);
      final lineAmounts = _extractRupiahAmountsFromLine(
        line,
        hasKeywordContext: tier >= 60,
      );

      if (lineAmounts.isNotEmpty) {
        // Ambil angka nominal paling kanan pada baris tersebut (umumnya nilai harga/total)
        final chosenAmount = lineAmounts.last;
        if (chosenAmount > 0) {
          candidates.add(
            _AmountCandidate(
              amount: chosenAmount,
              tierScore: tier,
              lineIndex: i,
            ),
          );
        }
      } else if (tier >= 60 && i + 1 < lines.length) {
        // Kasus multi-baris (contoh bukti transfer: baris N = "Total Transaksi", baris N+1 = "Rp125,000.00")
        final nextLine = lines[i + 1];
        if (!_exclusionLineRegex.hasMatch(nextLine) &&
            !_metadataLineRegex.hasMatch(nextLine) &&
            _classifyLineTier(nextLine) < 60) {
          final nextLineAmounts = _extractRupiahAmountsFromLine(
            nextLine,
            hasKeywordContext: true,
          );
          if (nextLineAmounts.isNotEmpty && nextLineAmounts.last > 0) {
            candidates.add(
              _AmountCandidate(
                amount: nextLineAmounts.last,
                tierScore: tier,
                lineIndex: i + 1,
              ),
            );
          }
        }
      }
    }

    if (candidates.isEmpty) return null;

    // Urutkan berdasarkan:
    // 1. tierScore tertinggi (Tier 1 > Tier 2 > Tier 3 > Tier 4 > Cash Tender)
    // 2. Jika tier sama pada kata kunci Total (Tier >= 60), utamakan kemunculan lebih bawah di struk
    //    atau nominal yang valid.
    // 3. Jika tier fallback (Tier < 60), utamakan nominal terbesar.
    candidates.sort((a, b) {
      if (b.tierScore != a.tierScore) {
        return b.tierScore.compareTo(a.tierScore);
      }
      if (a.tierScore >= 60) {
        // Pada struk dengan beberapa baris total selevel, baris total yang lebih akhir
        // biasanya adalah total final setelah subtotal.
        return b.lineIndex.compareTo(a.lineIndex);
      }
      return b.amount.compareTo(a.amount);
    });

    return candidates.first.amount;
  }

  /// Memberikan skor prioritas baris setelah lolos filter exclusion.
  /// - 100: Tier 1 (`Grand Total`, `Total Bayar`, `Total Belanja`, `Jumlah Bayar`, dll.)
  /// - 85: Tier 2 (`Total`, `Nominal`, `Jumlah`, `Sebesar`)
  /// - 65: Tier 3 (`Subtotal`, `Harga Jual`)
  /// - 30: Tier 4 (Baris nominal biasa tanpa kata kunci total maupun tunai)
  /// - 15: Tier 5 (Baris uang dibayar `Tunai` / `Cash` — hanya dipakai jika tidak ada baris total/harga lain)
  static int _classifyLineTier(String line) {
    if (_tier1TotalRegex.hasMatch(line)) {
      return 100;
    }
    if (_cashTenderLineRegex.hasMatch(line) &&
        !_tier2TotalRegex.hasMatch(line)) {
      return 15;
    }
    if (_tier2TotalRegex.hasMatch(line)) {
      return 85;
    }
    if (_tier3SubtotalRegex.hasMatch(line)) {
      return 65;
    }
    return 30;
  }

  /// Mengekstrak daftar nominal Rupiah [int] yang valid dari satu baris teks.
  static List<int> _extractRupiahAmountsFromLine(
    String line, {
    required bool hasKeywordContext,
  }) {
    // Abaikan porsi tanggal (misal 19/11/2026 atau 19-11-2026) dan jam (15:42 atau 15:42:10)
    var cleaned = line
        .replaceAll(RegExp(r'\b\d{1,4}[/-]\d{1,2}[/-]\d{1,4}\b'), ' ')
        .replaceAll(RegExp(r'\b\d{1,2}:\d{2}(:\d{2})?\b'), ' ')
        .replaceAll(
          RegExp(r'\b\d{1,2}\.\d{2}\s*(wib|wita|wit)\b', caseSensitive: false),
          ' ',
        );

    // Abaikan token kuantitas item seperti "2X", "1x", "3 pcs"
    cleaned = cleaned.replaceAll(
      RegExp(r'\b\d+\s*[xX]\b|\b\d+\s*(pcs|item|buah|bks)\b', caseSensitive: false),
      ' ',
    );

    // Tangkap token kandidat nominal: opsional prefix Rp/IDR + angka dengan/tanpa pemisah ribuan + opsional akhiran ,- / .- / .00 / ,00
    final tokenRegex = RegExp(
      r'(?:(Rp|IDR)\.?\s*)?(\d[\d.,]*)(?:\s*(?:,-|\.-|,-\s*|\.-))?',
      caseSensitive: false,
    );

    final results = <int>[];
    for (final match in tokenRegex.allMatches(cleaned)) {
      final hasCurrencyPrefix = match.group(1) != null;
      final rawNumberToken = match.group(2) ?? '';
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
  ///
  /// Menangani:
  /// - Akhiran `,-` atau `.-` (`35.000,-` -> `35000`)
  /// - Desimal sen `.00` atau `,00` (`125.000,00` / `125,000.00` -> `125000`)
  /// - Pemisah ribuan titik atau koma (`38.500` / `125,000` -> `38500` / `125000`)
  static int? _parseIndonesianAmountToken(
    String token, {
    required bool hasCurrencyPrefix,
    required bool hasKeywordContext,
  }) {
    var working = token.trim();

    // 1. Bersihkan akhiran khas Indonesia `,-` atau `.-` atau `-` di ujung angka
    working = working.replaceAll(RegExp(r'([.,]-|-)+$'), '');
    // Bersihkan tanda titik/koma menggantung di akhir setelah `-` dihapus
    working = working.replaceAll(RegExp(r'[.,]+$'), '');

    if (working.isEmpty) return null;

    // 2. Tangani desimal sen 2 digit di akhir (`.00` atau `,00` atau `.\d{2}` / `,\d{2}`).
    // Di Indonesia, pemisah ribuan selalu diikuti 3 digit (`.000`), sedangkan
    // sen di akhir selalu diikuti tepat 2 digit (`,00` atau `.00`).
    final decimalCentsMatch = RegExp(r'^(.+)[.,](\d{2})$').firstMatch(working);
    if (decimalCentsMatch != null) {
      working = decimalCentsMatch.group(1)!;
    }

    // 3. Cek apakah token memiliki format pemisah ribuan yang sah (misal 38.500 atau 1.250.000)
    final hasThousandGrouping =
        RegExp(r'^\d{1,3}([.,]\d{3})+$').hasMatch(working);

    final digitsOnly = working.replaceAll(RegExp(r'[^0-9]'), '');
    if (digitsOnly.isEmpty) return null;

    // 4. Tolak angka > 12 digit (nomor referensi/rekening/virtual account)
    if (digitsOnly.length > 12) return null;

    // 5. Tolak nomor telepon Indonesia (misal 0812... atau 62812...)
    if ((digitsOnly.startsWith('08') || digitsOnly.startsWith('628')) &&
        digitsOnly.length >= 10) {
      return null;
    }

    // 6. Jika angka polos panjang (>= 8 digit) tanpa pemisah ribuan dan tanpa prefix Rp,
    // besar kemungkinan itu ID transaksi / nomor rekening.
    if (!hasThousandGrouping &&
        !hasCurrencyPrefix &&
        digitsOnly.length >= 8) {
      return null;
    }

    // 7. Jika tidak ada prefix Rp, tidak ada format ribuan (misal angka "1", "2", "45"),
    // dan bukan di baris kata kunci total, abaikan agar nomor jalan / qty tidak tertangkap.
    if (!hasCurrencyPrefix && !hasThousandGrouping && !hasKeywordContext) {
      return null;
    }

    final value = int.tryParse(digitsOnly);
    if (value == null || value <= 0 || value > _maxRupiahAmount) {
      return null;
    }

    // 8. Nilai uang transaksi di Indonesia minimal Rp 100 (angka < 100 seperti "4" item diabaikan)
    if (value < 100) {
      return null;
    }

    return value;
  }

  /// Mengekstrak nama merchant atau penerima transfer.
  static String? _extractMerchantOrDestination(List<String> lines) {
    // 1. Cari pola label eksplisit: Merchant, Penerima, Nama Penerima, Tujuan, Transfer ke, Bayar ke, Kepada, Ke
    final explicitLabelRegex = RegExp(
      r'^(merchant|nama\s+merchant|penerima|nama\s+penerima|tujuan|transfer\s+ke|bayar\s+ke|kepada|ke)\b\s*(?::|-)?\s*(.*)$',
      caseSensitive: false,
    );

    for (var i = 0; i < lines.length; i++) {
      final line = lines[i];
      // Jangan salah tangkap "Bank Tujuan: BCA" sebagai nama merchant
      if (RegExp(r'^bank\s+tujuan\b', caseSensitive: false).hasMatch(line)) {
        continue;
      }

      final match = explicitLabelRegex.firstMatch(line);
      if (match != null) {
        final sameLineValue = _cleanMerchantText(match.group(2) ?? '');
        if (sameLineValue != null) {
          return sameLineValue;
        }
        // Jika nilai berada di baris berikutnya (contoh: baris "Penerima" lalu baris "Tahu Walik Pak Eko")
        if (i + 1 < lines.length) {
          final nextLineValue = _cleanMerchantText(lines[i + 1]);
          if (nextLineValue != null) {
            return nextLineValue;
          }
        }
      }
    }

    // 2. Heuristik judul atas struk (periksa hingga 5 baris teratas)
    final maxHeaderLines = lines.length < 5 ? lines.length : 5;
    for (var i = 0; i < maxHeaderLines; i++) {
      final line = lines[i];
      if (_isBoilerplateHeaderLine(line)) continue;

      final cleaned = _cleanMerchantText(line);
      if (cleaned != null) {
        return cleaned;
      }
    }

    return null;
  }

  static bool _isBoilerplateHeaderLine(String line) {
    final lower = line.toLowerCase();

    // Lewati garis pemisah atau baris tanpa huruf
    if (!RegExp(r'[a-zA-Z]{3,}').hasMatch(line)) return true;

    // Lewati header generik aplikasi/struk/alamat/metadata
    final boilerplateRegex = RegExp(
      r'^(struk|bukti\s+transaksi|transaksi\s+berhasil|pembayaran\s+berhasil|transfer\s+berhasil|berhasil|rincian\s+pembayaran|rincian\s+transaksi|detail\s+transaksi|bank\s+jago|jago|gopay|go-pay|shopee\s*paylater|spaylater|jl\.?\s|jalan\s|telp|npwp|tanggal|waktu|kasir|no\.?\s*ref|id\s+transaksi|terima\s+kasih)\b',
      caseSensitive: false,
    );
    if (boilerplateRegex.hasMatch(lower)) return true;

    // Lewati baris yang mengandung tanggal, jam, atau metadata struk di posisi mana pun
    if (RegExp(
      r'(\b\d{1,4}[/-]\d{1,2}[/-]\d{1,4}\b|\b\d{1,2}:\d{2}\b|\b(kasir|telp|telepon|npwp|no\.?\s*struk|no\.?\s*ref|id\s+transaksi)\b)',
      caseSensitive: false,
    ).hasMatch(lower)) {
      return true;
    }

    // Lewati baris yang mengandung kata kunci total
    if (_tier1TotalRegex.hasMatch(lower) || _tier2TotalRegex.hasMatch(lower)) {
      return true;
    }

    return false;
  }

  static String? _cleanMerchantText(String raw) {
    var cleaned = raw
        .replaceAll(RegExp(r'^[:\-•*#\s]+|[:\-•*#\s]+$'), '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();

    if (cleaned.length < 2) return null;
    if (!RegExp(r'[a-zA-Z]{2,}').hasMatch(cleaned)) return null;

    // Jika teks seluruhnya HURUF KAPITAL (seperti header struk kasir INDOMARET POINT SUDIRMAN),
    // ubah menjadi Title Case yang rapi agar nyaman dibaca di QuickAddTransactionSheet.
    if (cleaned == cleaned.toUpperCase() && cleaned != cleaned.toLowerCase()) {
      cleaned = cleaned
          .split(' ')
          .map((word) {
            if (word.isEmpty) return word;
            if (word.length <= 2 && RegExp(r'^[A-Z]+$').hasMatch(word)) {
              return word[0].toUpperCase() + word.substring(1).toLowerCase();
            }
            return word[0].toUpperCase() + word.substring(1).toLowerCase();
          })
          .join(' ');
    }

    if (cleaned.length > 50) {
      cleaned = cleaned.substring(0, 50).trim();
    }

    return cleaned;
  }

  /// Mendeteksi petunjuk akun pembayaran dan mengembalikan pasangan
  /// `(accountId, accountLabel)` yang sesuai dengan `DatabaseSeeder`.
  static (String, String)? _detectAccountHint(String fullText) {
    final lower = fullText.toLowerCase();

    if (RegExp(r'\b(bank\s+jago|kantong\s+.*jago|jago)\b').hasMatch(lower)) {
      return ('account_bank_jago', 'Bank Jago');
    }

    if (RegExp(r'\b(gopay|go-pay)\b').hasMatch(lower)) {
      return ('account_gopay', 'GoPay');
    }

    if (RegExp(r'\b(shopee\s*paylater|spaylater)\b').hasMatch(lower)) {
      return ('account_shopee_paylater', 'Shopee PayLater');
    }

    if (RegExp(r'\b(tunai|cash)\b').hasMatch(lower)) {
      return ('account_tunai', 'Tunai');
    }

    return null;
  }
}

class _AmountCandidate {
  final int amount;
  final int tierScore;
  final int lineIndex;

  const _AmountCandidate({
    required this.amount,
    required this.tierScore,
    required this.lineIndex,
  });
}
