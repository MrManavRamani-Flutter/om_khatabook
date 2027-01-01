part of 'challan_provider.dart';

extension ChallanProviderPnlExt on ChallanProvider {
  List<String> get availableProfitLossMonths {
    final Set<String> months = {};
    final now = DateTime.now();
    months.add('${now.year}-${now.month.toString().padLeft(2, '0')}');

    for (var c in challans) {
      months.add('${c.date.year}-${c.date.month.toString().padLeft(2, '0')}');
    }
    for (var e in incomeExpenseEntries) {
      months.add('${e.date.year}-${e.date.month.toString().padLeft(2, '0')}');
    }

    final list = months.toList();
    list.sort((a, b) => b.compareTo(a)); // Newest first
    return list;
  }

  ProfitLossCalculation computeProfitLoss({
    Set<String>? selectedMonthKeys,
    String searchQuery = '',
  }) {
    final cleanQuery = searchQuery.trim().toLowerCase();

    // 1. Filter Expenses
    final expList = <IncomeExpenseEntry>[];
    for (var e in allExpenses) {
      if (selectedMonthKeys != null && selectedMonthKeys.isNotEmpty) {
        final key = '${e.date.year}-${e.date.month.toString().padLeft(2, '0')}';
        if (!selectedMonthKeys.contains(key)) continue;
      }
      if (cleanQuery.isNotEmpty) {
        final matchesPart = e.particular.toLowerCase().contains(cleanQuery);
        final matchesCat = e.category.toLowerCase().contains(cleanQuery);
        if (!matchesPart && !matchesCat) continue;
      }
      expList.add(e);
    }
    expList.sort((a, b) => b.date.compareTo(a.date));

    // 2. Filter Incomes (Challan collections from parties + custom incomes)
    final partyMap = <String, ({String displayName, double amount})>{};
    final partySummaryAcc = <String, ({String name, int count, double finalAmt, double recAmt, double pendAmt})>{};
    double challanPendingSum = 0.0;
    double challanReceivedSum = 0.0;
    for (var c in challans) {
      if (selectedMonthKeys != null && selectedMonthKeys.isNotEmpty) {
        final key = '${c.date.year}-${c.date.month.toString().padLeft(2, '0')}';
        if (!selectedMonthKeys.contains(key)) continue;
      }
      final pName = c.partyName.trim();
      final normKey = pName.toLowerCase();
      final isRealized = c.paymentOption == PaymentOption.cash ||
          c.chequeDetails?.status == ChequeStatus.cleared;
      final realizedAmt = isRealized ? c.paidAmount : 0.0;
      if (realizedAmt > 0) {
        challanReceivedSum += realizedAmt;
        final prev = partyMap[normKey];
        partyMap[normKey] = (
          displayName: prev?.displayName ?? pName,
          amount: (prev?.amount ?? 0.0) + realizedAmt,
        );
      }
      if (c.remainingAmount > 0) {
        challanPendingSum += c.remainingAmount;
      }

      if (cleanQuery.isEmpty || normKey.contains(cleanQuery)) {
        final prevS = partySummaryAcc[normKey];
        partySummaryAcc[normKey] = (
          name: prevS?.name ?? pName,
          count: (prevS?.count ?? 0) + 1,
          finalAmt: (prevS?.finalAmt ?? 0.0) + c.finalAmount,
          recAmt: (prevS?.recAmt ?? 0.0) + realizedAmt,
          pendAmt: (prevS?.pendAmt ?? 0.0) + c.remainingAmount,
        );
      }
    }

    final partySummaryList = partySummaryAcc.values
        .map(
          (v) => PartyChallanSummary(
            partyName: v.name,
            challanCount: v.count,
            finalAmount: v.finalAmt,
            receivedAmount: v.recAmt,
            pendingAmount: v.pendAmt,
          ),
        )
        .toList()
      ..sort((a, b) => b.finalAmount.compareTo(a.finalAmount));

    final incList = <IncomeExpenseEntry>[];
    partyMap.forEach((_, entry) {
      final partyName = entry.displayName;
      final amt = entry.amount;
      if (cleanQuery.isNotEmpty && !partyName.toLowerCase().contains(cleanQuery)) {
        return;
      }
      incList.add(IncomeExpenseEntry(
        id: 'party_inc_$partyName',
        type: EntryType.income,
        date: DateTime.now(),
        particular: partyName,
        amount: amt,
        category: 'Party Challan Collection',
        paymentMode: 'Ledger Collection',
        createdAt: DateTime.now(),
      ));
    });

    for (var e in allCustomIncomes) {
      if (selectedMonthKeys != null && selectedMonthKeys.isNotEmpty) {
        final key = '${e.date.year}-${e.date.month.toString().padLeft(2, '0')}';
        if (!selectedMonthKeys.contains(key)) continue;
      }
      if (cleanQuery.isNotEmpty) {
        final matchesPart = e.particular.toLowerCase().contains(cleanQuery);
        final matchesCat = e.category.toLowerCase().contains(cleanQuery);
        if (!matchesPart && !matchesCat) continue;
      }
      incList.add(e);
    }
    incList.sort((a, b) => b.amount.compareTo(a.amount));

    final totalExp = expList.fold(0.0, (sum, e) => sum + e.amount);
    final totalInc = incList.fold(0.0, (sum, e) => sum + e.amount);
    final net = totalInc - totalExp;

    return ProfitLossCalculation(
      expenses: expList,
      incomes: incList,
      totalExpenses: totalExp,
      totalIncome: totalInc,
      netAmount: net.abs(),
      isProfit: net >= 0,
      totalChallanReceived: challanReceivedSum,
      totalChallanPending: challanPendingSum,
      partyWiseSummary: partySummaryList,
    );
  }

  // --- REAL REGISTERED PARTIES (FROM NOTEBOOK REGISTER) ---










  /// Cleans up and upgrades existing local database records on startup or demand:
}
