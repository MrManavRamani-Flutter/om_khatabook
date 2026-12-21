import '../models/challan_entry.dart';

class PartyAgingRow {
  final String partyId;
  final String partyName;
  final double bucket0to30;
  final double bucket31to60;
  final double bucket61to90;
  final double bucket90Plus;

  const PartyAgingRow({
    required this.partyId,
    required this.partyName,
    required this.bucket0to30,
    required this.bucket31to60,
    required this.bucket61to90,
    required this.bucket90Plus,
  });

  double get totalPending =>
      bucket0to30 + bucket31to60 + bucket61to90 + bucket90Plus;
}

class DesignPerformanceStat {
  final String designNo;
  final double totalQty;
  final double totalRevenue;
  final int challanCount;

  const DesignPerformanceStat({
    required this.designNo,
    required this.totalQty,
    required this.totalRevenue,
    required this.challanCount,
  });
}

class OwnerConclusionReport {
  final double totalBilled;
  final double totalReceived;
  final double totalPending;
  final double collectionPercent;
  final int overdueCount;
  final double overdueAmount;
  final int overdue60PlusCount;
  final double overdue60PlusAmount;
  final int gstChallanCount;
  final double gstTotalAmount;
  final double gstTaxCollected;
  final int nonGstChallanCount;
  final double nonGstTotalAmount;
  final Map<String, double> gstPrefixTotals;
  final List<PartyAgingRow> partyAgingRows;
  final List<DesignPerformanceStat> topDesigns;
  final String? topRiskPartyName;
  final double topRiskPartyPending;
  final double cashbookBalance;
  final double netProfitLoss;

  const OwnerConclusionReport({
    required this.totalBilled,
    required this.totalReceived,
    required this.totalPending,
    required this.collectionPercent,
    required this.overdueCount,
    required this.overdueAmount,
    required this.overdue60PlusCount,
    required this.overdue60PlusAmount,
    required this.gstChallanCount,
    required this.gstTotalAmount,
    required this.gstTaxCollected,
    required this.nonGstChallanCount,
    required this.nonGstTotalAmount,
    required this.gstPrefixTotals,
    required this.partyAgingRows,
    required this.topDesigns,
    required this.topRiskPartyName,
    required this.topRiskPartyPending,
    required this.cashbookBalance,
    required this.netProfitLoss,
  });

  String get executiveHeadline {
    final pct = collectionPercent.toStringAsFixed(1);
    if (totalBilled <= 0) {
      return 'No active challan billing recorded yet.';
    }
    if (overdue60PlusCount > 0 && topRiskPartyName != null) {
      return 'Collection Efficiency: $pct% • $overdue60PlusCount challan(s) overdue > 60 days (Highest pending: $topRiskPartyName).';
    }
    if (overdueCount > 0) {
      return 'Collection Efficiency: $pct% • $overdueCount challan(s) past due date.';
    }
    return 'Healthy Collection: $pct% recovered with 0 overdue challans.';
  }
}

/// Single-pass pure Dart analytics & conclusion engine for owner decisions.
class OwnerConclusionEngine {
  static OwnerConclusionReport analyze({
    required List<ChallanEntry> challans,
    double cashbookBalance = 0.0,
    double netProfitLoss = 0.0,
    DateTime? asOfDate,
  }) {
    final now = asOfDate ?? DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    double totalBilled = 0;
    double totalReceived = 0;
    double totalPending = 0;
    int overdueCount = 0;
    double overdueAmount = 0;
    int overdue60PlusCount = 0;
    double overdue60PlusAmount = 0;

    int gstChallanCount = 0;
    double gstTotalAmount = 0;
    double gstTaxCollected = 0;
    int nonGstChallanCount = 0;
    double nonGstTotalAmount = 0;
    final gstPrefixTotals = <String, double>{};

    final partyBuckets = <String, _MutablePartyAging>{};
    final designStats = <String, _MutableDesignStat>{};

    for (final c in challans) {
      if (c.isDeleted) continue;

      final finalAmt = c.finalAmount;
      final received = c.paymentOption == PaymentOption.cheque
          ? (c.chequeDetails?.status == ChequeStatus.cleared ? finalAmt : 0.0)
          : c.paidAmount;
      final pending = c.remainingAmount;

      totalBilled += finalAmt;
      totalReceived += received;
      totalPending += pending;

      if (c.gstBillNo.trim().isNotEmpty || c.gstAmount > 0) {
        gstChallanCount++;
        gstTotalAmount += finalAmt;
        gstTaxCollected += c.gstAmount;
        final billNo = c.gstBillNo.trim().toUpperCase();
        for (final prefix in const ['JK', 'OM', 'MK', 'KK']) {
          if (billNo.startsWith(prefix)) {
            gstPrefixTotals[prefix] = (gstPrefixTotals[prefix] ?? 0) + finalAmt;
            break;
          }
        }
      } else {
        nonGstChallanCount++;
        nonGstTotalAmount += finalAmt;
      }

      if (pending > 0.01) {
        final cDay = DateTime(c.date.year, c.date.month, c.date.day);
        final ageDays = today.difference(cDay).inDays;
        final bucket = partyBuckets.putIfAbsent(
          c.partyId,
          () => _MutablePartyAging(c.partyId, c.partyName),
        );
        if (ageDays <= 30) {
          bucket.b0to30 += pending;
        } else if (ageDays <= 60) {
          bucket.b31to60 += pending;
        } else if (ageDays <= 90) {
          bucket.b61to90 += pending;
        } else {
          bucket.b90Plus += pending;
        }

        final due = c.paymentDueDate ?? c.date.add(const Duration(days: 60));
        final dueDay = DateTime(due.year, due.month, due.day);
        if (today.isAfter(dueDay)) {
          overdueCount++;
          overdueAmount += pending;
          if (today.difference(dueDay).inDays > 60) {
            overdue60PlusCount++;
            overdue60PlusAmount += pending;
          }
        }
      }

      for (final item in c.effectiveItems) {
        final dNo = item.designNo.trim();
        if (dNo.isEmpty) continue;
        final stat = designStats.putIfAbsent(dNo, () => _MutableDesignStat(dNo));
        stat.qty += item.qty;
        stat.revenue += item.amount > 0 ? item.amount : finalAmt;
        stat.challanCount++;
      }
    }

    final agingRows = partyBuckets.values
        .map(
          (b) => PartyAgingRow(
            partyId: b.partyId,
            partyName: b.partyName,
            bucket0to30: b.b0to30,
            bucket31to60: b.b31to60,
            bucket61to90: b.b61to90,
            bucket90Plus: b.b90Plus,
          ),
        )
        .toList()
      ..sort((a, b) => b.totalPending.compareTo(a.totalPending));

    final topDesigns = designStats.values
        .map(
          (d) => DesignPerformanceStat(
            designNo: d.designNo,
            totalQty: d.qty,
            totalRevenue: d.revenue,
            challanCount: d.challanCount,
          ),
        )
        .toList()
      ..sort((a, b) => b.totalRevenue.compareTo(a.totalRevenue));

    final collectionPct =
        totalBilled > 0 ? ((totalReceived / totalBilled) * 100).clamp(0.0, 100.0) : 0.0;

    return OwnerConclusionReport(
      totalBilled: totalBilled,
      totalReceived: totalReceived,
      totalPending: totalPending,
      collectionPercent: collectionPct,
      overdueCount: overdueCount,
      overdueAmount: overdueAmount,
      overdue60PlusCount: overdue60PlusCount,
      overdue60PlusAmount: overdue60PlusAmount,
      gstChallanCount: gstChallanCount,
      gstTotalAmount: gstTotalAmount,
      gstTaxCollected: gstTaxCollected,
      nonGstChallanCount: nonGstChallanCount,
      nonGstTotalAmount: nonGstTotalAmount,
      gstPrefixTotals: gstPrefixTotals,
      partyAgingRows: agingRows,
      topDesigns: topDesigns.take(5).toList(),
      topRiskPartyName: agingRows.isNotEmpty ? agingRows.first.partyName : null,
      topRiskPartyPending: agingRows.isNotEmpty ? agingRows.first.totalPending : 0.0,
      cashbookBalance: cashbookBalance,
      netProfitLoss: netProfitLoss,
    );
  }
}

class _MutablePartyAging {
  final String partyId;
  final String partyName;
  double b0to30 = 0;
  double b31to60 = 0;
  double b61to90 = 0;
  double b90Plus = 0;

  _MutablePartyAging(this.partyId, this.partyName);
}

class _MutableDesignStat {
  final String designNo;
  double qty = 0;
  double revenue = 0;
  int challanCount = 0;

  _MutableDesignStat(this.designNo);
}
