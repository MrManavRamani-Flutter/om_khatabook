part of 'challan_provider.dart';

extension ChallanProviderBackupExt on ChallanProvider {
  Future<String> exportBackup() async {
    return await _storage.saveBackupToDocuments();
  }

  bool get autoBackupEnabled => _storage.autoBackupEnabled;

  Future<void> setAutoBackupEnabled(bool enabled) async {
    await _storage.setAutoBackupEnabled(enabled);
    notifyListeners();
  }

  Future<String?> runAutoBackupNow() async {
    return await _storage.runAutoDailyBackup(force: true);
  }

  Future<List<File>> getAutoBackupFiles() async {
    return await _storage.getAutoBackupFiles();
  }

  Future<List<File>> getRecentBackupFiles() async {
    return await _storage.getRecentBackupFiles();
  }

  BackupAnalysisResult analyzeBackupJson(String jsonString) {
    try {
      final trimmed = jsonString.trim();
      if (trimmed.isEmpty) {
        return BackupAnalysisResult(
          isValid: false,
          errorMessage: 'Backup content is empty.',
        );
      }
      final decoded = jsonDecode(trimmed);
      List<dynamic> rawChallans = [];
      List<dynamic> rawParties = [];
      List<dynamic> rawEntries = [];
      List<dynamic> rawCategoryItems = [];
      Map<String, dynamic>? brandingMap;
      bool isPartial = false;

      if (decoded is List) {
        isPartial = true;
        for (var item in decoded) {
          if (item is Map) {
            final m = Map<String, dynamic>.from(item);
            if (m.containsKey('challanNo') ||
                m.containsKey('challanAmount') ||
                m.containsKey('partyName')) {
              rawChallans.add(m);
            } else if (m.containsKey('name') || m.containsKey('gstNumber')) {
              rawParties.add(m);
            } else {
              rawChallans.add(m);
            }
          }
        }
      } else if (decoded is Map) {
        final map = Map<String, dynamic>.from(decoded);

        if (map['challans'] is List) {
          rawChallans = map['challans'] as List;
        } else if (map['transactions'] is List) {
          final txList = map['transactions'] as List;
          rawChallans = txList.map((tx) {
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
                'paymentOption': 'cash',
                'paymentStatus': 'paid',
                'notes': m['description'] ?? m['notes'] ?? m['remarks'] ?? '',
                'createdAt': m['createdAt'] ?? DateTime.now().toIso8601String(),
                'createdBy': 'OM MAVTAR',
              };
            }
            return tx;
          }).toList();
          isPartial = true;
        } else if (map['entries'] is List) {
          rawChallans = map['entries'] as List;
          isPartial = true;
        } else if (map['records'] is List) {
          rawChallans = map['records'] as List;
          isPartial = true;
        } else if (map['data'] is List) {
          rawChallans = map['data'] as List;
          isPartial = true;
        }

        if (map['parties'] is List) {
          rawParties = map['parties'] as List;
        } else if (map['customers'] is List) {
          rawParties = map['customers'] as List;
          isPartial = true;
        } else if (map['clients'] is List) {
          rawParties = map['clients'] as List;
          isPartial = true;
        }

        if (map['branding'] is Map) {
          brandingMap = Map<String, dynamic>.from(map['branding'] as Map);
        } else if (map['settings'] is Map) {
          brandingMap = Map<String, dynamic>.from(map['settings'] as Map);
        } else if (map['profile'] is Map) {
          final p = Map<String, dynamic>.from(map['profile'] as Map);
          brandingMap = {
            'companyName': p['groupName'] ?? 'OM Mavtar Group',
            'adminName': p['ownerName'] ?? 'OM Mavtar Admin',
          };
        }

        if (map['incomeExpenseEntries'] is List) {
          rawEntries = map['incomeExpenseEntries'] as List;
        } else if (map['dayEntries'] is List) {
          final deList = map['dayEntries'] as List;
          rawEntries = deList.map((de) {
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
        }

        if (map['ledgerCategoryItems'] is List) {
          rawCategoryItems = map['ledgerCategoryItems'] as List;
        }
      } else {
        return BackupAnalysisResult(
          isValid: false,
          errorMessage: 'Unrecognized JSON data format. Expected JSON Object or Array.',
        );
      }

      final parsedChallans = <ChallanEntry>[];
      for (var item in rawChallans) {
        if (item is Map) {
          try {
            final c = ChallanEntry.fromJson(Map<String, dynamic>.from(item));
            parsedChallans.add(c);
          } catch (e) {
            debugPrint('Skipping malformed challan entry: $e');
          }
        }
      }

      final parsedParties = <Party>[];
      for (var item in rawParties) {
        if (item is Map) {
          try {
            final p = Party.fromJson(Map<String, dynamic>.from(item));
            parsedParties.add(p);
          } catch (e) {
            debugPrint('Skipping malformed party entry: $e');
          }
        }
      }

      if (parsedParties.isEmpty && parsedChallans.isNotEmpty) {
        final Set<String> seenNames = {};
        for (var c in parsedChallans) {
          final cleanName = c.partyName.trim();
          if (cleanName.isNotEmpty && !seenNames.contains(cleanName.toUpperCase())) {
            seenNames.add(cleanName.toUpperCase());
            final partyId = c.partyId.isNotEmpty ? c.partyId : 'party_${_uuid.v4()}';
            parsedParties.add(Party(
              id: partyId,
              name: cleanName,
              createdAt: DateTime.now(),
            ));
          }
        }
      }

      final parsedEntries = <IncomeExpenseEntry>[];
      for (var item in rawEntries) {
        if (item is Map) {
          try {
            parsedEntries.add(IncomeExpenseEntry.fromJson(Map<String, dynamic>.from(item)));
          } catch (e) {
            debugPrint('Backup skipped invalid IncomeExpenseEntry: $e');
          }
        }
      }

      final parsedCategoryItems = <LedgerCategoryItem>[];
      for (var item in rawCategoryItems) {
        if (item is Map) {
          try {
            parsedCategoryItems.add(LedgerCategoryItem.fromJson(Map<String, dynamic>.from(item)));
          } catch (e) {
            debugPrint('Backup skipped invalid LedgerCategoryItem: $e');
          }
        }
      }

      final parsedBanks = <BankAccount>[];
      final parsedDescs = <String>[];
      final parsedSizes = <String>[];
      final parsedCashBook = <CashBookEntry>[];
      final parsedCashSections = <String>[];
      final parsedDeletedCashSections = <DeletedCashBookSection>[];
      final parsedPaymentReceives = <PaymentReceiveEntry>[];
      final parsedRepeatedDesigns = <RepeatedDesign>[];
      final parsedFirms = <FirmAccount>[];
      final parsedAuditLogs = <AuditLogEntry>[];
      final parsedUsers = <AppUser>[];
      final parsedCustomRoles = <AppRole>[];
      Map<String, RolePermissions>? parsedRolePermissions;
      double? parsedCashLimit;

      if (decoded is Map) {
        final rawBanks = decoded['bankAccounts'];
        if (rawBanks is List) {
          for (final item in rawBanks) {
            if (item is Map) {
              try {
                final b = BankAccount.fromJson(Map<String, dynamic>.from(item));
                if (b.bankName.trim().isNotEmpty) parsedBanks.add(b);
              } catch (e) {
                debugPrint('Backup skipped invalid BankAccount: $e');
              }
            }
          }
        }
        final rawDescs = decoded['challanDescriptions'];
        if (rawDescs is List) {
          for (final d in rawDescs) {
            final s = d.toString().trim();
            if (s.isNotEmpty) parsedDescs.add(s);
          }
        }
        final rawSizes = decoded['challanSizes'];
        if (rawSizes is List) {
          for (final sz in rawSizes) {
            final s = sz.toString().trim();
            if (s.isNotEmpty) parsedSizes.add(s);
          }
        }
        final rawCash = decoded['cashBookEntries'];
        if (rawCash is List) {
          for (final item in rawCash) {
            if (item is Map) {
              try {
                parsedCashBook.add(CashBookEntry.fromJson(Map<String, dynamic>.from(item)));
              } catch (e) {
                debugPrint('Backup skipped invalid CashBookEntry: $e');
              }
            }
          }
        }
        final rawSections = decoded['cashBookSections'];
        if (rawSections is List) {
          for (final s in rawSections) {
            final clean = s.toString().trim();
            if (clean.isNotEmpty && !parsedCashSections.contains(clean)) {
              parsedCashSections.add(clean);
            }
          }
        }
        final rawDeletedSections = decoded['deletedCashBookSections'];
        if (rawDeletedSections is List) {
          for (final item in rawDeletedSections) {
            if (item is Map) {
              try {
                parsedDeletedCashSections.add(
                  DeletedCashBookSection.fromJson(
                    Map<String, dynamic>.from(item),
                  ),
                );
              } catch (e) {
                debugPrint('Backup skipped invalid DeletedCashBookSection: $e');
              }
            }
          }
        }
        if (decoded['cashBookAlertLimit'] is num) {
          parsedCashLimit = (decoded['cashBookAlertLimit'] as num).toDouble();
        }
        final rawPayRec = decoded['paymentReceiveEntries'];
        if (rawPayRec is List) {
          for (final item in rawPayRec) {
            if (item is Map) {
              try {
                parsedPaymentReceives.add(
                  PaymentReceiveEntry.fromJson(
                    Map<String, dynamic>.from(item),
                  ),
                );
              } catch (e) {
                debugPrint('Backup skipped invalid PaymentReceiveEntry: $e');
              }
            }
          }
        }
        final rawRepDesigns = decoded['repeatedDesigns'];
        if (rawRepDesigns is List) {
          for (final item in rawRepDesigns) {
            if (item is Map) {
              try {
                final rd = RepeatedDesign.fromJson(
                  Map<String, dynamic>.from(item),
                );
                if (rd.designNo.isNotEmpty && rd.partyName.isNotEmpty) {
                  parsedRepeatedDesigns.add(rd);
                }
              } catch (e) {
                debugPrint('Backup skipped invalid RepeatedDesign: $e');
              }
            }
          }
        }
        final rawFirms = decoded['firms'];
        if (rawFirms is List) {
          for (final item in rawFirms) {
            if (item is Map) {
              try {
                final firm = FirmAccount.fromJson(
                  Map<String, dynamic>.from(item),
                );
                if (firm.name.isNotEmpty) parsedFirms.add(firm);
              } catch (e) {
                debugPrint('Backup skipped invalid FirmAccount: $e');
              }
            }
          }
        }
        final rawAuditLogs = decoded['auditLogs'];
        if (rawAuditLogs is List) {
          for (final item in rawAuditLogs) {
            if (item is Map) {
              try {
                parsedAuditLogs.add(
                  AuditLogEntry.fromJson(Map<String, dynamic>.from(item)),
                );
              } catch (e) {
                debugPrint('Backup skipped invalid AuditLogEntry: $e');
              }
            }
          }
        }
        final rawUsers = decoded['users'];
        if (rawUsers is List) {
          for (final item in rawUsers) {
            if (item is Map) {
              try {
                parsedUsers.add(
                  AppUser.fromJson(Map<String, dynamic>.from(item)),
                );
              } catch (e) {
                debugPrint('Backup skipped invalid AppUser: $e');
              }
            }
          }
        }
        final rawCustomRoles = decoded['customRoles'];
        if (rawCustomRoles is List) {
          for (final item in rawCustomRoles) {
            if (item is Map) {
              try {
                parsedCustomRoles.add(
                  AppRole.fromJson(Map<String, dynamic>.from(item)),
                );
              } catch (e) {
                debugPrint('Backup skipped invalid AppRole: $e');
              }
            }
          }
        }
        final rawRolePerms = decoded['rolePermissions'];
        if (rawRolePerms is Map) {
          final map = <String, RolePermissions>{};
          for (final entry in rawRolePerms.entries) {
            if (entry.value is Map) {
              try {
                map[entry.key.toString()] = RolePermissions.fromJson(
                  Map<String, dynamic>.from(entry.value as Map),
                );
              } catch (e) {
                debugPrint('Backup skipped invalid RolePermissions: $e');
              }
            }
          }
          if (map.isNotEmpty) parsedRolePermissions = map;
        }
      }

      if (parsedChallans.isEmpty &&
          parsedParties.isEmpty &&
          parsedEntries.isEmpty &&
          parsedCategoryItems.isEmpty &&
          parsedBanks.isEmpty &&
          parsedCashBook.isEmpty &&
          parsedPaymentReceives.isEmpty &&
          parsedRepeatedDesigns.isEmpty &&
          parsedFirms.isEmpty &&
          parsedAuditLogs.isEmpty &&
          parsedUsers.isEmpty &&
          brandingMap == null) {
        return BackupAnalysisResult(
          isValid: false,
          errorMessage: 'No challan records or parties could be identified in the provided file.',
        );
      }

      return BackupAnalysisResult(
        isValid: true,
        challans: parsedChallans,
        parties: parsedParties,
        incomeExpenseEntries: parsedEntries,
        ledgerCategoryItems: parsedCategoryItems,
        bankAccounts: parsedBanks,
        challanDescriptions: parsedDescs,
        challanSizes: parsedSizes,
        cashBookEntries: parsedCashBook,
        cashBookSections: parsedCashSections,
        deletedCashBookSections: parsedDeletedCashSections,
        paymentReceiveEntries: parsedPaymentReceives,
        repeatedDesigns: parsedRepeatedDesigns,
        firms: parsedFirms,
        auditLogs: parsedAuditLogs,
        users: parsedUsers,
        customRoles: parsedCustomRoles,
        rolePermissions: parsedRolePermissions,
        cashBookAlertLimit: parsedCashLimit,
        branding: brandingMap,
        isPartialOrLegacy: isPartial,
        totalChallans: parsedChallans.length,
        totalParties: parsedParties.length,
      );
    } catch (e) {
      return BackupAnalysisResult(
        isValid: false,
        errorMessage: 'JSON parse error: $e',
      );
    }
  }

}
