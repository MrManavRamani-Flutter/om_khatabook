part of 'storage_service.dart';

extension StoragePrefsExt on StorageService {
  List<FirmAccount> loadFirms() {
    final raw = _prefs.getString(StorageService._keyFirms);
    if (raw == null || raw.isEmpty) {
      return FirmAccount.defaultFirms();
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        final list = decoded
            .whereType<Map>()
            .map((e) => FirmAccount.fromJson(Map<String, dynamic>.from(e)))
            .where((f) => f.name.isNotEmpty)
            .toList();
        if (list.isNotEmpty) return list;
      }
    } catch (e) {
      debugPrint('Error loading firms: $e');
    }
    return FirmAccount.defaultFirms();
  }

  Future<void> saveFirms(List<FirmAccount> firms) async {
    await _prefs.setString(
      StorageService._keyFirms,
      jsonEncode(firms.map((f) => f.toJson()).toList()),
    );
  }

  // --- PERSISTENT MERGE UNDO SNAPSHOT ---
  ({
    String label,
    List<FirmAccount> firms,
    List<BankAccount> banks,
    List<PaymentReceiveEntry> paymentReceives,
    List<ChallanEntry> challans,
  })? loadLastMergeUndoSnapshot() {
    final raw = _prefs.getString(StorageService._keyLastMergeUndoSnapshot);
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return null;
      final map = Map<String, dynamic>.from(decoded);
      final label = map['label']?.toString() ?? '';
      if (label.isEmpty) return null;
      final firms = (map['firms'] as List? ?? const [])
          .whereType<Map>()
          .map((e) => FirmAccount.fromJson(Map<String, dynamic>.from(e)))
          .toList();
      final banks = (map['banks'] as List? ?? const [])
          .whereType<Map>()
          .map((e) => BankAccount.fromJson(Map<String, dynamic>.from(e)))
          .toList();
      final paymentReceives = (map['paymentReceives'] as List? ?? const [])
          .whereType<Map>()
          .map((e) => PaymentReceiveEntry.fromJson(Map<String, dynamic>.from(e)))
          .toList();
      final challans = (map['challans'] as List? ?? const [])
          .whereType<Map>()
          .map((e) => ChallanEntry.fromJson(Map<String, dynamic>.from(e)))
          .toList();
      return (
        label: label,
        firms: firms,
        banks: banks,
        paymentReceives: paymentReceives,
        challans: challans,
      );
    } catch (e) {
      debugPrint('Error loading merge undo snapshot: $e');
      return null;
    }
  }

  Future<void> saveLastMergeUndoSnapshot({
    required String label,
    required List<FirmAccount> firms,
    required List<BankAccount> banks,
    required List<PaymentReceiveEntry> paymentReceives,
    required List<ChallanEntry> challans,
  }) async {
    final payload = {
      'label': label,
      'firms': firms.map((f) => f.toJson()).toList(),
      'banks': banks.map((b) => b.toJson()).toList(),
      'paymentReceives': paymentReceives.map((p) => p.toJson()).toList(),
      'challans': challans.map((c) => c.toJson()).toList(),
    };
    await _prefs.setString(StorageService._keyLastMergeUndoSnapshot, jsonEncode(payload));
  }

  Future<void> clearLastMergeUndoSnapshot() async {
    await _prefs.remove(StorageService._keyLastMergeUndoSnapshot);
  }

  bool get autoBackupEnabled =>
      _prefs.getBool(StorageService._keyAutoBackupEnabled) ?? true;

  Future<void> setAutoBackupEnabled(bool enabled) async {
    await _prefs.setBool(StorageService._keyAutoBackupEnabled, enabled);
  }

  // --- LEDGER CATEGORY ITEMS (EXPENSE & INCOME PRESETS) ---
  Future<List<LedgerCategoryItem>> loadLedgerCategoryItems() async {
    final existing = await _db.loadCategories();
    if (existing.isNotEmpty) return existing;

    final str = _prefs.getString(StorageService._keyLedgerCategoryItems);
    if (str == null || str.isEmpty) {
      final defaults = LedgerCategoryItem.defaultItems();
      await saveLedgerCategoryItems(defaults);
      return defaults;
    }
    try {
      final List decoded = jsonDecode(str) as List;
      final parsed = decoded
          .map((e) => LedgerCategoryItem.fromJson(e as Map<String, dynamic>))
          .toList();
      await saveLedgerCategoryItems(parsed);
      return parsed;
    } catch (e) {
      debugPrint('Error loading ledger category items: $e');
      return LedgerCategoryItem.defaultItems();
    }
  }

  Future<void> saveLedgerCategoryItems(List<LedgerCategoryItem> items) async {
    await _db.replaceAllCategories(items);
  }

  // --- CHALLAN DESCRIPTIONS & SIZES MASTER LISTS ---



  Future<List<String>> loadChallanDescriptions() async {
    final str = _prefs.getString(StorageService._keyChallanDescriptions);
    if (str == null || str.isEmpty) {
      await saveChallanDescriptions(StorageService.defaultChallanDescriptions);
      return List<String>.from(StorageService.defaultChallanDescriptions);
    }
    try {
      final List decoded = jsonDecode(str) as List;
      final loaded = decoded
          .map((e) => e.toString().trim())
          .where((e) => e.isNotEmpty)
          .toList();
      // Auto-upgrade untouched legacy S..3XL default list to 18..42 farma sizes
      if (loaded.length == StorageService._legacyDefaultSizes.length &&
          List.generate(
            loaded.length,
            (i) => loaded[i] == StorageService._legacyDefaultSizes[i],
          ).every((match) => match)) {
        final migrated = List<String>.from(StorageService.defaultChallanSizes);
        await saveChallanSizes(migrated);
        return migrated;
      }
      return loaded;
    } catch (_) {
      return List<String>.from(StorageService.defaultChallanDescriptions);
    }
  }

  Future<void> saveChallanDescriptions(List<String> items) async {
    await _prefs.setString(StorageService._keyChallanDescriptions, jsonEncode(items));
  }

  Future<List<String>> loadChallanSizes() async {
    final str = _prefs.getString(StorageService._keyChallanSizes);
    if (str == null || str.isEmpty) {
      await saveChallanSizes(StorageService.defaultChallanSizes);
      return List<String>.from(StorageService.defaultChallanSizes);
    }
    try {
      final List decoded = jsonDecode(str) as List;
      final loaded = decoded
          .map((e) => e.toString().trim())
          .where((e) => e.isNotEmpty)
          .toList();
      // Auto-upgrade untouched legacy S..3XL default list to 18..42 farma sizes
      if (loaded.length == StorageService._legacyDefaultSizes.length &&
          List.generate(
            loaded.length,
            (i) => loaded[i] == StorageService._legacyDefaultSizes[i],
          ).every((match) => match)) {
        final migrated = List<String>.from(StorageService.defaultChallanSizes);
        await saveChallanSizes(migrated);
        return migrated;
      }
      return loaded;
    } catch (_) {
      return List<String>.from(StorageService.defaultChallanSizes);
    }
  }

  Future<void> saveChallanSizes(List<String> items) async {
    await _prefs.setString(StorageService._keyChallanSizes, jsonEncode(items));
  }

  Future<List<BankAccount>> loadBankAccounts() async {
    return _db.loadBanks();
  }

  Future<void> saveBankAccounts(List<BankAccount> accounts) async {
    await _db.replaceAllBanks(accounts);
  }

  DateTime? loadLastUsedChallanDate() {
    final raw = _prefs.getString(StorageService._keyLastUsedChallanDate);
    if (raw == null || raw.isEmpty) return null;
    return DateTime.tryParse(raw);
  }

  Future<void> saveLastUsedChallanDate(DateTime date) async {
    await _prefs.setString(StorageService._keyLastUsedChallanDate, date.toIso8601String());
  }

  Future<List<RepeatedDesign>> loadRepeatedDesigns() async {
    return _db.loadRepeatedDesigns();
  }

  Future<void> saveRepeatedDesigns(List<RepeatedDesign> items) async {
    await _db.replaceAllRepeatedDesigns(items);
  }


  List<String>? loadPaymentPdfFieldOrder() =>
      _prefs.getStringList(StorageService._keyPaymentPdfFieldOrder);

  Future<void> savePaymentPdfFieldOrder(List<String> names) async {
    await _prefs.setStringList(StorageService._keyPaymentPdfFieldOrder, names);
  }

  List<String>? loadPaymentPdfSelectedFields() =>
      _prefs.getStringList(StorageService._keyPaymentPdfSelectedFields);

  Future<void> savePaymentPdfSelectedFields(List<String> names) async {
    await _prefs.setStringList(StorageService._keyPaymentPdfSelectedFields, names);
  }

  Map<String, double> loadGridColumnWidths(String gridId) {
    final raw = _prefs.getString('om_grid_widths_$gridId');
    if (raw == null || raw.isEmpty) return {};
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      return decoded.map(
        (k, v) => MapEntry(k, (v as num).toDouble()),
      );
    } catch (_) {
      return {};
    }
  }

  Future<void> saveGridColumnWidths(
    String gridId,
    Map<String, double> widths,
  ) async {
    await _prefs.setString('om_grid_widths_$gridId', jsonEncode(widths));
    gridLayoutRevision.value++;
  }

  List<String>? loadGridHiddenColumns(String gridId) =>
      _prefs.getStringList('om_grid_hidden_$gridId');

  Future<void> saveGridHiddenColumns(
    String gridId,
    List<String> hiddenLabels,
  ) async {
    await _prefs.setStringList('om_grid_hidden_$gridId', hiddenLabels);
    gridLayoutRevision.value++;
  }

  List<String>? loadGridColumnOrder(String gridId) =>
      _prefs.getStringList('om_grid_order_$gridId');

  Future<void> saveGridColumnOrder(
    String gridId,
    List<String> orderedLabels,
  ) async {
    await _prefs.setStringList('om_grid_order_$gridId', orderedLabels);
    gridLayoutRevision.value++;
  }

  Future<void> resetGridPreferences(String gridId) async {
    await _prefs.remove('om_grid_widths_$gridId');
    await _prefs.remove('om_grid_hidden_$gridId');
    await _prefs.remove('om_grid_order_$gridId');
    gridLayoutRevision.value++;
  }


  double loadPaymentPdfPreviewZoom() =>
      (_prefs.getDouble(StorageService._keyPdfPreviewZoom) ?? 1.0).clamp(0.5, 2.5);

  Future<void> savePaymentPdfPreviewZoom(double zoom) async {
    await _prefs.setDouble(StorageService._keyPdfPreviewZoom, zoom.clamp(0.5, 2.5));
  }

  double loadPaymentPdfSidebarWidth() =>
      (_prefs.getDouble(StorageService._keyPdfSidebarWidth) ?? 320.0).clamp(240.0, 540.0);

  Future<void> savePaymentPdfSidebarWidth(double width) async {
    await _prefs.setDouble(StorageService._keyPdfSidebarWidth, width.clamp(240.0, 540.0));
  }
}
