import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import '../models/audit_log_entry.dart';
import '../models/bank_account.dart';
import '../models/cash_book_entry.dart';
import '../models/challan_entry.dart';
import '../models/income_expense_entry.dart';
import '../models/ledger_category_item.dart';
import '../models/party.dart';
import '../models/payment_receive_entry.dart';
import '../models/repeated_design.dart';

/// Indexed SQLite persistence engine for 1,00,000–10,00,000+ records.
/// Uses `sqflite_common_ffi` on macOS/Windows/Linux and supports isolated
/// in-memory databases during `flutter test`.
class DatabaseHelper {
  static const int _dbVersion = 3;
  static const String _dbFileName = 'om_khatabook_v3.db';

  Database? _db;
  final bool inMemory;

  DatabaseHelper({this.inMemory = false});

  bool get isOpen => _db != null && _db!.isOpen;

  Future<Database> get database async {
    if (_db != null && _db!.isOpen) return _db!;
    _db = await _openDatabase();
    return _db!;
  }

  Future<Database> _openDatabase() async {
    sqfliteFfiInit();
    final isTest = inMemory || Platform.environment.containsKey('FLUTTER_TEST');
    final factory = isTest ? databaseFactoryFfiNoIsolate : databaseFactoryFfi;

    final String dbPath;
    if (isTest) {
      dbPath = inMemoryDatabasePath;
    } else {
      final docsDir = await getApplicationDocumentsDirectory();
      final appDir = Directory(p.join(docsDir.path, 'OM_Mavtar_KhataBook'));
      if (!appDir.existsSync()) {
        appDir.createSync(recursive: true);
      }
      dbPath = p.join(appDir.path, _dbFileName);
    }

    return factory.openDatabase(
      dbPath,
      options: OpenDatabaseOptions(
        version: _dbVersion,
        singleInstance: !isTest,
        onCreate: _onCreate,
        onUpgrade: _onUpgrade,
        onConfigure: (db) async {
          await db.execute('PRAGMA journal_mode = WAL;');
          await db.execute('PRAGMA synchronous = NORMAL;');
          await db.execute('PRAGMA temp_store = MEMORY;');
        },
      ),
    );
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE challans (
        id TEXT PRIMARY KEY,
        date_ms INTEGER NOT NULL,
        challan_no TEXT NOT NULL,
        party_id TEXT NOT NULL,
        party_name TEXT NOT NULL,
        payment_status TEXT NOT NULL,
        is_deleted INTEGER NOT NULL DEFAULT 0,
        json_data TEXT NOT NULL
      )
    ''');
    await db.execute(
      'CREATE INDEX idx_challans_date ON challans (is_deleted, date_ms DESC)',
    );
    await db.execute(
      'CREATE INDEX idx_challans_party ON challans (is_deleted, party_id)',
    );
    await db.execute(
      'CREATE INDEX idx_challans_no ON challans (challan_no)',
    );

    await db.execute('''
      CREATE TABLE challan_items (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        challan_id TEXT NOT NULL,
        design_no TEXT NOT NULL,
        description TEXT NOT NULL,
        qty REAL NOT NULL,
        rate REAL NOT NULL,
        amount REAL NOT NULL
      )
    ''');
    await db.execute(
      'CREATE INDEX idx_items_challan ON challan_items (challan_id)',
    );
    await db.execute(
      'CREATE INDEX idx_items_design ON challan_items (design_no)',
    );

    await db.execute('''
      CREATE TABLE parties (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        is_deleted INTEGER NOT NULL DEFAULT 0,
        json_data TEXT NOT NULL
      )
    ''');
    await db.execute(
      'CREATE INDEX idx_parties_del ON parties (is_deleted, name)',
    );

    await db.execute('''
      CREATE TABLE ledger_items (
        id TEXT PRIMARY KEY,
        type TEXT NOT NULL,
        date_ms INTEGER NOT NULL,
        json_data TEXT NOT NULL
      )
    ''');
    await db.execute(
      'CREATE INDEX idx_ledger_date ON ledger_items (type, date_ms DESC)',
    );

    await db.execute('''
      CREATE TABLE cashbook_entries (
        id TEXT PRIMARY KEY,
        type TEXT NOT NULL,
        date_ms INTEGER NOT NULL,
        challan_id TEXT,
        json_data TEXT NOT NULL
      )
    ''');
    await db.execute(
      'CREATE INDEX idx_cashbook_date ON cashbook_entries (date_ms DESC)',
    );

    await db.execute('''
      CREATE TABLE bank_accounts (
        id TEXT PRIMARY KEY,
        json_data TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE ledger_categories (
        id TEXT PRIMARY KEY,
        type TEXT NOT NULL,
        json_data TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE audit_logs (
        id TEXT PRIMARY KEY,
        timestamp_ms INTEGER NOT NULL,
        json_data TEXT NOT NULL
      )
    ''');
    await db.execute(
      'CREATE INDEX idx_audit_ts ON audit_logs (timestamp_ms DESC)',
    );
    await _createPaymentReceiveTable(db);
    await _createRepeatedDesignsTable(db);
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      await _createPaymentReceiveTable(db);
    }
    if (oldVersion < 3) {
      await _createRepeatedDesignsTable(db);
    }
  }

  Future<void> _createRepeatedDesignsTable(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS repeated_designs (
        id TEXT PRIMARY KEY,
        party_id TEXT NOT NULL,
        party_name TEXT NOT NULL,
        design_no TEXT NOT NULL,
        json_data TEXT NOT NULL
      )
    ''');
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_rep_designs_party ON repeated_designs (party_id)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_rep_designs_party_name ON repeated_designs (party_name)',
    );
  }

  Future<void> _createPaymentReceiveTable(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS payment_receive_entries (
        id TEXT PRIMARY KEY,
        payment_mode TEXT NOT NULL,
        aavel_date_ms INTEGER NOT NULL,
        party_name TEXT NOT NULL,
        firm_name TEXT NOT NULL,
        json_data TEXT NOT NULL
      )
    ''');
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_payment_receive_date ON payment_receive_entries (aavel_date_ms DESC)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_payment_receive_party ON payment_receive_entries (party_name)',
    );
  }

  Future<void> close() async {
    if (_db != null && _db!.isOpen) {
      await _db!.close();
      _db = null;
    }
  }

  // --- CHALLANS (Active + Recycle Bin) ---

  Future<int> countChallans({bool isDeleted = false}) async {
    final db = await database;
    final res = await db.rawQuery(
      'SELECT COUNT(*) as cnt FROM challans WHERE is_deleted = ?',
      [isDeleted ? 1 : 0],
    );
    return (res.first['cnt'] as int?) ?? 0;
  }

  Future<List<ChallanEntry>> loadAllChallans() async {
    final db = await database;
    final rows = await db.query(
      'challans',
      columns: ['json_data'],
      orderBy: 'date_ms DESC',
    );
    final result = <ChallanEntry>[];
    for (final row in rows) {
      try {
        final map = jsonDecode(row['json_data'] as String) as Map<String, dynamic>;
        result.add(ChallanEntry.fromJson(map));
      } catch (e) {
        debugPrint('SQLite challan decode warning: $e');
      }
    }
    return result;
  }

  Future<void> replaceAllChallans(List<ChallanEntry> entries) async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.delete('challans');
      await txn.delete('challan_items');
      final batch = txn.batch();
      for (final c in entries) {
        batch.insert(
          'challans',
          {
            'id': c.id,
            'date_ms': c.date.millisecondsSinceEpoch,
            'challan_no': c.challanNo,
            'party_id': c.partyId,
            'party_name': c.partyName,
            'payment_status': c.paymentOption.name,
            'is_deleted': c.isDeleted ? 1 : 0,
            'json_data': jsonEncode(c.toJson()),
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
        if (!c.isDeleted) {
          for (final item in c.effectiveItems) {
            batch.insert('challan_items', {
              'challan_id': c.id,
              'design_no': item.designNo,
              'description': item.description,
              'qty': item.qty,
              'rate': item.rate,
              'amount': item.amount,
            });
          }
        }
      }
      await batch.commit(noResult: true);
    });
  }

  Future<List<ChallanEntry>> loadChallans({bool isDeleted = false}) async {
    final db = await database;
    final rows = await db.query(
      'challans',
      columns: ['json_data'],
      where: 'is_deleted = ?',
      whereArgs: [isDeleted ? 1 : 0],
      orderBy: 'date_ms DESC',
    );
    final result = <ChallanEntry>[];
    for (final row in rows) {
      try {
        final map = jsonDecode(row['json_data'] as String) as Map<String, dynamic>;
        result.add(ChallanEntry.fromJson(map));
      } catch (e) {
        debugPrint('SQLite challan decode warning: $e');
      }
    }
    return result;
  }

  /// Fast SQL-indexed query for 1,00,000–10,00,000+ records.
  Future<List<ChallanEntry>> queryChallansFiltered({
    DateTime? startDate,
    DateTime? endDate,
    String? partyId,
    String? searchQuery,
    int limit = 50,
    int offset = 0,
  }) async {
    final db = await database;
    final whereClauses = <String>['is_deleted = 0'];
    final args = <Object?>[];

    if (startDate != null) {
      final startMs =
          DateTime(startDate.year, startDate.month, startDate.day).millisecondsSinceEpoch;
      whereClauses.add('date_ms >= ?');
      args.add(startMs);
    }
    if (endDate != null) {
      final endMs = DateTime(
        endDate.year,
        endDate.month,
        endDate.day,
        23,
        59,
        59,
        999,
      ).millisecondsSinceEpoch;
      whereClauses.add('date_ms <= ?');
      args.add(endMs);
    }
    if (partyId != null && partyId.isNotEmpty) {
      whereClauses.add('party_id = ?');
      args.add(partyId);
    }
    if (searchQuery != null && searchQuery.trim().isNotEmpty) {
      final like = '%${searchQuery.trim()}%';
      whereClauses.add(
        '(challan_no LIKE ? OR party_name LIKE ? OR json_data LIKE ?)',
      );
      args.addAll([like, like, like]);
    }

    final rows = await db.query(
      'challans',
      columns: ['json_data'],
      where: whereClauses.join(' AND '),
      whereArgs: args,
      orderBy: 'date_ms DESC',
      limit: limit > 0 ? limit : null,
      offset: offset > 0 ? offset : null,
    );

    final result = <ChallanEntry>[];
    for (final row in rows) {
      try {
        final map = jsonDecode(row['json_data'] as String) as Map<String, dynamic>;
        result.add(ChallanEntry.fromJson(map));
      } catch (e) {
        debugPrint('SQLite filtered challan decode warning: $e');
      }
    }
    return result;
  }

  Future<void> replaceChallansByDeleteState(
    List<ChallanEntry> entries, {
    required bool isDeleted,
  }) async {
    final db = await database;
    final delFlag = isDeleted ? 1 : 0;
    await db.transaction((txn) async {
      await txn.delete('challans', where: 'is_deleted = ?', whereArgs: [delFlag]);
      if (!isDeleted) {
        await txn.delete('challan_items');
      }
      final batch = txn.batch();
      for (final c in entries) {
        batch.insert(
          'challans',
          {
            'id': c.id,
            'date_ms': c.date.millisecondsSinceEpoch,
            'challan_no': c.challanNo,
            'party_id': c.partyId,
            'party_name': c.partyName,
            'payment_status': c.paymentOption.name,
            'is_deleted': delFlag,
            'json_data': jsonEncode(c.toJson()),
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
        if (!isDeleted) {
          for (final item in c.effectiveItems) {
            batch.insert('challan_items', {
              'challan_id': c.id,
              'design_no': item.designNo,
              'description': item.description,
              'qty': item.qty,
              'rate': item.rate,
              'amount': item.amount,
            });
          }
        }
      }
      await batch.commit(noResult: true);
    });
  }

  Future<void> upsertChallan(ChallanEntry c, {bool isDeleted = false}) async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.insert(
        'challans',
        {
          'id': c.id,
          'date_ms': c.date.millisecondsSinceEpoch,
          'challan_no': c.challanNo,
          'party_id': c.partyId,
          'party_name': c.partyName,
          'payment_status': c.paymentOption.name,
          'is_deleted': isDeleted ? 1 : 0,
          'json_data': jsonEncode(c.toJson()),
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      await txn.delete('challan_items', where: 'challan_id = ?', whereArgs: [c.id]);
      if (!isDeleted) {
        for (final item in c.effectiveItems) {
          await txn.insert('challan_items', {
            'challan_id': c.id,
            'design_no': item.designNo,
            'description': item.description,
            'qty': item.qty,
            'rate': item.rate,
            'amount': item.amount,
          });
        }
      }
    });
  }

  // --- PARTIES ---

  Future<int> countParties({bool isDeleted = false}) async {
    final db = await database;
    final res = await db.rawQuery(
      'SELECT COUNT(*) as cnt FROM parties WHERE is_deleted = ?',
      [isDeleted ? 1 : 0],
    );
    return (res.first['cnt'] as int?) ?? 0;
  }

  Future<List<Party>> loadAllParties() async {
    final db = await database;
    final rows = await db.query(
      'parties',
      columns: ['json_data'],
      orderBy: 'name COLLATE NOCASE ASC',
    );
    final result = <Party>[];
    for (final row in rows) {
      try {
        final map = jsonDecode(row['json_data'] as String) as Map<String, dynamic>;
        result.add(Party.fromJson(map));
      } catch (e) {
        debugPrint('SQLite party decode warning: $e');
      }
    }
    return result;
  }

  Future<void> replaceAllParties(List<Party> parties) async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.delete('parties');
      final batch = txn.batch();
      for (final party in parties) {
        batch.insert(
          'parties',
          {
            'id': party.id,
            'name': party.name,
            'is_deleted': party.isDeleted ? 1 : 0,
            'json_data': jsonEncode(party.toJson()),
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
      await batch.commit(noResult: true);
    });
  }

  Future<List<Party>> loadParties({bool isDeleted = false}) async {
    final db = await database;
    final rows = await db.query(
      'parties',
      columns: ['json_data'],
      where: 'is_deleted = ?',
      whereArgs: [isDeleted ? 1 : 0],
      orderBy: 'name COLLATE NOCASE ASC',
    );
    final result = <Party>[];
    for (final row in rows) {
      try {
        final map = jsonDecode(row['json_data'] as String) as Map<String, dynamic>;
        result.add(Party.fromJson(map));
      } catch (e) {
        debugPrint('SQLite party decode warning: $e');
      }
    }
    return result;
  }

  Future<void> replacePartiesByDeleteState(
    List<Party> parties, {
    required bool isDeleted,
  }) async {
    final db = await database;
    final delFlag = isDeleted ? 1 : 0;
    await db.transaction((txn) async {
      await txn.delete('parties', where: 'is_deleted = ?', whereArgs: [delFlag]);
      final batch = txn.batch();
      for (final party in parties) {
        batch.insert(
          'parties',
          {
            'id': party.id,
            'name': party.name,
            'is_deleted': delFlag,
            'json_data': jsonEncode(party.toJson()),
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
      await batch.commit(noResult: true);
    });
  }

  // --- LEDGER ITEMS (Income / Expense) ---

  Future<List<IncomeExpenseEntry>> loadLedgerItems() async {
    final db = await database;
    final rows = await db.query(
      'ledger_items',
      columns: ['json_data'],
      orderBy: 'date_ms DESC',
    );
    final result = <IncomeExpenseEntry>[];
    for (final row in rows) {
      try {
        final map = jsonDecode(row['json_data'] as String) as Map<String, dynamic>;
        result.add(IncomeExpenseEntry.fromJson(map));
      } catch (e) {
        debugPrint('SQLite ledger decode warning: $e');
      }
    }
    return result;
  }

  Future<void> replaceAllLedgerItems(List<IncomeExpenseEntry> items) async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.delete('ledger_items');
      final batch = txn.batch();
      for (final item in items) {
        batch.insert(
          'ledger_items',
          {
            'id': item.id,
            'type': item.type.name,
            'date_ms': item.date.millisecondsSinceEpoch,
            'json_data': jsonEncode(item.toJson()),
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
      await batch.commit(noResult: true);
    });
  }

  // --- CASHBOOK ---

  Future<List<CashBookEntry>> loadCashBookEntries() async {
    final db = await database;
    final rows = await db.query(
      'cashbook_entries',
      columns: ['json_data'],
      orderBy: 'date_ms DESC',
    );
    final result = <CashBookEntry>[];
    for (final row in rows) {
      try {
        final map = jsonDecode(row['json_data'] as String) as Map<String, dynamic>;
        result.add(CashBookEntry.fromJson(map));
      } catch (e) {
        debugPrint('SQLite cashbook decode warning: $e');
      }
    }
    return result;
  }

  Future<void> replaceAllCashBookEntries(List<CashBookEntry> entries) async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.delete('cashbook_entries');
      final batch = txn.batch();
      for (final e in entries) {
        batch.insert(
          'cashbook_entries',
          {
            'id': e.id,
            'type': e.type.name,
            'date_ms': e.date.millisecondsSinceEpoch,
            'challan_id': e.id.startsWith('cb_challan_') ? e.id.substring(11) : null,
            'json_data': jsonEncode(e.toJson()),
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
      await batch.commit(noResult: true);
    });
  }

  // --- BANK ACCOUNTS ---

  Future<List<BankAccount>> loadBanks() async {
    final db = await database;
    final rows = await db.query('bank_accounts', columns: ['json_data']);
    final result = <BankAccount>[];
    for (final row in rows) {
      try {
        final map = jsonDecode(row['json_data'] as String) as Map<String, dynamic>;
        result.add(BankAccount.fromJson(map));
      } catch (e) {
        debugPrint('SQLite bank decode warning: $e');
      }
    }
    return result;
  }

  Future<void> replaceAllBanks(List<BankAccount> banks) async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.delete('bank_accounts');
      final batch = txn.batch();
      for (final b in banks) {
        batch.insert(
          'bank_accounts',
          {'id': b.id, 'json_data': jsonEncode(b.toJson())},
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
      await batch.commit(noResult: true);
    });
  }

  // --- LEDGER CATEGORIES ---

  Future<List<LedgerCategoryItem>> loadCategories() async {
    final db = await database;
    final rows = await db.query('ledger_categories', columns: ['json_data']);
    final result = <LedgerCategoryItem>[];
    for (final row in rows) {
      try {
        final map = jsonDecode(row['json_data'] as String) as Map<String, dynamic>;
        result.add(LedgerCategoryItem.fromJson(map));
      } catch (e) {
        debugPrint('SQLite category decode warning: $e');
      }
    }
    return result;
  }

  Future<void> replaceAllCategories(List<LedgerCategoryItem> categories) async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.delete('ledger_categories');
      final batch = txn.batch();
      for (final c in categories) {
        batch.insert(
          'ledger_categories',
          {
            'id': c.id,
            'type': c.type.name,
            'json_data': jsonEncode(c.toJson()),
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
      await batch.commit(noResult: true);
    });
  }

  // --- AUDIT LOGS ---

  Future<List<AuditLogEntry>> loadAuditLogs() async {
    final db = await database;
    final rows = await db.query(
      'audit_logs',
      columns: ['json_data'],
      orderBy: 'timestamp_ms DESC',
    );
    final result = <AuditLogEntry>[];
    for (final row in rows) {
      try {
        final map = jsonDecode(row['json_data'] as String) as Map<String, dynamic>;
        result.add(AuditLogEntry.fromJson(map));
      } catch (e) {
        debugPrint('SQLite audit log decode warning: $e');
      }
    }
    return result;
  }

  Future<void> replaceAllAuditLogs(List<AuditLogEntry> logs) async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.delete('audit_logs');
      final batch = txn.batch();
      for (final log in logs) {
        batch.insert(
          'audit_logs',
          {
            'id': log.id,
            'timestamp_ms': log.timestamp.millisecondsSinceEpoch,
            'json_data': jsonEncode(log.toJson()),
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
      await batch.commit(noResult: true);
    });
  }

  // --- PAYMENT RECEIVE ENTRIES ---

  Future<List<PaymentReceiveEntry>> loadPaymentReceiveEntries() async {
    final db = await database;
    final rows = await db.query(
      'payment_receive_entries',
      columns: ['json_data'],
      orderBy: 'aavel_date_ms DESC',
    );
    final result = <PaymentReceiveEntry>[];
    for (final row in rows) {
      try {
        final map = jsonDecode(row['json_data'] as String) as Map<String, dynamic>;
        result.add(PaymentReceiveEntry.fromJson(map));
      } catch (e) {
        debugPrint('SQLite payment receive decode warning: $e');
      }
    }
    return result;
  }

  Future<void> replaceAllPaymentReceiveEntries(
    List<PaymentReceiveEntry> entries,
  ) async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.delete('payment_receive_entries');
      final batch = txn.batch();
      for (final e in entries) {
        batch.insert(
          'payment_receive_entries',
          {
            'id': e.id,
            'payment_mode': e.paymentMode,
            'aavel_date_ms': e.aavelDate.millisecondsSinceEpoch,
            'party_name': e.partyName,
            'firm_name': e.firmName,
            'json_data': jsonEncode(e.toJson()),
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
      await batch.commit(noResult: true);
    });
  }

  // --- REPEATED DESIGNS MASTER ---

  Future<List<RepeatedDesign>> loadRepeatedDesigns() async {
    final db = await database;
    final rows = await db.query(
      'repeated_designs',
      columns: ['json_data'],
      orderBy: 'party_name ASC, design_no ASC',
    );
    final result = <RepeatedDesign>[];
    for (final row in rows) {
      try {
        final map = jsonDecode(row['json_data'] as String) as Map<String, dynamic>;
        result.add(RepeatedDesign.fromJson(map));
      } catch (e) {
        debugPrint('SQLite repeated design decode warning: $e');
      }
    }
    return result;
  }

  Future<void> replaceAllRepeatedDesigns(List<RepeatedDesign> items) async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.delete('repeated_designs');
      final batch = txn.batch();
      for (final d in items) {
        batch.insert(
          'repeated_designs',
          {
            'id': d.id,
            'party_id': d.partyId,
            'party_name': d.partyName,
            'design_no': d.designNo,
            'json_data': jsonEncode(d.toJson()),
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
      await batch.commit(noResult: true);
    });
  }
}
