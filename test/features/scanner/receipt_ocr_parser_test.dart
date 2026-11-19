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
  });
}
