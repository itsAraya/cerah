import 'package:cerah/features/notifications/domain/bank_notification_parser.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('BankNotificationParser — Whitelist & Security Guards', () {
    test('Menolak packageName di luar whitelist (termasuk com.bca) atau whitelist kosong',
        () {
      final nonWhitelisted = BankNotificationParser.parse(
        packageName: 'com.whatsapp',
        title: 'Budi',
        body: 'Transfer ke Tahu Walik Rp15.000 berhasil',
      );
      expect(nonWhitelisted, isNull);

      final removedBca = BankNotificationParser.parse(
        packageName: 'com.bca',
        title: 'myBCA Debit',
        body: 'Debit Rp75.000 di Warteg Bahari.',
      );
      expect(removedBca, isNull);

      final emptyWhitelist = BankNotificationParser.parse(
        packageName: 'com.jago.digitalBanking',
        title: 'Pembayaran QRIS',
        body: 'Pembayaran QRIS Rp15.000 di Tahu Walik berhasil.',
        whitelistedPackages: const <String>{},
      );
      expect(emptyWhitelist, isNull);
    });

    test('Menolak keras pesan OTP, kode verifikasi, PIN, password, dan promo',
        () {
      const rejectedSamples = [
        (
          'id.co.bri.brimo',
          'Kode Verifikasi BRImo',
          'Jangan berikan kode OTP 482910 kepada siapa pun. Transaksi Rp150.000.',
        ),
        (
          'com.jago.digitalBanking',
          'Verification Code',
          'Your verification code is 991822 for payment Rp50.000.',
        ),
        (
          'com.gojek.app',
          'Keamanan Akun',
          'Masukkan PIN transaksi kamu untuk membayar Rp25.000.',
        ),
        (
          'id.dana',
          'Kode Rahasia DANA',
          'Kode rahasia login Rp0 jangan berikan ke siapapun.',
        ),
        (
          'com.shopee.id',
          'Reset Password',
          'Password baru diminta untuk tagihan Rp100.000.',
        ),
        (
          'com.grabtaxi.passenger',
          'Promo GrabFood Hari Ini!',
          'Dapatkan promo cashback hingga Rp50.000 di kopi favoritmu!',
        ),
        (
          'id.flip',
          'Voucher Belanja',
          'Klaim voucher diskon Rp25.000 sebelum kehabisan.',
        ),
      ];

      for (final (pkg, title, body) in rejectedSamples) {
        final result = BankNotificationParser.parse(
          packageName: pkg,
          title: title,
          body: body,
        );
        expect(
          result,
          isNull,
          reason: 'Seharusnya menolak "$title | $body"',
        );
      }
    });
  });

  group('BankNotificationParser — Ekstraksi Bank, E-Wallet & Presisi int', () {
    test('Bank Jago QRIS -> account_bank_jago, EXPENSE, 15000, Tahu Walik', () {
      final result = BankNotificationParser.parse(
        packageName: 'com.jago.digitalBanking',
        title: 'Pembayaran QRIS Berhasil',
        body: 'Pembayaran QRIS Rp15.000 di Tahu Walik berhasil.',
      );

      expect(result, isNotNull);
      expect(result!.amount, equals(15000));
      expect(result.merchantOrNote, equals('Tahu Walik'));
      expect(result.suggestedAccountId, equals('account_bank_jago'));
      expect(result.type, equals('EXPENSE'));
    });

    test('GoPay -> account_gopay, EXPENSE, 22000, Kopi Susu (tidak terblokir kata PIN)', () {
      final result = BankNotificationParser.parse(
        packageName: 'com.gojek.app',
        title: 'GoPay',
        body: 'Kamu berhasil bayar Rp22.000 ke Kopi Susu Topping Boba dengan GoPay.',
      );

      expect(result, isNotNull);
      expect(result!.amount, equals(22000));
      expect(result.merchantOrNote, equals('Kopi Susu Topping Boba'));
      expect(result.suggestedAccountId, equals('account_gopay'));
      expect(result.type, equals('EXPENSE'));
    });

    test('DANA, BRImo BRI, Grab, BYOND by BSI, dan Flip didukung & terpetakan ke ID akun spesifik masing-masing',
        () {
      final dana = BankNotificationParser.parse(
        packageName: 'id.dana',
        title: 'Pembayaran DANA',
        body: 'Pembayaran sebesar Rp 35.000,- di Warung Mbak Yanti telah berhasil.',
      );
      expect(dana, isNotNull);
      expect(dana!.amount, equals(35000));
      expect(dana.merchantOrNote, equals('Warung Mbak Yanti'));
      expect(dana.suggestedAccountId, equals('account_dana'));
      expect(dana.type, equals('EXPENSE'));

      final brimo = BankNotificationParser.parse(
        packageName: 'id.co.bri.brimo',
        title: 'BRImo',
        body: 'Pembayaran QRIS Rp48.000 di Kedai Kopi Kenangan berhasil.',
      );
      expect(brimo, isNotNull);
      expect(brimo!.amount, equals(48000));
      expect(brimo.merchantOrNote, equals('Kedai Kopi Kenangan'));
      expect(brimo.suggestedAccountId, equals('account_brimo'));
      expect(brimo.type, equals('EXPENSE'));

      final grab = BankNotificationParser.parse(
        packageName: 'com.grabtaxi.passenger',
        title: 'Grab',
        body: 'Pembayaran Rp27.500 di GrabFood Ayam Geprek berhasil.',
      );
      expect(grab, isNotNull);
      expect(grab!.amount, equals(27500));
      expect(grab.merchantOrNote, equals('GrabFood Ayam Geprek'));
      expect(grab.suggestedAccountId, equals('account_grab'));
      expect(grab.type, equals('EXPENSE'));

      final byondBsi = BankNotificationParser.parse(
        packageName: 'co.id.bankbsi.superapp',
        title: 'BYOND by BSI',
        body: 'Transfer ke Kakak sebesar Rp200.000,00 berhasil.',
      );
      expect(byondBsi, isNotNull);
      expect(byondBsi!.amount, equals(200000));
      expect(byondBsi.merchantOrNote, equals('Kakak'));
      expect(byondBsi.suggestedAccountId, equals('account_bsi'));
      expect(byondBsi.type, equals('EXPENSE'));

      final flip = BankNotificationParser.parse(
        packageName: 'id.flip',
        title: 'Flip',
        body: 'Transfer ke Budi Santoso Rp150.000 berhasil.',
      );
      expect(flip, isNotNull);
      expect(flip!.amount, equals(150000));
      expect(flip.merchantOrNote, equals('Budi Santoso'));
      expect(flip.suggestedAccountId, equals('account_flip'));
      expect(flip.type, equals('EXPENSE'));
    });

    test('Shopee SPayLater -> account_shopee_paylater, sedangkan Shopee non-PayLater -> account_shopeepay',
        () {
      final spaylater = BankNotificationParser.parse(
        packageName: 'com.shopee.id',
        title: 'SPayLater',
        body: 'Pembelian Rp120.000 di Toko Elektronik menggunakan SPayLater berhasil.',
      );
      expect(spaylater, isNotNull);
      expect(spaylater!.amount, equals(120000));
      expect(spaylater.merchantOrNote, equals('Toko Elektronik'));
      expect(spaylater.suggestedAccountId, equals('account_shopee_paylater'));
      expect(spaylater.type, equals('EXPENSE'));

      final nonPaylater = BankNotificationParser.parse(
        packageName: 'com.shopee.id',
        title: 'ShopeePay',
        body: 'Pembayaran Rp45.000 di Toko Buku berhasil.',
      );
      expect(nonPaylater, isNotNull);
      expect(nonPaylater!.suggestedAccountId, equals('account_shopeepay'));
    });

    test('Deteksi INCOME untuk transfer masuk, top up berhasil, dan kredit', () {
      final transferMasuk = BankNotificationParser.parse(
        packageName: 'com.jago.digitalBanking',
        title: 'Uang Masuk',
        body: 'Transfer masuk Rp2.500.000,00 dari PT Cerah Nusantara berhasil diterima.',
      );

      expect(transferMasuk, isNotNull);
      expect(transferMasuk!.type, equals('INCOME'));
      expect(transferMasuk.amount, equals(2500000));
      expect(transferMasuk.merchantOrNote, equals('PT Cerah Nusantara'));
      expect(transferMasuk.suggestedAccountId, equals('account_bank_jago'));

      final topUp = BankNotificationParser.parse(
        packageName: 'com.gojek.app',
        title: 'Top Up GoPay',
        body: 'Top up berhasil sebesar IDR 150,000.00 dari Bank BRI.',
      );
      expect(topUp, isNotNull);
      expect(topUp!.type, equals('INCOME'));
      expect(topUp.amount, equals(150000));
      expect(topUp.merchantOrNote, equals('Bank BRI'));
      expect(topUp.suggestedAccountId, equals('account_gopay'));
    });

    test('Format nominal desimal ,00 / .00 / ,-, batas 12 digit, dan skip sisa saldo',
        () {
      expect(BankNotificationParser.extractAmount('Total Rp15.000'), equals(15000));
      expect(BankNotificationParser.extractAmount('Total Rp 15.000'), equals(15000));
      expect(
        BankNotificationParser.extractAmount('Nominal Rp15.000,00 berhasil'),
        equals(15000),
      );
      expect(
        BankNotificationParser.extractAmount('Amount IDR 25,000.00'),
        equals(25000),
      );
      expect(
        BankNotificationParser.extractAmount('Bayar Rp35.000,- di Kantin'),
        equals(35000),
      );

      // Mengabaikan nominal sisa saldo dan memilih nominal transaksi
      final withBalance = BankNotificationParser.parse(
        packageName: 'id.co.bri.brimo',
        title: 'BRImo Debit',
        body: 'Debit Rp75.000 di Warteg Bahari. Sisa saldo Rp1.500.000.',
      );
      expect(withBalance, isNotNull);
      expect(withBalance!.amount, equals(75000));
      expect(withBalance.merchantOrNote, equals('Warteg Bahari'));

      // Batas aman maksimal 12 digit
      expect(
        BankNotificationParser.extractAmount('Rp 999.999.999.999'),
        equals(999999999999),
      );
      expect(
        BankNotificationParser.extractAmount('Rp 1.000.000.000.000'),
        isNull,
      );
    });

    test(
      'Kasus Nyata Xiaomi 11T — Bank Jago English + Hyphen Line-Wrap + Call Center Number 1500 746',
      () {
        final result = BankNotificationParser.parse(
          packageName: 'com.jago.digitalBanking',
          title: 'Jago',
          body:
              'You have paid Rp 5.000 to ANEKA GOREN- GAN PUTRA TASI. Need help? Contact Tanya Jago at 1500 746.',
        );

        expect(result, isNotNull);
        expect(result!.amount, equals(5000));
        expect(result.type, equals('EXPENSE'));
        expect(result.suggestedAccountId, equals('account_bank_jago'));
        expect(result.merchantOrNote, equals('Aneka Gorengan Putra Tasi'));
      },
    );

    test(
      'Case-insensitive packageName whitelist, English INCOME prepositions (from vs to you), dan preservasi singkatan PT./CV.',
      () {
        // 1. Variasi kapitalisasi packageName tetap cocok dengan whitelist
        final lowerCasePkg = BankNotificationParser.parse(
          packageName: 'com.jago.digitalbanking',
          title: 'Jago',
          body: 'You have paid Rp 18.500 to Kopi Kenangan.',
        );
        expect(lowerCasePkg, isNotNull);
        expect(lowerCasePkg!.amount, equals(18500));
        expect(lowerCasePkg.type, equals('EXPENSE'));
        expect(lowerCasePkg.suggestedAccountId, equals('account_bank_jago'));
        expect(lowerCasePkg.merchantOrNote, equals('Kopi Kenangan'));

        // 2. INCOME bahasa Inggris memprioritaskan "from" sebelum "to you" dan tidak menangkap "you"
        final englishIncome = BankNotificationParser.parse(
          packageName: 'com.jago.digitalBanking',
          title: 'Incoming Transfer',
          body:
              'Rp 350.000 was transferred to you from PT. Maju Bersama. Need help? Contact Tanya Jago at 1500 746.',
        );
        expect(englishIncome, isNotNull);
        expect(englishIncome!.amount, equals(350000));
        expect(englishIncome.type, equals('INCOME'));
        expect(englishIncome.merchantOrNote, equals('PT. Maju Bersama'));

        // 3. Singkatan CV. pada ALL-CAPS tetap utuh dan di-format rapi
        final cvMerchant = BankNotificationParser.parse(
          packageName: 'com.gojek.app',
          title: 'GoPay Payment',
          body: 'Payment of Rp 42.000 at CV. SUMBER REJEKI was successful.',
        );
        expect(cvMerchant, isNotNull);
        expect(cvMerchant!.amount, equals(42000));
        expect(cvMerchant.type, equals('EXPENSE'));
        expect(cvMerchant.merchantOrNote, equals('CV. Sumber Rejeki'));
      },
    );
  });
}
