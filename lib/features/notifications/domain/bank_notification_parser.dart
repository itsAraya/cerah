/// Hasil ekstraksi murni (Pure Dart) dari notifikasi transaksi bank/e-wallet di RAM.
///
/// Seluruh nominal wajib bertipe [int] Rupiah murni (tanpa [double]/[float]).
/// Tidak pernah menyimpan teks mentah notifikasi maupun kode OTP.
class BankNotificationResult {
  final int amount;
  final String? merchantOrNote;
  final String? suggestedAccountId;
  final String type; // 'EXPENSE' | 'INCOME'
  final String packageName;

  const BankNotificationResult({
    required this.amount,
    this.merchantOrNote,
    this.suggestedAccountId,
    required this.type,
    required this.packageName,
  });

  bool get isIncome => type == 'INCOME';
  bool get isExpense => type == 'EXPENSE';

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is BankNotificationResult &&
          runtimeType == other.runtimeType &&
          amount == other.amount &&
          merchantOrNote == other.merchantOrNote &&
          suggestedAccountId == other.suggestedAccountId &&
          type == other.type &&
          packageName == other.packageName;

  @override
  int get hashCode =>
      amount.hashCode ^
      merchantOrNote.hashCode ^
      suggestedAccountId.hashCode ^
      type.hashCode ^
      packageName.hashCode;
}

/// Parser notifikasi bank & e-wallet Indonesia 100% Pure Dart (bebas dependensi UI/Android).
///
/// Pola Regex dan aturan keamanan di sini dicerminkan secara identik pada
/// service native Kotlin `CerahNotificationListener.kt`.
class BankNotificationParser {
  const BankNotificationParser._();

  static const int _maxRupiahAmount = 999999999999; // Maksimal 12 digit

  /// Daftar whitelist default aplikasi keuangan Indonesia.
  static const Set<String> defaultWhitelistedPackages = {
    'com.jago.digitalBanking',
    'com.gojek.app',
    'id.dana',
    'com.shopee.id',
    'id.co.bri.brimo',
    'com.grabtaxi.passenger',
    'co.id.bankbsi.superapp',
    'id.flip',
  };

  /// Penjaga OTP, kredensial, dan notifikasi promosi non-transaksi.
  /// Menggunakan word-boundary agar tidak salah memblokir kata normal seperti "kopi"/"topping".
  static final RegExp _sensitiveOrPromoRegex = RegExp(
    r'\b(otp|kode\s+verifikasi|verification\s+code|kode\s+rahasia|pin|password|rahasia|jangan\s+berikan|promo|diskon|cashback\s+hingga|voucher)\b',
    caseSensitive: false,
  );

  /// Penanda uang masuk (`INCOME`) — dievaluasi lebih dulu sebelum penanda pengeluaran.
  static final RegExp _incomeKeywordRegex = RegExp(
    r'\b(transfer\s+masuk|uang\s+masuk|menerima|diterima|kredit|top\s*up\s+berhasil)\b',
    caseSensitive: false,
  );

  /// Penanda uang keluar (`EXPENSE`).
  static final RegExp _expenseKeywordRegex = RegExp(
    r'\b(pembayaran|berhasil\s+bayar|qris|transfer\s+ke|debit|pembelian|terpotong)\b',
    caseSensitive: false,
  );

  /// Token mata uang Rupiah/IDR (`Rp15.000`, `Rp 15.000,00`, `IDR 25,000.00`, `Rp35.000,-`).
  static final RegExp _currencyTokenRegex = RegExp(
    r'(?:rp|idr)\.?\s*[0-9][0-9.,]*(?:[.,]-|-)?',
    caseSensitive: false,
  );

  /// Konteks sisa saldo yang tidak boleh dianggap nominal transaksi bila ada nominal lain.
  static final RegExp _balancePrefixRegex = RegExp(
    r'(?:sisa\s+saldo|saldo\s+akhir|saldo\s+tersisa|saldo|balance)\s*:?\s*$',
    caseSensitive: false,
  );

  /// Pola preposisi untuk mengekstrak nama merchant atau pihak transaksi.
  static final RegExp _merchantPrepositionRegex = RegExp(
    r'(?:^|[\s,(])(?:merchant\s*:?|kepada|transfer\s+ke|bayar\s+ke|di|ke|pada|dari)\s+([A-Za-z0-9][^\n.;!?]{1,70})',
    caseSensitive: false,
  );

  /// Mengekstrak informasi transaksi dari [packageName], [title], dan [body] di memori (RAM).
  ///
  /// Mengembalikan `null` apabila:
  /// - [packageName] tidak ada di [whitelistedPackages] (default [defaultWhitelistedPackages])
  /// - Teks mengandung kata kunci OTP / sensitif / promosi
  /// - Nominal Rupiah valid (`> 0` dan `<= 12 digit`) tidak ditemukan
  static BankNotificationResult? parse({
    required String packageName,
    required String title,
    required String body,
    Set<String>? whitelistedPackages,
  }) {
    final normalizedPackage = packageName.trim();
    if (normalizedPackage.isEmpty) {
      return null;
    }

    final activeWhitelist = whitelistedPackages ?? defaultWhitelistedPackages;
    if (!activeWhitelist.contains(normalizedPackage)) {
      return null;
    }

    final normalizedTitle = title.trim();
    final normalizedBody = body.trim();
    final combined = [
      if (normalizedTitle.isNotEmpty) normalizedTitle,
      if (normalizedBody.isNotEmpty) normalizedBody,
    ].join('\n');

    if (combined.isEmpty) {
      return null;
    }

    // 1. OTP & Non-Transaction Guard mutlak
    if (_sensitiveOrPromoRegex.hasMatch(combined)) {
      return null;
    }

    // 2. Ekstraksi nominal Rupiah murni int (tanpa double)
    final amount = extractAmount(combined);
    if (amount == null || amount <= 0) {
      return null;
    }

    // 3. Deteksi tipe transaksi (INCOME vs EXPENSE)
    final type = detectTransactionType(combined);

    // 4. Ekstraksi merchant / tujuan (prioritaskan body lalu title)
    final merchant = _extractMerchant(normalizedBody) ??
        _extractMerchant(normalizedTitle);

    // 5. Pemetaan akun berdasarkan packageName
    final accountId = mapPackageToAccountId(
      packageName: normalizedPackage,
      combinedText: combined,
    );

    return BankNotificationResult(
      amount: amount,
      merchantOrNote: merchant,
      suggestedAccountId: accountId,
      type: type,
      packageName: normalizedPackage,
    );
  }

  /// Mengekstrak nominal Rupiah murni [int] dari teks notifikasi tanpa menggunakan [double].
  static int? extractAmount(String text) {
    final matches = _currencyTokenRegex.allMatches(text).toList();
    if (matches.isEmpty) {
      return null;
    }

    int? fallbackAmount;
    for (final match in matches) {
      final parsed = _parseRupiahTokenToInt(match.group(0) ?? '');
      if (parsed == null) continue;

      final lookbackStart = match.start >= 24 ? match.start - 24 : 0;
      final prefixContext = text.substring(lookbackStart, match.start);
      if (_balancePrefixRegex.hasMatch(prefixContext)) {
        fallbackAmount ??= parsed;
        continue;
      }

      return parsed;
    }

    return fallbackAmount;
  }

  /// Mengonversi token seperti `Rp15.000`, `Rp15.000,00`, `IDR 25,000.00`, atau `Rp35.000,-`
  /// menjadi [int] murni (maksimal 12 digit) tanpa melibatkan [double].
  static int? _parseRupiahTokenToInt(String rawToken) {
    var working = rawToken
        .replaceFirst(RegExp(r'^(?:rp|idr)\.?\s*', caseSensitive: false), '')
        .trim();

    // Bersihkan akhiran khas Rupiah `,-` atau `.-` atau `-`
    working = working.replaceAll(RegExp(r'([.,]-|-)+$'), '');
    working = working.replaceAll(RegExp(r'[.,]+$'), '');

    if (working.isEmpty) {
      return null;
    }

    // Hapus bagian sen desimal 2 digit di akhir (misal `,00` pada Rp15.000,00 atau `.00` pada IDR 25,000.00)
    final decimalCentsMatch = RegExp(r'^(.+)[.,](\d{2})$').firstMatch(working);
    if (decimalCentsMatch != null) {
      working = decimalCentsMatch.group(1)!;
    }

    final digitsOnly = working.replaceAll(RegExp(r'[^0-9]'), '');
    if (digitsOnly.isEmpty || digitsOnly.length > 12) {
      return null;
    }

    final parsed = int.tryParse(digitsOnly);
    if (parsed == null || parsed <= 0 || parsed > _maxRupiahAmount) {
      return null;
    }

    return parsed;
  }

  /// Mendeteksi tipe transaksi (`INCOME` atau `EXPENSE`).
  static String detectTransactionType(String text) {
    if (_incomeKeywordRegex.hasMatch(text)) {
      return 'INCOME';
    }
    if (_expenseKeywordRegex.hasMatch(text)) {
      return 'EXPENSE';
    }
    return 'EXPENSE';
  }

  /// Memetakan [packageName] menjadi ID akun di `DatabaseSeeder`.
  static String? mapPackageToAccountId({
    required String packageName,
    required String combinedText,
  }) {
    switch (packageName) {
      case 'com.jago.digitalBanking':
        return 'account_bank_jago';
      case 'com.gojek.app':
        return 'account_gopay';
      case 'com.shopee.id':
        if (RegExp(r'\b(spaylater|paylater|shopee\s*paylater)\b',
                caseSensitive: false)
            .hasMatch(combinedText)) {
          return 'account_shopee_paylater';
        }
        return null;
      default:
        return null;
    }
  }

  static String? _extractMerchant(String sourceText) {
    if (sourceText.isEmpty) return null;

    for (final match in _merchantPrepositionRegex.allMatches(sourceText)) {
      final rawCandidate = match.group(1)?.trim() ?? '';
      if (rawCandidate.isEmpty) continue;

      // Lewati konteks tanggal/waktu/metadata setelah kata "pada" atau "dari"
      if (RegExp(
        r'^(tanggal|pukul|jam|aplikasi|rekening\s+(?:anda|kamu|utama)|kantong\s+utama|\d{1,2}[/-]\d)',
        caseSensitive: false,
      ).hasMatch(rawCandidate)) {
        continue;
      }

      final cleaned = _cleanMerchantCandidate(rawCandidate);
      if (cleaned != null) {
        return cleaned;
      }
    }

    return null;
  }

  static String? _cleanMerchantCandidate(String raw) {
    var cleaned = raw;

    // Potong sebelum informasi nominal/saldo/alat bayar/penutup kalimat
    cleaned = cleaned.replaceFirst(
      RegExp(
        r'\s+(?:(?:rp|idr)\.?\s*\d|(?:sebesar|senilai|nominal|dengan|menggunakan|melalui|via|untuk|pada\s+tanggal|pada\s+\d|telah|berhasil|sukses|diterima)\b).*$',
        caseSensitive: false,
      ),
      '',
    );

    // Potong pada delimiter vertikal / tanda kurung sisa
    cleaned = cleaned.replaceFirst(RegExp(r'\s*[|\[\]].*$'), '');

    // Bersihkan kata penutup di ujung kalimat
    cleaned = cleaned.replaceAll(
      RegExp(
        r'\s*\b(?:berhasil|telah|sukses|diterima)\b[\s.,!?:;\-]*$',
        caseSensitive: false,
      ),
      '',
    );

    cleaned = cleaned
        .replaceAll(RegExp(r'^[:\-•*#\s.,;!?]+|[:\-•*#\s.,;!?]+$'), '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();

    if (cleaned.length < 2) return null;
    if (!RegExp(r'[a-zA-Z]{2,}').hasMatch(cleaned)) return null;

    // Abaikan kata umum yang bukan nama merchant
    if (RegExp(
      r'^(aplikasi|akun|saldo|rekening|qris|transaksi|pembayaran)$',
      caseSensitive: false,
    ).hasMatch(cleaned)) {
      return null;
    }

    if (cleaned.length > 50) {
      cleaned = cleaned.substring(0, 50).trim();
    }

    return cleaned;
  }
}
