part of 'challan_provider.dart';

extension ChallanProviderCrudExt on ChallanProvider {
  // --- FILTERED ENTRIES ---
  List<ChallanEntry> get filteredChallans {
    final now = DateTime.now();
    final dayKey = '${now.year}-${now.month}-${now.day}';
    if (_cachedFilteredChallans != null && _cachedFilterDayKey == dayKey) {
      return _cachedFilteredChallans!;
    }
    _cachedFilterDayKey = dayKey;

    final result = challans.where((item) {
      // 1. Search Query
      if (_searchQuery.isNotEmpty) {
        final q = _searchQuery.toLowerCase();
        final matchChallan = item.challanNo.toLowerCase().contains(q);
        final matchParty = item.partyName.toLowerCase().contains(q);
        final matchDesign = item.designNo.toLowerCase().contains(q) ||
            item.effectiveItems.any(
              (li) =>
                  li.designNo.toLowerCase().contains(q) ||
                  li.description.toLowerCase().contains(q),
            );
        final matchGst = item.gstBillNo.toLowerCase().contains(q);
        final matchChequeNo =
            item.chequeDetails?.chequeNo.toLowerCase().contains(q) ?? false;
        final matchBank =
            item.chequeDetails?.bankName.toLowerCase().contains(q) ?? false;

        if (!matchChallan &&
            !matchParty &&
            !matchDesign &&
            !matchGst &&
            !matchChequeNo &&
            !matchBank) {
          return false;
        }
      }

      // 2. Party Filter (All / Single / Multiple)
      if (_selectedPartyIds.isNotEmpty) {
        if (!_selectedPartyIds.contains(item.partyId)) {
          return false;
        }
      }

      // 3. Payment Option Filter
      if (_paymentOptionFilter != null) {
        if (item.paymentOption != _paymentOptionFilter) return false;
      }

      // 4. Status Filter
      if (_statusFilter != null && _statusFilter != 'all') {
        if (_statusFilter == 'unpaid') {
          if (!item.isPending && !item.hasWarning) return false;
        } else if (_statusFilter == 'overdue') {
          if (item.isFullyPaid || !item.isPaymentOverdue) return false;
        } else if (_statusFilter == 'paid') {
          if (!item.isFullyPaid) return false;
        } else if (_statusFilter == 'bounced') {
          if (item.chequeDetails?.status != ChequeStatus.bounced) return false;
        }
      }

      // 5. Date Filter
      if (_dateFilter == 'recent2days') {
        final todayStart = DateTime(now.year, now.month, now.day);
        final yesterdayStart = todayStart.subtract(const Duration(days: 1));
        final tomorrowStart = todayStart.add(const Duration(days: 1));
        if (item.date.isBefore(yesterdayStart) || !item.date.isBefore(tomorrowStart)) {
          return false;
        }
      } else if (_dateFilter == 'today') {
        if (item.date.year != now.year ||
            item.date.month != now.month ||
            item.date.day != now.day) {
          return false;
        }
      } else if (_dateFilter == 'week') {
        final sevenDaysAgo = now.subtract(const Duration(days: 7));
        if (item.date.isBefore(sevenDaysAgo)) return false;
      } else if (_dateFilter == 'month') {
        final thirtyDaysAgo = now.subtract(const Duration(days: 30));
        if (item.date.isBefore(thirtyDaysAgo)) return false;
      } else if (_dateFilter == 'monthly_picker' &&
          _selectedMonth != null &&
          _selectedYear != null) {
        if (item.date.month != _selectedMonth ||
            item.date.year != _selectedYear) {
          return false;
        }
      } else if (_dateFilter == 'custom' &&
          _customStartDate != null &&
          _customEndDate != null) {
        final startBound = DateTime(_customStartDate!.year, _customStartDate!.month, _customStartDate!.day);
        final endBound = DateTime(_customEndDate!.year, _customEndDate!.month, _customEndDate!.day, 23, 59, 59, 999);
        if (item.date.isBefore(startBound) || item.date.isAfter(endBound)) {
          return false;
        }
      }

      return true;
    }).toList();

    // 6. Sorting (Date or Challan #)
    if (_sortField == ChallanSortField.challanNo) {
      result.sort((a, b) => Formatters.compareChallanNumbers(
            a.challanNo,
            b.challanNo,
            ascending: _sortAscending,
          ));
    } else {
      result.sort((a, b) =>
          _sortAscending ? a.date.compareTo(b.date) : b.date.compareTo(a.date));
    }

    _cachedFilteredChallans = result;
    return result;
  }

  // --- FILTER SUMMARY DESCRIPTION ---
  String get activeFilterSummary {
    final List<String> parts = [];

    // Party description
    if (_selectedPartyIds.isEmpty) {
      parts.add('All Parties');
    } else if (_selectedPartyIds.length == 1) {
      final p = _parties.firstWhere((p) => p.id == _selectedPartyIds.first,
          orElse: () => Party(id: '', name: 'Selected Party', createdAt: DateTime.now()));
      parts.add('Party: ${p.name}');
    } else {
      parts.add('${_selectedPartyIds.length} Selected Parties');
    }

    // Date description
    if (_dateFilter == 'monthly_picker' && _selectedMonth != null && _selectedYear != null) {
      final date = DateTime(_selectedYear!, _selectedMonth!);
      parts.add('Month: ${DateFormat('MMMM yyyy').format(date)}');
    } else if (_dateFilter == 'recent2days') {
      parts.add('Period: Today & Yesterday');
    } else if (_dateFilter == 'today') {
      parts.add('Period: Today');
    } else if (_dateFilter == 'week') {
      parts.add('Period: Last 7 Days');
    } else if (_dateFilter == 'month') {
      parts.add('Period: Last 30 Days');
    } else if (_dateFilter == 'custom' && _customStartDate != null && _customEndDate != null) {
      parts.add(
          'Period: ${DateFormat('dd/MM/yy').format(_customStartDate!)} - ${DateFormat('dd/MM/yy').format(_customEndDate!)}');
    } else {
      parts.add('Period: All Time');
    }

    // Payment & Status
    if (_paymentOptionFilter != null) {
      parts.add('Mode: ${_paymentOptionFilter!.label}');
    }
    if (_statusFilter != null && _statusFilter != 'all') {
      if (_statusFilter == 'overdue') {
        parts.add('Status: OVERDUE 🚨');
      } else {
        parts.add('Status: ${_statusFilter!.toUpperCase()}');
      }
    }

    if (_sortField == ChallanSortField.challanNo) {
      parts.add('Sort: Challan # (${_sortAscending ? "1 → 9 (Asc)" : "9 → 1 (Desc)"})');
    } else {
      parts.add('Sort: Date (${_sortAscending ? "Oldest First (Asc)" : "Newest First (Desc)"})');
    }

    return parts.join(' • ');
  }

  // Available unique months from data (for month dropdown)
  List<DateTime> get availableMonths {
    final Set<String> seen = {};
    final List<DateTime> list = [];
    for (var c in _challans) {
      final key = '${c.date.year}-${c.date.month}';
      if (!seen.contains(key)) {
        seen.add(key);
        list.add(DateTime(c.date.year, c.date.month, 1));
      }
    }
    list.sort((a, b) => b.compareTo(a)); // Newest month first
    return list;
  }

  // --- SUMMARY TOTALS (SINGLE-PASS CACHED) ---
  void _ensureSummaryTotals() {
    if (_cachedTotalChallan != null) return;
    double challanSum = 0.0;
    double discountSum = 0.0;
    double finalSum = 0.0;
    double paidSum = 0.0;
    double gstSum = 0.0;
    double unpaidSum = 0.0;
    double receivedSum = 0.0;
    int warningCount = 0;

    for (final c in filteredChallans) {
      challanSum += c.challanAmount;
      discountSum += c.discountAmount;
      finalSum += c.finalAmount;
      paidSum += c.paidAmount;
      gstSum += c.gstAmount;
      if (c.paymentOption == PaymentOption.cash) {
        unpaidSum += c.remainingAmount;
        receivedSum += c.paidAmount;
      } else if (c.paymentOption == PaymentOption.cheque) {
        if (c.chequeDetails?.status == ChequeStatus.cleared) {
          receivedSum += c.finalAmount;
        } else {
          unpaidSum += c.finalAmount;
        }
      }
      if (c.hasWarning) warningCount++;
    }

    _cachedTotalChallan = challanSum;
    _cachedTotalDiscount = discountSum;
    _cachedTotalFinal = finalSum;
    _cachedTotalPaid = paidSum;
    _cachedTotalGst = gstSum;
    _cachedTotalUnpaid = unpaidSum;
    _cachedTotalReceived = receivedSum;
    _cachedUnpaidWarningCount = warningCount;
  }

  double get totalChallanAmount {
    _ensureSummaryTotals();
    return _cachedTotalChallan!;
  }

  double get totalDiscountAmount {
    _ensureSummaryTotals();
    return _cachedTotalDiscount!;
  }

  double get totalFinalAmount {
    _ensureSummaryTotals();
    return _cachedTotalFinal!;
  }

  double get totalPaidAmount {
    _ensureSummaryTotals();
    return _cachedTotalPaid!;
  }

  double get totalGstAmount {
    _ensureSummaryTotals();
    return _cachedTotalGst!;
  }

  double get totalUnpaidAmount {
    _ensureSummaryTotals();
    return _cachedTotalUnpaid!;
  }

  double get totalReceivedAmount {
    _ensureSummaryTotals();
    return _cachedTotalReceived!;
  }

  int get unpaidWarningCount {
    _ensureSummaryTotals();
    return _cachedUnpaidWarningCount!;
  }

  /// Active overdue unpaid challans (due date passed and entry is not fully paid)
  List<ChallanEntry> get overdueChallans => _cachedOverdueChallans ??=
      challans.where((c) => !c.isFullyPaid && c.isPaymentOverdue).toList();

  int get overdueCount => overdueChallans.length;

  double get overdueAmount {
    double sum = 0.0;
    for (var c in overdueChallans) {
      if (c.paymentOption == PaymentOption.cash) {
        sum += c.remainingAmount;
      } else if (c.paymentOption == PaymentOption.cheque &&
          c.chequeDetails?.status != ChequeStatus.cleared) {
        sum += c.finalAmount;
      }
    }
    return sum;
  }

  // --- CRUD & RECYCLE BIN: PARTIES ---
  Future<Party> addParty({
    required String name,
    String phone = '',
    String address = '',
    String gstNumber = '',
    double defaultDiscountPercent = 0.0,
    String performedBy = 'OM MAVTAR',
    String userRole = 'MASTER',
  }) async {
    final party = Party(
      id: _uuid.v4(),
      name: name.trim(),
      phone: phone.trim(),
      address: address.trim(),
      gstNumber: gstNumber.trim(),
      defaultDiscountPercent: defaultDiscountPercent,
      createdAt: DateTime.now(),
      createdBy: performedBy,
    );
    _parties.add(party);
    await _storage.saveParties(_parties);

    await logAction(
      action: AuditAction.create,
      entityType: AuditEntityType.party,
      entityId: party.id,
      entityTitle: party.name,
      performedBy: performedBy,
      userRole: userRole,
      description: 'Registered new commercial party: ${party.name}',
    );

    notifyListeners();
    return party;
  }

  Future<void> updateParty(Party updated, {String performedBy = 'OM MAVTAR', String userRole = 'MASTER'}) async {
    final idx = _parties.indexWhere((p) => p.id == updated.id);
    if (idx != -1) {
      final oldName = _parties[idx].name;
      _parties[idx] = updated.copyWith(
        lastModifiedBy: performedBy,
        lastModifiedAt: DateTime.now(),
      );
      bool challansChanged = false;
      bool designsChanged = false;
      if (oldName != updated.name) {
        for (int i = 0; i < _challans.length; i++) {
          if (_challans[i].partyId == updated.id && _challans[i].partyName != updated.name) {
            _challans[i] = _challans[i].copyWith(partyName: updated.name);
            challansChanged = true;
          }
        }
        for (int i = 0; i < _repeatedDesigns.length; i++) {
          if (_repeatedDesigns[i].partyId == updated.id &&
              _repeatedDesigns[i].partyName != updated.name) {
            _repeatedDesigns[i] = _repeatedDesigns[i].copyWith(
              partyName: updated.name,
              updatedAt: DateTime.now(),
            );
            designsChanged = true;
          }
        }
      }
      await _storage.saveParties(_parties);
      if (challansChanged) {
        await _storage.saveChallans(_challans);
      }
      if (designsChanged) {
        await _storage.saveRepeatedDesigns(_repeatedDesigns);
      }

      await logAction(
        action: AuditAction.update,
        entityType: AuditEntityType.party,
        entityId: updated.id,
        entityTitle: updated.name,
        performedBy: performedBy,
        userRole: userRole,
        description: 'Updated party profile details for ${updated.name}',
      );

      notifyListeners();
    }
  }

  Future<void> moveToBinParty(String partyId, {String performedBy = 'OM MAVTAR', String userRole = 'MASTER'}) async {
    final idx = _parties.indexWhere((p) => p.id == partyId);
    if (idx != -1) {
      final p = _parties[idx];
      _parties[idx] = p.copyWith(
        isDeleted: true,
        deletedAt: DateTime.now(),
        deletedBy: performedBy,
      );
      _selectedPartyIds.remove(partyId);
      await _storage.saveParties(_parties);

      await logAction(
        action: AuditAction.softDelete,
        entityType: AuditEntityType.party,
        entityId: p.id,
        entityTitle: p.name,
        performedBy: performedBy,
        userRole: userRole,
        description: 'Moved party ${p.name} to Recycle Bin',
      );

      notifyListeners();
    }
  }

  Future<void> restoreParty(String partyId, {String performedBy = 'OM MAVTAR', String userRole = 'MASTER'}) async {
    final idx = _parties.indexWhere((p) => p.id == partyId);
    if (idx != -1) {
      final p = _parties[idx];
      _parties[idx] = p.copyWith(
        isDeleted: false,
        clearDeletedAt: true,
      );
      await _storage.saveParties(_parties);

      await logAction(
        action: AuditAction.restore,
        entityType: AuditEntityType.party,
        entityId: p.id,
        entityTitle: p.name,
        performedBy: performedBy,
        userRole: userRole,
        description: 'Restored party ${p.name} from Recycle Bin to active directory',
      );

      notifyListeners();
    }
  }

  Future<void> deletePermanentlyParty(String partyId, {String performedBy = 'OM MAVTAR', String userRole = 'MASTER'}) async {
    final idx = _parties.indexWhere((p) => p.id == partyId);
    final partyName = idx != -1 ? _parties[idx].name : partyId;
    _parties.removeWhere((p) => p.id == partyId);
    _selectedPartyIds.remove(partyId);
    await _storage.saveParties(_parties);

    await logAction(
      action: AuditAction.permanentDelete,
      entityType: AuditEntityType.party,
      entityId: partyId,
      entityTitle: partyName,
      performedBy: performedBy,
      userRole: userRole,
      description: 'Permanently purged party record for $partyName from database',
    );

    notifyListeners();
  }

  /// Backward compatibility: Deleting a party moves it to the Recycle Bin
  Future<void> deleteParty(String partyId) => moveToBinParty(partyId);

  // --- CRUD & RECYCLE BIN: CHALLAN ENTRIES ---
  /// Returns an active Challan matching the same Date + Party + Challan No.,
  /// or `null` if none exists (used to prevent accidental duplicate entries).
  ChallanEntry? findDuplicateChallan({
    required DateTime date,
    required String challanNo,
    required String partyId,
    String? partyName,
    String? excludeId,
  }) {
    final normNo = challanNo.trim().toUpperCase();
    if (normNo.isEmpty) return null;
    final normParty = (partyName ?? '').trim().toUpperCase();

    for (final c in _challans) {
      if (c.isDeleted) continue;
      if (excludeId != null && c.id == excludeId) continue;
      final sameDate = c.date.year == date.year &&
          c.date.month == date.month &&
          c.date.day == date.day;
      if (!sameDate) continue;
      if (c.challanNo.trim().toUpperCase() != normNo) continue;
      final sameParty = (partyId.isNotEmpty && c.partyId == partyId) ||
          (normParty.isNotEmpty && c.partyName.trim().toUpperCase() == normParty);
      if (sameParty) return c;
    }
    return null;
  }

  Future<ChallanEntry> addChallan({
    required DateTime date,
    required String challanNo,
    required String partyId,
    required String partyName,
    String designNo = '',
    String description = '',
    double qty = 0.0,
    double rate = 0.0,
    required double challanAmount,
    double discountAmount = 0.0,
    double discountPercent = 0.0,
    required double finalAmount,
    double? paidAmount,
    String gstBillNo = '',
    double gstAmount = 0.0,
    PaymentOption paymentOption = PaymentOption.cash,
    bool isCashPaid = true,
    ChequeDetails? chequeDetails,
    DateTime? paymentDueDate,
    String notes = '',
    List<ChallanLineItem> items = const [],
    String performedBy = 'OM MAVTAR',
    String userRole = 'MASTER',
  }) async {
    final entry = ChallanEntry(
      id: _uuid.v4(),
      date: date,
      challanNo: challanNo.trim(),
      partyId: partyId,
      partyName: partyName.trim(),
      designNo: designNo.trim(),
      description: description.trim(),
      qty: qty,
      rate: rate,
      challanAmount: challanAmount,
      discountAmount: discountAmount,
      discountPercent: discountPercent,
      finalAmount: finalAmount,
      paidAmount: paidAmount,
      gstBillNo: gstBillNo.trim(),
      gstAmount: gstAmount,
      paymentOption: paymentOption,
      isCashPaid: isCashPaid,
      chequeDetails: chequeDetails,
      paymentDueDate: paymentDueDate,
      notes: notes.trim(),
      items: items,
      createdAt: DateTime.now(),
      createdBy: performedBy,
    );

    _challans.insert(0, entry);
    _lastUsedChallanDate = date;
    _lastAddedChallanNo = challanNo.trim();
    await _storage.saveLastUsedChallanDate(date);
    await _storage.saveChallans(_challans);
    await _syncChallanCashbookEntry(entry);

    await logAction(
      action: AuditAction.create,
      entityType: AuditEntityType.challan,
      entityId: entry.id,
      entityTitle: 'Challan #${entry.challanNo} (${entry.partyName})',
      performedBy: performedBy,
      userRole: userRole,
      description: 'Created delivery challan #${entry.challanNo} for ${entry.partyName} (Final Amt: ₹${Formatters.currency(entry.finalAmount)})',
    );

    notifyListeners();
    return entry;
  }

  Future<void> updateChallan(ChallanEntry updated, {String performedBy = 'OM MAVTAR', String userRole = 'MASTER'}) async {
    final idx = _challans.indexWhere((c) => c.id == updated.id);
    if (idx != -1) {
      final stamped = updated.copyWith(
        lastModifiedBy: performedBy,
        lastModifiedAt: DateTime.now(),
      );
      _challans[idx] = stamped;
      await _storage.saveChallans(_challans);
      await _syncChallanCashbookEntry(stamped);

      await logAction(
        action: AuditAction.update,
        entityType: AuditEntityType.challan,
        entityId: stamped.id,
        entityTitle: 'Challan #${stamped.challanNo} (${stamped.partyName})',
        performedBy: performedBy,
        userRole: userRole,
        description: 'Updated challan #${stamped.challanNo} details (Final Amt: ₹${Formatters.currency(stamped.finalAmount)})',
      );

      notifyListeners();
    }
  }

  Future<void> moveToBinChallan(String id, {String performedBy = 'OM MAVTAR', String userRole = 'MASTER'}) async {
    final idx = _challans.indexWhere((c) => c.id == id);
    if (idx != -1) {
      final c = _challans[idx];
      _challans[idx] = c.copyWith(
        isDeleted: true,
        deletedAt: DateTime.now(),
        deletedBy: performedBy,
      );
      await _storage.saveChallans(_challans);
      await _removeChallanCashbookEntry(c.id);

      await logAction(
        action: AuditAction.softDelete,
        entityType: AuditEntityType.challan,
        entityId: c.id,
        entityTitle: 'Challan #${c.challanNo} (${c.partyName})',
        performedBy: performedBy,
        userRole: userRole,
        description: 'Moved challan #${c.challanNo} to Recycle Bin',
      );

      notifyListeners();
    }
  }

  Future<void> restoreChallan(String id, {String performedBy = 'OM MAVTAR', String userRole = 'MASTER'}) async {
    final idx = _challans.indexWhere((c) => c.id == id);
    if (idx != -1) {
      final c = _challans[idx];
      final restored = c.copyWith(
        isDeleted: false,
        clearDeletedAt: true,
      );
      _challans[idx] = restored;
      await _storage.saveChallans(_challans);
      await _syncChallanCashbookEntry(restored);

      await logAction(
        action: AuditAction.restore,
        entityType: AuditEntityType.challan,
        entityId: c.id,
        entityTitle: 'Challan #${c.challanNo} (${c.partyName})',
        performedBy: performedBy,
        userRole: userRole,
        description: 'Restored challan #${c.challanNo} from Recycle Bin to active ledger',
      );

      notifyListeners();
    }
  }

  Future<void> deletePermanentlyChallan(String id, {String performedBy = 'OM MAVTAR', String userRole = 'MASTER'}) async {
    final idx = _challans.indexWhere((c) => c.id == id);
    final title = idx != -1 ? 'Challan #${_challans[idx].challanNo} (${_challans[idx].partyName})' : 'Challan ID $id';
    _challans.removeWhere((c) => c.id == id);
    await _storage.saveChallans(_challans);
    await _removeChallanCashbookEntry(id);

    await logAction(
      action: AuditAction.permanentDelete,
      entityType: AuditEntityType.challan,
      entityId: id,
      entityTitle: title,
      performedBy: performedBy,
      userRole: userRole,
      description: 'Permanently purged challan record ($title) from database',
    );

    notifyListeners();
  }

  Future<void> _syncChallanCashbookEntry(ChallanEntry entry) async {
    if (!_autoSyncCashToCashbook) return;
    final linkedId = 'challan_cash_${entry.id}';
    final shouldExist = !entry.isDeleted &&
        entry.paymentOption == PaymentOption.cash &&
        entry.paidAmount > 0;
    final existingIdx = _cashBookEntries.indexWhere((e) => e.id == linkedId);
    if (!shouldExist) {
      if (existingIdx != -1) {
        _cashBookEntries.removeAt(existingIdx);
        await _storage.saveCashBookEntries(_cashBookEntries);
      }
      return;
    }

    final synced = CashBookEntry(
      id: linkedId,
      type: CashBookType.cashIn,
      date: entry.date,
      description: 'Challan #${entry.challanNo} • ${entry.partyName}',
      amount: entry.paidAmount,
      notes: 'Auto-synced from Cash Challan',
      createdAt: entry.createdAt,
    );
    if (existingIdx != -1) {
      _cashBookEntries[existingIdx] = synced;
    } else {
      _cashBookEntries.insert(0, synced);
    }
    _cashBookEntries.sort((a, b) => b.date.compareTo(a.date));
    await _storage.saveCashBookEntries(_cashBookEntries);
  }

  Future<void> _removeChallanCashbookEntry(String challanId) async {
    final linkedId = 'challan_cash_$challanId';
    final before = _cashBookEntries.length;
    _cashBookEntries.removeWhere((e) => e.id == linkedId);
    if (_cashBookEntries.length != before) {
      await _storage.saveCashBookEntries(_cashBookEntries);
    }
  }

  /// Backward compatibility: Deleting a challan moves it to the Recycle Bin
  Future<void> deleteChallan(String id) => moveToBinChallan(id);

  /// Moves multiple Challans to the Recycle Bin in one batch.
  Future<void> moveMultipleChallansToBin(List<String> ids) async {
    for (final id in ids) {
      await moveToBinChallan(id);
    }
  }

  /// Moves multiple Parties to the Recycle Bin in one batch.
  Future<void> moveMultiplePartiesToBin(List<String> ids) async {
    for (final id in ids) {
      await moveToBinParty(id);
    }
  }

  // --- EMPTY RECYCLE BIN ---
  Future<void> emptyRecycleBin({String performedBy = 'OM MAVTAR', String userRole = 'MASTER'}) async {
    final deletedIncomeExpenseCount = _incomeExpenseEntries.where((e) => e.isDeleted).length;
    final deletedPrCount = _paymentReceiveEntries.where((e) => e.isDeleted).length;
    final deletedRdCount = _repeatedDesigns.where((d) => d.isDeleted).length;
    final count = deletedChallans.length +
        deletedParties.length +
        deletedIncomeExpenseCount +
        deletedPrCount +
        deletedRdCount;
    _challans.removeWhere((c) => c.isDeleted);
    _parties.removeWhere((p) => p.isDeleted);
    _incomeExpenseEntries.removeWhere((e) => e.isDeleted);
    _paymentReceiveEntries.removeWhere((e) => e.isDeleted);
    _repeatedDesigns.removeWhere((d) => d.isDeleted);
    await _storage.saveChallans(_challans);
    await _storage.saveParties(_parties);
    await _storage.saveIncomeExpenseEntries(_incomeExpenseEntries);
    await _storage.savePaymentReceiveEntries(_paymentReceiveEntries);
    await _storage.saveRepeatedDesigns(_repeatedDesigns);

    await logAction(
      action: AuditAction.permanentDelete,
      entityType: AuditEntityType.settings,
      entityId: 'recycle_bin',
      entityTitle: 'Recycle Bin',
      performedBy: performedBy,
      userRole: userRole,
      description: 'Emptied Recycle Bin: permanently purged $count soft-deleted records',
    );

    notifyListeners();
  }


  // --- THEME & COLOR CUSTOMIZATION ---
  Future<void> toggleTheme() async {
    _isDarkMode = !_isDarkMode;
    await _storage.setDarkMode(_isDarkMode);
    notifyListeners();
  }

  Future<void> setThemePreset(String name, Color primary) async {
    _themePreset = name;
    _primaryColor = primary;
    AppColors.primary = primary;
    await _storage.setThemePresetName(name);
    await _storage.setThemePrimaryColorValue(primary.toARGB32());
    notifyListeners();
  }

  Future<void> setPrimaryColor(Color color) async {
    _primaryColor = color;
    AppColors.primary = color;
    _themePreset = 'Custom';
    await _storage.setThemePresetName('Custom');
    await _storage.setThemePrimaryColorValue(color.toARGB32());
    notifyListeners();
  }

  Future<void> setSuccessColor(Color color) async {
    _successColor = color;
    await _storage.setStatusSuccessColorValue(color.toARGB32());
    notifyListeners();
  }

  Future<void> setWarningColor(Color color) async {
    _warningColor = color;
    await _storage.setStatusWarningColorValue(color.toARGB32());
    notifyListeners();
  }

  Future<void> setPartialColor(Color color) async {
    _partialColor = color;
    await _storage.setStatusPartialColorValue(color.toARGB32());
    notifyListeners();
  }

  Future<void> setHighContrast(bool value) async {
    _isHighContrast = value;
    await _storage.setHighContrast(value);
    notifyListeners();
  }


  // --- AUDIT TRAIL & HISTORY LOGGING ---
  Future<void> addAuditLog(AuditLogEntry entry) async {
    _auditLogs.insert(0, entry);
    if (_auditLogs.length > 2000) {
      _auditLogs = _auditLogs.sublist(0, 2000);
    }
    await _storage.saveAuditLogs(_auditLogs);
    notifyListeners();
  }

  Future<void> logAction({
    required AuditAction action,
    required AuditEntityType entityType,
    required String entityId,
    required String entityTitle,
    String performedBy = 'OM MAVTAR',
    String userRole = 'MASTER',
    required String description,
    Map<String, dynamic> metadata = const {},
  }) async {
    final entry = AuditLogEntry(
      id: _uuid.v4(),
      timestamp: DateTime.now(),
      action: action,
      entityType: entityType,
      entityId: entityId,
      entityTitle: entityTitle,
      performedBy: performedBy,
      userRole: userRole,
      description: description,
      metadata: metadata,
    );
    await addAuditLog(entry);
  }

  Future<void> clearAuditLogs() async {
    _auditLogs.clear();
    await _storage.saveAuditLogs(_auditLogs);
    notifyListeners();
  }

  /// Indexed SQLite query for 1L–10L record paging without full-table memory scans.
  Future<List<ChallanEntry>> queryChallansPageFromDb({
    DateTime? startDate,
    DateTime? endDate,
    String? partyId,
    String? searchQuery,
    int page = 0,
    int pageSize = 50,
  }) =>
      _storage.db.queryChallansFiltered(
        startDate: startDate,
        endDate: endDate,
        partyId: partyId,
        searchQuery: searchQuery,
        limit: pageSize,
        offset: page * pageSize,
      );

  // --- BACKUP & RESTORE ---
}
