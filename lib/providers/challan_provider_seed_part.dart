part of 'challan_provider.dart';

extension ChallanProviderSeedExt on ChallanProvider {
  Future<void> _seedRealParties() async {
    final now = DateTime.now();
    _parties = [];
    for (int i = 0; i < ChallanProvider.initialPartyNames.length; i++) {
      _parties.add(
        Party(
          id: _uuid.v4(),
          name: ChallanProvider.initialPartyNames[i],
          phone: '',
          address: '',
          gstNumber: '',
          createdAt: now.subtract(
            Duration(minutes: (ChallanProvider.initialPartyNames.length - i) * 5),
          ),
        ),
      );
    }
    await _storage.saveParties(_parties);

    _challans = [];
    await _storage.saveChallans(_challans);

    _viewMode = LedgerViewMode.table;
    await _storage.setLedgerViewMode(LedgerViewMode.table.name);
  }

  Future<void> _cleanAndSeedRealParties() async {
    const dummyNames = {
      'ramesh patel & sons',
      'shreeji traders',
      'krishna textile mills',
    };
    _parties.removeWhere((p) => dummyNames.contains(p.name.trim().toLowerCase()));

    const dummyChallans = {
      'ch-2026-101',
      'ch-2026-098',
      'ch-2026-092',
      'ch-2026-085',
    };
    _challans.removeWhere((c) => dummyChallans.contains(c.challanNo.trim().toLowerCase()));

    final existingNames = _parties.map((p) => p.name.trim().toLowerCase()).toSet();
    final now = DateTime.now();
    final toAdd = <Party>[];
    for (int i = 0; i < ChallanProvider.initialPartyNames.length; i++) {
      final name = ChallanProvider.initialPartyNames[i];
      if (!existingNames.contains(name.toLowerCase())) {
        toAdd.add(
          Party(
            id: _uuid.v4(),
            name: name,
            phone: '',
            address: '',
            gstNumber: '',
            createdAt: now.subtract(
              Duration(minutes: (ChallanProvider.initialPartyNames.length - i) * 5),
            ),
          ),
        );
      }
    }
    _parties.addAll(toAdd);

    await _storage.saveParties(_parties);
    await _storage.saveChallans(_challans);

    _viewMode = LedgerViewMode.table;
    await _storage.setLedgerViewMode(LedgerViewMode.table.name);
  }

  List<ChallanEntry> findChallanDateAmountMatches(
    DateTime date,
    double amount, {
    String? excludeId,
  }) {
    if (amount <= 0) return const [];
    return _challans.where((c) {
      if (c.isDeleted) return false;
      if (excludeId != null && c.id == excludeId) return false;
      return c.date.year == date.year &&
          c.date.month == date.month &&
          c.date.day == date.day &&
          (c.finalAmount - amount).abs() < 0.01;
    }).toList();
  }

  List<CashBookEntry> findCashBookDateAmountMatches(
    DateTime date,
    double amount, {
    String? excludeId,
  }) {
    if (amount <= 0) return const [];
    return _cashBookEntries.where((e) {
      if (excludeId != null && e.id == excludeId) return false;
      return e.date.year == date.year &&
          e.date.month == date.month &&
          e.date.day == date.day &&
          (e.amount - amount).abs() < 0.01;
    }).toList();
  }

  List<IncomeExpenseEntry> findIncomeExpenseDateAmountMatches(
    DateTime date,
    double amount, {
    String? excludeId,
  }) {
    if (amount <= 0) return const [];
    return _incomeExpenseEntries.where((e) {
      if (excludeId != null && e.id == excludeId) return false;
      return e.date.year == date.year &&
          e.date.month == date.month &&
          e.date.day == date.day &&
          (e.amount - amount).abs() < 0.01;
    }).toList();
  }

  List<PaymentReceiveEntry> findPaymentReceiveDateAmountMatches(
    DateTime date,
    double amount, {
    String? excludeId,
  }) {
    if (amount <= 0) return const [];
    return _paymentReceiveEntries.where((e) {
      if (excludeId != null && e.id == excludeId) return false;
      return e.aavelDate.year == date.year &&
          e.aavelDate.month == date.month &&
          e.aavelDate.day == date.day &&
          ((e.billAmount - amount).abs() < 0.01 ||
              (e.gstTotalAmount - amount).abs() < 0.01);
    }).toList();
  }

  Future<
      ({
        int partiesRemoved,
        int challansRemoved,
        int incomeExpenseRemoved,
        int banksRemoved,
        int cashBookRemoved,
      })> cleanupAndUpgradeDatabase() async {
    int partiesRemoved = 0;
    int challansRemoved = 0;
    int incomeExpenseRemoved = 0;
    int banksRemoved = 0;
    int cashBookRemoved = 0;

    final dedupParties = <Party>[];
    final partyIdRemap = <String, String>{};
    bool partiesChanged = false;
    for (final p in _parties) {
      final normName = p.name.trim().toUpperCase();
      final idx = dedupParties.indexWhere(
        (x) => x.id == p.id || x.name.trim().toUpperCase() == normName,
      );
      if (idx == -1) {
        dedupParties.add(p);
        partyIdRemap[p.id] = p.id;
      } else {
        final kept = dedupParties[idx];
        partyIdRemap[p.id] = kept.id;
        if ((kept.phone.isEmpty && p.phone.isNotEmpty) ||
            (kept.address.isEmpty && p.address.isNotEmpty) ||
            (kept.gstNumber.isEmpty && p.gstNumber.isNotEmpty)) {
          dedupParties[idx] = kept.copyWith(
            phone: kept.phone.isEmpty ? p.phone : kept.phone,
            address: kept.address.isEmpty ? p.address : kept.address,
            gstNumber: kept.gstNumber.isEmpty ? p.gstNumber : kept.gstNumber,
          );
        }
        partiesRemoved++;
        partiesChanged = true;
      }
    }
    if (partiesChanged) {
      _parties = dedupParties;
      await _storage.saveParties(_parties);
    }

    final dedupChallans = <ChallanEntry>[];
    bool challansChanged = false;
    for (final rawC in _challans) {
      final mappedPid = partyIdRemap[rawC.partyId] ?? rawC.partyId;
      final c =
          mappedPid != rawC.partyId ? rawC.copyWith(partyId: mappedPid) : rawC;
      if (mappedPid != rawC.partyId) challansChanged = true;

      final idx = dedupChallans.indexWhere(
        (x) =>
            x.id == c.id ||
            ChallanProvider.isSameChallanContent(x, c) ||
            ChallanProvider.isSameChallanIdentity(x, c),
      );
      if (idx == -1) {
        dedupChallans.add(c);
      } else {
        dedupChallans[idx] = ChallanProvider._preferBetterChallan(dedupChallans[idx], c);
        challansRemoved++;
        challansChanged = true;
      }
    }
    if (challansChanged) {
      dedupChallans.sort((a, b) => b.date.compareTo(a.date));
      _challans = dedupChallans;
      await _storage.saveChallans(_challans);
    }

    final dedupIe = <IncomeExpenseEntry>[];
    bool ieChanged = false;
    for (final e in _incomeExpenseEntries) {
      final dup = dedupIe.any(
        (x) => x.id == e.id || ChallanProvider.isSameIncomeExpenseContent(x, e),
      );
      if (!dup) {
        dedupIe.add(e);
      } else {
        incomeExpenseRemoved++;
        ieChanged = true;
      }
    }
    if (ieChanged) {
      _incomeExpenseEntries = dedupIe;
      await _storage.saveIncomeExpenseEntries(_incomeExpenseEntries);
    }

    final dedupBanks = <BankAccount>[];
    bool banksChanged = false;
    for (final b in _bankAccounts) {
      final dup = dedupBanks.any(
        (x) =>
            x.id == b.id ||
            (x.bankName.trim().toLowerCase() ==
                    b.bankName.trim().toLowerCase() &&
                x.accountNumber.trim().toUpperCase() ==
                    b.accountNumber.trim().toUpperCase()),
      );
      if (!dup) {
        dedupBanks.add(b);
      } else {
        banksRemoved++;
        banksChanged = true;
      }
    }
    if (banksChanged) {
      _bankAccounts = dedupBanks;
      await _storage.saveBankAccounts(_bankAccounts);
    }

    final dedupCb = <CashBookEntry>[];
    bool cbChanged = false;
    for (final e in _cashBookEntries) {
      if (!_autoSyncCashToCashbook &&
          ChallanProvider.isAutoSyncedChallanCashEntry(e)) {
        cashBookRemoved++;
        cbChanged = true;
        continue;
      }
      final dupIdx = dedupCb.indexWhere(
        (x) => x.id == e.id || ChallanProvider.isSameCashBookContent(x, e),
      );
      if (dupIdx == -1) {
        dedupCb.add(e);
      } else {
        if (dedupCb[dupIdx].id.startsWith('demo_cb_') &&
            !e.id.startsWith('demo_cb_')) {
          dedupCb[dupIdx] = e;
        }
        cashBookRemoved++;
        cbChanged = true;
      }
    }
    if (cbChanged) {
      dedupCb.sort((a, b) => b.date.compareTo(a.date));
      _cashBookEntries = dedupCb;
      await _storage.saveCashBookEntries(_cashBookEntries);
    }

    return (
      partiesRemoved: partiesRemoved,
      challansRemoved: challansRemoved,
      incomeExpenseRemoved: incomeExpenseRemoved,
      banksRemoved: banksRemoved,
      cashBookRemoved: cashBookRemoved,
    );
  }
}

