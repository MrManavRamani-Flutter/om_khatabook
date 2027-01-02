import 'dart:convert';
import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';
import 'package:crypto/crypto.dart' as crypto_hash;
import 'package:cryptography/cryptography.dart';
import 'google_drive_config.dart';

/// Pure-Dart AES-256-GCM + PBKDF2-HMAC-SHA256 encryption & Smart Merge service.
/// All heavy work runs inside [Isolate.run] using only plain serializable primitives.
class DriveCryptoService {
  DriveCryptoService._();

  static const int _pbkdf2Iterations = 100000;

  static String computeSha256(String input) {
    return crypto_hash.sha256.convert(utf8.encode(input)).toString();
  }

  /// Computes a deterministic SHA-256 over backup content, ignoring volatile
  /// metadata like `exportedAt` so unchanged databases produce the exact same hash.
  static String computeContentSha256(String plainJson) {
    try {
      final decoded = jsonDecode(plainJson);
      if (decoded is Map) {
        final copy = Map<String, dynamic>.from(decoded);
        copy.remove('exportedAt');
        return computeSha256(jsonEncode(copy));
      }
    } catch (_) {}
    return computeSha256(plainJson);
  }

  static String effectivePassphrase(String? customPassphrase) {
    final trimmed = customPassphrase?.trim() ?? '';
    return trimmed.isNotEmpty
        ? trimmed
        : GoogleDriveConfig.defaultFallbackPassphrase;
  }

  /// Encrypts [plainJson] using AES-256-GCM inside a background Isolate.
  static Future<String> encryptJson({
    required String plainJson,
    String? passphrase,
  }) {
    final effectiveKey = effectivePassphrase(passphrase);
    return Isolate.run(() => _encryptInIsolate(plainJson, effectiveKey));
  }

  /// Decrypts an `.enc` JSON envelope using AES-256-GCM inside a background Isolate.
  static Future<String> decryptJson({
    required String encryptedEnvelope,
    String? passphrase,
  }) {
    final effectiveKey = effectivePassphrase(passphrase);
    return Isolate.run(
      () => _decryptInIsolate(encryptedEnvelope, effectiveKey),
    );
  }

  /// Smart-merges [localJson] and [remoteJson] inside a background Isolate.
  /// Preserves all unique records from both sides, preferring newer updates.
  static Future<String> smartMergeBackups({
    required String localJson,
    required String remoteJson,
  }) {
    return Isolate.run(() => _smartMergeInIsolate(localJson, remoteJson));
  }

  static Future<String> _encryptInIsolate(
    String plainJson,
    String passphrase,
  ) async {
    final rng = Random.secure();
    final salt = Uint8List.fromList(
      List<int>.generate(16, (_) => rng.nextInt(256)),
    );
    final nonce = Uint8List.fromList(
      List<int>.generate(12, (_) => rng.nextInt(256)),
    );

    final pbkdf2 = Pbkdf2(
      macAlgorithm: Hmac.sha256(),
      iterations: _pbkdf2Iterations,
      bits: 256,
    );
    final secretKey = await pbkdf2.deriveKeyFromPassword(
      password: passphrase,
      nonce: salt,
    );

    final aesGcm = AesGcm.with256bits();
    final secretBox = await aesGcm.encrypt(
      utf8.encode(plainJson),
      secretKey: secretKey,
      nonce: nonce,
    );

    final payloadHash = crypto_hash.sha256
        .convert(utf8.encode(plainJson))
        .toString();

    return jsonEncode({
      'v': 1,
      'app': GoogleDriveConfig.appName,
      'alg': 'AES-256-GCM',
      'kdf': 'PBKDF2-SHA256',
      'iter': _pbkdf2Iterations,
      'salt': base64Encode(salt),
      'nonce': base64Encode(secretBox.nonce),
      'cipher': base64Encode(secretBox.cipherText),
      'mac': base64Encode(secretBox.mac.bytes),
      'sha256': payloadHash,
      'createdAt': DateTime.now().toUtc().toIso8601String(),
    });
  }

  static Future<String> _decryptInIsolate(
    String encryptedEnvelope,
    String passphrase,
  ) async {
    final decoded = jsonDecode(encryptedEnvelope);
    if (decoded is! Map) {
      throw const FormatException('Invalid encrypted backup envelope.');
    }
    final map = Map<String, dynamic>.from(decoded);
    final salt = base64Decode(map['salt'].toString());
    final nonce = base64Decode(map['nonce'].toString());
    final cipherText = base64Decode(map['cipher'].toString());
    final macBytes = base64Decode(map['mac'].toString());
    final iter = (map['iter'] as num?)?.toInt() ?? _pbkdf2Iterations;

    final pbkdf2 = Pbkdf2(
      macAlgorithm: Hmac.sha256(),
      iterations: iter,
      bits: 256,
    );
    final secretKey = await pbkdf2.deriveKeyFromPassword(
      password: passphrase,
      nonce: salt,
    );

    final aesGcm = AesGcm.with256bits();
    final clearBytes = await aesGcm.decrypt(
      SecretBox(cipherText, nonce: nonce, mac: Mac(macBytes)),
      secretKey: secretKey,
    );
    return utf8.decode(clearBytes);
  }

  static String _smartMergeInIsolate(String localJson, String remoteJson) {
    final localMap = Map<String, dynamic>.from(jsonDecode(localJson) as Map);
    final remoteMap = Map<String, dynamic>.from(jsonDecode(remoteJson) as Map);

    List<Map<String, dynamic>> mergeByKeys(
      String listKey,
      String Function(Map<String, dynamic> item) identityFn,
    ) {
      final result = <String, Map<String, dynamic>>{};
      final localList = (localMap[listKey] as List? ?? const [])
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e));
      final remoteList = (remoteMap[listKey] as List? ?? const [])
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e));

      for (final item in remoteList) {
        final key = identityFn(item);
        if (key.isNotEmpty) result[key] = item;
      }
      for (final item in localList) {
        final key = identityFn(item);
        if (key.isEmpty) continue;
        final existing = result[key];
        if (existing == null) {
          result[key] = item;
        } else {
          // Prefer whichever has a newer updatedAt/lastModifiedAt/createdAt, else local.
          final localTs = _extractTimestamp(item);
          final remoteTs = _extractTimestamp(existing);
          if (localTs >= remoteTs) {
            result[key] = item;
          }
        }
      }
      return result.values.toList();
    }

    String idOrName(Map<String, dynamic> m) {
      final id = (m['id'] ?? '').toString().trim();
      if (id.isNotEmpty) return id;
      return (m['name'] ?? '').toString().trim().toLowerCase();
    }

    String challanKey(Map<String, dynamic> m) {
      final id = (m['id'] ?? '').toString().trim();
      if (id.isNotEmpty) return id;
      return '${m['date']}|${m['challanNo']}|${m['partyName']}'.toLowerCase();
    }

    String designKey(Map<String, dynamic> m) {
      final id = (m['id'] ?? '').toString().trim();
      if (id.isNotEmpty) return id;
      return '${m['partyName']}|${m['designNo']}|${m['size']}'.toUpperCase();
    }

    String genericIdOrJson(Map<String, dynamic> m) {
      final id = (m['id'] ?? '').toString().trim();
      if (id.isNotEmpty) return id;
      return jsonEncode(m);
    }

    List<String> mergeStringLists(String key) {
      final set = <String>{
        ...(remoteMap[key] as List? ?? const []).map((e) => e.toString()),
        ...(localMap[key] as List? ?? const []).map((e) => e.toString()),
      };
      return set.where((s) => s.trim().isNotEmpty).toList();
    }

    final merged = Map<String, dynamic>.from(remoteMap);
    merged.addAll(localMap);
    merged['exportedAt'] = DateTime.now().toIso8601String();
    merged['parties'] = mergeByKeys('parties', idOrName);
    merged['challans'] = mergeByKeys('challans', challanKey);
    merged['repeatedDesigns'] = mergeByKeys('repeatedDesigns', designKey);
    merged['paymentReceiveEntries'] =
        mergeByKeys('paymentReceiveEntries', genericIdOrJson);
    merged['cashBookEntries'] = mergeByKeys('cashBookEntries', genericIdOrJson);
    merged['incomeExpenseEntries'] =
        mergeByKeys('incomeExpenseEntries', genericIdOrJson);
    merged['ledgerCategoryItems'] =
        mergeByKeys('ledgerCategoryItems', idOrName);
    merged['bankAccounts'] = mergeByKeys('bankAccounts', idOrName);
    merged['firms'] = mergeByKeys('firms', idOrName);
    merged['auditLogs'] = mergeByKeys('auditLogs', genericIdOrJson);
    merged['users'] = mergeByKeys('users', (m) {
      final id = (m['id'] ?? '').toString().trim();
      if (id.isNotEmpty) return id;
      return (m['username'] ?? '').toString().trim().toLowerCase();
    });
    merged['customRoles'] = mergeByKeys('customRoles', idOrName);
    final remotePerms = remoteMap['rolePermissions'];
    final localPerms = localMap['rolePermissions'];
    if (remotePerms is Map || localPerms is Map) {
      merged['rolePermissions'] = <String, dynamic>{
        if (remotePerms is Map) ...Map<String, dynamic>.from(remotePerms),
        if (localPerms is Map) ...Map<String, dynamic>.from(localPerms),
      };
    }
    merged['deletedCashBookSections'] =
        mergeByKeys('deletedCashBookSections', (m) {
      return (m['sectionName'] ?? '').toString().trim().toLowerCase();
    });
    merged['cashBookSections'] = mergeStringLists('cashBookSections');
    merged['challanDescriptions'] = mergeStringLists('challanDescriptions');
    merged['challanSizes'] = mergeStringLists('challanSizes');
    return jsonEncode(merged);
  }

  static int _extractTimestamp(Map<String, dynamic> m) {
    for (final field in [
      'updatedAt',
      'lastModifiedAt',
      'deletedAt',
      'createdAt',
    ]) {
      final raw = m[field]?.toString();
      if (raw != null && raw.isNotEmpty) {
        final dt = DateTime.tryParse(raw);
        if (dt != null) return dt.millisecondsSinceEpoch;
      }
    }
    return 0;
  }
}

