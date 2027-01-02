import 'dart:convert';
import 'package:http/http.dart' as http;
import 'google_drive_auth_service.dart';
import 'google_drive_config.dart';

class DriveFileMetadata {
  final String id;
  final String name;
  final DateTime? modifiedTime;
  final int sizeBytes;

  const DriveFileMetadata({
    required this.id,
    required this.name,
    this.modifiedTime,
    this.sizeBytes = 0,
  });

  factory DriveFileMetadata.fromJson(Map<String, dynamic> json) {
    return DriveFileMetadata(
      id: (json['id'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      modifiedTime: json['modifiedTime'] != null
          ? DateTime.tryParse(json['modifiedTime'].toString())
          : null,
      sizeBytes: int.tryParse((json['size'] ?? '0').toString()) ?? 0,
    );
  }
}

class DriveFolderHierarchy {
  final String rootId;
  final String liveSyncId;
  final String activityLogsId;
  final String dailyRootId;
  final String weeklyId;
  final String monthlyId;
  final String yearlyId;

  const DriveFolderHierarchy({
    required this.rootId,
    required this.liveSyncId,
    required this.activityLogsId,
    required this.dailyRootId,
    required this.weeklyId,
    required this.monthlyId,
    required this.yearlyId,
  });
}

/// Non-destructive Google Drive REST API v3 client using `drive.file` scope.
class GoogleDriveService {
  final GoogleDriveAuthService _auth;
  final http.Client _http;
  DriveFolderHierarchy? _cachedHierarchy;

  GoogleDriveService(this._auth, {http.Client? httpClient})
      : _http = httpClient ?? http.Client();

  GoogleDriveAuthService get auth => _auth;

  void clearFolderCache() {
    _cachedHierarchy = null;
  }

  Future<Map<String, String>> _authHeaders() async {
    final token = await _auth.getValidAccessToken();
    if (token == null || token.isEmpty) {
      throw const DriveAuthException(
        'Not signed in to Google Drive. Please connect authorized Gmail.',
      );
    }
    return {'Authorization': 'Bearer $token'};
  }

  Future<DriveFolderHierarchy> ensureFolderHierarchy() async {
    if (_cachedHierarchy != null) return _cachedHierarchy!;
    final rootId = await ensureFolder(GoogleDriveConfig.rootFolderName);
    final liveSyncId = await ensureFolder(
      GoogleDriveConfig.liveSyncFolderName,
      parentId: rootId,
    );
    final activityLogsId = await ensureFolder(
      GoogleDriveConfig.activityLogsFolderName,
      parentId: rootId,
    );
    final dailyRootId = await ensureFolder(
      GoogleDriveConfig.dailyFolderName,
      parentId: rootId,
    );
    final weeklyId = await ensureFolder(
      GoogleDriveConfig.weeklyFolderName,
      parentId: rootId,
    );
    final monthlyId = await ensureFolder(
      GoogleDriveConfig.monthlyFolderName,
      parentId: rootId,
    );
    final yearlyId = await ensureFolder(
      GoogleDriveConfig.yearlyFolderName,
      parentId: rootId,
    );
    _cachedHierarchy = DriveFolderHierarchy(
      rootId: rootId,
      liveSyncId: liveSyncId,
      activityLogsId: activityLogsId,
      dailyRootId: dailyRootId,
      weeklyId: weeklyId,
      monthlyId: monthlyId,
      yearlyId: yearlyId,
    );
    return _cachedHierarchy!;
  }

  /// Ensures `Daily/<YYYY>/<MM>/` folder exists for date-partitioned snapshots.
  Future<String> ensureDailyDateFolder(DateTime date) async {
    final h = await ensureFolderHierarchy();
    final yearId = await ensureFolder(
      date.year.toString(),
      parentId: h.dailyRootId,
    );
    return ensureFolder(
      date.month.toString().padLeft(2, '0'),
      parentId: yearId,
    );
  }

  Future<String> ensureFolder(String name, {String? parentId}) async {
    final existing = await findItemInFolder(
      name: name,
      parentId: parentId,
      mimeType: 'application/vnd.google-apps.folder',
    );
    if (existing != null) return existing.id;

    final headers = await _authHeaders();
    headers['Content-Type'] = 'application/json; charset=UTF-8';
    final body = <String, dynamic>{
      'name': name,
      'mimeType': 'application/vnd.google-apps.folder',
      if (parentId != null) 'parents': [parentId],
    };

    final resp = await _http.post(
      Uri.https('www.googleapis.com', '/drive/v3/files', {'fields': 'id,name'}),
      headers: headers,
      body: jsonEncode(body),
    );
    if (resp.statusCode < 200 || resp.statusCode >= 300) {
      throw Exception(
        'Failed to create Drive folder "$name" (${resp.statusCode}): ${resp.body}',
      );
    }
    final json = Map<String, dynamic>.from(jsonDecode(resp.body) as Map);
    return json['id'].toString();
  }

  Future<DriveFileMetadata?> findItemInFolder({
    required String name,
    String? parentId,
    String? mimeType,
  }) async {
    final headers = await _authHeaders();
    final escapedName = name.replaceAll("'", "\\'");
    final clauses = <String>[
      "name = '$escapedName'",
      'trashed = false',
      if (parentId != null) "'$parentId' in parents",
      if (mimeType != null) "mimeType = '$mimeType'",
    ];

    final resp = await _http.get(
      Uri.https('www.googleapis.com', '/drive/v3/files', {
        'q': clauses.join(' and '),
        'fields': 'files(id,name,modifiedTime,size)',
        'pageSize': '5',
      }),
      headers: headers,
    );
    if (resp.statusCode < 200 || resp.statusCode >= 300) {
      throw Exception(
        'Drive query failed (${resp.statusCode}): ${resp.body}',
      );
    }
    final json = Map<String, dynamic>.from(jsonDecode(resp.body) as Map);
    final files = (json['files'] as List? ?? const [])
        .whereType<Map>()
        .map((m) => DriveFileMetadata.fromJson(Map<String, dynamic>.from(m)))
        .toList();
    return files.isEmpty ? null : files.first;
  }

  Future<List<DriveFileMetadata>> listFilesInFolder(
    String folderId, {
    int pageSize = 50,
  }) async {
    final headers = await _authHeaders();
    final resp = await _http.get(
      Uri.https('www.googleapis.com', '/drive/v3/files', {
        'q': "'$folderId' in parents and trashed = false and mimeType != 'application/vnd.google-apps.folder'",
        'orderBy': 'modifiedTime desc',
        'fields': 'files(id,name,modifiedTime,size)',
        'pageSize': '$pageSize',
      }),
      headers: headers,
    );
    if (resp.statusCode < 200 || resp.statusCode >= 300) {
      throw Exception(
        'Drive list failed (${resp.statusCode}): ${resp.body}',
      );
    }
    final json = Map<String, dynamic>.from(jsonDecode(resp.body) as Map);
    return (json['files'] as List? ?? const [])
        .whereType<Map>()
        .map((m) => DriveFileMetadata.fromJson(Map<String, dynamic>.from(m)))
        .toList();
  }

  /// Creates or updates a UTF-8 text/JSON/encrypted file inside [folderId].
  Future<DriveFileMetadata> uploadTextFile({
    required String folderId,
    required String fileName,
    required String content,
    String mimeType = 'application/json',
  }) async {
    final existing = await findItemInFolder(name: fileName, parentId: folderId);
    final headers = await _authHeaders();
    final boundary = 'om_drive_boundary_${DateTime.now().microsecondsSinceEpoch}';
    headers['Content-Type'] = 'multipart/related; boundary=$boundary';

    final metadataJson = jsonEncode({
      'name': fileName,
      'mimeType': mimeType,
      if (existing == null) 'parents': [folderId],
    });

    final bodyStr = '--$boundary\r\n'
        'Content-Type: application/json; charset=UTF-8\r\n\r\n'
        '$metadataJson\r\n'
        '--$boundary\r\n'
        'Content-Type: $mimeType; charset=UTF-8\r\n\r\n'
        '$content\r\n'
        '--$boundary--';

    final uri = existing == null
        ? Uri.https(
            'www.googleapis.com',
            '/upload/drive/v3/files',
            {'uploadType': 'multipart', 'fields': 'id,name,modifiedTime,size'},
          )
        : Uri.https(
            'www.googleapis.com',
            '/upload/drive/v3/files/${existing.id}',
            {'uploadType': 'multipart', 'fields': 'id,name,modifiedTime,size'},
          );

    final resp = existing == null
        ? await _http.post(uri, headers: headers, body: utf8.encode(bodyStr))
        : await _http.patch(uri, headers: headers, body: utf8.encode(bodyStr));

    if (resp.statusCode < 200 || resp.statusCode >= 300) {
      throw Exception(
        'Failed to upload "$fileName" (${resp.statusCode}): ${resp.body}',
      );
    }
    return DriveFileMetadata.fromJson(
      Map<String, dynamic>.from(jsonDecode(resp.body) as Map),
    );
  }

  Future<String> downloadTextFile(String fileId) async {
    final headers = await _authHeaders();
    final resp = await _http.get(
      Uri.https('www.googleapis.com', '/drive/v3/files/$fileId', {'alt': 'media'}),
      headers: headers,
    );
    if (resp.statusCode < 200 || resp.statusCode >= 300) {
      throw Exception(
        'Failed to download Drive file ($fileId): ${resp.statusCode}',
      );
    }
    return utf8.decode(resp.bodyBytes);
  }

  Future<Map<String, dynamic>?> fetchLiveMeta() async {
    final h = await ensureFolderHierarchy();
    final file = await findItemInFolder(
      name: GoogleDriveConfig.metaJsonFileName,
      parentId: h.liveSyncId,
    );
    if (file == null) return null;
    final raw = await downloadTextFile(file.id);
    final decoded = jsonDecode(raw);
    if (decoded is Map) return Map<String, dynamic>.from(decoded);
    return null;
  }
}

