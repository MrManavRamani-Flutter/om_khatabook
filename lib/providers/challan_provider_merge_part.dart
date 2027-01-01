part of 'challan_provider.dart';

extension ChallanProviderMergeExt on ChallanProvider {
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
    _notify();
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
    _notify();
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
    _notify();
    return snap.label;
  }
}

