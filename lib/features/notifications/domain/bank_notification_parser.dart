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

  /// Penjaga OTP, PIN, dan kredensial sensitif (mutlak ditolak).
  /// Menggunakan word-boundary agar tidak salah memblokir kata normal seperti "kopi"/"topping".
  static final RegExp _sensitiveRegex = RegExp(
    r'\b(otp|kode\s+verifikasi|verification\s+code|kode\s+rahasia|kode\s+keamanan|security\s+code|pin|password|passcode|kata\s+sandi|rahasia|jangan\s+berikan|do\s+not\s+share|never\s+share)\b',
    caseSensitive: false,
  );

  /// Penjaga notifikasi iklan, promo, cashback, penawaran produk, investasi, dan info harga/kurs.
  static final RegExp _promoOrMarketingRegex = RegExp(
    r'\b(promo|promosi|promos|diskon|discount|discounts|voucher|kupon|coupon|coupons|deals?|flash\s*sale|big\s*sale|super\s*sale|mega\s*sale|birthday\s+sale|harbolnas|cashback|potongan\s+harga|potongan\s+langsung|ekstra\s+potongan|extra\s+off|gratis\s+ongkir|free\s+ongkir|free\s+delivery|free\s+shipping|bebas\s+ongkir|bebas\s+biaya|tanpa\s+biaya|gratis\s+admin|biaya\s+admin\s+cuma|hadiah|giveaway|undian|menangkan|nikmati|dapatkan|raih|klaim|claim|serbu|buruan|jangan\s+lewatkan|don\x27?t\s+miss|limited\s+time|penawaran|offers?|special\s+(?:offer|discount|promo|deal)|eksklusif|exclusive|curated|recap|wrapped|discover\s+(?:cashback|promo|deals?|offers?|rewards?)|enjoy\s+(?:special|exclusive|up\s+to|cashback|discounts?|promo|free|your)|check\s+out|cek\s+sekarang|klik\s+di\s+sini|tunggu\s+apa\s+lagi|makin\s+hemat|lebih\s+hemat|hemat\s+(?:hingga|sampai|s[/.]?d|up\s+to)|save\s+up\s+to|kode\s+promo|promo\s+code|pakai\s+kode|use\s+code|lebih\s+murah|paling\s+murah|turun\s+harga|hangus|hampir\s+kedaluwarsa|rewards?|dana\s+kaget|dana\s+deals|dana\s+cicil|dana\s+emas|dana\s+poly|shopee\s+live|shopee\s+video|koin\s+shopee|gopay\s+coins|spinjam|gopay\s+pinjam|briguna|grabunlimited|ajak\s+teman|referral|informasi\s+harga|update\s+harga|harga\s+beli|harga\s+jual|harga\s+emas|tabungan\s+emas|investasi\s+emas|cicil\s+emas|gadai\s+emas|kurs\s+(?:paket|hari\s+ini|jual|beli|valas)|suku\s+bunga|bunga\s+(?:hingga|rendah)|imbal\s+hasil|reksa\s*dana|deposito|pembiayaan\s+syariah|kartu\s+pembiayaan|pinjaman\s+tunai|plafon|tenor|limit\s+(?:hingga|sampai|s[/.]?d|kredit|pinjaman|spaylater|paylater|gopay|dana|kamu|anda|naik|up\s+to)|aktifkan\s+(?:sekarang|dana|spaylater|gopay|jago)|ajukan\s+(?:sekarang|kredit|pinjaman)|daftar\s+sekarang|buka\s+rekening|langganan\s+\w+\s+cuma)\b|(?:\b(?:dp|cicilan|bunga)\s+0%|\bhemat\s+\d+%)',
    caseSensitive: false,
  );

  /// Penjaga notifikasi belum dibayar, pengingat jatuh tempo, gagal, batal, atau status pengiriman.
  static final RegExp _nonCompletedOrReminderRegex = RegExp(
    r'\b(menunggu\s+pembayaran|belum\s+dibayar|segera\s+bayar|selesaikan\s+pembayaran|complete\s+your\s+payment|awaiting\s+payment|pending\s+payment|pay\s+before|bayar\s+sebelum|jatuh\s+tempo|due\s+date|pengingat\s+tagihan|bill\s+reminder|jangan\s+lupa\s+bayar|terhindar\s+dari\s+denda|keranjang(?:mu)?|check\s*out\s+sekarang|sedang\s+dikirim|dalam\s+pengiriman|pesanan\s+(?:tiba|dikirim|dibatalkan|selesai)|nilai\s+produk|beri\s+penilaian|dibatalkan|transaksi\s+gagal|pembayaran\s+gagal|transfer\s+gagal|gagal\s+diproses|failed|declined|cancelled|canceled|expired|kadaluarsa|kedaluwarsa)\b',
    caseSensitive: false,
  );

  /// Frasa nominal promosi/rentang/singkatan/harga per satuan (bukan nominal transaksi nyata).
  static final RegExp _promoAmountPhraseRegex = RegExp(
    r'(?:\b(?:hingga|sampai(?:\s+dengan)?|s[/.]?d\.?|up\s+to|mulai(?:\s+dari)?|starting\s+(?:from|at)|cuma|hanya|only)\s+(?:rp|idr)\.?\s*\d)|(?:\b(?:rp|idr)\.?\s*\d[\d.,]*(?:[.,]-|-)?(?:\s*(?:ribu|rb|juta|jt|miliar|milyar|triliun|million|thousand|billion)\b|(?:k|m|b)\b|\s*/\s*(?:gram|gr|g|bulan|bln|hari|tahun|thn|pcs|pack|kg|liter|porsi|org|orang|month|day|year|sar|usd)\b))',
    caseSensitive: false,
  );

  /// Akhiran satuan/singkatan marketing sesudah token nominal (misal `Million`, `Ribu`, `K`, `/gram`).
  static final RegExp _nonTransactionAmountSuffixRegex = RegExp(
    r'^(?:\s*(?:ribu|rb|juta|jt|miliar|milyar|triliun|million|thousand|billion)\b|(?:k|m|b)\b|\s*/\s*(?:gram|gr|g|bulan|bln|hari|tahun|thn|pcs|pack|kg|liter|porsi|org|orang|month|day|year|sar|usd)\b)',
    caseSensitive: false,
  );

  /// Penanda uang masuk (`INCOME`) — dievaluasi lebih dulu sebelum penanda pengeluaran.
  /// Mendukung Bahasa Indonesia dan Bahasa Inggris.
  static final RegExp _incomeKeywordRegex = RegExp(
    r'\b(transfer\s+masuk|uang\s+masuk|dana\s+masuk|saldo\s+masuk|saldo\s+\w*\s*bertambah|(?:kamu|anda)\s+menerima|menerima\s+(?:transfer|uang|dana|saldo|pembayaran|(?:rp|idr)\.?\s*\d+)|(?:dapat|mendapat|mendapatkan)\s+transfer|(?:berhasil|telah)\s+diterima|diterima\s+(?:sebesar|senilai|(?:rp|idr)\.?\s*\d+)|mutasi\s+kredit|kredit\s+(?:sebesar|senilai|(?:rp|idr)\.?\s*\d+)|top\s*up\b[^\n]{0,50}\b(?:berhasil|sukses|successful|completed)|isi\s+saldo\b[^\n]{0,50}\b(?:berhasil|sukses|successful)|pengembalian\s+dana|refund\b[^\n]{0,50}\b(?:berhasil|sukses|masuk|completed|credited)|you\s+(?:have\s+)?received|received\s+(?:(?:rp|idr)\.?\s*\d+|a\s+transfer|money|payment)|credited|incoming\s+transfer|money\s+in|transferred\s+to\s+you)\b',
    caseSensitive: false,
  );

  /// Penanda uang keluar (`EXPENSE`) yang terkonfirmasi sebagai transaksi nyata.
  /// Mendukung Bahasa Indonesia dan Bahasa Inggris.
  static final RegExp _expenseKeywordRegex = RegExp(
    r'\b(pembayaran\s+(?:qris|berhasil|sukses|selesai|sebesar|senilai|dana|gopay|shopeepay|spaylater|(?:rp|idr)\.?\s*\d+)|pembayaran\b[^\n]{0,60}\b(?:berhasil|sukses|selesai|dibayar)|berhasil\s+(?:bayar|membayar|dibayar|beli|membeli|transfer|kirim\s+uang)|bayar\b[^\n]{0,60}\b(?:berhasil|sukses)|telah\s+(?:membayar|dibayar|terbayar|terpotong|dideb[ie]t|ditransfer)|kamu\s+(?:membayar|bayar)\s+(?:sebesar|senilai|(?:rp|idr)\.?\s*\d+)|pembelian\s+(?:sebesar|senilai|(?:rp|idr)\.?\s*\d+)|pembelian\b[^\n]{0,60}\b(?:berhasil|sukses|selesai)|transfer\s+(?:ke|berhasil|sukses|keluar|sebesar|senilai|(?:rp|idr)\.?\s*\d+)|kirim\s+uang\b[^\n]{0,60}\b(?:berhasil|sukses)|transaksi\b[^\n]{0,60}\b(?:berhasil|sukses)|tarik\s+tunai\b[^\n]{0,50}\b(?:berhasil|sukses|(?:rp|idr)\.?\s*\d+)|penarikan\s+tunai\b[^\n]{0,50}\b(?:berhasil|sukses|(?:rp|idr)\.?\s*\d+)|terpotong|mutasi\s+deb[ie]t|deb[ie]t\s+(?:sebesar|senilai|(?:rp|idr)\.?\s*\d+)|qris\b[^\n]{0,60}\b(?:berhasil|sukses|(?:rp|idr)\.?\s*\d+)|you\s+(?:have\s+)?paid|paid\s+(?:(?:rp|idr)\.?\s*\d+|sebesar)|payment\s+(?:of|successful|completed|to)|payment\b[^\n]{0,60}\b(?:successful|completed|confirmed)|you\s+(?:have\s+)?spent|spent\s+(?:rp|idr)\.?\s*\d+|you\s+(?:have\s+)?transferred|transferred\s+(?:rp|idr)\.?\s*\d+|transfer\s+to\b[^\n]{0,60}\b(?:successful|completed|(?:rp|idr)\.?\s*\d+)|you\s+(?:have\s+)?sent|sent\s+(?:rp|idr)\.?\s*\d+|debited|(?:has\s+been\s+|was\s+)?charged|charged\s+(?:rp|idr)\.?\s*\d+|purchase\b[^\n]{0,60}\b(?:successful|completed|confirmed))\b',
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

  /// Pola kata terpenggal akibat line-wrap notifikasi Android (misal: `GOREN- GAN` -> `GORENGAN`).
  static final RegExp _hyphenLineWrapRegex = RegExp(
    r'([A-Za-z])-\s+([A-Za-z])',
  );

  /// Pola preposisi khusus pengirim (`INCOME`) yang diprioritaskan lebih dulu (`dari` / `from`).
  static final RegExp _incomeSourcePrepositionRegex = RegExp(
    r'(?:^|[\s,(])\b(?:dari|from)\b\s+([A-Za-z0-9][^\n;!?]{1,80})',
    caseSensitive: false,
  );

  /// Pola preposisi untuk mengekstrak nama merchant atau pihak transaksi (ID & EN).
  /// Menggunakan word-boundary `\b` agar tidak memotong tengah kata seperti `total`/`auto`/`diterima`.
  static final RegExp _merchantPrepositionRegex = RegExp(
    r'(?:^|[\s,(])\b(?:merchant\s*:?|kepada|transfer\s+ke|bayar\s+ke|transfer\s+to|paid\s+to|payment\s+to|dari|from|di|ke|pada|to|at|for)\b\s+([A-Za-z0-9][^\n;!?]{1,80})',
    caseSensitive: false,
  );

  static const Set<String> _preservedUppercaseAcronyms = {
    'PT',
    'PT.',
    'CV',
    'CV.',
    'UD',
    'UD.',
    'RM',
    'RM.',
    'TBK',
    'QRIS',
    'BCA',
    'BRI',
    'BNI',
    'BSI',
    'BTN',
  };

  /// Mengekstrak informasi transaksi dari [packageName], [title], dan [body] di memori (RAM).
  ///
  /// Mengembalikan `null` apabila:
  /// - [packageName] tidak ada di [whitelistedPackages] (default [defaultWhitelistedPackages], case-insensitive)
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
    final lowerPkg = normalizedPackage.toLowerCase();
    final isWhitelisted = activeWhitelist.any(
      (item) => item.trim().toLowerCase() == lowerPkg,
    );
    if (!isWhitelisted) {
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

    // 1. OTP, Kredensial, Promo/Iklan, Pengingat/Belum Dibayar, & Frasa Nominal Marketing Guard mutlak
    if (_isSensitiveOrNonTransaction(combined)) {
      return null;
    }

    // 2. Deteksi tipe transaksi terkonfirmasi (INCOME vs EXPENSE); tolak jika tidak ada sinyal transaksi nyata
    final type = detectTransactionType(combined);
    if (type == null) {
      return null;
    }

    // 3. Ekstraksi nominal Rupiah murni int (tanpa double)
    final amount = extractAmount(combined);
    if (amount == null || amount <= 0) {
      return null;
    }

    // 4. Ekstraksi merchant / tujuan (prioritaskan body lalu title)
    final merchant =
        _extractMerchant(normalizedBody, transactionType: type) ??
            _extractMerchant(normalizedTitle, transactionType: type);

    // 5. Pemetaan akun berdasarkan packageName (case-insensitive)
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
      final suffixContext = text.substring(match.end);
      if (_nonTransactionAmountSuffixRegex.hasMatch(suffixContext)) {
        continue;
      }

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

  static bool _isSensitiveOrNonTransaction(String combined) {
    return _sensitiveRegex.hasMatch(combined) ||
        _promoOrMarketingRegex.hasMatch(combined) ||
        _nonCompletedOrReminderRegex.hasMatch(combined) ||
        _promoAmountPhraseRegex.hasMatch(combined);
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

  /// Mendeteksi tipe transaksi terkonfirmasi (`INCOME` atau `EXPENSE`).
  /// Mengembalikan `null` jika tidak ada kata kunci transaksi nyata (mencegah iklan lolos sebagai EXPENSE).
  static String? detectTransactionType(String text) {
    if (_incomeKeywordRegex.hasMatch(text)) {
      return 'INCOME';
    }
    if (_expenseKeywordRegex.hasMatch(text)) {
      return 'EXPENSE';
    }
    return null;
  }

  /// Memetakan [packageName] menjadi ID akun di `DatabaseSeeder` (case-insensitive).
  static String? mapPackageToAccountId({
    required String packageName,
    required String combinedText,
  }) {
    switch (packageName.trim().toLowerCase()) {
      case 'com.jago.digitalbanking':
        return 'account_bank_jago';
      case 'com.gojek.app':
        return 'account_gopay';
      case 'id.dana':
        return 'account_dana';
      case 'com.shopee.id':
        if (RegExp(r'\b(spaylater|paylater|shopee\s*paylater)\b',
                caseSensitive: false)
            .hasMatch(combinedText)) {
          return 'account_shopee_paylater';
        }
        return 'account_shopeepay';
      case 'id.co.bri.brimo':
        return 'account_brimo';
      case 'com.grabtaxi.passenger':
        return 'account_grab';
      case 'co.id.bankbsi.superapp':
        return 'account_bsi';
      case 'id.flip':
        return 'account_flip';
      default:
        return null;
    }
  }

  static String? _extractMerchant(
    String sourceText, {
    required String transactionType,
  }) {
    if (sourceText.isEmpty) return null;

    // 1. Gabungkan kata yang terpenggal line-wrap notifikasi Android (misal: GOREN- GAN -> GORENGAN)
    final unwrapped = sourceText.replaceAllMapped(
      _hyphenLineWrapRegex,
      (m) => '${m.group(1)}${m.group(2)}',
    );

    // 2. Jika transaksi INCOME, prioritaskan preposisi pengirim (`dari` / `from`) lebih dulu
    if (transactionType == 'INCOME') {
      final fromIncomeSource = _findFirstValidMerchant(
        unwrapped,
        _incomeSourcePrepositionRegex,
      );
      if (fromIncomeSource != null) {
        return fromIncomeSource;
      }
    }

    // 3. Evaluasi seluruh preposisi merchant (ID & EN)
    return _findFirstValidMerchant(unwrapped, _merchantPrepositionRegex);
  }

  static String? _findFirstValidMerchant(String text, RegExp regex) {
    for (final match in regex.allMatches(text)) {
      final rawCandidate = match.group(1)?.trim() ?? '';
      if (rawCandidate.isEmpty) continue;

      // Lewati konteks tanggal/waktu/metadata atau kata ganti penerima ("you"/"anda")
      if (RegExp(
        r'^(tanggal|pukul|jam|aplikasi|rekening\s+(?:anda|kamu|utama)|kantong\s+(?:utama|anda|kamu)|your\s+(?:account|pocket|wallet)|you\b|anda\b|kamu\b|\d{1,2}[/-]\d)',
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

    // 1. Potong pada `. ` yang diikuti klausa penutup bank / kalimat bantuan (tanpa memutus singkatan PT. / CV.)
    cleaned = cleaned.replaceFirst(
      RegExp(
        r'\.\s+(?:need\s+help|contact\s+tanya\s+jago|contact\b|hubungi\b|info\s+lebih\s+lanjut|info\b|sisa\s+saldo|saldo\b|balance\b|no\.?\s*ref\b|ref\b|id\b|terima\s+kasih|thank\s+you).*$',
        caseSensitive: false,
      ),
      '',
    );

    // 2. Potong pada titik akhir kalimat umum `. ` yang BUKAN singkatan badan usaha/gelar (PT., CV., UD., RM., TB., Dr., Jl., No.)
    cleaned = cleaned.replaceFirst(
      RegExp(
        r'(?<!\b(?:pt|cv|ud|rm|tb|pd|dr|ir|hj|jl|no|st|mt|ny|tn|co|inc|ltd))(?<!\b[a-z])\.\s+.*$',
        caseSensitive: false,
      ),
      '',
    );

    // 3. Potong sebelum klausa penutup bank / informasi nominal / saldo / alat bayar
    cleaned = cleaned.replaceFirst(
      RegExp(
        r'\s+(?:(?:rp|idr)\.?\s*\d|(?:need\s+help|contact\s+tanya\s+jago|contact|hubungi|info\s+lebih\s+lanjut|sisa\s+saldo|saldo\s+akhir|saldo|balance|no\.?\s*ref|ref\s*:|ref\s+id|id\s+transaksi|sebesar|senilai|nominal|dengan|menggunakan|melalui|via|untuk|pada\s+tanggal|pada\s+\d|telah|berhasil|sukses|diterima|using|with|on\s+\d|has\s+been|was\s+successful|successful|successfully)\b).*$',
        caseSensitive: false,
      ),
      '',
    );

    // 4. Potong pada delimiter vertikal / tanda kurung sisa
    cleaned = cleaned.replaceFirst(RegExp(r'\s*[|\[\]].*$'), '');

    // 5. Bersihkan kata penutup di ujung kalimat
    cleaned = cleaned.replaceAll(
      RegExp(
        r'\s*\b(?:berhasil|telah|sukses|diterima|successful|successfully|need\s+help|contact|hubungi|saldo|balance|ref|id)\b[\s.,!?:;\-]*$',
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

    // Abaikan kata umum atau kata ganti yang bukan nama merchant
    if (RegExp(
      r'^(aplikasi|akun|saldo|rekening|qris|transaksi|pembayaran|you|anda|kamu|your\s+account|your\s+pocket|balance|ref|id|contact|tanya\s+jago)$',
      caseSensitive: false,
    ).hasMatch(cleaned)) {
      return null;
    }

    // Normalisasi ALL-CAPS menjadi Title Case rapi (misal: ANEKA GORENGAN PUTRA TASI -> Aneka Gorengan Putra Tasi)
    cleaned = _formatMerchantTitleCase(cleaned);

    if (cleaned.length > 50) {
      cleaned = cleaned.substring(0, 50).trim();
    }

    return cleaned;
  }

  static String _formatMerchantTitleCase(String text) {
    if (text != text.toUpperCase() || text == text.toLowerCase()) {
      return text;
    }
    return text
        .split(' ')
        .map((word) {
          if (word.isEmpty) return word;
          final upper = word.toUpperCase();
          if (_preservedUppercaseAcronyms.contains(upper)) {
            return upper;
          }
          return word[0].toUpperCase() + word.substring(1).toLowerCase();
        })
        .join(' ');
  }
}
