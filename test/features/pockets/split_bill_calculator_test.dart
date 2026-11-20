import 'package:cerah/features/pockets/domain/split_bill_calculator.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const calculator = SplitBillCalculator();

  group('SplitBillCalculator — Mode A: Bagi Rata (calculateEqualSplit)', () {
    test('Lapangan futsal Rp 105.000 untuk 10 orang (aku ikut patungan)', () {
      final participants = [
        const SplitParticipantInput(id: 'p_me', name: 'Aku', isMe: true),
        for (var i = 1; i <= 9; i++)
          SplitParticipantInput(id: 'p_$i', name: 'Teman $i'),
      ];

      final result = calculator.calculateEqualSplit(
        totalAmount: 105000,
        participants: participants,
      );

      expect(result.grandTotal, equals(105000));
      expect(result.shares.length, equals(10));
      for (final share in result.shares) {
        expect(share.finalAmount, equals(10500));
      }
      expect(result.myShareAmount, equals(10500));
      expect(result.totalReceivableAmount, equals(94500));
      expect(
        result.myShareAmount + result.totalReceivableAmount,
        equals(result.grandTotal),
      );
    });

    test('Lapangan futsal Rp 105.000 untuk 10 orang (aku tidak ikut / murni nalangin)', () {
      final participants = [
        for (var i = 1; i <= 10; i++)
          SplitParticipantInput(id: 'p_$i', name: 'Teman $i'),
      ];

      final result = calculator.calculateEqualSplit(
        totalAmount: 105000,
        participants: participants,
      );

      expect(result.grandTotal, equals(105000));
      expect(result.myShareAmount, equals(0));
      expect(result.totalReceivableAmount, equals(105000));
      expect(
        result.shares.fold<int>(0, (sum, s) => sum + s.finalAmount),
        equals(105000),
      );
    });

    test('Pembagian tidak habis Rp 100.000 / 3 orang -> sisa modulo +Rp1 deterministik', () {
      const participants = [
        SplitParticipantInput(id: 'p1', name: 'Aku', isMe: true),
        SplitParticipantInput(id: 'p2', name: 'Budi'),
        SplitParticipantInput(id: 'p3', name: 'Citra'),
      ];

      final result = calculator.calculateEqualSplit(
        totalAmount: 100000,
        participants: participants,
      );

      expect(result.shares.map((s) => s.finalAmount).toList(), equals([33334, 33333, 33333]));
      expect(
        result.shares.fold<int>(0, (sum, s) => sum + s.finalAmount),
        equals(100000),
      );
      expect(result.myShareAmount, equals(33334));
      expect(result.totalReceivableAmount, equals(66666));
    });

    test('Pembagian tidak habis Rp 100.000 / 7 orang -> total tetap pas Rp 100.000', () {
      final participants = [
        for (var i = 1; i <= 7; i++)
          SplitParticipantInput(id: 'p_$i', name: 'Orang $i'),
      ];

      final result = calculator.calculateEqualSplit(
        totalAmount: 100000,
        participants: participants,
      );

      // 100000 ~/ 7 = 14285, sisa 5 -> 5 peserta awal dapat 14286, 2 peserta akhir 14285
      expect(
        result.shares.map((s) => s.finalAmount).toList(),
        equals([14286, 14286, 14286, 14286, 14286, 14285, 14285]),
      );
      expect(
        result.shares.fold<int>(0, (sum, s) => sum + s.finalAmount),
        equals(100000),
      );
    });
  });

  group('SplitBillCalculator — Mode B: Patungan Per Pesanan (calculateItemizedSplit)', () {
    const fourParticipants = [
      SplitParticipantInput(id: 'me', name: 'Aku', isMe: true),
      SplitParticipantInput(id: 'andi', name: 'Andi'),
      SplitParticipantInput(id: 'budi', name: 'Budi'),
      SplitParticipantInput(id: 'citra', name: 'Citra'),
    ];

    test('ShopeeFood 4 orang pesanan berbeda + ongkir + layanan + kemasan + voucher besar (Proporsional Penuh)', () {
      const items = [
        SplitItemInput(
          id: 'i1',
          name: 'Ayam Geprek Sambal Matah',
          price: 24000,
          qty: 1,
          assignedParticipantIds: ['me'],
        ),
        SplitItemInput(
          id: 'i2',
          name: 'Ayam Geprek Keju Mozarella',
          price: 29000,
          qty: 1,
          assignedParticipantIds: ['andi'],
        ),
        SplitItemInput(
          id: 'i3',
          name: 'Nasi Goreng Geprek Pedas',
          price: 27000,
          qty: 1,
          assignedParticipantIds: ['budi'],
        ),
        SplitItemInput(
          id: 'i4',
          name: 'Es Teh Manis',
          price: 10000,
          qty: 2,
          assignedParticipantIds: ['citra'],
        ),
      ];

      // Subtotal = 90.000
      // Fees = 12.000 (ongkir) + 4.000 (layanan) + 3.000 (kemasan) = 19.000
      // Discount = 34.000
      // GrandTotal = 90.000 + 19.000 - 34.000 = 75.000
      final result = calculator.calculateItemizedSplit(
        participants: fourParticipants,
        items: items,
        deliveryFee: 12000,
        serviceFee: 4000,
        packagingFee: 3000,
        discountAmount: 34000,
        rule: SplitAdjustmentRule.proportionalAll,
      );

      expect(result.itemsSubtotal, equals(90000));
      expect(result.totalFees, equals(19000));
      expect(result.totalDiscount, equals(34000));
      expect(result.grandTotal, equals(75000));

      final sumFinal = result.shares.fold<int>(0, (s, e) => s + e.finalAmount);
      expect(sumFinal, equals(75000), reason: 'Exact sum reconciliation wajib pas hingga Rp1');
      expect(result.myShareAmount + result.totalReceivableAmount, equals(75000));

      // Verifikasi proporsionalitas murni integer:
      // 24k * 75k / 90k = 20.000 tepat
      // 29k * 75k / 90k = 24.166,666... -> 24.167 (sisa terbesar 2/3)
      // 27k * 75k / 90k = 22.500 tepat
      // 10k * 75k / 90k = 8.333,333... -> 8.333 (sisa 1/3)
      // Total = 20.000 + 24.167 + 22.500 + 8.333 = 75.000!
      expect(result.shares[0].finalAmount, equals(20000));
      expect(result.shares[1].finalAmount, equals(24167));
      expect(result.shares[2].finalAmount, equals(22500));
      expect(result.shares[3].finalAmount, equals(8333));
      expect(result.myShareAmount, equals(20000));
      expect(result.totalReceivableAmount, equals(55000));
      expect(result.shares[3].itemSummary, equals('2x Es Teh Manis'));
    });

    test('ShopeeFood 4 orang dengan aturan Ongkir/Fee Rata & Diskon Proporsional', () {
      const items = [
        SplitItemInput(
          id: 'i1',
          name: 'Ayam Geprek',
          price: 24000,
          qty: 1,
          assignedParticipantIds: ['me'],
        ),
        SplitItemInput(
          id: 'i2',
          name: 'Ayam Keju',
          price: 29000,
          qty: 1,
          assignedParticipantIds: ['andi'],
        ),
        SplitItemInput(
          id: 'i3',
          name: 'Nasi Goreng',
          price: 27000,
          qty: 1,
          assignedParticipantIds: ['budi'],
        ),
        SplitItemInput(
          id: 'i4',
          name: 'Es Teh',
          price: 10000,
          qty: 2,
          assignedParticipantIds: ['citra'],
        ),
      ];

      final result = calculator.calculateItemizedSplit(
        participants: fourParticipants,
        items: items,
        deliveryFee: 12000,
        serviceFee: 4000,
        packagingFee: 3000,
        discountAmount: 34000,
        rule: SplitAdjustmentRule.equalFeesProportionalDiscount,
      );

      expect(result.grandTotal, equals(75000));
      // Total fees 19.000 / 4 = 4.750 tiap orang
      expect(result.shares.every((s) => s.feeShare == 4750), isTrue);
      // Total diskon 34.000 terdistribusi exact
      expect(
        result.shares.fold<int>(0, (s, e) => s + e.discountShare),
        equals(34000),
      );
      // Exact sum reconciliation
      expect(
        result.shares.fold<int>(0, (s, e) => s + e.finalAmount),
        equals(75000),
      );
      expect(result.shares.every((s) => s.finalAmount >= 0), isTrue);
    });

    test('Item di-share oleh 2 orang dengan nominal ganjil + item pribadi lain', () {
      const participants = [
        SplitParticipantInput(id: 'me', name: 'Aku', isMe: true),
        SplitParticipantInput(id: 'dina', name: 'Dina'),
      ];
      const items = [
        SplitItemInput(
          id: 'shared_1',
          name: 'Martabak Manis Spesial',
          price: 35001,
          qty: 1,
          assignedParticipantIds: ['me', 'dina'],
        ),
        SplitItemInput(
          id: 'dina_only',
          name: 'Es Kopi Susu',
          price: 18000,
          qty: 1,
          assignedParticipantIds: ['dina'],
        ),
      ];

      final result = calculator.calculateItemizedSplit(
        participants: participants,
        items: items,
        deliveryFee: 10000,
        discountAmount: 13001,
      );

      // Assigned items = 53.001, +10.000 -13.001 = 50.000
      expect(result.itemsSubtotal, equals(53001));
      expect(result.grandTotal, equals(50000));
      // Shared item split: me=17501, dina=17500 + 18000 = 35500
      expect(result.shares[0].itemsSubtotal, equals(17501));
      expect(result.shares[1].itemsSubtotal, equals(35500));
      expect(result.shares[0].itemSummary, contains('(1/2)'));
      expect(result.shares[1].itemSummary, contains('(1/2)'));
      expect(
        result.shares.fold<int>(0, (s, e) => s + e.finalAmount),
        equals(50000),
      );
      expect(result.myShareAmount + result.totalReceivableAmount, equals(50000));
    });

    test('Diskon lebih besar dari total item + biaya -> grandTotal clamp 0 & semua share 0', () {
      const participants = [
        SplitParticipantInput(id: 'me', name: 'Aku', isMe: true),
        SplitParticipantInput(id: 'eko', name: 'Eko'),
      ];
      const items = [
        SplitItemInput(
          id: 'i1',
          name: 'Bakso',
          price: 20000,
          assignedParticipantIds: ['me'],
        ),
        SplitItemInput(
          id: 'i2',
          name: 'Mie Ayam',
          price: 15000,
          assignedParticipantIds: ['eko'],
        ),
      ];

      final result = calculator.calculateItemizedSplit(
        participants: participants,
        items: items,
        deliveryFee: 5000,
        discountAmount: 50000,
      );

      expect(result.grandTotal, equals(0));
      expect(result.myShareAmount, equals(0));
      expect(result.totalReceivableAmount, equals(0));
      expect(result.shares.every((s) => s.finalAmount == 0), isTrue);
    });

    test('Mode Ongkir Rata + Diskon sangat besar men-clamp peserta negatif ke 0 dan tetap pas grandTotal', () {
      const participants = [
        SplitParticipantInput(id: 'a', name: 'A'),
        SplitParticipantInput(id: 'b', name: 'B'),
      ];
      const items = [
        SplitItemInput(
          id: 'i1',
          name: 'Paket Sultan',
          price: 50000,
          assignedParticipantIds: ['b'],
        ),
      ];

      // Subtotal A=0, B=50000; fees=4000 (rata: 2000/2000); discount=53000 (proporsional: A=0, B=53000)
      // Tentative: A=2000, B=-1000 -> grandTotal = 1000 -> reconciled: A=1000, B=0
      final result = calculator.calculateItemizedSplit(
        participants: participants,
        items: items,
        deliveryFee: 4000,
        discountAmount: 53000,
        rule: SplitAdjustmentRule.equalFeesProportionalDiscount,
      );

      expect(result.grandTotal, equals(1000));
      expect(result.shares.every((s) => s.finalAmount >= 0), isTrue);
      expect(
        result.shares.fold<int>(0, (s, e) => s + e.finalAmount),
        equals(1000),
      );
      expect(result.shares[0].finalAmount, equals(1000));
      expect(result.shares[1].finalAmount, equals(0));
    });
  });
}
