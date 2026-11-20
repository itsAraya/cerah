import 'package:cerah/features/scanner/domain/itemized_receipt_parser.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ItemizedReceiptParser — ShopeeFood / GoFood / Resto OCR Parser', () {
    test('Mengekstrak struk contoh ShopeeFood lengkap (item, ongkir, layanan, kemasan, diskon -Rp, total)', () {
      final result = ItemizedReceiptParser.parse(
        ItemizedReceiptParser.sampleShopeeFoodReceipt,
      );

      expect(result.merchantName, equals('Ayam Geprek Bensu - Tebet'));
      expect(result.items.length, equals(4));
      expect(
        result.items[0],
        equals(
          const ParsedReceiptItem(
            name: 'Ayam Geprek Sambal Matah',
            qty: 1,
            price: 24000,
          ),
        ),
      );
      expect(
        result.items[1],
        equals(
          const ParsedReceiptItem(
            name: 'Ayam Geprek Keju Mozarella',
            qty: 1,
            price: 29000,
          ),
        ),
      );
      expect(
        result.items[2],
        equals(
          const ParsedReceiptItem(
            name: 'Nasi Goreng Geprek Pedas',
            qty: 1,
            price: 27000,
          ),
        ),
      );
      expect(
        result.items[3],
        equals(
          const ParsedReceiptItem(
            name: 'Es Teh Manis',
            qty: 2,
            price: 10000,
          ),
        ),
      );

      expect(result.itemsSubtotal, equals(90000));
      expect(result.deliveryFee, equals(12000));
      expect(result.serviceFee, equals(4000));
      expect(result.packagingFee, equals(3000));
      expect(result.taxAmount, equals(0));
      // 18.000 + 10.000 + 6.000 = 34.000
      expect(result.discountAmount, equals(34000));
      expect(result.detectedGrandTotal, equals(75000));
      expect(result.computedGrandTotal, equals(75000));
      expect(result.suggestedAccountId, equals('account_bank_jago'));
    });

    test('Menangani format OCR multi-line (nama item/label dan harga terpisah baris) + pajak PB1 + teks kotor', () {
      const messyReceipt = '''
GoFood
Sate Taichan Senayan
Order ID: GF9988776655
Jl. Asia Afrika No. 12
081234567890
19/11/2026 19:45 WIB
========================
1x Sate Taichan Dada
Rp 32.000
2x Lontong
Rp 12.000
Es Jeruk Nipis 1 11.000
------------------------
Biaya Pengiriman
Rp 15.000
Biaya Aplikasi
Rp 5.000
PB1 10% Rp 5.500
Voucher Promo GoFood
-Rp 20.000
Potongan Ongkir -Rp 5.000
Total Pembayaran
Rp 55.500
Pesan Lagi
Beri Nilai
''';

      final result = ItemizedReceiptParser.parse(messyReceipt);

      expect(result.merchantName, equals('Sate Taichan Senayan'));
      expect(result.items.length, equals(3));
      expect(
        result.items[0],
        equals(const ParsedReceiptItem(name: 'Sate Taichan Dada', qty: 1, price: 32000)),
      );
      expect(
        result.items[1],
        equals(const ParsedReceiptItem(name: 'Lontong', qty: 2, price: 12000)),
      );
      expect(
        result.items[2],
        equals(const ParsedReceiptItem(name: 'Es Jeruk Nipis', qty: 1, price: 11000)),
      );

      expect(result.deliveryFee, equals(15000));
      expect(result.serviceFee, equals(5000));
      expect(result.taxAmount, equals(5500));
      expect(result.discountAmount, equals(25000));
      expect(result.detectedGrandTotal, equals(55500));
      expect(result.computedGrandTotal, equals(55500));
    });

    test('Mengembalikan hasil kosong yang aman untuk teks kosong atau teks noise tanpa harga', () {
      final emptyResult = ItemizedReceiptParser.parse('   \n  ');
      expect(emptyResult.hasItems, isFalse);
      expect(emptyResult.itemsSubtotal, equals(0));
      expect(emptyResult.discountAmount, equals(0));

      final noiseResult = ItemizedReceiptParser.parse('''
Terima kasih telah memesan
No. Pesanan: ABC123456789
081299887766
Pesan Lagi
''');
      expect(noiseResult.hasItems, isFalse);
      expect(noiseResult.totalFees, equals(0));
    });
  });
}
