part of 'challan_provider.dart';

extension ChallanProviderBackupImportExt on ChallanProvider {
  Future<BackupImportSummary> importBackupWithStrategy({
    required String jsonString,
    required BackupImportMode mode,
    bool importBranding = true,
    String performedBy = 'OM MAVTAR',
  }) async {
    final analysis = analyzeBackupJson(jsonString);
    if (!analysis.isValid) {
      return BackupImportSummary(
        success: false,
        mode: mode,
        message: analysis.errorMessage ?? 'Invalid backup JSON data.',
      );
    }

    if (mode == BackupImportMode.replace) {
      // 1. CLEAN REPLACE (Overwrites database with backup data)
      final newParties = List<Party>.from(analysis.parties);
      final newChallans = <ChallanEntry>[];

      final partyMap = {for (var p in newParties) p.name.trim().toUpperCase(): p};
      for (var c in analysis.challans) {
        var resolvedPartyId = c.partyId;
        if (resolvedPartyId.isEmpty || !newParties.any((p) => p.id == resolvedPartyId)) {
          final existingP = partyMap[c.partyName.trim().toUpperCase()];
          if (existingP != null) {
            resolvedPartyId = existingP.id;
          } else if (c.partyName.trim().isNotEmpty) {
            final np = Party(
              id: 'party_${_uuid.v4()}',
              name: c.partyName.trim(),
              createdAt: DateTime.now(),
            );
            newParties.add(np);
            partyMap[np.name.trim().toUpperCase()] = np;
            resolvedPartyId = np.id;
          }
        }
        newChallans.add(c.copyWith(partyId: resolvedPartyId));
      }

      // Sort DESCENDING by date (newest/current date first)
      newChallans.sort((a, b) => b.date.compareTo(a.date));

      final dedupParties = <Party>[];
      final replacePartyIdRemap = <String, String>{};
      for (final p in newParties) {
        final existingIdx = dedupParties.indexWhere(
          (x) =>
              x.id == p.id ||
              x.name.trim().toUpperCase() == p.name.trim().toUpperCase(),
        );
        if (existingIdx == -1) {
          dedupParties.add(p);
          replacePartyIdRemap[p.id] = p.id;
        } else {
          final kept = dedupParties[existingIdx];
          replacePartyIdRemap[p.id] = kept.id;
        }
      }
      final dedupChallans = <ChallanEntry>[];
      for (final rawC in newChallans) {
        final c = rawC.copyWith(
          partyId: replacePartyIdRemap[rawC.partyId] ?? rawC.partyId,
        );
        if (!dedupChallans.any(
          (x) =>
              x.id == c.id ||
              ChallanProvider.isSameChallanContent(x, c) ||
              ChallanProvider.isSameChallanIdentity(x, c),
        )) {
          dedupChallans.add(c);
        }
      }

      _parties = dedupParties;
      _challans = dedupChallans;
      _sortAscending = false;

      await _storage.saveParties(_parties);
      await _storage.saveChallans(_challans);
      final dedupEntries = <IncomeExpenseEntry>[];
      for (final e in analysis.incomeExpenseEntries) {
        if (!dedupEntries.any(
          (x) =>
              x.id == e.id ||
              ChallanProvider.isSameIncomeExpenseContent(x, e),
        )) {
          dedupEntries.add(e);
        }
      }
      _incomeExpenseEntries = dedupEntries;
      await _storage.saveIncomeExpenseEntries(_incomeExpenseEntries);

      if (analysis.ledgerCategoryItems.isNotEmpty) {
        _ledgerCategoryItems = List.from(analysis.ledgerCategoryItems);
        await _storage.saveLedgerCategoryItems(_ledgerCategoryItems);
      } else if (_ledgerCategoryItems.isEmpty) {
        _ledgerCategoryItems = LedgerCategoryItem.defaultItems();
        await _storage.saveLedgerCategoryItems(_ledgerCategoryItems);
      }

      _bankAccounts = List.from(analysis.bankAccounts);
      // Auto-seed bankAccounts from legacy Cheque entries if backup predates Banks feature
      if (_bankAccounts.isEmpty && _challans.isNotEmpty) {
        final existingNames = <String>{};
        for (final c in _challans) {
          final bName = c.chequeDetails?.bankName.trim() ?? '';
          if (bName.isNotEmpty && existingNames.add(bName.toLowerCase())) {
            _bankAccounts.add(BankAccount(
              id: 'bank_${_uuid.v4()}',
              bankName: bName,
              accountName: '',
              accountNumber: '',
              createdAt: c.createdAt,
            ));
          }
        }
      }
      await _storage.saveBankAccounts(_bankAccounts);

      if (analysis.challanDescriptions.isNotEmpty) {
        _challanDescriptions = List.from(analysis.challanDescriptions);
        await _storage.saveChallanDescriptions(_challanDescriptions);
      }
      if (analysis.challanSizes.isNotEmpty) {
        const legacySizes = ['S', 'M', 'L', 'XL', 'XXL', '3XL', 'FREE SIZE', '3.5', '4.0'];
        final isUntouchedLegacy = analysis.challanSizes.length == legacySizes.length &&
            List.generate(legacySizes.length, (i) => analysis.challanSizes[i] == legacySizes[i])
                .every((m) => m);
        _challanSizes = isUntouchedLegacy
            ? List<String>.from(StorageService.defaultChallanSizes)
            : List.from(analysis.challanSizes);
        await _storage.saveChallanSizes(_challanSizes);
      }

      if (importBranding && analysis.branding != null) {
        await _applyBranding(analysis.branding!);
      }

      final dedupCashBook = <CashBookEntry>[];
      for (final e in analysis.cashBookEntries) {
        if (!_autoSyncCashToCashbook &&
            ChallanProvider.isAutoSyncedChallanCashEntry(e)) {
          continue;
        }
        if (!dedupCashBook.any(
          (x) => x.id == e.id || ChallanProvider.isSameCashBookContent(x, e),
        )) {
          dedupCashBook.add(e);
        }
      }
      _cashBookEntries = dedupCashBook;
      _cashBookEntries.sort((a, b) => b.date.compareTo(a.date));
      await _storage.saveCashBookEntries(_cashBookEntries);
      _cashBookSections = analysis.cashBookSections.isNotEmpty
          ? List.from(analysis.cashBookSections)
          : [CashBookEntry.defaultSection];
      for (final e in _cashBookEntries) {
        if (!_cashBookSections.any(
          (s) => s.toLowerCase() == e.effectiveSection.toLowerCase(),
        )) {
          _cashBookSections.add(e.effectiveSection);
        }
      }
      await _storage.saveCashBookSections(_cashBookSections);
      _deletedCashBookSections = List.from(analysis.deletedCashBookSections);
      await _storage.saveDeletedCashBookSectionsRaw(
        _deletedCashBookSections.map((d) => d.toJson()).toList(),
      );
      _firms = analysis.firms.isNotEmpty
          ? List.from(analysis.firms)
          : FirmAccount.defaultFirms();
      await _storage.saveFirms(_firms);
      final dedupPayRec = <PaymentReceiveEntry>[];
      for (final p in analysis.paymentReceiveEntries) {
        if (!dedupPayRec.any(
          (x) =>
              x.id == p.id ||
              ChallanProvider.isSamePaymentReceiveContent(x, p),
        )) {
          dedupPayRec.add(p);
        }
      }
      dedupPayRec.sort((a, b) => b.aavelDate.compareTo(a.aavelDate));
      _paymentReceiveEntries = dedupPayRec;
      await _storage.savePaymentReceiveEntries(_paymentReceiveEntries);
      final dedupRepDesigns = <RepeatedDesign>[];
      for (final rd in analysis.repeatedDesigns) {
        if (!dedupRepDesigns.any(
          (x) => x.id == rd.id || x.identityKey == rd.identityKey,
        )) {
          dedupRepDesigns.add(rd);
        }
      }
      _repeatedDesigns = dedupRepDesigns;
      await _storage.saveRepeatedDesigns(_repeatedDesigns);
      if (analysis.cashBookAlertLimit != null) {
        _cashBookAlertLimit = analysis.cashBookAlertLimit!;
        await _storage.setCashBookAlertLimit(_cashBookAlertLimit);
      }
      if (analysis.auditLogs.isNotEmpty) {
        final dedupLogs = <AuditLogEntry>[];
        for (final log in analysis.auditLogs) {
          if (!dedupLogs.any((x) => x.id == log.id)) {
            dedupLogs.add(log);
          }
        }
        dedupLogs.sort((a, b) => b.timestamp.compareTo(a.timestamp));
        _auditLogs = dedupLogs;
        await _storage.saveAuditLogs(_auditLogs);
      }
      if (analysis.users.isNotEmpty) {
        final dedupUsers = <AppUser>[];
        for (final u in analysis.users) {
          if (!dedupUsers.any(
            (x) => x.id == u.id || x.username.toLowerCase() == u.username.toLowerCase(),
          )) {
            dedupUsers.add(u);
          }
        }
        await _storage.saveUsers(dedupUsers);
      }
      if (analysis.customRoles.isNotEmpty) {
        final dedupRoles = <AppRole>[];
        for (final r in analysis.customRoles) {
          if (!dedupRoles.any(
            (x) => x.id == r.id || x.name.toLowerCase() == r.name.toLowerCase(),
          )) {
            dedupRoles.add(r);
          }
        }
        await _storage.saveCustomRoles(dedupRoles);
      }
      if (analysis.rolePermissions != null && analysis.rolePermissions!.isNotEmpty) {
        await _storage.saveRolePermissions(analysis.rolePermissions!);
      }
      if (_challans.isNotEmpty) {
        final latest = _challans.reduce(
          (a, b) => a.createdAt.isAfter(b.createdAt) ? a : b,
        );
        _lastUsedChallanDate = latest.date;
        _lastAddedChallanNo = latest.challanNo;
        await _storage.saveLastUsedChallanDate(latest.date);
      }

      await addAuditLog(AuditLogEntry(
        id: _uuid.v4(),
        timestamp: DateTime.now(),
        action: AuditAction.settingsChange,
        entityType: AuditEntityType.settings,
        entityId: 'backup_restore_replace',
        entityTitle: 'Backup Restored (Clean Replace)',
        performedBy: performedBy,
        userRole: 'MASTER',
        description: 'Clean overwrite with backup: ${_challans.length} challans, ${_parties.length} parties loaded.',
      ));

      notifyListeners();

      return BackupImportSummary(
        success: true,
        mode: mode,
        challansAdded: _challans.length,
        partiesAdded: _parties.length,
        totalActiveChallans: _challans.length,
        totalActiveParties: _parties.length,
        message: 'Database replaced successfully with ${_challans.length} challans and ${_parties.length} parties.',
      );
    } else {
      // 2. COMBINE & MERGE WITH DEDUPLICATION AND COLLISION RESOLUTION
      int challansAdded = 0;
      int challansDuplicateSkipped = 0;
      int partiesAdded = 0;
      int partiesDuplicateSkipped = 0;

      final existingPartyById = {for (var p in _parties) p.id: p};
      final existingPartyByName = {for (var p in _parties) p.name.trim().toUpperCase(): p};
      final Map<String, String> partyIdRemap = {};

      for (var party in analysis.parties) {
        final normName = party.name.trim().toUpperCase();
        if (existingPartyById.containsKey(party.id)) {
          final existing = existingPartyById[party.id]!;
          if (ChallanProvider.isSamePartyContent(existing, party) ||
              existing.name.trim().toUpperCase() == normName) {
            partyIdRemap[party.id] = existing.id;
            partiesDuplicateSkipped++;
          } else {
            final newId = 'party_${_uuid.v4()}';
            final newParty = party.copyWith(id: newId);
            _parties.add(newParty);
            partyIdRemap[party.id] = newId;
            existingPartyById[newId] = newParty;
            existingPartyByName[normName] = newParty;
            partiesAdded++;
          }
        } else if (existingPartyByName.containsKey(normName)) {
          final existing = existingPartyByName[normName]!;
          partyIdRemap[party.id] = existing.id;
          // Enrich missing contact details without creating duplicate party
          if ((existing.phone.isEmpty && party.phone.isNotEmpty) ||
              (existing.address.isEmpty && party.address.isNotEmpty) ||
              (existing.gstNumber.isEmpty && party.gstNumber.isNotEmpty)) {
            final pIdx = _parties.indexWhere((x) => x.id == existing.id);
            if (pIdx != -1) {
              final enriched = existing.copyWith(
                phone: existing.phone.isEmpty ? party.phone : existing.phone,
                address:
                    existing.address.isEmpty ? party.address : existing.address,
                gstNumber: existing.gstNumber.isEmpty
                    ? party.gstNumber
                    : existing.gstNumber,
              );
              _parties[pIdx] = enriched;
              existingPartyById[existing.id] = enriched;
              existingPartyByName[normName] = enriched;
            }
          }
          partiesDuplicateSkipped++;
        } else {
          _parties.add(party);
          partyIdRemap[party.id] = party.id;
          existingPartyById[party.id] = party;
          existingPartyByName[normName] = party;
          partiesAdded++;
        }
      }

      // Merge Challans
      final existingChallanById = {for (var c in _challans) c.id: c};

      for (var c in analysis.challans) {
        var resolvedPartyId = partyIdRemap[c.partyId] ?? c.partyId;
        if (resolvedPartyId.isEmpty || !_parties.any((p) => p.id == resolvedPartyId)) {
          Party? p;
          final cleanPartyName = c.partyName.trim().toUpperCase();
          for (var item in _parties) {
            if (item.name.trim().toUpperCase() == cleanPartyName) {
              p = item;
              break;
            }
          }
          if (p != null) {
            resolvedPartyId = p.id;
          } else if (c.partyName.trim().isNotEmpty) {
            final newP = Party(
              id: 'party_${_uuid.v4()}',
              name: c.partyName.trim(),
              createdAt: DateTime.now(),
            );
            _parties.add(newP);
            resolvedPartyId = newP.id;
            partiesAdded++;
          }
        }
        c = c.copyWith(partyId: resolvedPartyId);

        // Deduplication & Collision checks
        if (existingChallanById.containsKey(c.id)) {
          final existing = existingChallanById[c.id]!;
          if (ChallanProvider.isSameChallanContent(existing, c) ||
              ChallanProvider.isSameChallanIdentity(existing, c)) {
            challansDuplicateSkipped++;
          } else {
            final newId = _uuid.v4();
            final newChallan = c.copyWith(id: newId);
            _challans.add(newChallan);
            existingChallanById[newId] = newChallan;
            challansAdded++;
          }
        } else {
          final duplicateExists = _challans.any(
            (existing) =>
                ChallanProvider.isSameChallanContent(existing, c) ||
                ChallanProvider.isSameChallanIdentity(existing, c),
          );
          if (duplicateExists) {
            challansDuplicateSkipped++;
          } else {
            _challans.add(c);
            existingChallanById[c.id] = c;
            challansAdded++;
          }
        }
      }

      // Sort DESCENDING by date (newest/current date first)
      _challans.sort((a, b) => b.date.compareTo(a.date));
      _sortAscending = false;

      await _storage.saveParties(_parties);
      await _storage.saveChallans(_challans);
      // Merge income/expense entries without duplicates (by ID or content)
      for (var entry in analysis.incomeExpenseEntries) {
        final exists = _incomeExpenseEntries.any(
          (e) =>
              e.id == entry.id ||
              ChallanProvider.isSameIncomeExpenseContent(e, entry),
        );
        if (!exists) {
          _incomeExpenseEntries.add(entry);
        }
      }
      await _storage.saveIncomeExpenseEntries(_incomeExpenseEntries);

      if (analysis.ledgerCategoryItems.isNotEmpty) {
        for (var item in analysis.ledgerCategoryItems) {
          if (!_ledgerCategoryItems.any((i) =>
              i.id == item.id ||
              (i.name.trim().toLowerCase() == item.name.trim().toLowerCase() && i.type == item.type))) {
            _ledgerCategoryItems.add(item);
          }
        }
        await _storage.saveLedgerCategoryItems(_ledgerCategoryItems);
      } else if (_ledgerCategoryItems.isEmpty) {
        _ledgerCategoryItems = LedgerCategoryItem.defaultItems();
        await _storage.saveLedgerCategoryItems(_ledgerCategoryItems);
      }

      if (analysis.bankAccounts.isNotEmpty) {
        for (final bank in analysis.bankAccounts) {
          final exists = _bankAccounts.any(
            (b) =>
                b.id == bank.id ||
                (b.bankName.trim().toLowerCase() == bank.bankName.trim().toLowerCase() &&
                    b.accountNumber.trim().toUpperCase() == bank.accountNumber.trim().toUpperCase()),
          );
          if (!exists) _bankAccounts.add(bank);
        }
        await _storage.saveBankAccounts(_bankAccounts);
      }
      if (analysis.challanDescriptions.isNotEmpty) {
        for (final d in analysis.challanDescriptions) {
          if (!_challanDescriptions.any((x) => x.toLowerCase() == d.toLowerCase())) {
            _challanDescriptions.add(d);
          }
        }
        await _storage.saveChallanDescriptions(_challanDescriptions);
      }
      if (analysis.challanSizes.isNotEmpty) {
        const legacySizes = ['S', 'M', 'L', 'XL', 'XXL', '3XL', 'FREE SIZE', '3.5', '4.0'];
        final isUntouchedLegacy = analysis.challanSizes.length == legacySizes.length &&
            List.generate(legacySizes.length, (i) => analysis.challanSizes[i] == legacySizes[i])
                .every((m) => m);
        if (!isUntouchedLegacy) {
          for (final s in analysis.challanSizes) {
            if (!_challanSizes.any((x) => x.toLowerCase() == s.toLowerCase())) {
              _challanSizes.add(s);
            }
          }
          await _storage.saveChallanSizes(_challanSizes);
        }
      }
      if (importBranding && analysis.branding != null) {
        await _applyBranding(analysis.branding!);
      }

      bool cashSectionsChanged = false;
      for (final sec in analysis.cashBookSections) {
        if (!_cashBookSections.any(
          (s) => s.toLowerCase() == sec.toLowerCase(),
        )) {
          _cashBookSections.add(sec);
          cashSectionsChanged = true;
        }
      }
      if (analysis.cashBookEntries.isNotEmpty) {
        for (final entry in analysis.cashBookEntries) {
          if (!_autoSyncCashToCashbook &&
              ChallanProvider.isAutoSyncedChallanCashEntry(entry)) {
            continue;
          }
          final exists = _cashBookEntries.any(
            (e) =>
                e.id == entry.id ||
                ChallanProvider.isSameCashBookContent(e, entry),
          );
          if (!exists) {
            _cashBookEntries.add(entry);
          }
          if (!_cashBookSections.any(
            (s) => s.toLowerCase() == entry.effectiveSection.toLowerCase(),
          )) {
            _cashBookSections.add(entry.effectiveSection);
            cashSectionsChanged = true;
          }
        }
        _cashBookEntries.sort((a, b) => b.date.compareTo(a.date));
        await _storage.saveCashBookEntries(_cashBookEntries);
      }
      if (cashSectionsChanged) {
        await _storage.saveCashBookSections(_cashBookSections);
      }
      if (analysis.deletedCashBookSections.isNotEmpty) {
        bool deletedChanged = false;
        for (final del in analysis.deletedCashBookSections) {
          if (!_deletedCashBookSections.any(
            (d) => d.sectionName.toLowerCase() == del.sectionName.toLowerCase(),
          )) {
            _deletedCashBookSections.add(del);
            deletedChanged = true;
          }
        }
        if (deletedChanged) {
          await _storage.saveDeletedCashBookSectionsRaw(
            _deletedCashBookSections.map((d) => d.toJson()).toList(),
          );
        }
      }
      if (analysis.firms.isNotEmpty) {
        bool firmsChanged = false;
        for (final f in analysis.firms) {
          final exists = _firms.any(
            (x) => x.name.trim().toUpperCase() == f.name.trim().toUpperCase(),
          );
          if (!exists) {
            _firms.add(f);
            firmsChanged = true;
          }
        }
        if (firmsChanged) {
          await _storage.saveFirms(_firms);
        }
      }
      if (analysis.paymentReceiveEntries.isNotEmpty) {
        bool payRecChanged = false;
        for (final p in analysis.paymentReceiveEntries) {
          final exists = _paymentReceiveEntries.any(
            (x) =>
                x.id == p.id ||
                ChallanProvider.isSamePaymentReceiveContent(x, p),
          );
          if (!exists) {
            _paymentReceiveEntries.add(p);
            payRecChanged = true;
          }
        }
        if (payRecChanged) {
          _paymentReceiveEntries
              .sort((a, b) => b.aavelDate.compareTo(a.aavelDate));
          await _storage.savePaymentReceiveEntries(_paymentReceiveEntries);
        }
      }
      if (analysis.repeatedDesigns.isNotEmpty) {
        bool rdChanged = false;
        for (final rd in analysis.repeatedDesigns) {
          final exists = _repeatedDesigns.any(
            (x) => x.id == rd.id || x.identityKey == rd.identityKey,
          );
          if (!exists) {
            _repeatedDesigns.add(rd);
            rdChanged = true;
          }
        }
        if (rdChanged) {
          await _storage.saveRepeatedDesigns(_repeatedDesigns);
        }
      }
      if (analysis.auditLogs.isNotEmpty) {
        bool logsChanged = false;
        for (final log in analysis.auditLogs) {
          if (!_auditLogs.any((x) => x.id == log.id)) {
            _auditLogs.add(log);
            logsChanged = true;
          }
        }
        if (logsChanged) {
          _auditLogs.sort((a, b) => b.timestamp.compareTo(a.timestamp));
          await _storage.saveAuditLogs(_auditLogs);
        }
      }
      if (analysis.users.isNotEmpty) {
        final existingUsers = await _storage.loadUsers();
        bool usersChanged = false;
        for (final u in analysis.users) {
          final exists = existingUsers.any(
            (x) => x.id == u.id || x.username.toLowerCase() == u.username.toLowerCase(),
          );
          if (!exists) {
            existingUsers.add(u);
            usersChanged = true;
          }
        }
        if (usersChanged) {
          await _storage.saveUsers(existingUsers);
        }
      }
      if (analysis.customRoles.isNotEmpty) {
        final existingRoles = await _storage.loadCustomRoles();
        bool rolesChanged = false;
        for (final r in analysis.customRoles) {
          final exists = existingRoles.any(
            (x) => x.id == r.id || x.name.toLowerCase() == r.name.toLowerCase(),
          );
          if (!exists) {
            existingRoles.add(r);
            rolesChanged = true;
          }
        }
        if (rolesChanged) {
          await _storage.saveCustomRoles(existingRoles);
        }
      }
      if (analysis.rolePermissions != null && analysis.rolePermissions!.isNotEmpty) {
        final existingPerms = await _storage.loadRolePermissions();
        bool permsChanged = false;
        for (final entry in analysis.rolePermissions!.entries) {
          if (!existingPerms.containsKey(entry.key)) {
            existingPerms[entry.key] = entry.value;
            permsChanged = true;
          }
        }
        if (permsChanged) {
          await _storage.saveRolePermissions(existingPerms);
        }
      }

      await addAuditLog(AuditLogEntry(
        id: _uuid.v4(),
        timestamp: DateTime.now(),
        action: AuditAction.settingsChange,
        entityType: AuditEntityType.settings,
        entityId: 'backup_restore_merge',
        entityTitle: 'Backup Merged (Combine)',
        performedBy: performedBy,
        userRole: 'MASTER',
        description: 'Merged backup: $challansAdded challans added, $challansDuplicateSkipped duplicates skipped. Total active: ${_challans.length}.',
      ));

      notifyListeners();

      return BackupImportSummary(
        success: true,
        mode: mode,
        challansAdded: challansAdded,
        challansDuplicateSkipped: challansDuplicateSkipped,
        partiesAdded: partiesAdded,
        partiesDuplicateSkipped: partiesDuplicateSkipped,
        totalActiveChallans: _challans.length,
        totalActiveParties: _parties.length,
        message: 'Merge complete: $challansAdded new challans added, $challansDuplicateSkipped duplicates skipped.',
      );
    }
  }

  Future<void> _applyBranding(Map<String, dynamic> b) async {
    if (b['companyName'] is String) {
      _companyName = b['companyName'] as String;
      await _storage.setCompanyName(_companyName);
    }
    if (b['companyTagline'] is String) {
      _companyTagline = b['companyTagline'] as String;
      await _storage.setCompanyTagline(_companyTagline);
    }
    if (b['companyAddress'] is String) {
      _companyAddress = b['companyAddress'] as String;
      await _storage.setCompanyAddress(_companyAddress);
    }
    if (b['companyGstin'] is String) {
      _companyGstin = b['companyGstin'] as String;
      await _storage.setCompanyGstin(_companyGstin);
    }
    if (b['companyPhone'] is String) {
      _companyPhone = b['companyPhone'] as String;
      await _storage.setCompanyPhone(_companyPhone);
    }
    if (b['companyEmail'] is String) {
      _companyEmail = b['companyEmail'] as String;
      await _storage.setCompanyEmail(_companyEmail);
    }
    if (b['bankName'] is String) {
      _bankName = b['bankName'] as String;
      await _storage.setBankName(_bankName);
    }
    if (b['bankAccountNo'] is String) {
      _bankAccountNo = b['bankAccountNo'] as String;
      await _storage.setBankAccountNo(_bankAccountNo);
    }
    if (b['bankIfsc'] is String) {
      _bankIfsc = b['bankIfsc'] as String;
      await _storage.setBankIfsc(_bankIfsc);
    }
    if (b['bankBranch'] is String) {
      _bankBranch = b['bankBranch'] as String;
      await _storage.setBankBranch(_bankBranch);
    }
    if (b['adminName'] is String) {
      _adminName = b['adminName'] as String;
      await _storage.setAdminName(_adminName);
    }
    if (b['adminRole'] is String) {
      _adminRole = b['adminRole'] as String;
      await _storage.setAdminRole(_adminRole);
    }
    if (b['appLogoBase64'] is String) {
      _appLogoBase64 = b['appLogoBase64'] as String;
      await _storage.setAppLogoBase64(_appLogoBase64);
    }
    if (b['selectedLogoPreset'] is String) {
      _selectedLogoPreset = b['selectedLogoPreset'] as String;
      await _storage.setSelectedLogoPreset(_selectedLogoPreset);
    }
    if (b['profileLogoBase64'] is String) {
      _profileLogoBase64 = b['profileLogoBase64'] as String;
      await _storage.setProfileLogoBase64(_profileLogoBase64);
    }
    if (b['pdfBillTitle'] is String) {
      _pdfBillTitle = b['pdfBillTitle'] as String;
      await _storage.setPdfBillTitle(_pdfBillTitle);
    }
    if (b['pdfPageFormat'] is String) {
      _pdfPageFormat = b['pdfPageFormat'] as String;
      await _storage.setPdfPageFormat(_pdfPageFormat);
    }
    if (b['pdfShowLogo'] is bool) {
      _pdfShowLogo = b['pdfShowLogo'] as bool;
      await _storage.setPdfShowLogo(_pdfShowLogo);
    }
    if (b['pdfShowBankDetails'] is bool) {
      _pdfShowBankDetails = b['pdfShowBankDetails'] as bool;
      await _storage.setPdfShowBankDetails(_pdfShowBankDetails);
    }
    if (b['pdfShowQrCode'] is bool) {
      _pdfShowQrCode = b['pdfShowQrCode'] as bool;
      await _storage.setPdfShowQrCode(_pdfShowQrCode);
    }
    if (b['pdfShowTerms'] is bool) {
      _pdfShowTerms = b['pdfShowTerms'] as bool;
      await _storage.setPdfShowTerms(_pdfShowTerms);
    }
    if (b['pdfTermsText'] is String) {
      _pdfTermsText = b['pdfTermsText'] as String;
      await _storage.setPdfTermsText(_pdfTermsText);
    }
    // Keep autoSyncCashToCashbook disabled unless explicitly toggled in Settings
    // so restored old backups never pollute Cash Book with Challan amounts.
    if (b['textCasingStyle'] is String) {
      final savedCasing = b['textCasingStyle'] as String;
      _textCasingStyle = TextCasingStyle.values.firstWhere(
        (e) => e.name == savedCasing,
        orElse: () => TextCasingStyle.uppercase,
      );
      await _storage.setTextCasingStyle(savedCasing);
    }
    if (b['ledgerViewMode'] is String) {
      final savedMode = b['ledgerViewMode'] as String;
      _viewMode = LedgerViewMode.values.firstWhere(
        (e) => e.name == savedMode,
        orElse: () => LedgerViewMode.table,
      );
      await _storage.setLedgerViewMode(savedMode);
    }
    if (b['partyViewMode'] is String) {
      final savedMode = b['partyViewMode'] as String;
      _partyViewMode = LedgerViewMode.values.firstWhere(
        (e) => e.name == savedMode,
        orElse: () => LedgerViewMode.table,
      );
      await _storage.setPartyViewMode(savedMode);
    }
  }

  Future<bool> importBackup(String jsonString) async {
    final summary = await importBackupWithStrategy(
      jsonString: jsonString,
      mode: BackupImportMode.replace,
    );
    return summary.success;
  }

  /// Completely wipes ALL app data across SQLite, SharedPreferences, and memory,
  /// leaving 0 records in every module without re-seeding sample data.
  Future<void> clearAllAppData() async {
    await _storage.clearAllData();
    await _storage.markCleanDataMigrated();
    await _storage.markFirstRunComplete();

    _parties = [];
    _challans = [];
    _auditLogs = [];
    _incomeExpenseEntries = [];
    _ledgerCategoryItems = [];
    _challanDescriptions = [];
    _challanSizes = [];
    _bankAccounts = [];
    _cashBookEntries = [];
    _cashBookSections = ['MAIN CASH'];
    _deletedCashBookSections = [];
    _cashBookAlertLimit = 0.0;
    _paymentReceiveEntries = [];
    _repeatedDesigns = [];
    _firms = [];
    _lastMergeUndoSnapshot = null;
    _lastUsedChallanDate = null;
    _selectedPartyIds.clear();
    _searchQuery = '';
    _paymentOptionFilter = null;
    _statusFilter = null;
    _dateFilter = 'all';
    _invalidateCache();
    _notify();
  }
}
