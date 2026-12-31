import 'dart:math';

/// Aturan distribusi biaya tambahan (ongkir/layanan/kemasan/pajak) dan diskon/voucher
/// pada mode split bill per pesanan (ShopeeFood, GoFood, GrabFood, resto).
enum SplitAdjustmentRule {
  /// Default & paling adil untuk voucher ShopeeFood:
  /// Seluruh `netAdjustment = totalFees - totalDiscount` dibagi proporsional
  /// terhadap subtotal pesanan tiap peserta (murni integer + Largest Remainder).
  proportionalAll,

  /// Ongkir & biaya tambahan dibagi rata antar peserta, sedangkan diskon/voucher
  /// dibagi proporsional terhadap subtotal pesanan tiap peserta.
  equalFeesProportionalDiscount,
}

/// Cara pembagian diskon pada mode Nominal Custom di Split Bill.
enum SplitCustomDiscountMode {
  /// Total diskon dibagi rata berdasarkan jumlah peserta yang ikut split bill.
  equalPerPerson,

  /// Diskon dibagi proporsional sesuai harga normal pesanan masing-masing peserta.
  proportional,
}

class SplitParticipantInput {
  final String id;
  final String name;
  final bool isMe;

  const SplitParticipantInput({
    required this.id,
    required this.name,
    this.isMe = false,
  });

  SplitParticipantInput copyWith({
    String? id,
    String? name,
    bool? isMe,
  }) {
    return SplitParticipantInput(
      id: id ?? this.id,
      name: name ?? this.name,
      isMe: isMe ?? this.isMe,
    );
  }
}

class SplitItemInput {
  final String id;
  final String name;

  /// Harga total baris dalam Rupiah murni `int` (sesuai tampilan struk, mis.
  /// `2x Es Teh Manis 10.000` -> `qty: 2, price: 10000`).
  final int price;
  final int qty;

  /// Daftar ID peserta yang memesan / berbagi item ini (1 orang atau beberapa orang).
  final List<String> assignedParticipantIds;

  const SplitItemInput({
    required this.id,
    required this.name,
    required this.price,
    this.qty = 1,
    this.assignedParticipantIds = const [],
  });

  SplitItemInput copyWith({
    String? id,
    String? name,
    int? price,
    int? qty,
    List<String>? assignedParticipantIds,
  }) {
    return SplitItemInput(
      id: id ?? this.id,
      name: name ?? this.name,
      price: price ?? this.price,
      qty: qty ?? this.qty,
      assignedParticipantIds:
          assignedParticipantIds ?? this.assignedParticipantIds,
    );
  }
}

class ParticipantSplitShare {
  final String participantId;
  final String name;
  final bool isMe;
  final int itemsSubtotal;
  final int feeShare;
  final int discountShare;
  final int finalAmount;
  final String? itemSummary;

  const ParticipantSplitShare({
    required this.participantId,
    required this.name,
    required this.isMe,
    required this.itemsSubtotal,
    required this.feeShare,
    required this.discountShare,
    required this.finalAmount,
    this.itemSummary,
  });

  int get netAdjustment => finalAmount - itemsSubtotal;
}

class SplitBillResult {
  final int grandTotal;
  final int itemsSubtotal;
  final int totalFees;
  final int totalDiscount;
  final int myShareAmount;
  final int totalReceivableAmount;
  final List<ParticipantSplitShare> shares;
  final int unassignedItemsCount;
  final int unassignedItemsTotal;

  const SplitBillResult({
    required this.grandTotal,
    required this.itemsSubtotal,
    required this.totalFees,
    required this.totalDiscount,
    required this.myShareAmount,
    required this.totalReceivableAmount,
    required this.shares,
    this.unassignedItemsCount = 0,
    this.unassignedItemsTotal = 0,
  });

  bool get hasUnassignedItems => unassignedItemsCount > 0;
}

/// Engine perhitungan Split Bill 100% Pure Dart & 100% `int` Rupiah murni.
///
/// Dilarang menggunakan `double` atau `float` pada seluruh proses kalkulasi.
class SplitBillCalculator {
  const SplitBillCalculator();

  /// Menghitung nominal diskon (Rupiah murni `int`, nol `double`) dari [baseAmount].
  /// - Jika [isPercentage] true: `floor(baseAmount * clamp(rawValue, 0, 100) / 100)` via `BigInt`.
  /// - Jika [isPercentage] false: `clamp(rawValue, 0, baseAmount)`.
  int calculateDiscountAmount({
    required int baseAmount,
    required int rawValue,
    required bool isPercentage,
  }) {
    if (baseAmount <= 0 || rawValue <= 0) return 0;
    if (isPercentage) {
      final pct = rawValue.clamp(0, 100);
      return (BigInt.from(baseAmount) * BigInt.from(pct) ~/ BigInt.from(100))
          .toInt();
    }
    return min(baseAmount, rawValue);
  }

  /// Menghitung nominal bersih setelah diskon (`max(0, baseAmount - discountAmount)`).
  int calculateNetAmountAfterDiscount({
    required int baseAmount,
    required int rawValue,
    required bool isPercentage,
  }) {
    final discount = calculateDiscountAmount(
      baseAmount: baseAmount,
      rawValue: rawValue,
      isPercentage: isPercentage,
    );
    return max(0, baseAmount - discount);
  }

  /// Menghitung nominal diskon (Rupiah murni `int`) ketika user memasukkan
  /// **Total Akhir Setelah Diskon** (mis. total normal 150.000, total akhir 105.000 -> diskon 45.000).
  int calculateDiscountFromFinalTotal({
    required int baseAmount,
    required int finalTotalAfterDiscount,
  }) {
    if (baseAmount <= 0 || finalTotalAfterDiscount <= 0) return 0;
    if (finalTotalAfterDiscount >= baseAmount) return 0;
    return baseAmount - finalTotalAfterDiscount;
  }

  /// Membagi diskon [discountAmount] pada mode Nominal Custom (input harga normal
  /// tiap peserta) dengan 2 pilihan distribusi murni `int`/`BigInt`:
  /// - [SplitCustomDiscountMode.equalPerPerson]: diskon dibagi rata sesuai jumlah
  ///   peserta yang ikut split bill (dengan rekonsiliasi non-negatif bila penuh).
  /// - [SplitCustomDiscountMode.proportional]: diskon dibagi proporsional sesuai
  ///   harga normal tiap peserta (Largest Remainder).
  ///
  /// Bila [baseSubtotal] diberikan dan sebagian peserta belum diisi
  /// (`sum(rawShares) < baseSubtotal`), pratinjau live untuk peserta yang sudah
  /// diisi tetap dihitung akurat terhadap [baseSubtotal] / jumlah peserta agar
  /// harga tidak jatuh ke Rp 0 saat mengetik.
  SplitBillResult calculateCustomSplitWithDiscount({
    required List<SplitParticipantInput> participants,
    required Map<String, int> rawSharesByParticipantId,
    required int discountAmount,
    int? baseSubtotal,
    SplitCustomDiscountMode discountMode = SplitCustomDiscountMode.proportional,
  }) {
    if (participants.isEmpty) {
      return const SplitBillResult(
        grandTotal: 0,
        itemsSubtotal: 0,
        totalFees: 0,
        totalDiscount: 0,
        myShareAmount: 0,
        totalReceivableAmount: 0,
        shares: [],
      );
    }

    final weights = <int>[
      for (final p in participants)
        max(0, rawSharesByParticipantId[p.id] ?? 0),
    ];
    final enteredSubtotal = weights.fold<int>(0, (sum, w) => sum + w);
    final isPartialDraft =
        baseSubtotal != null && baseSubtotal > 0 && enteredSubtotal < baseSubtotal;
    final referenceSubtotal =
        isPartialDraft ? baseSubtotal : enteredSubtotal;
    final effectiveDiscount =
        referenceSubtotal <= 0 ? 0 : discountAmount.clamp(0, referenceSubtotal);

    late final List<int> finalAmounts;
    late final List<int> discountShares;

    if (effectiveDiscount == 0) {
      discountShares = List<int>.filled(participants.length, 0);
      finalAmounts = List<int>.from(weights);
    } else if (discountMode == SplitCustomDiscountMode.equalPerPerson) {
      final rawEqualDiscounts = _distributeEqually(
        totalToDistribute: effectiveDiscount,
        count: participants.length,
      );
      if (isPartialDraft) {
        finalAmounts = [
          for (var i = 0; i < participants.length; i++)
            weights[i] > 0 ? max(0, weights[i] - rawEqualDiscounts[i]) : 0,
        ];
        discountShares = [
          for (var i = 0; i < participants.length; i++)
            weights[i] > 0 ? weights[i] - finalAmounts[i] : 0,
        ];
      } else {
        final targetTotal = max(0, enteredSubtotal - effectiveDiscount);
        final tentative = [
          for (var i = 0; i < participants.length; i++)
            weights[i] - rawEqualDiscounts[i],
        ];
        finalAmounts = _reconcileNonNegative(
          tentative: tentative,
          targetTotal: targetTotal,
        );
        discountShares = [
          for (var i = 0; i < participants.length; i++)
            max(0, weights[i] - finalAmounts[i]),
        ];
      }
    } else {
      // Proportional mode
      if (isPartialDraft) {
        discountShares = [
          for (var i = 0; i < participants.length; i++)
            weights[i] > 0
                ? (BigInt.from(weights[i]) *
                        BigInt.from(effectiveDiscount) ~/
                        BigInt.from(referenceSubtotal))
                    .toInt()
                : 0,
        ];
        finalAmounts = [
          for (var i = 0; i < participants.length; i++)
            max(0, weights[i] - discountShares[i]),
        ];
      } else {
        discountShares = _distributeProportionally(
          totalToDistribute: effectiveDiscount,
          weights: weights,
        );
        finalAmounts = [
          for (var i = 0; i < participants.length; i++)
            max(0, weights[i] - min(weights[i], discountShares[i])),
        ];
      }
    }

    final shares = <ParticipantSplitShare>[];
    var myShare = 0;
    var totalReceivable = 0;
    var grandTotal = 0;

    for (var i = 0; i < participants.length; i++) {
      final p = participants[i];
      final raw = weights[i];
      final disc = discountShares[i];
      final finalAmt = finalAmounts[i];
      grandTotal += finalAmt;
      if (p.isMe) {
        myShare += finalAmt;
      } else {
        totalReceivable += finalAmt;
      }
      shares.add(
        ParticipantSplitShare(
          participantId: p.id,
          name: p.name,
          isMe: p.isMe,
          itemsSubtotal: raw,
          feeShare: 0,
          discountShare: disc,
          finalAmount: finalAmt,
        ),
      );
    }

    return SplitBillResult(
      grandTotal: grandTotal,
      itemsSubtotal: enteredSubtotal,
      totalFees: 0,
      totalDiscount: effectiveDiscount,
      myShareAmount: myShare,
      totalReceivableAmount: totalReceivable,
      shares: shares,
    );
  }

  /// Mode A — Bagi Rata (`calculateEqualSplit`).
  ///
  /// Menggunakan pembagian integer `total ~/ count` dan mendistribusikan sisa
  /// modulo (`total % count`) `+Rp1` ke peserta awal secara deterministik agar
  /// `SUM(all_shares) == totalAmount` persis hingga Rp1.
  ///
  /// Jika terdapat peserta dengan `isMe == true`, bagian tersebut masuk ke
  /// `myShareAmount` (pengeluaran pribadi), sedangkan total bagian peserta
  /// `!isMe` masuk ke `totalReceivableAmount` (piutang aktif teman).
  SplitBillResult calculateEqualSplit({
    required int totalAmount,
    required List<SplitParticipantInput> participants,
  }) {
    final safeTotal = max(0, totalAmount);
    if (participants.isEmpty) {
      return SplitBillResult(
        grandTotal: 0,
        itemsSubtotal: 0,
        totalFees: 0,
        totalDiscount: 0,
        myShareAmount: 0,
        totalReceivableAmount: 0,
        shares: const [],
      );
    }

    final distributed = _distributeEqually(
      totalToDistribute: safeTotal,
      count: participants.length,
    );

    final shares = <ParticipantSplitShare>[];
    var myShare = 0;
    var totalReceivable = 0;

    for (var i = 0; i < participants.length; i++) {
      final p = participants[i];
      final amount = distributed[i];
      if (p.isMe) {
        myShare += amount;
      } else {
        totalReceivable += amount;
      }
      shares.add(
        ParticipantSplitShare(
          participantId: p.id,
          name: p.name,
          isMe: p.isMe,
          itemsSubtotal: amount,
          feeShare: 0,
          discountShare: 0,
          finalAmount: amount,
        ),
      );
    }

    return SplitBillResult(
      grandTotal: safeTotal,
      itemsSubtotal: safeTotal,
      totalFees: 0,
      totalDiscount: 0,
      myShareAmount: myShare,
      totalReceivableAmount: totalReceivable,
      shares: shares,
    );
  }

  /// Mode B — Patungan Per Pesanan (`calculateItemizedSplit` — ShopeeFood / GoFood / Resto).
  ///
  /// - Mendukung 1 item dimiliki 1 orang atau dibagi (shared) oleh beberapa orang.
  /// - Mendukung biaya tambahan (`deliveryFee`, `serviceFee`, `packagingFee`, `tax`)
  ///   serta diskon/voucher (`discountAmount`), seluruhnya murni `int`.
  /// - Menjamin `grandTotal = max(0, sumAssignedItems + totalFees - discountAmount)`
  ///   dan `SUM(finalAmount) == grandTotal` (minimal `0` per orang) tanpa `double`.
  SplitBillResult calculateItemizedSplit({
    required List<SplitParticipantInput> participants,
    required List<SplitItemInput> items,
    int deliveryFee = 0,
    int serviceFee = 0,
    int packagingFee = 0,
    int tax = 0,
    int discountAmount = 0,
    SplitAdjustmentRule rule = SplitAdjustmentRule.proportionalAll,
  }) {
    final safeDelivery = max(0, deliveryFee);
    final safeService = max(0, serviceFee);
    final safePackaging = max(0, packagingFee);
    final safeTax = max(0, tax);
    final totalFees = safeDelivery + safeService + safePackaging + safeTax;
    final safeDiscount = max(0, discountAmount);

    if (participants.isEmpty) {
      final unassignedSum = items.fold<int>(0, (s, item) => s + max(0, item.price));
      return SplitBillResult(
        grandTotal: 0,
        itemsSubtotal: 0,
        totalFees: totalFees,
        totalDiscount: safeDiscount,
        myShareAmount: 0,
        totalReceivableAmount: 0,
        shares: const [],
        unassignedItemsCount: items.length,
        unassignedItemsTotal: unassignedSum,
      );
    }

    final participantIndexById = <String, int>{
      for (var i = 0; i < participants.length; i++) participants[i].id: i,
    };

    final subtotals = List<int>.filled(participants.length, 0);
    final itemLabelsByParticipant = List<List<String>>.generate(
      participants.length,
      (_) => <String>[],
    );

    var assignedItemsSubtotal = 0;
    var unassignedItemsCount = 0;
    var unassignedItemsTotal = 0;

    for (final item in items) {
      final safePrice = max(0, item.price);
      final safeQty = max(1, item.qty);

      // Kumpulkan peserta valid secara deterministik mengikuti urutan daftar peserta
      final validIndices = <int>[];
      final seen = <int>{};
      for (final pid in item.assignedParticipantIds) {
        final idx = participantIndexById[pid];
        if (idx != null && seen.add(idx)) {
          validIndices.add(idx);
        }
      }
      validIndices.sort();

      if (validIndices.isEmpty) {
        unassignedItemsCount += 1;
        unassignedItemsTotal += safePrice;
        continue;
      }

      assignedItemsSubtotal += safePrice;
      final splitPrices = _distributeEqually(
        totalToDistribute: safePrice,
        count: validIndices.length,
      );

      final qtyPrefix = safeQty > 1 ? '${safeQty}x ' : '';
      final shareSuffix =
          validIndices.length > 1 ? ' (1/${validIndices.length})' : '';
      final label = '$qtyPrefix${item.name.trim()}$shareSuffix';

      for (var k = 0; k < validIndices.length; k++) {
        final pIdx = validIndices[k];
        subtotals[pIdx] += splitPrices[k];
        if (label.trim().isNotEmpty) {
          itemLabelsByParticipant[pIdx].add(label);
        }
      }
    }

    final grandTotal = max(0, assignedItemsSubtotal + totalFees - safeDiscount);

    final List<int> feeShares;
    final List<int> discountShares;
    final List<int> finalAmounts;

    if (grandTotal == 0) {
      feeShares = List<int>.filled(participants.length, 0);
      discountShares = List<int>.filled(participants.length, 0);
      finalAmounts = List<int>.filled(participants.length, 0);
    } else if (rule == SplitAdjustmentRule.proportionalAll) {
      // Proporsional penuh:
      // subtotal_i + subtotal_i * (totalFees - safeDiscount) / assignedItemsSubtotal
      // == subtotal_i * grandTotal / assignedItemsSubtotal (>= 0 dan exact sum == grandTotal).
      feeShares = _distributeProportionally(
        totalToDistribute: totalFees,
        weights: subtotals,
      );
      discountShares = _distributeProportionally(
        totalToDistribute: safeDiscount,
        weights: subtotals,
      );
      finalAmounts = _distributeProportionally(
        totalToDistribute: grandTotal,
        weights: subtotals,
      );
    } else {
      // Aturan 2: Ongkir/Fee dibagi rata antar peserta, diskon dibagi proporsional subtotal.
      feeShares = _distributeEqually(
        totalToDistribute: totalFees,
        count: participants.length,
      );
      discountShares = _distributeProportionally(
        totalToDistribute: safeDiscount,
        weights: subtotals,
      );

      final tentative = List<int>.generate(
        participants.length,
        (i) => subtotals[i] + feeShares[i] - discountShares[i],
      );
      finalAmounts = _reconcileNonNegative(
        tentative: tentative,
        targetTotal: grandTotal,
      );
    }

    final shares = <ParticipantSplitShare>[];
    var myShare = 0;
    var totalReceivable = 0;

    for (var i = 0; i < participants.length; i++) {
      final p = participants[i];
      final finalAmt = finalAmounts[i];
      if (p.isMe) {
        myShare += finalAmt;
      } else {
        totalReceivable += finalAmt;
      }
      final labels = itemLabelsByParticipant[i];
      shares.add(
        ParticipantSplitShare(
          participantId: p.id,
          name: p.name,
          isMe: p.isMe,
          itemsSubtotal: subtotals[i],
          feeShare: feeShares[i],
          discountShare: discountShares[i],
          finalAmount: finalAmt,
          itemSummary: labels.isEmpty ? null : labels.join(', '),
        ),
      );
    }

    return SplitBillResult(
      grandTotal: grandTotal,
      itemsSubtotal: assignedItemsSubtotal,
      totalFees: totalFees,
      totalDiscount: safeDiscount,
      myShareAmount: myShare,
      totalReceivableAmount: totalReceivable,
      shares: shares,
      unassignedItemsCount: unassignedItemsCount,
      unassignedItemsTotal: unassignedItemsTotal,
    );
  }

  /// Pembagian rata murni integer: `total ~/ count` + `+1` sisa modulo ke awal.
  List<int> _distributeEqually({
    required int totalToDistribute,
    required int count,
  }) {
    if (count <= 0) return const [];
    final safeTotal = max(0, totalToDistribute);
    final base = safeTotal ~/ count;
    final remainder = safeTotal % count;
    return List<int>.generate(
      count,
      (index) => base + (index < remainder ? 1 : 0),
    );
  }

  /// Distribusi proporsional murni integer menggunakan Largest Remainder Reconciliation
  /// dengan perbandingan pecahan lewat perkalian silang integer (`BigInt`), nol `double`.
  List<int> _distributeProportionally({
    required int totalToDistribute,
    required List<int> weights,
  }) {
    final n = weights.length;
    if (n == 0) return const [];
    final safeTotal = max(0, totalToDistribute);
    if (safeTotal == 0) {
      return List<int>.filled(n, 0);
    }

    final safeWeights = weights.map((w) => max(0, w)).toList();
    final totalWeight = safeWeights.fold<BigInt>(
      BigInt.zero,
      (sum, w) => sum + BigInt.from(w),
    );

    if (totalWeight == BigInt.zero) {
      return _distributeEqually(totalToDistribute: safeTotal, count: n);
    }

    final bigTotal = BigInt.from(safeTotal);
    final quotients = List<int>.filled(n, 0);
    final remainders = List<BigInt>.filled(n, BigInt.zero);

    var sumQuotients = 0;
    for (var i = 0; i < n; i++) {
      final numerator = bigTotal * BigInt.from(safeWeights[i]);
      final q = (numerator ~/ totalWeight).toInt();
      final r = numerator % totalWeight;
      quotients[i] = q;
      remainders[i] = r;
      sumQuotients += q;
    }

    final leftover = safeTotal - sumQuotients;
    if (leftover > 0) {
      final order = List<int>.generate(n, (i) => i);
      order.sort((a, b) {
        // Perbandingan pecahan exact via perkalian silang integer (tanpa double):
        // (remainders[b] / totalWeight) vs (remainders[a] / totalWeight)
        final crossCmp = _compareFractions(
          remainders[b],
          totalWeight,
          remainders[a],
          totalWeight,
        );
        if (crossCmp != 0) return crossCmp;
        return a.compareTo(b);
      });
      for (var i = 0; i < leftover; i++) {
        quotients[order[i]] += 1;
      }
    }

    return quotients;
  }

  /// Menjamin setiap nilai akhir >= 0 dan `SUM(result) == targetTotal` secara murni integer.
  List<int> _reconcileNonNegative({
    required List<int> tentative,
    required int targetTotal,
  }) {
    final values = List<int>.from(tentative);
    if (targetTotal <= 0) {
      return List<int>.filled(values.length, 0);
    }

    // Jika ada peserta yang nilainya negatif akibat diskon sangat besar,
    // clamp ke 0 dan serap selisihnya secara proporsional dari peserta positif.
    while (values.any((v) => v < 0)) {
      var deficit = 0;
      for (var i = 0; i < values.length; i++) {
        if (values[i] < 0) {
          deficit += -values[i];
          values[i] = 0;
        }
      }
      if (deficit == 0) break;

      final positiveWeights = values.map((v) => v > 0 ? v : 0).toList();
      final totalPositive = positiveWeights.fold<int>(0, (s, w) => s + w);
      if (totalPositive <= 0) {
        return List<int>.filled(values.length, 0);
      }

      final reductions = _distributeProportionally(
        totalToDistribute: min(deficit, totalPositive),
        weights: positiveWeights,
      );
      for (var i = 0; i < values.length; i++) {
        values[i] -= reductions[i];
      }
    }

    // Rekonsiliasi akhir bila terdapat selisih terhadap targetTotal
    final currentSum = values.fold<int>(0, (s, v) => s + v);
    final diff = targetTotal - currentSum;
    if (diff > 0) {
      final additions = _distributeProportionally(
        totalToDistribute: diff,
        weights: values,
      );
      for (var i = 0; i < values.length; i++) {
        values[i] += additions[i];
      }
    } else if (diff < 0) {
      final reductions = _distributeProportionally(
        totalToDistribute: -diff,
        weights: values,
      );
      for (var i = 0; i < values.length; i++) {
        values[i] = max(0, values[i] - reductions[i]);
      }
    }

    return values;
  }

  /// Perbandingan dua pecahan `numA / denA` vs `numB / denB` murni integer via perkalian silang.
  int _compareFractions(BigInt numA, BigInt denA, BigInt numB, BigInt denB) {
    return (numA * denB).compareTo(numB * denA);
  }
}
