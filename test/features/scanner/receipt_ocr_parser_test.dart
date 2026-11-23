import 'dart:io';
import 'dart:ui' show Rect;

import 'package:cerah/features/scanner/data/ocr_engine.dart';
import 'package:cerah/features/scanner/data/receipt_ocr_service.dart';
import 'package:cerah/features/scanner/domain/receipt_ocr_parser.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ReceiptOcrParser — Pure Dart On-Device OCR Extraction', () {
    test(
      '1. Struk minimarket (Total + Tunai + Kembalian): memilih TOTAL, bukan TUNAI atau KEMBALI, dan mendeteksi akun Tunai',
      () {
        const rawText = '''
INDOMARET POINT SUDIRMAN
JL. JEND SUDIRMAN NO. 45
TELP: 021-5551234
19/11/2026 15:42 KASIR: RINA
--------------------------------
ROTI TAWAR KUPAS      1   16.500
SUSU UHT FULL CREAM   2   22.000
--------------------------------
HARGA JUAL                38.500
TOTAL                     38.500
TUNAI                     50.000
KEMBALI                   11.500
PPN DTP                    3.850
TERIMA KASIH
''';

        final result = ReceiptOcrParser.parse(rawText);

        expect(result.hasAmount, isTrue);
        expect(result.amount, equals(38500));
        expect(result.hasMerchant, isTrue);
        expect(result.merchantOrNote, equals('Indomaret Point Sudirman'));
        expect(result.suggestedAccountId, equals('account_tunai'));
        expect(result.detectedAccountLabel, equals('Tunai'));
      },
    );

    test(
      '2. Evaluasi exclusion sebelum Tier 1-3: mengabaikan TOTAL ITEM, TOTAL DISKON, dan TOTAL HEMAT pada struk minimarket',
      () {
        const rawText = '''
ALFAMART DIPONEGORO
NPWP: 01.234.567.8-901.000
19-11-2026 16:10
--------------------------------
KOPI KENANGANMANTAN 2X    18.000
MINYAK GORENG 2L          36.000
SNACK KENTANG             15.500
--------------------------------
TOTAL ITEM                     4
TOTAL DISKON               2.500
TOTAL BELANJA             67.000
TUNAI                    100.000
KEMBALIAN                 33.000
ANDA HEMAT                 5.000
TOTAL HEMAT                5.000
TOTAL POIN                   120
''';

        final result = ReceiptOcrParser.parse(rawText);

        expect(result.amount, equals(67000));
        expect(result.merchantOrNote, equals('Alfamart Diponegoro'));
        expect(result.suggestedAccountId, equals('account_tunai'));
      },
    );

    test(
      '3. Menangani format akhiran Rupiah khas Indonesia (Rp 35.000,- dan Rp 42.500.-) pada struk warung tanpa double',
      () {
        const rawText = '''
WARUNG MAKAN BU SRI
Jl. Kaliurang Km 5
1x Nasi Ayam Bakar    Rp 25.000,-
1x Es Jeruk           Rp 10.000,-
Jumlah Bayar:         Rp 35.000,-
Bayar Tunai:          Rp 50.000.-
Kembalian:            Rp 15.000,-
''';

        final result = ReceiptOcrParser.parse(rawText);

        expect(result.amount, equals(35000));
        expect(result.merchantOrNote, equals('Warung Makan Bu Sri'));
        expect(result.suggestedAccountId, equals('account_tunai'));
      },
    );

    test(
      '4. Screenshot bukti transfer Bank Jago dengan desimal ,00 dan .00: membuang 2 digit sen tanpa double.parse',
      () {
        const rawTextJago = '''
Bank Jago
Transaksi Berhasil
19 Nov 2026 • 14:20 WIB
ID Transaksi: 2026111988776655
Penerima
Tahu Walik Pak Eko
Bank Tujuan: BCA - 8810293847
Nominal
Rp 125.000,00
Biaya Admin
Rp 0,00
Total Transaksi
Rp125,000.00
Sumber Dana: Kantong Utama Jago
''';

        final result = ReceiptOcrParser.parse(rawTextJago);

        expect(result.amount, equals(125000));
        expect(result.merchantOrNote, equals('Tahu Walik Pak Eko'));
        expect(result.suggestedAccountId, equals('account_bank_jago'));
        expect(result.detectedAccountLabel, equals('Bank Jago'));
      },
    );

    test(
      '5. Screenshot pembayaran GoPay dan Shopee PayLater: mencocokkan ID akun sesuai DatabaseSeeder',
      () {
        const rawTextGopay = '''
GoPay
Pembayaran Berhasil
Merchant: Kopi Tuku Cipete
Waktu: 19/11/2026 09:15
No. Ref: GP99887766554433
Total Pembayaran
Rp 28.000
Metode Pembayaran: Saldo GoPay
''';

        final gopayResult = ReceiptOcrParser.parse(rawTextGopay);
        expect(gopayResult.amount, equals(28000));
        expect(gopayResult.merchantOrNote, equals('Kopi Tuku Cipete'));
        expect(gopayResult.suggestedAccountId, equals('account_gopay'));
        expect(gopayResult.detectedAccountLabel, equals('GoPay'));

        const rawTextSpayLater = '''
Rincian Pembayaran
Tujuan: Toko Buku Gramedia
Metode: Shopee PayLater (SPayLater)
Grand Total: Rp 145.000
''';

        final spayResult = ReceiptOcrParser.parse(rawTextSpayLater);
        expect(spayResult.amount, equals(145000));
        expect(spayResult.merchantOrNote, equals('Toko Buku Gramedia'));
        expect(
          spayResult.suggestedAccountId,
          equals('account_shopee_paylater'),
        );
        expect(spayResult.detectedAccountLabel, equals('Shopee PayLater'));
      },
    );

    test(
      '6. Teks kotor dengan tanggal, jam, nomor telepon, nomor referensi panjang, dan angka > 12 digit tidak salah tangkap',
      () {
        const rawTextNoisy = '''
BUKTI TRANSAKSI
Tanggal: 19/11/2026 16:45:12
Telp/WA: 081234567890
No. Rekening: 1234567890123456
Ref ID: 998877665544332211
Kepada: Laundromat Express
Sebesar: Rp 45.500
Saldo Akhir: Rp 2.500.000
''';

        final result = ReceiptOcrParser.parse(rawTextNoisy);

        expect(result.amount, equals(45500));
        expect(result.merchantOrNote, equals('Laundromat Express'));
        // Tidak ada petunjuk akun spesifik -> null (fallback ke default payment)
        expect(result.suggestedAccountId, isNull);
      },
    );

    test(
      '7. Teks kosong atau struk pudar tanpa nominal: mengembalikan amount null secara aman tanpa exception',
      () {
        expect(ReceiptOcrParser.parse('').hasAmount, isFalse);
        expect(ReceiptOcrParser.parse('   \n  ').amount, isNull);

        const fadedText = '''
APOTEK SEHAT SENTOSA
JL. MERDEKA NO. 10
TELP 081299887766
19/11/2026 10:15
TERIMA KASIH SEMOGA LEKAS SEMBUH
''';

        final fadedResult = ReceiptOcrParser.parse(fadedText);
        expect(fadedResult.hasAmount, isFalse);
        expect(fadedResult.amount, isNull);
        expect(fadedResult.hasMerchant, isTrue);
        expect(fadedResult.merchantOrNote, equals('Apotek Sehat Sentosa'));
      },
    );

    test(
      '8. Kasus Nyata #1 — Bukti Transfer ShopeePay: memilih Rp100.000, penerima ILHAM ADITYA PRATAMA (bukan Transfer From), payment hint ShopeePay',
      () {
        const shopeePayText = '''
Successful
Transfer From ARYA *******
Transfer To ILHAM ADITYA PRATAMA
Bank Mandiri: 1140032530217
Source of Fund ShopeePay Balance
Total Amount To Pay Rp100.000
Admin Fee Rp2.500 Free
Order SN 2611209988776655
Completed Time 20-11-2026 14:30
''';

        final result = ReceiptOcrParser.parse(shopeePayText);

        expect(result.amount, equals(100000));
        expect(result.merchantOrNote, isNotNull);
        expect(
          result.merchantOrNote!.toUpperCase(),
          contains('ILHAM ADITYA PRATAMA'),
        );
        expect(
          result.merchantOrNote!.toLowerCase(),
          isNot(contains('transfer from')),
        );
        expect(result.detectedPaymentSource, equals('ShopeePay'));
        expect(result.suggestedAccountId, equals('account_shopeepay'));
      },
    );

    test(
      '9. Kasus Nyata #2 — Struk Thermal Alfamart: memilih Total Belanja 11,400 (bukan Total Item 12,200), merchant ALFAMART TIYASAN SLEMAN (bukan Disc.), hint ShopeePay',
      () {
        const alfamartText = '''
ALFAMART TIYASAN SLEMAN
PT SUMBER ALFARIA TRIJAYA TBK
JL. TIYASAN NO 12 SLEMAN
--------------------------------
AQUA 600ML           1    4,000
ROTI COKLAT          1    8,200
Disc.                     -800
--------------------------------
Total Item 2             12,200
Total Disc.                 800
Total Belanja            11,400
CPM QRIS Shopeepay       11,400
Kembalian                     0
DPP: 10,991 PPN: 1,299
''';

        final result = ReceiptOcrParser.parse(alfamartText);

        expect(result.amount, equals(11400));
        expect(result.merchantOrNote, isNotNull);
        expect(
          result.merchantOrNote!.toUpperCase(),
          equals('ALFAMART TIYASAN SLEMAN'),
        );
        expect(result.merchantOrNote!.toLowerCase(), isNot(contains('disc')));
        expect(result.detectedPaymentSource, equals('ShopeePay'));
        expect(result.suggestedAccountId, equals('account_shopeepay'));
      },
    );

    test(
      '10. Kasus Nyata #3 — Struk Thermal Mechin Petshop (Diskon Member): memilih Grand Total Rp 29.450 (WAJIB bukan Subtotal 31.000), merchant MECHIN PETSHOP 4, hint Kartu Debit',
      () {
        const mechinText = '''
MECHIN PETSHOP 4
JL. KALIURANG KM 7 SLEMAN
TELP 081234567890
SALE TIME 20/11/2026 13:15
CASHIER: DINA
--------------------------------
CAT CHOIZE KITTEN TUNA 1KG 31.000
Subtotal 31.000
Disc% Member -1.550
Grand Total Rp 29.450
Kartu Debit Rp 29.450
''';

        final result = ReceiptOcrParser.parse(mechinText);

        expect(result.amount, equals(29450));
        expect(result.merchantOrNote, isNotNull);
        expect(
          result.merchantOrNote!.toUpperCase(),
          equals('MECHIN PETSHOP 4'),
        );
        expect(result.detectedPaymentSource, equals('Kartu Debit'));
        // Menyimpan kandidat alternatif termasuk 29.450 & 31.000 untuk 1-tap picker
        expect(result.candidateAmounts, containsAll([29450, 31000]));
        expect(result.candidateAmounts.first, equals(29450));
      },
    );

    test(
      '10B. Kasus Nyata #4 — Bukti Transfer ShopeePay 2-Baris & Logo Bank BCA: memilih Rp11.500 (mengabaikan banner 100RB) dan menggabungkan merchant Yoggy Efani Yancandra (BUKAN Bca)',
      () {
        const shopeePayTwoLineText = '''
Rp 11.500
Aplikasi ShopeePay | Kirim Uang | Dapat Koin s.d. 100RB
Transaction Status: Sent to Bank / Received by Recipient
Transfer Details
Transfer From       ARYA *******
Transfer To         [logo BCA] YOGGY EFANI
                    YANCANDRA
                    BCA: 2670416910
Transaction Time    22 Nov 2026, 00:05
Total Amount To Pay Rp11.500
''';

        final result = ReceiptOcrParser.parse(shopeePayTwoLineText);

        expect(result.amount, equals(11500));
        expect(result.merchantOrNote, equals('Yoggy Efani Yancandra'));
        expect(result.merchantOrNote!.toLowerCase(), isNot(equals('bca')));
        expect(result.detectedPaymentSource, equals('ShopeePay'));
        expect(result.suggestedAccountId, equals('account_shopeepay'));

        // Variasi OCR ketika logo BCA terbaca di baris sendiri di bawah/samping Transfer To,
        // diikuti 2 baris nama penerima (nameLineIdx + 1)
        const shopeePaySeparateBankLineText = '''
Rp 11.500
Aplikasi ShopeePay | Kirim Uang | Dapat Koin s.d. 100RB
Transaction Status: Sent to Bank / Received by Recipient
Transfer Details
Transfer From       ARYA *******
Transfer To         BCA
YOGGY EFANI
YANCANDRA
BCA: 2670416910
Transaction Time    22 Nov 2026, 00:05
Total Amount To Pay Rp11.500
''';

        final resultSeparate =
            ReceiptOcrParser.parse(shopeePaySeparateBankLineText);
        expect(resultSeparate.amount, equals(11500));
        expect(
          resultSeparate.merchantOrNote,
          equals('Yoggy Efani Yancandra'),
        );
        expect(resultSeparate.suggestedAccountId, equals('account_shopeepay'));
      },
    );

    test(
      '10C. Kasus Nyata #5 Xiaomi 11T — Bukti Transfer ShopeePay (Aplikasi S ShopeePay + J ARYA ANDREAN PRATAMA + Bank Jago tujuan): memilih Rp30.000, Arya Andrean Pratama, account_shopeepay',
      () {
        const shopeePayJagoTargetText = '''
Rp 30.000
Aplikasi S ShopeePay
Kirim Uang
Ke Bank, E-Wallet Lain & Sesama ShopeePay
Dapat Koin s.d. 100RB
Transaction Status
Sent to Bank
22 Nov 2026, 03:30
Received by Recipient
22 Nov 2026, 03:30
Transfer Details
Transfer From      ARYA *******
Transfer To        J ARYA ANDREAN PRATAMA
                   Bank Jago: 101428955249
Transaction Time   22 Nov 2026, 03:30
Total Amount To Pay Rp30.000
''';

        final result = ReceiptOcrParser.parse(shopeePayJagoTargetText);

        expect(result.amount, equals(30000));
        expect(result.merchantOrNote, equals('Arya Andrean Pratama'));
        expect(
          result.merchantOrNote!.toLowerCase(),
          isNot(contains('shopeepay')),
        );
        expect(result.suggestedAccountId, equals('account_shopeepay'));
        expect(result.detectedPaymentSource, equals('ShopeePay'));

        // Variasi prefix ikon logo OCR 1 karakter/simbol (`3 `, `• J `) & banner promo `O ShopeePay` / `© ShopeePay` / `Reward Claimed`
        const digitIconVariant = '''
Rp 30.000
O ShopeePay
Reward Claimed
Get Reward
Transfer To 3 ARYA ANDREAN PRATAMA
Bank Jago: 101428955249
Total Amount To Pay Rp30.000
''';
        final digitResult = ReceiptOcrParser.parse(digitIconVariant);
        expect(digitResult.amount, equals(30000));
        expect(digitResult.merchantOrNote, equals('Arya Andrean Pratama'));
        expect(digitResult.suggestedAccountId, equals('account_shopeepay'));

        const bulletIconVariant = '''
Rp 30.000
© ShopeePay
Transfer To • J ARYA ANDREAN PRATAMA
Bank Jago: 101428955249
Total Amount To Pay Rp30.000
''';
        final bulletResult = ReceiptOcrParser.parse(bulletIconVariant);
        expect(bulletResult.merchantOrNote, equals('Arya Andrean Pratama'));
        expect(bulletResult.suggestedAccountId, equals('account_shopeepay'));

        // Anti-regresi inisial bertitik: `M. Rizki Pratama` tidak boleh terpotong `M.`
        const dottedInitialVariant = '''
Rp 50.000
Aplikasi S ShopeePay
Transfer To M. Rizki Pratama
Bank Jago: 101428955249
Total Amount To Pay Rp50.000
''';
        final dottedResult = ReceiptOcrParser.parse(dottedInitialVariant);
        expect(dottedResult.merchantOrNote, equals('M. Rizki Pratama'));
        expect(dottedResult.suggestedAccountId, equals('account_shopeepay'));

        // Banner promo ShopeePay tanpa Transfer To tidak boleh salah dibaca sebagai merchant `S ShopeePay`
        const bannerOnlyText = '''
Rp 30.000
S ShopeePay
O ShopeePay
© ShopeePay
Kirim Uang
Dapat Koin s.d. 100RB
Reward Claimed
Get Reward
''';
        final bannerResult = ReceiptOcrParser.parse(bannerOnlyText);
        expect(bannerResult.merchantOrNote, isNull);
        expect(bannerResult.suggestedAccountId, equals('account_shopeepay'));
      },
    );

    test(
      '10D. Pemetaan sumber pembayaran OCR ke seluruh 10 akun DatabaseSeeder & anti-tertukar bank tujuan',
      () {
        const samples = <(String, String)>[
          (
            'DANA\nTujuan: Warung Bu Ani\nTotal Bayar Rp 25.000',
            'account_dana',
          ),
          (
            'BRImo\nTujuan: Toko Roti\nTotal Pembayaran Rp 40.000',
            'account_brimo',
          ),
          (
            'BYOND by BSI\nTujuan: Kantin Kampus\nTotal Transaksi Rp 18.000',
            'account_bsi',
          ),
          (
            'Grab\nMerchant: Ayam Geprek\nTotal Bayar Rp 32.000',
            'account_grab',
          ),
          (
            'Flip\nTujuan: Budi Santoso\nTotal Transfer Rp 150.000',
            'account_flip',
          ),
          // Bank Jago mengirim ke ShopeePay tujuan -> sumber dana tetap Bank Jago
          (
            'Bank Jago\nTransfer To ShopeePay\nShopeePay: 081234567890\nTotal Transaksi Rp 75.000',
            'account_bank_jago',
          ),
        ];

        for (final (text, expectedAccountId) in samples) {
          final parsed = ReceiptOcrParser.parse(text);
          expect(
            parsed.suggestedAccountId,
            equals(expectedAccountId),
            reason: 'Seharusnya memetakan "$text" ke $expectedAccountId',
          );
        }
      },
    );

    test(
      '11. Spatial Row-Aware Reconstruction menggabungkan kolom kiri & kanan 2-kolom berdasarkan boundingBox ke 1 baris visual utuh',
      () {
        // Simulasi output ML Kit yang memecah kolom kiri & kolom kanan ke blok terpisah
        const scrambledBoxes = [
          // Blok kolom kiri
          OcrTextLineBox(
            text: 'Transfer To',
            left: 20,
            top: 100,
            right: 160,
            bottom: 124,
          ),
          OcrTextLineBox(
            text: 'Source of Fund',
            left: 20,
            top: 150,
            right: 180,
            bottom: 174,
          ),
          OcrTextLineBox(
            text: 'Total Amount To Pay',
            left: 20,
            top: 200,
            right: 210,
            bottom: 224,
          ),
          OcrTextLineBox(
            text: 'Admin Fee',
            left: 20,
            top: 250,
            right: 140,
            bottom: 274,
          ),
          // Blok kolom kanan (sedikit bergeser vertikal dalam toleransi 0.6 * 24 = 14.4px)
          OcrTextLineBox(
            text: 'ILHAM ADITYA PRATAMA',
            left: 260,
            top: 104,
            right: 520,
            bottom: 128,
          ),
          OcrTextLineBox(
            text: 'ShopeePay Balance',
            left: 280,
            top: 148,
            right: 520,
            bottom: 172,
          ),
          OcrTextLineBox(
            text: 'Rp100.000',
            left: 360,
            top: 203,
            right: 520,
            bottom: 227,
          ),
          OcrTextLineBox(
            text: 'Rp2.500 Free',
            left: 340,
            top: 251,
            right: 520,
            bottom: 275,
          ),
        ];

        final reconstructed =
            ReceiptOcrService.reconstructVisualRows(scrambledBoxes);
        expect(
          reconstructed,
          equals(
            'Transfer To ILHAM ADITYA PRATAMA\n'
            'Source of Fund ShopeePay Balance\n'
            'Total Amount To Pay Rp100.000\n'
            'Admin Fee Rp2.500 Free',
          ),
        );

        final parsed = ReceiptOcrParser.parse(reconstructed);
        expect(parsed.amount, equals(100000));
        expect(
          parsed.merchantOrNote!.toUpperCase(),
          equals('ILHAM ADITYA PRATAMA'),
        );
        expect(parsed.detectedPaymentSource, equals('ShopeePay'));
      },
    );

    test(
      '12. FallbackOcrEngine otomatis beralih ke mesin cadangan saat primary tidak tersedia atau gagal inferensi',
      () async {
        final fallbackLines = [
          const OcrTextLine(
            text: 'ALFAMART TIYASAN SLEMAN',
            boundingBox: Rect.fromLTRB(10, 10, 260, 34),
          ),
          const OcrTextLine(
            text: 'Total Belanja',
            boundingBox: Rect.fromLTRB(10, 80, 140, 104),
          ),
          const OcrTextLine(
            text: '11,400',
            boundingBox: Rect.fromLTRB(200, 82, 260, 106),
          ),
        ];

        // Kasus A: Primary tidak tersedia (misal file .onnx belum dibundel)
        final unavailableFallback = FallbackOcrEngine(
          primary: _StubOcrEngine(available: false, lines: const []),
          fallback: _StubOcrEngine(available: true, lines: fallbackLines),
        );
        final resA = await unavailableFallback.recognizeLines('/tmp/dummy.jpg');
        expect(resA.length, equals(3));

        // Kasus B: Primary tersedia tetapi melempar exception saat inferensi
        final throwingFallback = FallbackOcrEngine(
          primary: _StubOcrEngine(
            available: true,
            shouldThrow: true,
            lines: const [],
          ),
          fallback: _StubOcrEngine(available: true, lines: fallbackLines),
        );
        final resB = await throwingFallback.recognizeLines('/tmp/dummy.jpg');
        expect(resB.length, equals(3));

        // Kasus C: PaddleOnnxOcrEngine pada non-Android mengembalikan false & empty list
        final desktopPaddle = PaddleOnnxOcrEngine(debugIsAndroidOverride: false);
        expect(await desktopPaddle.isAvailable(), isFalse);
        expect(await desktopPaddle.recognizeLines('/tmp/dummy.jpg'), isEmpty);

        // Kasus D: Engine default ReceiptOcrService langsung menggunakan MlKitOcrEngine
        expect(ReceiptOcrService.createDefaultEngine(), isA<MlKitOcrEngine>());
      },
    );

    test(
      '13. Strategi Dual-Pass menjalankan Pass 2 jika skor Pass 1 < 4, memilih skor tertinggi, dan WAJIB menghapus file cache temporer di finally',
      () async {
        final tempDir =
            Directory.systemTemp.createTempSync('cerah_dual_pass_');
        addTearDown(() {
          if (tempDir.existsSync()) {
            tempDir.deleteSync(recursive: true);
          }
        });

        final originalFile = File('${tempDir.path}/orig.png')
          ..writeAsBytesSync([1, 2, 3]);
        final prepFile = File('${tempDir.path}/cerah_ocr_prep_1.png')
          ..writeAsBytesSync([4, 5, 6]);

        final visitedPaths = <String>[];
        final dualPassEngine = _PathAwareStubOcrEngine((path) async {
          visitedPaths.add(path);
          if (path == prepFile.path) {
            // Pass 1 hanya terbaca merchant (skor = 1 < 4) -> wajib memicu Pass 2
            return const [
              OcrTextLine(
                text: 'ALFAMART TIYASAN SLEMAN',
                boundingBox: Rect.fromLTRB(10, 10, 260, 34),
              ),
            ];
          }
          // Pass 2 (gambar asli) terbaca lengkap (amount + merchant + paymentSource = skor 4)
          return const [
            OcrTextLine(
              text: 'ALFAMART TIYASAN SLEMAN',
              boundingBox: Rect.fromLTRB(10, 10, 260, 34),
            ),
            OcrTextLine(
              text: 'Total Belanja',
              boundingBox: Rect.fromLTRB(10, 80, 140, 104),
            ),
            OcrTextLine(
              text: '11,400',
              boundingBox: Rect.fromLTRB(200, 82, 260, 106),
            ),
            OcrTextLine(
              text: 'CPM QRIS Shopeepay 11,400',
              boundingBox: Rect.fromLTRB(10, 120, 260, 144),
            ),
          ];
        });

        final best = await ReceiptOcrService.recognizeAndParseImageFile(
          originalFile.path,
          engine: dualPassEngine,
          customPreprocessor: (_) async => prepFile,
        );

        expect(visitedPaths, equals([prepFile.path, originalFile.path]));
        expect(best.amount, equals(11400));
        expect(best.merchantOrNote!.toUpperCase(), equals('ALFAMART TIYASAN SLEMAN'));
        expect(best.detectedPaymentSource, equals('ShopeePay'));
        // File temporer hasil pre-processing wajib sudah dihapus di blok finally
        expect(prepFile.existsSync(), isFalse);
      },
    );
  });
}

class _StubOcrEngine implements OcrEngine {
  final bool available;
  final bool shouldThrow;
  final List<OcrTextLine> lines;

  const _StubOcrEngine({
    required this.available,
    required this.lines,
    this.shouldThrow = false,
  });

  @override
  String get engineName => 'StubOcr';

  @override
  Future<bool> isAvailable() async => available;

  @override
  Future<List<OcrTextLine>> recognizeLines(String imagePath) async {
    if (shouldThrow) {
      throw StateError('Simulated inference crash');
    }
    return lines;
  }
}

class _PathAwareStubOcrEngine implements OcrEngine {
  final Future<List<OcrTextLine>> Function(String imagePath) handler;

  const _PathAwareStubOcrEngine(this.handler);

  @override
  String get engineName => 'PathAwareStub';

  @override
  Future<bool> isAvailable() async => true;

  @override
  Future<List<OcrTextLine>> recognizeLines(String imagePath) =>
      handler(imagePath);
}
