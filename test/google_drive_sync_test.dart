import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:om_khatabook/services/google_drive/drive_crypto_service.dart';
import 'package:om_khatabook/services/google_drive/drive_sync_manager.dart';
import 'package:om_khatabook/services/google_drive/google_drive_config.dart';

void main() {
  group('Google Drive Cloud Sync, Encryption & Merge Tests', () {
    test('Email lock strictly allows only productionpulsee@gmail.com', () {
      expect(
        GoogleDriveConfig.isEmailAllowed('productionpulsee@gmail.com'),
        isTrue,
      );
      expect(
        GoogleDriveConfig.isEmailAllowed('  ProductionPulsee@Gmail.COM  '),
        isTrue,
      );
      expect(GoogleDriveConfig.isEmailAllowed('other@gmail.com'), isFalse);
      expect(GoogleDriveConfig.isEmailAllowed(''), isFalse);
      expect(GoogleDriveConfig.isEmailAllowed(null), isFalse);
      expect(
        GoogleDriveConfig.unauthorizedEmailError,
        'Only authorized backup Gmail (productionpulsee@gmail.com) is allowed.',
      );
      expect(
        GoogleDriveConfig.rootFolderName,
        'OM_Mavtar_KhataBook_Backups',
      );
      expect(GoogleDriveConfig.driveScope, 'https://www.googleapis.com/auth/drive.file');
    });

    test('AES-256-GCM encryption & decryption round-trip in Isolate.run', () async {
      final sampleBackup = jsonEncode({
        'app': 'OM_Mavtar_KhataBook',
        'parties': [
          {'id': 'p1', 'name': 'MANAV FAB'},
        ],
        'challans': [
          {'id': 'c1', 'challanNo': '101', 'finalAmount': 15000},
        ],
      });

      // 1. Default fallback passphrase
      final encDefault = await DriveCryptoService.encryptJson(
        plainJson: sampleBackup,
      );
      final decDefault = await DriveCryptoService.decryptJson(
        encryptedEnvelope: encDefault,
      );
      expect(jsonDecode(decDefault), jsonDecode(sampleBackup));

      // 2. Custom passphrase
      final encCustom = await DriveCryptoService.encryptJson(
        plainJson: sampleBackup,
        passphrase: 'my_secret_sync_key_2027',
      );
      final decCustom = await DriveCryptoService.decryptJson(
        encryptedEnvelope: encCustom,
        passphrase: 'my_secret_sync_key_2027',
      );
      expect(jsonDecode(decCustom), jsonDecode(sampleBackup));

      // 3. Wrong passphrase fails cleanly
      await expectLater(
        () => DriveCryptoService.decryptJson(
          encryptedEnvelope: encCustom,
          passphrase: 'wrong_key',
        ),
        throwsA(anything),
      );
    });

    test('Smart Merge deduplicates and keeps newer records across local & remote', () async {
      final localJson = jsonEncode({
        'parties': [
          {'id': 'p1', 'name': 'PARTY ONE', 'updatedAt': '2027-01-02T10:00:00Z'},
          {'id': 'p2', 'name': 'LOCAL ONLY'},
        ],
        'challans': [
          {'id': 'c1', 'challanNo': '101', 'partyName': 'PARTY ONE', 'finalAmount': 5000},
        ],
        'repeatedDesigns': [
          {'id': 'd1', 'partyName': 'PARTY ONE', 'designNo': 'D-1', 'size': '18', 'fixedRate': 200},
        ],
        'cashBookSections': ['MAIN CASH', 'OFFICE'],
      });

      final remoteJson = jsonEncode({
        'parties': [
          {'id': 'p1', 'name': 'PARTY ONE OLD', 'updatedAt': '2027-01-01T10:00:00Z'},
          {'id': 'p3', 'name': 'REMOTE ONLY'},
        ],
        'challans': [
          {'id': 'c1', 'challanNo': '101', 'partyName': 'PARTY ONE', 'finalAmount': 5000},
          {'id': 'c2', 'challanNo': '102', 'partyName': 'REMOTE ONLY', 'finalAmount': 8000},
        ],
        'repeatedDesigns': [
          {'id': 'd1', 'partyName': 'PARTY ONE', 'designNo': 'D-1', 'size': '18', 'fixedRate': 200},
          {'id': 'd2', 'partyName': 'REMOTE ONLY', 'designNo': 'D-2', 'size': '20', 'fixedRate': 350},
        ],
        'cashBookSections': ['MAIN CASH', 'FACTORY'],
      });

      final mergedStr = await DriveCryptoService.smartMergeBackups(
        localJson: localJson,
        remoteJson: remoteJson,
      );
      final merged = Map<String, dynamic>.from(jsonDecode(mergedStr) as Map);

      final parties = (merged['parties'] as List).cast<Map<String, dynamic>>();
      expect(parties.length, 3);
      expect(
        parties.firstWhere((p) => p['id'] == 'p1')['name'],
        'PARTY ONE',
      );

      final challans = (merged['challans'] as List).cast<Map<String, dynamic>>();
      expect(challans.length, 2);

      final designs =
          (merged['repeatedDesigns'] as List).cast<Map<String, dynamic>>();
      expect(designs.length, 2);

      final sections = (merged['cashBookSections'] as List).cast<String>();
      expect(sections.toSet(), {'MAIN CASH', 'OFFICE', 'FACTORY'});
    });

    test('Offline pending user backup queue & Clear-All auto-restore pause guard', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();

      final mgr = DriveSyncManager();
      await mgr.initialize(prefs: prefs);

      // 1. Queue user/profile backup while offline/disconnected
      await mgr.queueOrUploadUserBackup(
        jsonEncode({'users': [{'username': 'admin'}]}),
      );
      expect(mgr.hasPendingUserBackup, isTrue);
      expect(mgr.state, DriveSyncState.offlinePending);
      expect(mgr.statusMessage, 'Offline — Backup pending');

      // 2. Clear All Local Data guard pauses auto-restore
      await mgr.pauseAutoRestoreAfterClear();
      expect(mgr.autoRestorePausedAfterClear, isTrue);
      expect(prefs.getBool('om_drive_auto_restore_paused_v1'), isTrue);
    });
  });
}

