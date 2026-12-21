import '../models/challan_entry.dart';

/// Unified invoice / challan breakdown used by Forms, Bill View, PDF Export,
/// and Excel Export so every calculation stays 100% consistent.
class InvoiceCalculationBreakdown {
  final double grossChallanAmount;
  final double discountPercent;
  final double discountAmount;
  final double taxableValue;
  final double gstPercent;
  final double gstAmount;
  final bool hasGst;
  final double finalAmount;
  final double paidAmount;
  final double remainingDue;
  final double totalQty;

  const InvoiceCalculationBreakdown({
    required this.grossChallanAmount,
    required this.discountPercent,
    required this.discountAmount,
    required this.taxableValue,
    required this.gstPercent,
    required this.gstAmount,
    required this.hasGst,
    required this.finalAmount,
    required this.paidAmount,
    required this.remainingDue,
    required this.totalQty,
  });

  String get discountPercentLabel => discountPercent > 0
      ? '${discountPercent.toStringAsFixed(discountPercent % 1 == 0 ? 0 : 1)}%'
      : '0%';

  String get gstPercentLabel => gstPercent > 0
      ? '${gstPercent.toStringAsFixed(gstPercent % 1 == 0 ? 0 : 1)}%'
      : '0%';
}

/// Pure domain calculator for all Challan, Discount, GST, and Invoice totals.
class InvoiceCalculator {
  InvoiceCalculator._();

  /// Rounds positive amounts to the nearest whole rupee (`>= 0.50` -> ceil).
  static double roundHalfUp(double value) {
    if (value <= 0) return 0.0;
    final floored = value.floorToDouble();
    final frac = value - floored;
    return frac >= 0.5 - 1e-9 ? floored + 1.0 : floored;
  }

  static double computeDiscountAmount(double challanAmt, double discountPct) {
    if (challanAmt <= 0) return 0.0;
    final pct = discountPct.clamp(0.0, 100.0);
    if (pct <= 0) return 0.0;
    return roundHalfUp((challanAmt * pct) / 100.0);
  }

  static double computeTotalQty(ChallanEntry entry) {
    if (entry.items.length > 1) {
      return entry.effectiveItems.fold<double>(0.0, (s, it) => s + it.qty);
    }
    return entry.qty;
  }

  /// Computes a complete, legacy-compatible [InvoiceCalculationBreakdown]
  /// for [entry].
  static InvoiceCalculationBreakdown computeBreakdown(ChallanEntry entry) {
    final baseAmount =
        entry.finalAmount > 0 ? entry.finalAmount : entry.challanAmount;
    final gstAmount = entry.gstAmount;
    final hasGst = gstAmount > 0 || entry.gstBillNo.trim().isNotEmpty;

    final netAfterDiscount =
        (entry.challanAmount - entry.discountAmount).clamp(0.0, double.infinity);

    final finalAlreadyIncludesGst = hasGst &&
        gstAmount > 0 &&
        entry.finalAmount > gstAmount &&
        (entry.challanAmount <= 0 || entry.finalAmount > netAfterDiscount + 0.5) &&
        (entry.challanAmount > 0
            ? (entry.finalAmount - (netAfterDiscount + gstAmount)).abs() <
                (entry.finalAmount - netAfterDiscount).abs()
            : false);

    final taxableValue = finalAlreadyIncludesGst
        ? (entry.finalAmount - gstAmount).clamp(0.0, double.infinity)
        : baseAmount;

    final discPct = entry.discountPercent > 0
        ? entry.discountPercent
        : (entry.discountAmount > 0 && entry.challanAmount > 0
            ? (entry.discountAmount / entry.challanAmount) * 100.0
            : 0.0);

    final gstPct = (taxableValue > 0 && gstAmount > 0)
        ? (gstAmount / taxableValue) * 100.0
        : 0.0;

    final totalInvoiceAmount = finalAlreadyIncludesGst
        ? entry.finalAmount
        : taxableValue + (hasGst ? gstAmount : 0.0);

    final remainingDue =
        (totalInvoiceAmount - entry.paidAmount).clamp(0.0, double.infinity);

    return InvoiceCalculationBreakdown(
      grossChallanAmount: entry.challanAmount,
      discountPercent: discPct,
      discountAmount: entry.discountAmount,
      taxableValue: taxableValue,
      gstPercent: gstPct,
      gstAmount: gstAmount,
      hasGst: hasGst,
      finalAmount: totalInvoiceAmount,
      paidAmount: entry.paidAmount,
      remainingDue: remainingDue,
      totalQty: computeTotalQty(entry),
    );
  }
}

