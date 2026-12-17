import '../../models/challan_entry.dart';

/// Pre-computed aggregate statistics for a single commercial Party.
class PartyLedgerStats {
  final double totalBilled;
  final double totalDue;
  final int challanCount;

  const PartyLedgerStats({
    this.totalBilled = 0.0,
    this.totalDue = 0.0,
    this.challanCount = 0,
  });

  /// Aggregates all active challans in a single O(C) pass keyed by `partyId`.
  static Map<String, PartyLedgerStats> computeMap(List<ChallanEntry> challans) {
    final map = <String, _MutableStats>{};
    for (final c in challans) {
      final bucket = map.putIfAbsent(c.partyId, () => _MutableStats());
      bucket.billed += c.finalAmount;
      bucket.count++;
      if (c.paymentOption == PaymentOption.cash) {
        bucket.due += c.remainingAmount;
      } else if (c.chequeDetails?.status != ChequeStatus.cleared) {
        bucket.due += c.finalAmount;
      }
    }
    return map.map(
      (k, v) => MapEntry(
        k,
        PartyLedgerStats(
          totalBilled: v.billed,
          totalDue: v.due,
          challanCount: v.count,
        ),
      ),
    );
  }
}

class _MutableStats {
  double billed = 0.0;
  double due = 0.0;
  int count = 0;
}

