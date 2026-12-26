part of 'challan_provider.dart';

extension ChallanProviderAnalyticsExt on ChallanProvider {
  // --- PROFIT & LOSS / INCOME & EXPENSES ---
  List<IncomeExpenseEntry> get incomeExpenseEntries =>
      _incomeExpenseEntries.where((e) => !e.isDeleted).toList();

  List<IncomeExpenseEntry> get allExpenses =>
      incomeExpenseEntries.where((e) => e.isExpense).toList();

  List<IncomeExpenseEntry> get allCustomIncomes =>
      incomeExpenseEntries.where((e) => e.isIncome).toList();

  Future<void> addIncomeExpenseEntry(IncomeExpenseEntry entry) async {
    _incomeExpenseEntries.insert(0, entry);
    await _storage.saveIncomeExpenseEntries(_incomeExpenseEntries);
    await logAction(
      action: AuditAction.create,
      entityType: AuditEntityType.challan,
      entityId: entry.id,
      entityTitle: '${entry.type.name.toUpperCase()}: ${entry.particular}',
      performedBy: 'OM MAVTAR',
      userRole: 'MASTER',
      description: 'Added ${entry.type.name} entry: ${entry.particular} (${Formatters.currency(entry.amount)})',
    );
    notifyListeners();
  }

  Future<void> updateIncomeExpenseEntry(IncomeExpenseEntry updated) async {
    final idx = _incomeExpenseEntries.indexWhere((e) => e.id == updated.id);
    if (idx != -1) {
      _incomeExpenseEntries[idx] = updated;
      await _storage.saveIncomeExpenseEntries(_incomeExpenseEntries);
      await logAction(
        action: AuditAction.update,
        entityType: AuditEntityType.challan,
        entityId: updated.id,
        entityTitle: '${updated.type.name.toUpperCase()}: ${updated.particular}',
        performedBy: 'OM MAVTAR',
        userRole: 'MASTER',
        description: 'Updated ${updated.type.name} entry: ${updated.particular} (${Formatters.currency(updated.amount)})',
      );
      notifyListeners();
    }
  }

  Future<void> deleteIncomeExpenseEntry(String id) async {
    final idx = _incomeExpenseEntries.indexWhere((e) => e.id == id);
    if (idx != -1) {
      final removed = _incomeExpenseEntries[idx];
      _incomeExpenseEntries.removeAt(idx);
      await _storage.saveIncomeExpenseEntries(_incomeExpenseEntries);
      await logAction(
        action: AuditAction.permanentDelete,
        entityType: AuditEntityType.challan,
        entityId: removed.id,
        entityTitle: '${removed.type.name.toUpperCase()}: ${removed.particular}',
        performedBy: 'OM MAVTAR',
        userRole: 'MASTER',
        description: 'Deleted ${removed.type.name} entry: ${removed.particular}',
      );
      notifyListeners();
    }
  }

  // --- LEDGER CATEGORY ITEMS (EXPENSES & INCOME PRESETS) ---
  List<LedgerCategoryItem> get ledgerCategoryItems =>
      List.unmodifiable(_ledgerCategoryItems);

  List<LedgerCategoryItem> get expenseCategoryItems =>
      _ledgerCategoryItems.where((i) => i.isExpense).toList();

  List<LedgerCategoryItem> get incomeCategoryItems =>
      _ledgerCategoryItems.where((i) => i.isIncome).toList();

  // --- CASH BOOK (GREEN-RED LEDGER) ---
  List<CashBookEntry> get cashBookEntries => List.unmodifiable(_cashBookEntries);
  List<String> get cashBookSections => List.unmodifiable(_cashBookSections);

  List<CashBookSectionSummary> get cashBookSectionSummaries {
    final map = <String, _MutableSectionAcc>{};
    for (final sec in _cashBookSections) {
      map[sec] = _MutableSectionAcc(sec);
    }
    for (final e in _cashBookEntries) {
      final sec = e.effectiveSection;
      final acc = map.putIfAbsent(sec, () => _MutableSectionAcc(sec));
      acc.count++;
      if (e.isCashIn) {
        acc.totalIn += e.amount;
        if (acc.firstIn == null || e.date.isBefore(acc.firstIn!)) {
          acc.firstIn = e.date;
        }
        if (acc.lastInEntry == null ||
            e.date.isAfter(acc.lastInEntry!.date) ||
            (e.date.isAtSameMomentAs(acc.lastInEntry!.date) &&
                e.createdAt.isAfter(acc.lastInEntry!.createdAt))) {
          acc.lastInEntry = e;
        }
      } else {
        acc.totalOut += e.amount;
        if (acc.lastOut == null || e.date.isAfter(acc.lastOut!)) {
          acc.lastOut = e.date;
        }
        if (acc.lastOutEntry == null ||
            e.date.isAfter(acc.lastOutEntry!.date) ||
            (e.date.isAtSameMomentAs(acc.lastOutEntry!.date) &&
                e.createdAt.isAfter(acc.lastOutEntry!.createdAt))) {
          acc.lastOutEntry = e;
        }
      }
    }
    return map.values
        .map(
          (a) => CashBookSectionSummary(
            sectionName: a.name,
            totalIn: a.totalIn,
            totalOut: a.totalOut,
            firstInDate: a.firstIn,
            lastOutDate: a.lastOut,
            lastInEntry: a.lastInEntry,
            lastOutEntry: a.lastOutEntry,
            entryCount: a.count,
          ),
        )
        .toList();
  }

  /// Loads realistic dummy data across 3 Cash Book sections (MAIN CASH, FACTORY, HOME)
  /// without duplicating entries if already present.
  Future<int> loadDummyCashBookData() async {
    final samples = <CashBookEntry>[
      CashBookEntry(
        id: 'demo_cb_main_in_1',
        type: CashBookType.cashIn,
        date: DateTime(2026, 12, 13),
        description: 'PB AE CASH AAPEL',
        amount: 40000,
        sectionName: CashBookEntry.defaultSection,
        createdAt: DateTime(2026, 12, 13, 9, 0),
      ),
      CashBookEntry(
        id: 'demo_cb_main_out_1',
        type: CashBookType.cashOut,
        date: DateTime(2026, 12, 20),
        description: 'CHAA',
        amount: 330,
        sectionName: CashBookEntry.defaultSection,
        createdAt: DateTime(2026, 12, 20, 10, 0),
      ),
      CashBookEntry(
        id: 'demo_cb_main_out_2',
        type: CashBookType.cashOut,
        date: DateTime(2026, 12, 18),
        description: '3 MTR TAP',
        amount: 60,
        sectionName: CashBookEntry.defaultSection,
        createdAt: DateTime(2026, 12, 18, 11, 0),
      ),
      CashBookEntry(
        id: 'demo_cb_main_out_3',
        type: CashBookType.cashOut,
        date: DateTime(2026, 12, 18),
        description: 'SPOTLIFETR',
        amount: 900,
        sectionName: CashBookEntry.defaultSection,
        createdAt: DateTime(2026, 12, 18, 12, 0),
      ),
      CashBookEntry(
        id: 'demo_cb_main_out_4',
        type: CashBookType.cashOut,
        date: DateTime(2026, 12, 17),
        description: 'THINER',
        amount: 400,
        sectionName: CashBookEntry.defaultSection,
        createdAt: DateTime(2026, 12, 17, 13, 0),
      ),
      CashBookEntry(
        id: 'demo_cb_main_out_5',
        type: CashBookType.cashOut,
        date: DateTime(2026, 12, 14),
        description: 'KAMLA NO MAL AAVEL TEMPO BHADU',
        amount: 600,
        sectionName: CashBookEntry.defaultSection,
        createdAt: DateTime(2026, 12, 14, 14, 0),
      ),
      CashBookEntry(
        id: 'demo_cb_main_out_6',
        type: CashBookType.cashOut,
        date: DateTime(2026, 12, 13),
        description: 'BEADS MACHINE PARTS',
        amount: 8750,
        sectionName: CashBookEntry.defaultSection,
        createdAt: DateTime(2026, 12, 13, 15, 0),
      ),
      CashBookEntry(
        id: 'demo_cb_main_out_7',
        type: CashBookType.cashOut,
        date: DateTime(2026, 12, 13),
        description: 'PARCEL',
        amount: 720,
        sectionName: CashBookEntry.defaultSection,
        createdAt: DateTime(2026, 12, 13, 16, 0),
      ),
      CashBookEntry(
        id: 'demo_cb_main_out_8',
        type: CashBookType.cashOut,
        date: DateTime(2026, 12, 13),
        description: 'RAMJI NE AAPEL DIESEL+ OTHER EXPENSE',
        amount: 20000,
        sectionName: CashBookEntry.defaultSection,
        createdAt: DateTime(2026, 12, 13, 17, 0),
      ),
      CashBookEntry(
        id: 'demo_cb_fac_in_1',
        type: CashBookType.cashIn,
        date: DateTime(2026, 12, 15),
        description: 'FACTORY OPENING CASH',
        amount: 30000,
        sectionName: 'FACTORY',
        createdAt: DateTime(2026, 12, 15, 9, 0),
      ),
      CashBookEntry(
        id: 'demo_cb_fac_out_1',
        type: CashBookType.cashOut,
        date: DateTime(2026, 12, 19),
        description: 'KARIGAR ADVANCE',
        amount: 12500,
        sectionName: 'FACTORY',
        createdAt: DateTime(2026, 12, 19, 18, 0),
      ),
      CashBookEntry(
        id: 'demo_cb_home_in_1',
        type: CashBookType.cashIn,
        date: DateTime(2026, 12, 16),
        description: 'HOME CASH RESERVE',
        amount: 30000,
        sectionName: 'HOME',
        createdAt: DateTime(2026, 12, 16, 10, 0),
      ),
      CashBookEntry(
        id: 'demo_cb_home_out_1',
        type: CashBookType.cashOut,
        date: DateTime(2026, 12, 21),
        description: 'GROCERY & ELECTRICITY',
        amount: 9000,
        sectionName: 'HOME',
        createdAt: DateTime(2026, 12, 21, 19, 0),
      ),
    ];

    int added = 0;
    for (final s in samples) {
      if (!_cashBookSections
          .any((sec) => sec.toLowerCase() == s.effectiveSection.toLowerCase())) {
        _cashBookSections.add(s.effectiveSection);
      }
      if (!_cashBookEntries.any((e) => e.id == s.id)) {
        _cashBookEntries.add(s);
        added++;
      }
    }
    if (added > 0) {
      _cashBookEntries.sort((a, b) => b.date.compareTo(a.date));
      await _storage.saveCashBookSections(_cashBookSections);
      await _storage.saveCashBookEntries(_cashBookEntries);
      notifyListeners();
    }
    return added;
  }

  Future<void> addCashBookSection(String name) async {
    final clean = formatCasedText(name.trim());
    if (clean.isEmpty) return;
    if (_cashBookSections.any((s) => s.toLowerCase() == clean.toLowerCase())) {
      return;
    }
    _cashBookSections.add(clean);
    await _storage.saveCashBookSections(_cashBookSections);
    notifyListeners();
  }

  Future<void> renameCashBookSection(String oldName, String newName) async {
    final cleanNew = formatCasedText(newName.trim());
    if (cleanNew.isEmpty || oldName == cleanNew) return;
    final idx = _cashBookSections.indexWhere(
      (s) => s.toLowerCase() == oldName.toLowerCase(),
    );
    if (idx != -1) {
      _cashBookSections[idx] = cleanNew;
      await _storage.saveCashBookSections(_cashBookSections);
    }
    bool changed = false;
    for (int i = 0; i < _cashBookEntries.length; i++) {
      if (_cashBookEntries[i].effectiveSection.toLowerCase() ==
          oldName.toLowerCase()) {
        _cashBookEntries[i] =
            _cashBookEntries[i].copyWith(sectionName: cleanNew);
        changed = true;
      }
    }
    if (changed) {
      await _storage.saveCashBookEntries(_cashBookEntries);
    }
    notifyListeners();
  }

  Future<void> deleteCashBookSection(String name) async {
    if (_cashBookSections.length <= 1) return;
    final matchingEntries = _cashBookEntries
        .where((e) => e.effectiveSection.toLowerCase() == name.toLowerCase())
        .toList();
    final actualName = _cashBookSections.firstWhere(
      (s) => s.toLowerCase() == name.toLowerCase(),
      orElse: () => name,
    );

    _deletedCashBookSections.removeWhere(
      (d) => d.sectionName.toLowerCase() == actualName.toLowerCase(),
    );
    _deletedCashBookSections.insert(
      0,
      DeletedCashBookSection(
        sectionName: actualName,
        deletedAt: DateTime.now(),
        entries: matchingEntries,
      ),
    );
    await _storage.saveDeletedCashBookSectionsRaw(
      _deletedCashBookSections.map((d) => d.toJson()).toList(),
    );

    _cashBookSections.removeWhere(
      (s) => s.toLowerCase() == name.toLowerCase(),
    );
    if (_cashBookSections.isEmpty) {
      _cashBookSections.add(CashBookEntry.defaultSection);
    }
    await _storage.saveCashBookSections(_cashBookSections);

    if (matchingEntries.isNotEmpty) {
      _cashBookEntries.removeWhere(
        (e) => e.effectiveSection.toLowerCase() == name.toLowerCase(),
      );
      await _storage.saveCashBookEntries(_cashBookEntries);
    }
    await logAction(
      action: AuditAction.softDelete,
      entityType: AuditEntityType.challan,
      entityId: 'cb_sec_$actualName',
      entityTitle: 'CASH BOOK SECTION: $actualName',
      performedBy: 'OM MAVTAR',
      userRole: 'MASTER',
      description:
          'Deleted Cash Book section "$actualName" (${matchingEntries.length} entries moved to Restore bin).',
    );
    notifyListeners();
  }

  Future<void> restoreCashBookSection(String sectionName) async {
    final idx = _deletedCashBookSections.indexWhere(
      (d) => d.sectionName.toLowerCase() == sectionName.toLowerCase(),
    );
    if (idx == -1) return;
    final deleted = _deletedCashBookSections.removeAt(idx);
    await _storage.saveDeletedCashBookSectionsRaw(
      _deletedCashBookSections.map((d) => d.toJson()).toList(),
    );

    if (!_cashBookSections.any(
      (s) => s.toLowerCase() == deleted.sectionName.toLowerCase(),
    )) {
      _cashBookSections.add(deleted.sectionName);
      await _storage.saveCashBookSections(_cashBookSections);
    }

    bool entriesAdded = false;
    for (final e in deleted.entries) {
      if (!_cashBookEntries.any(
        (x) => x.id == e.id || ChallanProvider.isSameCashBookContent(x, e),
      )) {
        _cashBookEntries.add(e);
        entriesAdded = true;
      }
    }
    if (entriesAdded) {
      _cashBookEntries.sort((a, b) => b.date.compareTo(a.date));
      await _storage.saveCashBookEntries(_cashBookEntries);
    }

    await logAction(
      action: AuditAction.restore,
      entityType: AuditEntityType.challan,
      entityId: 'cb_sec_restore_${deleted.sectionName}',
      entityTitle: 'RESTORED CASH BOOK SECTION: ${deleted.sectionName}',
      performedBy: 'OM MAVTAR',
      userRole: 'MASTER',
      description:
          'Restored Cash Book section "${deleted.sectionName}" with ${deleted.entries.length} entries.',
    );
    notifyListeners();
  }

  Future<void> permanentlyDeleteCashBookSection(String sectionName) async {
    _deletedCashBookSections.removeWhere(
      (d) => d.sectionName.toLowerCase() == sectionName.toLowerCase(),
    );
    await _storage.saveDeletedCashBookSectionsRaw(
      _deletedCashBookSections.map((d) => d.toJson()).toList(),
    );
    notifyListeners();
  }

  // --- PAYMENT RECEIVE CRUD ---
  Future<void> _syncChallanPaidForGstBill(
    String gstBillNo,
    String partyName,
  ) async {
    final cleanBill = gstBillNo.trim().toUpperCase();
    final cleanParty = partyName.trim().toLowerCase();
    if (cleanBill.isEmpty) return;

    bool changed = false;
    for (int i = 0; i < _challans.length; i++) {
      final c = _challans[i];
      if (c.gstBillNo.trim().toUpperCase() == cleanBill &&
          (cleanParty.isEmpty ||
              c.partyName.trim().toLowerCase() == cleanParty)) {
        final totalReceivedForBill = _paymentReceiveEntries
            .where((p) =>
                p.gstBillNo.trim().toUpperCase() == cleanBill &&
                p.partyName.trim().toLowerCase() ==
                    c.partyName.trim().toLowerCase())
            .fold<double>(0.0, (sum, p) => sum + p.billAmount);
        final clampedPaid =
            totalReceivedForBill.clamp(0.0, c.finalAmount).toDouble();
        final fullyPaid =
            c.finalAmount > 0 && clampedPaid >= c.finalAmount - 0.001;
        if ((c.paidAmount - clampedPaid).abs() > 0.001 ||
            c.isCashPaid != fullyPaid) {
          _challans[i] = c.copyWith(
            paidAmount: clampedPaid,
            isCashPaid: fullyPaid,
          );
          changed = true;
        }
      }
    }
    if (changed) {
      await _storage.saveChallans(_challans);
    }
  }

  Future<void> addPaymentReceiveEntry(PaymentReceiveEntry entry) async {
    _paymentReceiveEntries.insert(0, entry);
    _paymentReceiveEntries.sort((a, b) => b.aavelDate.compareTo(a.aavelDate));
    await _storage.savePaymentReceiveEntries(_paymentReceiveEntries);
    await _syncChallanPaidForGstBill(entry.gstBillNo, entry.partyName);
    await logAction(
      action: AuditAction.create,
      entityType: AuditEntityType.challan,
      entityId: entry.id,
      entityTitle:
          'PAYMENT RECEIVE (${entry.isCash ? "CASH" : "CHEQUE"}): ${entry.partyName}',
      performedBy: 'OM MAVTAR',
      userRole: 'MASTER',
      description:
          'Added Payment Receive from ${entry.partyName} (Bill ${entry.gstBillNo}, Bill ₹${entry.billAmount.toStringAsFixed(0)}, Final ₹${entry.gstTotalAmount.toStringAsFixed(0)})',
    );
    notifyListeners();
  }

  Future<void> updatePaymentReceiveEntry(PaymentReceiveEntry updated) async {
    final idx = _paymentReceiveEntries.indexWhere((e) => e.id == updated.id);
    if (idx != -1) {
      final old = _paymentReceiveEntries[idx];
      _paymentReceiveEntries[idx] = updated;
      _paymentReceiveEntries.sort((a, b) => b.aavelDate.compareTo(a.aavelDate));
      await _storage.savePaymentReceiveEntries(_paymentReceiveEntries);
      if (old.gstBillNo != updated.gstBillNo ||
          old.partyName != updated.partyName) {
        await _syncChallanPaidForGstBill(old.gstBillNo, old.partyName);
      }
      await _syncChallanPaidForGstBill(updated.gstBillNo, updated.partyName);
      await logAction(
        action: AuditAction.update,
        entityType: AuditEntityType.challan,
        entityId: updated.id,
        entityTitle: 'PAYMENT RECEIVE: ${updated.partyName}',
        performedBy: 'OM MAVTAR',
        userRole: 'MASTER',
        description:
            'Updated Payment Receive for ${updated.partyName} (Final ₹${updated.gstTotalAmount.toStringAsFixed(0)})',
      );
      notifyListeners();
    }
  }

  Future<void> deletePaymentReceiveEntry(String id) async {
    final idx = _paymentReceiveEntries.indexWhere((e) => e.id == id);
    if (idx == -1) return;
    final removed = _paymentReceiveEntries.removeAt(idx);
    await _storage.savePaymentReceiveEntries(_paymentReceiveEntries);
    await _syncChallanPaidForGstBill(removed.gstBillNo, removed.partyName);
    await logAction(
      action: AuditAction.permanentDelete,
      entityType: AuditEntityType.challan,
      entityId: removed.id,
      entityTitle: 'PAYMENT RECEIVE DELETED: ${removed.partyName}',
      performedBy: 'OM MAVTAR',
      userRole: 'MASTER',
      description:
          'Deleted Payment Receive entry for ${removed.partyName} (₹${removed.gstTotalAmount.toStringAsFixed(0)})',
    );
    notifyListeners();
  }
  List<CashBookEntry> get cashBookInEntries =>
      _cashBookEntries.where((e) => e.isCashIn).toList();
  List<CashBookEntry> get cashBookOutEntries =>
      _cashBookEntries.where((e) => e.isCashOut).toList();
  double get cashBookTotalIn =>
      _cashBookEntries.where((e) => e.isCashIn).fold(0.0, (s, e) => s + e.amount);
  double get cashBookTotalOut =>
      _cashBookEntries.where((e) => e.isCashOut).fold(0.0, (s, e) => s + e.amount);
  double get cashBookBalance => cashBookTotalIn - cashBookTotalOut;
  double get cashBookAlertLimit => _cashBookAlertLimit;
  bool get isCashBookLowBalance =>
      (_cashBookAlertLimit > 0 && cashBookBalance <= _cashBookAlertLimit) ||
      cashBookBalance < 0;

  Future<void> addCashBookEntry(CashBookEntry entry) async {
    final sec = entry.effectiveSection;
    if (!_cashBookSections.any((s) => s.toLowerCase() == sec.toLowerCase())) {
      _cashBookSections.add(sec);
      await _storage.saveCashBookSections(_cashBookSections);
    }
    _cashBookEntries.insert(0, entry);
    _cashBookEntries.sort((a, b) => b.date.compareTo(a.date));
    await _storage.saveCashBookEntries(_cashBookEntries);
    await logAction(
      action: AuditAction.create,
      entityType: AuditEntityType.challan,
      entityId: entry.id,
      entityTitle: 'CASH BOOK (${entry.isCashIn ? "IN" : "OUT"}): ${entry.description}',
      performedBy: 'OM MAVTAR',
      userRole: 'MASTER',
      description: 'Added Cash Book ${entry.isCashIn ? "Cash In (Green)" : "Cash Out (Red)"}: ${entry.description} (${Formatters.currency(entry.amount)})',
    );
    notifyListeners();
  }

  Future<void> updateCashBookEntry(CashBookEntry updated) async {
    final sec = updated.effectiveSection;
    if (!_cashBookSections.any((s) => s.toLowerCase() == sec.toLowerCase())) {
      _cashBookSections.add(sec);
      await _storage.saveCashBookSections(_cashBookSections);
    }
    final idx = _cashBookEntries.indexWhere((e) => e.id == updated.id);
    if (idx != -1) {
      _cashBookEntries[idx] = updated;
      _cashBookEntries.sort((a, b) => b.date.compareTo(a.date));
      await _storage.saveCashBookEntries(_cashBookEntries);
      await logAction(
        action: AuditAction.update,
        entityType: AuditEntityType.challan,
        entityId: updated.id,
        entityTitle: 'CASH BOOK (${updated.isCashIn ? "IN" : "OUT"}): ${updated.description}',
        performedBy: 'OM MAVTAR',
        userRole: 'MASTER',
        description: 'Updated Cash Book entry: ${updated.description} (${Formatters.currency(updated.amount)})',
      );
      notifyListeners();
    }
  }

  Future<void> deleteCashBookEntry(String id) async {
    final idx = _cashBookEntries.indexWhere((e) => e.id == id);
    if (idx != -1) {
      final removed = _cashBookEntries.removeAt(idx);
      await _storage.saveCashBookEntries(_cashBookEntries);
      await logAction(
        action: AuditAction.permanentDelete,
        entityType: AuditEntityType.challan,
        entityId: removed.id,
        entityTitle: 'CASH BOOK (${removed.isCashIn ? "IN" : "OUT"}): ${removed.description}',
        performedBy: 'OM MAVTAR',
        userRole: 'MASTER',
        description: 'Deleted Cash Book entry: ${removed.description} (${Formatters.currency(removed.amount)})',
      );
      notifyListeners();
    }
  }

  Future<void> setCashBookAlertLimit(double limit) async {
    _cashBookAlertLimit = limit < 0 ? 0.0 : limit;
    await _storage.setCashBookAlertLimit(_cashBookAlertLimit);
    await logAction(
      action: AuditAction.settingsChange,
      entityType: AuditEntityType.settings,
      entityId: 'cash_book_limit',
      entityTitle: 'Cash Book Alert Limit',
      performedBy: 'OM MAVTAR',
      userRole: 'MASTER',
      description: 'Updated Cash Book Low Balance Alert Limit to ${Formatters.currency(_cashBookAlertLimit)}',
    );
    notifyListeners();
  }

  Future<void> addLedgerCategoryItem(LedgerCategoryItem item) async {
    _ledgerCategoryItems.insert(0, item);
    await _storage.saveLedgerCategoryItems(_ledgerCategoryItems);
    await logAction(
      action: AuditAction.create,
      entityType: AuditEntityType.challan,
      entityId: item.id,
      entityTitle: '${item.type.name.toUpperCase()} ITEM: ${item.name}',
      performedBy: 'OM MAVTAR',
      userRole: 'MASTER',
      description: 'Added ${item.type.name} category item: ${item.name} (${item.category})',
    );
    notifyListeners();
  }

  Future<void> updateLedgerCategoryItem(LedgerCategoryItem updated) async {
    final idx = _ledgerCategoryItems.indexWhere((i) => i.id == updated.id);
    if (idx != -1) {
      _ledgerCategoryItems[idx] = updated;
      await _storage.saveLedgerCategoryItems(_ledgerCategoryItems);
      await logAction(
        action: AuditAction.update,
        entityType: AuditEntityType.challan,
        entityId: updated.id,
        entityTitle: '${updated.type.name.toUpperCase()} ITEM: ${updated.name}',
        performedBy: 'OM MAVTAR',
        userRole: 'MASTER',
        description: 'Updated ${updated.type.name} category item: ${updated.name}',
      );
      notifyListeners();
    }
  }

  Future<void> deleteLedgerCategoryItem(String id) async {
    final idx = _ledgerCategoryItems.indexWhere((i) => i.id == id);
    if (idx != -1) {
      final removed = _ledgerCategoryItems[idx];
      _ledgerCategoryItems.removeAt(idx);
      await _storage.saveLedgerCategoryItems(_ledgerCategoryItems);
      await logAction(
        action: AuditAction.permanentDelete,
        entityType: AuditEntityType.challan,
        entityId: removed.id,
        entityTitle: '${removed.type.name.toUpperCase()} ITEM: ${removed.name}',
        performedBy: 'OM MAVTAR',
        userRole: 'MASTER',
        description: 'Deleted ${removed.type.name} category item: ${removed.name}',
      );
      notifyListeners();
    }
  }

  Future<void> resetDefaultLedgerCategoryItems() async {
    _ledgerCategoryItems = LedgerCategoryItem.defaultItems();
    await _storage.saveLedgerCategoryItems(_ledgerCategoryItems);
    notifyListeners();
  }

  // --- CHALLAN DESCRIPTIONS & SIZES ---
  List<String> get challanDescriptions => List.unmodifiable(_challanDescriptions);
  List<String> get challanSizes => List.unmodifiable(_challanSizes);

  /// Combined searchable presets: every `Desc - Size`, plus standalone `Desc` and `Size`.
  List<String> get combinedDescriptionSizeOptions {
    final results = <String>[];
    final seen = <String>{};
    for (final desc in _challanDescriptions) {
      for (final size in _challanSizes) {
        final combo = '$desc - $size';
        if (seen.add(combo.toUpperCase())) results.add(combo);
      }
      if (seen.add(desc.toUpperCase())) results.add(desc);
    }
    for (final size in _challanSizes) {
      if (seen.add(size.toUpperCase())) results.add(size);
    }
    return results;
  }

  Future<void> addChallanDescription(String value) async {
    final clean = formatCasedText(value.trim());
    if (clean.isEmpty) return;
    if (_challanDescriptions.any((d) => d.toLowerCase() == clean.toLowerCase())) {
      return;
    }
    _challanDescriptions.insert(0, clean);
    await _storage.saveChallanDescriptions(_challanDescriptions);
    notifyListeners();
  }

  Future<void> updateChallanDescription(int index, String newValue) async {
    if (index < 0 || index >= _challanDescriptions.length) return;
    final clean = formatCasedText(newValue.trim());
    if (clean.isEmpty) return;
    _challanDescriptions[index] = clean;
    await _storage.saveChallanDescriptions(_challanDescriptions);
    notifyListeners();
  }

  Future<void> deleteChallanDescription(int index) async {
    if (index < 0 || index >= _challanDescriptions.length) return;
    _challanDescriptions.removeAt(index);
    await _storage.saveChallanDescriptions(_challanDescriptions);
    notifyListeners();
  }

  Future<void> addChallanSize(String value) async {
    final clean = formatCasedText(value.trim());
    if (clean.isEmpty) return;
    if (_challanSizes.any((s) => s.toLowerCase() == clean.toLowerCase())) {
      return;
    }
    _challanSizes.insert(0, clean);
    await _storage.saveChallanSizes(_challanSizes);
    notifyListeners();
  }

  Future<void> updateChallanSize(int index, String newValue) async {
    if (index < 0 || index >= _challanSizes.length) return;
    final clean = formatCasedText(newValue.trim());
    if (clean.isEmpty) return;
    _challanSizes[index] = clean;
    await _storage.saveChallanSizes(_challanSizes);
    notifyListeners();
  }

  Future<void> deleteChallanSize(int index) async {
    if (index < 0 || index >= _challanSizes.length) return;
    _challanSizes.removeAt(index);
    await _storage.saveChallanSizes(_challanSizes);
    notifyListeners();
  }

  Future<void> resetDefaultDescriptionsAndSizes() async {
    _challanDescriptions =
        List<String>.from(StorageService.defaultChallanDescriptions);
    _challanSizes = List<String>.from(StorageService.defaultChallanSizes);
    await _storage.saveChallanDescriptions(_challanDescriptions);
    await _storage.saveChallanSizes(_challanSizes);
    notifyListeners();
  }

  // --- BANK ACCOUNTS (CHEQUE DEPOSIT MASTER) ---
  List<BankAccount> get bankAccounts => List.unmodifiable(_bankAccounts);

  Future<bool> addBankAccount({
    required String bankName,
    required String accountName,
    required String accountNumber,
    String ifscCode = '',
  }) async {
    final cleanBank = formatCasedText(bankName.trim());
    final cleanAccName = formatCasedText(accountName.trim());
    final cleanAccNo = accountNumber.trim().toUpperCase();
    final cleanIfsc = ifscCode.trim().toUpperCase();
    if (cleanBank.isEmpty) return false;

    final isDuplicate = _bankAccounts.any(
      (b) =>
          b.bankName.trim().toLowerCase() == cleanBank.toLowerCase() &&
          b.accountNumber.trim().toUpperCase() == cleanAccNo,
    );
    if (isDuplicate) return false;

    final account = BankAccount(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      bankName: cleanBank,
      accountName: cleanAccName,
      accountNumber: cleanAccNo,
      ifscCode: cleanIfsc,
      createdAt: DateTime.now(),
    );
    _bankAccounts.insert(0, account);
    await _storage.saveBankAccounts(_bankAccounts);
    notifyListeners();
    return true;
  }

  Future<void> updateBankAccount(BankAccount updated) async {
    final idx = _bankAccounts.indexWhere((b) => b.id == updated.id);
    if (idx == -1) return;
    _bankAccounts[idx] = updated.copyWith(
      bankName: formatCasedText(updated.bankName.trim()),
      accountName: formatCasedText(updated.accountName.trim()),
      accountNumber: updated.accountNumber.trim().toUpperCase(),
      ifscCode: updated.ifscCode.trim().toUpperCase(),
    );
    await _storage.saveBankAccounts(_bankAccounts);
    notifyListeners();
  }

  Future<void> deleteBankAccount(String id) async {
    _bankAccounts.removeWhere((b) => b.id == id);
    await _storage.saveBankAccounts(_bankAccounts);
    notifyListeners();
  }

  // --- FIRMS MASTER (18+ GST FIRMS & LINKED DEPOSIT BANKS) ---
  List<FirmAccount> get firms => List.unmodifiable(_firms);

  Future<bool> addFirm({
    required String name,
    String gstin = '',
    String defaultBankId = '',
    String defaultBankName = '',
  }) async {
    final cleanName = name.trim().toUpperCase();
    if (cleanName.isEmpty) return false;
    if (_firms.any((f) => f.name.trim().toUpperCase() == cleanName)) {
      return false;
    }
    final firm = FirmAccount(
      id: 'firm_${DateTime.now().microsecondsSinceEpoch}',
      name: cleanName,
      gstin: gstin.trim().toUpperCase(),
      defaultBankId: defaultBankId.trim(),
      defaultBankName: defaultBankName.trim(),
      createdAt: DateTime.now(),
    );
    _firms.add(firm);
    await _storage.saveFirms(_firms);
    notifyListeners();
    return true;
  }

  Future<void> updateFirm(FirmAccount updated) async {
    final idx = _firms.indexWhere((f) => f.id == updated.id);
    if (idx == -1) return;
    _firms[idx] = updated.copyWith(
      name: updated.name.trim().toUpperCase(),
      gstin: updated.gstin.trim().toUpperCase(),
      defaultBankId: updated.defaultBankId.trim(),
      defaultBankName: updated.defaultBankName.trim(),
    );
    await _storage.saveFirms(_firms);
    notifyListeners();
  }

  Future<void> deleteFirm(String id) async {
    _firms.removeWhere((f) => f.id == id);
    if (_firms.isEmpty) {
      _firms = FirmAccount.defaultFirms();
    }
    await _storage.saveFirms(_firms);
    notifyListeners();
  }

  /// Merges [sourceFirmId] into [targetFirmId], updating all PaymentReceive entries
  /// and Challan GST bill prefixes, and saves an Undo snapshot.
  Future<({int paymentReceivesUpdated, int challansUpdated})> mergeFirms({
    required String sourceFirmId,
    required String targetFirmId,
  }) async {
    if (sourceFirmId == targetFirmId) {
      return (paymentReceivesUpdated: 0, challansUpdated: 0);
    }
    final srcIdx = _firms.indexWhere((f) => f.id == sourceFirmId);
    final tgtIdx = _firms.indexWhere((f) => f.id == targetFirmId);
    if (srcIdx == -1 || tgtIdx == -1) {
      return (paymentReceivesUpdated: 0, challansUpdated: 0);
    }

    final source = _firms[srcIdx];
    final target = _firms[tgtIdx];
    final srcUpper = source.name.trim().toUpperCase();
    final tgtUpper = target.name.trim().toUpperCase();

    // Save Undo snapshot before mutating (persisted across restarts)
    _lastMergeUndoSnapshot = (
      label: 'Merge Firm "$srcUpper" -> "$tgtUpper"',
      firms: List<FirmAccount>.from(_firms),
      banks: List<BankAccount>.from(_bankAccounts),
      paymentReceives: List<PaymentReceiveEntry>.from(_paymentReceiveEntries),
      challans: List<ChallanEntry>.from(_challans),
    );
    await _storage.saveLastMergeUndoSnapshot(
      label: _lastMergeUndoSnapshot!.label,
      firms: _lastMergeUndoSnapshot!.firms,
      banks: _lastMergeUndoSnapshot!.banks,
      paymentReceives: _lastMergeUndoSnapshot!.paymentReceives,
      challans: _lastMergeUndoSnapshot!.challans,
    );

    int prUpdated = 0;
    for (int i = 0; i < _paymentReceiveEntries.length; i++) {
      final p = _paymentReceiveEntries[i];
      if (p.firmName.trim().toUpperCase() == srcUpper) {
        _paymentReceiveEntries[i] = p.copyWith(firmName: tgtUpper);
        prUpdated++;
      }
    }

    int chUpdated = 0;
    for (int i = 0; i < _challans.length; i++) {
      final c = _challans[i];
      final bill = c.gstBillNo.trim().toUpperCase();
      if (bill.isEmpty) continue;
      String? newBill;
      if (bill == srcUpper) {
        newBill = tgtUpper;
      } else if (bill.startsWith('$srcUpper-')) {
        newBill = '$tgtUpper-${bill.substring(srcUpper.length + 1)}';
      } else if (bill.startsWith('$srcUpper ')) {
        newBill = '$tgtUpper ${bill.substring(srcUpper.length + 1)}';
      }
      if (newBill != null && newBill != bill) {
        _challans[i] = c.copyWith(gstBillNo: newBill);
        chUpdated++;
      }
    }

    // Preserve target metadata if missing
    _firms[tgtIdx] = target.copyWith(
      gstin: target.gstin.isNotEmpty ? target.gstin : source.gstin,
      defaultBankId: target.defaultBankId.isNotEmpty
          ? target.defaultBankId
          : source.defaultBankId,
      defaultBankName: target.defaultBankName.isNotEmpty
          ? target.defaultBankName
          : source.defaultBankName,
    );
    _firms.removeWhere((f) => f.id == sourceFirmId);

    await _storage.saveFirms(_firms);
    if (prUpdated > 0) {
      await _storage.savePaymentReceiveEntries(_paymentReceiveEntries);
    }
    if (chUpdated > 0) {
      await _storage.saveChallans(_challans);
    }

    await logAction(
      action: AuditAction.update,
      entityType: AuditEntityType.challan,
      entityId: target.id,
      entityTitle: 'MERGE FIRM: $srcUpper -> $tgtUpper',
      performedBy: 'OM MAVTAR',
      userRole: 'MASTER',
      description:
          'Merged firm "$srcUpper" into "$tgtUpper" ($prUpdated Payment Receives, $chUpdated Challans updated)',
    );
    notifyListeners();
    return (paymentReceivesUpdated: prUpdated, challansUpdated: chUpdated);
  }

  /// Merges [sourceBankId] into [targetBankId], updating all PaymentReceive entries,
  /// Challan cheque banks, and Firm default banks, and saves an Undo snapshot.
  Future<({int paymentReceivesUpdated, int challansUpdated, int firmsUpdated})>
      mergeBanks({
    required String sourceBankId,
    required String targetBankId,
  }) async {
    if (sourceBankId == targetBankId) {
      return (paymentReceivesUpdated: 0, challansUpdated: 0, firmsUpdated: 0);
    }
    final srcIdx = _bankAccounts.indexWhere((b) => b.id == sourceBankId);
    final tgtIdx = _bankAccounts.indexWhere((b) => b.id == targetBankId);
    if (srcIdx == -1 || tgtIdx == -1) {
      return (paymentReceivesUpdated: 0, challansUpdated: 0, firmsUpdated: 0);
    }

    final source = _bankAccounts[srcIdx];
    final target = _bankAccounts[tgtIdx];
    final targetLabel = target.displayLabel.trim();

    bool matchesSourceBank(String raw) {
      final s = raw.trim().toLowerCase();
      if (s.isEmpty) return false;
      final srcLabel = source.displayLabel.trim().toLowerCase();
      final srcName = source.bankName.trim().toLowerCase();
      final srcAcc = source.accountNumber.trim().toLowerCase();
      if (s == srcLabel) return true;
      if (srcAcc.isNotEmpty && s.contains(srcName) && s.contains(srcAcc)) {
        return true;
      }
      return s == srcName || s.startsWith('$srcName •');
    }

    // Save Undo snapshot before mutating (persisted across restarts)
    _lastMergeUndoSnapshot = (
      label: 'Merge Bank "${source.bankName}" -> "${target.bankName}"',
      firms: List<FirmAccount>.from(_firms),
      banks: List<BankAccount>.from(_bankAccounts),
      paymentReceives: List<PaymentReceiveEntry>.from(_paymentReceiveEntries),
      challans: List<ChallanEntry>.from(_challans),
    );
    await _storage.saveLastMergeUndoSnapshot(
      label: _lastMergeUndoSnapshot!.label,
      firms: _lastMergeUndoSnapshot!.firms,
      banks: _lastMergeUndoSnapshot!.banks,
      paymentReceives: _lastMergeUndoSnapshot!.paymentReceives,
      challans: _lastMergeUndoSnapshot!.challans,
    );

    int prUpdated = 0;
    for (int i = 0; i < _paymentReceiveEntries.length; i++) {
      final p = _paymentReceiveEntries[i];
      final updAavel = matchesSourceBank(p.aavelBankName);
      final updGai = matchesSourceBank(p.gaiBankName);
      if (updAavel || updGai) {
        _paymentReceiveEntries[i] = p.copyWith(
          aavelBankName: updAavel ? targetLabel : p.aavelBankName,
          gaiBankName: updGai ? targetLabel : p.gaiBankName,
        );
        prUpdated++;
      }
    }

    int chUpdated = 0;
    for (int i = 0; i < _challans.length; i++) {
      final c = _challans[i];
      if (c.chequeDetails != null &&
          matchesSourceBank(c.chequeDetails!.bankName)) {
        _challans[i] = c.copyWith(
          chequeDetails: c.chequeDetails!.copyWith(bankName: targetLabel),
        );
        chUpdated++;
      }
    }

    int firmsUpdated = 0;
    for (int i = 0; i < _firms.length; i++) {
      final f = _firms[i];
      if (f.defaultBankId == source.id || matchesSourceBank(f.defaultBankName)) {
        _firms[i] = f.copyWith(
          defaultBankId: target.id,
          defaultBankName: target.bankName,
        );
        firmsUpdated++;
      }
    }

    _bankAccounts.removeWhere((b) => b.id == sourceBankId);

    await _storage.saveBankAccounts(_bankAccounts);
    if (firmsUpdated > 0) await _storage.saveFirms(_firms);
    if (prUpdated > 0) {
      await _storage.savePaymentReceiveEntries(_paymentReceiveEntries);
    }
    if (chUpdated > 0) await _storage.saveChallans(_challans);

    await logAction(
      action: AuditAction.update,
      entityType: AuditEntityType.challan,
      entityId: target.id,
      entityTitle: 'MERGE BANK: ${source.bankName} -> ${target.bankName}',
      performedBy: 'OM MAVTAR',
      userRole: 'MASTER',
      description:
          'Merged bank "${source.bankName}" into "${target.bankName}" ($prUpdated Payment Receives, $chUpdated Challans, $firmsUpdated Firms updated)',
    );
    notifyListeners();
    return (
      paymentReceivesUpdated: prUpdated,
      challansUpdated: chUpdated,
      firmsUpdated: firmsUpdated,
    );
  }

  /// Reverts the most recent Firm or Bank merge across all affected modules.
  Future<String?> undoLastMerge() async {
    final snap = _lastMergeUndoSnapshot;
    if (snap == null) return null;

    _firms = List<FirmAccount>.from(snap.firms);
    _bankAccounts = List<BankAccount>.from(snap.banks);
    _paymentReceiveEntries = List<PaymentReceiveEntry>.from(snap.paymentReceives);
    _challans = List<ChallanEntry>.from(snap.challans);
    _lastMergeUndoSnapshot = null;

    await Future.wait([
      _storage.saveFirms(_firms),
      _storage.saveBankAccounts(_bankAccounts),
      _storage.savePaymentReceiveEntries(_paymentReceiveEntries),
      _storage.saveChallans(_challans),
      _storage.clearLastMergeUndoSnapshot(),
    ]);

    await logAction(
      action: AuditAction.restore,
      entityType: AuditEntityType.challan,
      entityId: 'undo_merge',
      entityTitle: 'UNDO: ${snap.label}',
      performedBy: 'OM MAVTAR',
      userRole: 'MASTER',
      description: 'Reverted ${snap.label}',
    );
    notifyListeners();
    return snap.label;
  }

}
