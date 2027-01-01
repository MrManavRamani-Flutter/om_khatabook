part of 'storage_service.dart';

extension StorageServiceBackupExt on StorageService {
  // --- BACKUP & RESTORE ---
  Future<String> exportBackupJson() async {
    final results = await Future.wait([
      loadParties(),
      loadChallans(),
      loadAuditLogs(),
      loadIncomeExpenseEntries(),
      loadLedgerCategoryItems(),
      loadBankAccounts(),
      loadCashBookEntries(),
      loadPaymentReceiveEntries(),
      loadRepeatedDesigns(),
    ]);

    final parties = results[0] as List<Party>;
    final challans = results[1] as List<ChallanEntry>;
    final auditLogs = results[2] as List<AuditLogEntry>;
    final incomeExpense = results[3] as List<IncomeExpenseEntry>;
    final categories = results[4] as List<LedgerCategoryItem>;
    final banks = results[5] as List<BankAccount>;
    final cashBook = results[6] as List<CashBookEntry>;
    final paymentReceives = results[7] as List<PaymentReceiveEntry>;
    final repeatedDesigns = results[8] as List<RepeatedDesign>;

    final usersStr = _prefs.getString(StorageService._keyUsers) ?? '[]';
    final permissionsStr = _prefs.getString(StorageService._keyRolePermissions) ?? '{}';
    final customRolesStr = _prefs.getString(StorageService._keyCustomRoles) ?? '[]';
    final challanDescStr = _prefs.getString(StorageService._keyChallanDescriptions) ?? '[]';
    final challanSizesStr = _prefs.getString(StorageService._keyChallanSizes) ?? '[]';

    dynamic safeDecode(String? raw, dynamic fallback) {
      if (raw == null || raw.isEmpty) return fallback;
      try {
        return jsonDecode(raw);
      } catch (e) {
        debugPrint('Backup safeDecode fallback: $e');
        return fallback;
      }
    }

    final data = {
      'app': 'OM Mavtar Group Khata Book',
      'version': '2.5.0',
      'buildNumber': 9,
      'exportedAt': DateTime.now().toIso8601String(),
      'parties': parties.map((e) => e.toJson()).toList(),
      'challans': challans.map((e) => e.toJson()).toList(),
      'users': safeDecode(usersStr, []),
      'auditLogs': auditLogs.map((e) => e.toJson()).toList(),
      'rolePermissions': safeDecode(permissionsStr, {}),
      'customRoles': safeDecode(customRolesStr, []),
      'incomeExpenseEntries': incomeExpense.map((e) => e.toJson()).toList(),
      'ledgerCategoryItems': categories.map((e) => e.toJson()).toList(),
      'challanDescriptions': safeDecode(challanDescStr, []),
      'challanSizes': safeDecode(challanSizesStr, []),
      'bankAccounts': banks.map((e) => e.toJson()).toList(),
      'cashBookEntries': cashBook.map((e) => e.toJson()).toList(),
      'cashBookSections': loadCashBookSections(),
      'deletedCashBookSections': loadDeletedCashBookSectionsRaw(),
      'cashBookAlertLimit': cashBookAlertLimit,
      'paymentReceiveEntries':
          paymentReceives.map((e) => e.toJson()).toList(),
      'repeatedDesigns': repeatedDesigns.map((d) => d.toJson()).toList(),
      'firms': loadFirms().map((f) => f.toJson()).toList(),
      'branding': {
        'companyName': companyName,
        'companyTagline': companyTagline,
        'companyAddress': companyAddress,
        'companyGstin': companyGstin,
        'companyPhone': companyPhone,
        'companyEmail': companyEmail,
        'bankName': bankName,
        'bankAccountNo': bankAccountNo,
        'bankIfsc': bankIfsc,
        'bankBranch': bankBranch,
        'adminName': adminName,
        'adminRole': adminRole,
        'appLogoBase64': appLogoBase64,
        'selectedLogoPreset': selectedLogoPreset,
        'profileLogoBase64': profileLogoBase64,
        'pdfBillTitle': pdfBillTitle,
        'pdfPageFormat': pdfPageFormat,
        'pdfShowLogo': pdfShowLogo,
        'pdfShowBankDetails': pdfShowBankDetails,
        'pdfShowQrCode': pdfShowQrCode,
        'pdfShowTerms': pdfShowTerms,
        'pdfTermsText': pdfTermsText,
        'autoSyncCashToCashbook': autoSyncCashToCashbook,
        'textCasingStyle': textCasingStyle,
        'ledgerViewMode': ledgerViewMode,
        'partyViewMode': partyViewMode,
        'uiScale': uiScale,
        'isDarkMode': isDarkMode,
      },
    };
    return const JsonEncoder.withIndent('  ').convert(data);
  }

  Future<String> saveBackupToDocuments() async {
    final jsonStr = await exportBackupJson();
    final dir = await getApplicationDocumentsDirectory();
    final filename =
        'OM_Mavtar_ChallanLedger_Backup_${DateTime.now().millisecondsSinceEpoch}.json';
    final file = File('${dir.path}/$filename');
    await file.writeAsString(jsonStr);
    return file.path;
  }

  Future<List<File>> getRecentBackupFiles() async {
    final files = <File>[];
    final seenPaths = <String>{};

    void scanDir(Directory dir) {
      try {
        if (!dir.existsSync()) return;
        final entities = dir.listSync();
        for (final e in entities) {
          if (e is File) {
            final name = e.uri.pathSegments.last;
            if ((name.startsWith('OM_Mavtar_') || name.startsWith('OM_Khatabook_')) &&
                name.endsWith('.json')) {
              if (seenPaths.add(e.path)) {
                files.add(e);
              }
            }
          }
        }
      } catch (e) {
        debugPrint('Error scanning dir ${dir.path}: $e');
      }
    }

    try {
      final docDir = await getApplicationDocumentsDirectory();
      scanDir(docDir);
      scanDir(Directory('${docDir.path}/OM_Mavtar_Backups/AutoDaily'));

      final home = Platform.environment['HOME'] ?? Platform.environment['USERPROFILE'];
      if (home != null && home.isNotEmpty) {
        scanDir(Directory('$home/Downloads'));
        scanDir(Directory('$home/Documents'));
        scanDir(Directory('$home/Desktop'));
      }
    } catch (e) {
      debugPrint('Error listing backup files: $e');
    }

    files.sort((a, b) {
      try {
        return b.lastModifiedSync().compareTo(a.lastModifiedSync());
      } catch (_) {
        return 0;
      }
    });

    return files;
  }

  /// Writes one daily JSON snapshot into `Documents/OM_Mavtar_Backups/AutoDaily/`
  /// and auto-rotates keeping the latest 10 daily backups.
  Future<String?> runAutoDailyBackup({bool force = false}) async {
    if (!force && Platform.environment.containsKey('FLUTTER_TEST')) return null;
    if (!force && !autoBackupEnabled) return null;
    try {
      final docDir = await getApplicationDocumentsDirectory();
      final backupDir = Directory('${docDir.path}/OM_Mavtar_Backups/AutoDaily');
      if (!backupDir.existsSync()) {
        backupDir.createSync(recursive: true);
      }
      final now = DateTime.now();
      final dateStr =
          '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
      final fileName = force
          ? 'OM_Mavtar_AutoBackup_${dateStr}_${now.millisecondsSinceEpoch}.json'
          : 'OM_Mavtar_AutoBackup_$dateStr.json';
      final todayFile = File('${backupDir.path}/$fileName');
      if (!force && todayFile.existsSync()) return todayFile.path;

      final jsonStr = await exportBackupJson();
      await todayFile.writeAsString(jsonStr);

      final existing = backupDir
          .listSync()
          .whereType<File>()
          .where((f) => f.path.endsWith('.json'))
          .toList()
        ..sort((a, b) => b.path.compareTo(a.path));
      if (existing.length > 10) {
        for (final old in existing.sublist(10)) {
          try {
            old.deleteSync();
          } catch (e) {
            debugPrint('Auto-backup cleanup skipped ${old.path}: $e');
          }
        }
      }
      return todayFile.path;
    } catch (e) {
      debugPrint('Auto-daily backup skipped: $e');
      return null;
    }
  }

  Future<List<File>> getAutoBackupFiles() async {
    try {
      final docDir = await getApplicationDocumentsDirectory();
      final backupDir = Directory('${docDir.path}/OM_Mavtar_Backups/AutoDaily');
      if (!backupDir.existsSync()) return const [];
      final files = backupDir
          .listSync()
          .whereType<File>()
          .where((f) => f.path.endsWith('.json'))
          .toList()
        ..sort((a, b) => b.path.compareTo(a.path));
      return files;
    } catch (_) {
      return const [];
    }
  }

  Future<bool> importBackupJson(String jsonString) async {
    try {
      final decoded = jsonDecode(jsonString);
      final Map<String, dynamic> data = decoded is Map
          ? Map<String, dynamic>.from(decoded)
          : (decoded is List
              ? {'challans': decoded}
              : throw const FormatException('Unsupported backup JSON root'));
      if (data.containsKey('parties')) {
        await _prefs.setString(StorageService._keyParties, jsonEncode(data['parties']));
      }
      if (data.containsKey('challans')) {
        await _prefs.setString(StorageService._keyChallans, jsonEncode(data['challans']));
      } else if (data.containsKey('transactions')) {
        final txList = data['transactions'] as List;
        final converted = txList.map((tx) {
          if (tx is Map) {
            final m = Map<String, dynamic>.from(tx);
            final rawAmt = m['amount'];
            double amt = 0.0;
            if (rawAmt is num) {
              amt = rawAmt.toDouble();
            } else if (rawAmt != null) {
              final clean = rawAmt.toString().replaceAll('₹', '').replaceAll(',', '').replaceAll('Rs.', '').replaceAll(' ', '').trim();
              amt = double.tryParse(clean) ?? 0.0;
            }
            return {
              'id': m['id'] ?? 'migrated_${DateTime.now().millisecondsSinceEpoch}',
              'challanNo': m['referenceNo'] ?? m['id'] ?? 'CH-LEGACY',
              'partyId': m['partyId'] ?? '',
              'partyName': m['partyName'] ?? 'Legacy Party',
              'date': m['date'] ?? DateTime.now().toIso8601String(),
              'challanAmount': amt,
              'discountAmount': 0.0,
              'hasGstBill': false,
              'gstRate': 0.0,
              'gstAmount': 0.0,
              'finalAmount': amt,
              'paidAmount': amt,
              'designNo': m['designNo'] ?? m['design_no'] ?? m['design'] ?? '',
              'paymentOption': 'cash',
              'paymentStatus': 'paid',
              'notes': m['description'] ?? m['notes'] ?? m['remarks'] ?? 'Migrated from legacy backup',
              'createdAt': m['createdAt'] ?? DateTime.now().toIso8601String(),
              'createdBy': 'OM MAVTAR',
            };
          }
          return tx;
        }).toList();
        await _prefs.setString(StorageService._keyChallans, jsonEncode(converted));
      }

      if (data.containsKey('users')) {
        await _prefs.setString(StorageService._keyUsers, jsonEncode(data['users']));
      }
      if (data.containsKey('auditLogs')) {
        await _prefs.setString(StorageService._keyAuditLogs, jsonEncode(data['auditLogs']));
      }
      if (data.containsKey('rolePermissions')) {
        await _prefs.setString(StorageService._keyRolePermissions, jsonEncode(data['rolePermissions']));
      }
      if (data.containsKey('customRoles')) {
        await _prefs.setString(StorageService._keyCustomRoles, jsonEncode(data['customRoles']));
      }
      if (data.containsKey('incomeExpenseEntries')) {
        await _prefs.setString(StorageService._keyIncomeExpenseEntries, jsonEncode(data['incomeExpenseEntries']));
      } else if (data.containsKey('dayEntries')) {
        final deList = data['dayEntries'] as List;
        final converted = deList.map((de) {
          if (de is Map) {
            final m = Map<String, dynamic>.from(de);
            final typeStr = (m['type'] as String?)?.toLowerCase() ?? 'expense';
            final rawAmt = m['amount'];
            double amt = 0.0;
            if (rawAmt is num) {
              amt = rawAmt.toDouble();
            } else if (rawAmt != null) {
              final clean = rawAmt.toString().replaceAll('₹', '').replaceAll(',', '').replaceAll('Rs.', '').replaceAll(' ', '').trim();
              amt = double.tryParse(clean) ?? 0.0;
            }
            return {
              'id': m['id'] ?? 'de_${DateTime.now().millisecondsSinceEpoch}',
              'type': typeStr == 'income' ? 'income' : 'expense',
              'date': m['date'] ?? DateTime.now().toIso8601String(),
              'particular': m['description'] ?? m['particular'] ?? '',
              'amount': amt,
              'category': m['category'] ?? m['group'] ?? (typeStr == 'income' ? 'Income' : 'Expense'),
              'paymentMode': m['paymentMode'] ?? m['mode'] ?? 'Cash',
              'notes': m['remarks'] ?? m['remark'] ?? m['notes'] ?? m['note'] ?? '',
              'createdAt': m['createdAt'] ?? DateTime.now().toIso8601String(),
              'createdBy': 'OM MAVTAR',
            };
          }
          return de;
        }).toList();
        await _prefs.setString(StorageService._keyIncomeExpenseEntries, jsonEncode(converted));
      }
      if (data.containsKey('ledgerCategoryItems')) {
        await _prefs.setString(StorageService._keyLedgerCategoryItems, jsonEncode(data['ledgerCategoryItems']));
      } else {
        final existing = _prefs.getString(StorageService._keyLedgerCategoryItems);
        if (existing == null || existing.isEmpty || existing == '[]') {
          await saveLedgerCategoryItems(LedgerCategoryItem.defaultItems());
        }
      }
      if (data['challanDescriptions'] is List) {
        await _prefs.setString(
          StorageService._keyChallanDescriptions,
          jsonEncode(data['challanDescriptions']),
        );
      }
      if (data['challanSizes'] is List) {
        await _prefs.setString(
          StorageService._keyChallanSizes,
          jsonEncode(data['challanSizes']),
        );
      }
      if (data['bankAccounts'] is List) {
        await _prefs.setString(
          StorageService._keyBankAccounts,
          jsonEncode(data['bankAccounts']),
        );
      }
      if (data.containsKey('cashBookEntries')) {
        await _prefs.setString(StorageService._keyCashBookEntries, jsonEncode(data['cashBookEntries']));
      }
      if (data['cashBookSections'] is List) {
        await saveCashBookSections(
          (data['cashBookSections'] as List)
              .map((e) => e.toString().trim())
              .where((e) => e.isNotEmpty)
              .toList(),
        );
      } else if (data['cashBookEntries'] is List) {
        final derived = <String>[CashBookEntry.defaultSection];
        for (final item in data['cashBookEntries'] as List) {
          if (item is Map) {
            final sec = (item['sectionName'] as String? ?? '').trim();
            if (sec.isNotEmpty &&
                !derived.any((s) => s.toLowerCase() == sec.toLowerCase())) {
              derived.add(sec);
            }
          }
        }
        await saveCashBookSections(derived);
      }
      if (data['deletedCashBookSections'] is List) {
        await saveDeletedCashBookSectionsRaw(
          (data['deletedCashBookSections'] as List)
              .whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList(),
        );
      }
      if (data['paymentReceiveEntries'] is List) {
        final parsed = (data['paymentReceiveEntries'] as List)
            .whereType<Map>()
            .map((e) => PaymentReceiveEntry.fromJson(Map<String, dynamic>.from(e)))
            .toList();
        await savePaymentReceiveEntries(parsed);
      }
      if (data['firms'] is List) {
        final parsedFirms = (data['firms'] as List)
            .whereType<Map>()
            .map((e) => FirmAccount.fromJson(Map<String, dynamic>.from(e)))
            .where((f) => f.name.isNotEmpty)
            .toList();
        if (parsedFirms.isNotEmpty) {
          await saveFirms(parsedFirms);
        }
      }
      if (data['cashBookAlertLimit'] is num) {
        await setCashBookAlertLimit((data['cashBookAlertLimit'] as num).toDouble());
      }

      if (data.containsKey('branding') && data['branding'] is Map) {
        final b = Map<String, dynamic>.from(data['branding'] as Map);
        if (b['companyName'] is String) await setCompanyName(b['companyName'] as String);
        if (b['companyTagline'] is String) await setCompanyTagline(b['companyTagline'] as String);
        if (b['companyAddress'] is String) await setCompanyAddress(b['companyAddress'] as String);
        if (b['companyGstin'] is String) await setCompanyGstin(b['companyGstin'] as String);
        if (b['companyPhone'] is String) await setCompanyPhone(b['companyPhone'] as String);
        if (b['companyEmail'] is String) await setCompanyEmail(b['companyEmail'] as String);
        if (b['bankName'] is String) await setBankName(b['bankName'] as String);
        if (b['bankAccountNo'] is String) await setBankAccountNo(b['bankAccountNo'] as String);
        if (b['bankIfsc'] is String) await setBankIfsc(b['bankIfsc'] as String);
        if (b['bankBranch'] is String) await setBankBranch(b['bankBranch'] as String);
        if (b['adminName'] is String) await setAdminName(b['adminName'] as String);
        if (b['adminRole'] is String) await setAdminRole(b['adminRole'] as String);
        if (b['appLogoBase64'] is String) await setAppLogoBase64(b['appLogoBase64'] as String);
        if (b['selectedLogoPreset'] is String) {
          await setSelectedLogoPreset(b['selectedLogoPreset'] as String);
        }
        if (b['profileLogoBase64'] is String) await setProfileLogoBase64(b['profileLogoBase64'] as String);
        if (b['pdfBillTitle'] is String) await setPdfBillTitle(b['pdfBillTitle'] as String);
        if (b['pdfPageFormat'] is String) await setPdfPageFormat(b['pdfPageFormat'] as String);
        if (b['pdfShowLogo'] is bool) await setPdfShowLogo(b['pdfShowLogo'] as bool);
        if (b['pdfShowBankDetails'] is bool) {
          await setPdfShowBankDetails(b['pdfShowBankDetails'] as bool);
        }
        if (b['pdfShowQrCode'] is bool) await setPdfShowQrCode(b['pdfShowQrCode'] as bool);
        if (b['pdfShowTerms'] is bool) await setPdfShowTerms(b['pdfShowTerms'] as bool);
        if (b['pdfTermsText'] is String) await setPdfTermsText(b['pdfTermsText'] as String);
        // Do not re-enable autoSyncCashToCashbook from legacy backups.
        if (b['textCasingStyle'] is String) await setTextCasingStyle(b['textCasingStyle'] as String);
        if (b['ledgerViewMode'] is String) await setLedgerViewMode(b['ledgerViewMode'] as String);
        if (b['partyViewMode'] is String) await setPartyViewMode(b['partyViewMode'] as String);
        if (b['uiScale'] is num) await setUiScale((b['uiScale'] as num).toDouble());
        if (b['isDarkMode'] is bool) await setDarkMode(b['isDarkMode'] as bool);
      }
      if (data['appLogoBase64'] is String) {
        await setAppLogoBase64(data['appLogoBase64'] as String);
      }
      if (data['profileLogoBase64'] is String) {
        await setProfileLogoBase64(data['profileLogoBase64'] as String);
      }
      await _syncPrefsToSqliteAfterImport();
      return true;
    } catch (e) {
      debugPrint('Import backup failed: $e');
      return false;
    }
  }

  Future<void> _syncPrefsToSqliteAfterImport() async {
    await _db.replaceAllParties(
      _safeDecodeList(_prefs.getString(StorageService._keyParties), Party.fromJson, 'parties'),
    );
    await _db.replaceAllChallans(
      _safeDecodeList(_prefs.getString(StorageService._keyChallans), ChallanEntry.fromJson, 'challans'),
    );
    await _db.replaceAllAuditLogs(
      _safeDecodeList(_prefs.getString(StorageService._keyAuditLogs), AuditLogEntry.fromJson, 'audit logs'),
    );
    await _db.replaceAllLedgerItems(
      _safeDecodeList(
        _prefs.getString(StorageService._keyIncomeExpenseEntries),
        IncomeExpenseEntry.fromJson,
        'income/expense',
      ),
    );
    await _db.replaceAllCategories(
      _safeDecodeList(
        _prefs.getString(StorageService._keyLedgerCategoryItems),
        LedgerCategoryItem.fromJson,
        'categories',
      ),
    );
    await _db.replaceAllBanks(
      _safeDecodeList(_prefs.getString(StorageService._keyBankAccounts), BankAccount.fromJson, 'banks'),
    );
    await _db.replaceAllCashBookEntries(
      _safeDecodeList(
        _prefs.getString(StorageService._keyCashBookEntries),
        CashBookEntry.fromJson,
        'cashbook',
      ),
    );
    await _db.replaceAllPaymentReceiveEntries(
      _safeDecodeList(
        _prefs.getString(StorageService._keyPaymentReceiveEntries),
        PaymentReceiveEntry.fromJson,
        'payment_receive',
      ),
    );
  }

  Future<void> clearAllData() async {
    await _db.replaceAllParties([]);
    await _db.replaceAllChallans([]);
    await _db.replaceAllAuditLogs([]);
    await _db.replaceAllLedgerItems([]);
    await _db.replaceAllCategories([]);
    await _db.replaceAllBanks([]);
    await _db.replaceAllCashBookEntries([]);
    await _db.replaceAllPaymentReceiveEntries([]);
    await _db.replaceAllRepeatedDesigns([]);
    await _prefs.remove(StorageService._keyParties);
    await _prefs.remove(StorageService._keyChallans);
    await _prefs.remove(StorageService._keyFirstRun);
    await _prefs.remove(StorageService._keyUsers);
    await _prefs.remove(StorageService._keyActiveSession);
    await _prefs.remove(StorageService._keyAuditLogs);
    await _prefs.remove(StorageService._keyRolePermissions);
    await _prefs.remove(StorageService._keyCustomRoles);
    await _prefs.remove(StorageService._keyIncomeExpenseEntries);
    await _prefs.remove(StorageService._keyLedgerCategoryItems);
    await _prefs.remove(StorageService._keyChallanDescriptions);
    await _prefs.remove(StorageService._keyChallanSizes);
    await _prefs.remove(StorageService._keyBankAccounts);
    await _prefs.remove(StorageService._keyCashBookEntries);
    await _prefs.remove(StorageService._keyCashBookSections);
    await _prefs.remove(StorageService._keyDeletedCashBookSections);
    await _prefs.remove(StorageService._keyCashBookAlertLimit);
    await _prefs.remove(StorageService._keyPaymentReceiveEntries);
    await _prefs.remove(StorageService._keyRepeatedDesigns);
    await _prefs.remove(StorageService._keyFirms);
    await _prefs.remove(StorageService._keyLastMergeUndoSnapshot);
    await _prefs.remove(StorageService._keyLastUsedChallanDate);
  }
}
