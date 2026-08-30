import 'dart:convert';

import 'package:extension_google_sign_in_as_googleapis_auth/extension_google_sign_in_as_googleapis_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:googleapis/drive/v3.dart' as drive;

import '../models/book_record.dart';
import 'export_service.dart';

class GoogleDriveExportService {
  GoogleDriveExportService({
    ExportService exportService = const ExportService(),
  }) : _exportService = exportService;

  static const _scopes = <String>[drive.DriveApi.driveFileScope];
  static const _folderName = '本ごよみ';

  final ExportService _exportService;
  final GoogleSignIn _signIn = GoogleSignIn.instance;
  Future<void>? _initializing;
  GoogleSignInAccount? _account;

  String? get accountEmail => _account?.email;

  Future<void> initialize() {
    return _initializing ??= _initializeOnce();
  }

  Future<void> _initializeOnce() async {
    await _signIn.initialize();
    _signIn.authenticationEvents.listen((event) {
      switch (event) {
        case GoogleSignInAuthenticationEventSignIn():
          _account = event.user;
        case GoogleSignInAuthenticationEventSignOut():
          _account = null;
      }
    });
    final attempt = _signIn.attemptLightweightAuthentication();
    if (attempt != null) _account = await attempt;
  }

  Future<String?> restoreConnection() async {
    await initialize();
    return _account?.email;
  }

  Future<String> connect() async {
    await initialize();
    _account ??= await _signIn.authenticate(scopeHint: _scopes);
    await _account!.authorizationClient.authorizeScopes(_scopes);
    return _account!.email;
  }

  Future<void> disconnect() async {
    await initialize();
    await _signIn.signOut();
    _account = null;
  }

  Future<String> upload(
    List<BookRecord> books, {
    bool interactive = false,
  }) async {
    await initialize();
    if (_account == null && interactive) await connect();
    final account = _account;
    if (account == null) throw const GoogleDriveNotConnectedException();

    final authorization =
        await account.authorizationClient.authorizationForScopes(_scopes) ??
        (interactive
            ? await account.authorizationClient.authorizeScopes(_scopes)
            : null);
    if (authorization == null) throw const GoogleDriveNotConnectedException();

    final client = authorization.authClient(scopes: _scopes);
    try {
      final api = drive.DriveApi(client);
      final folderId = await _findOrCreateFolder(api);
      final bundle = _exportService.buildBundle(books);
      await _upsert(
        api,
        folderId,
        'hongoyomi-books.csv',
        bundle.booksCsv,
        'text/csv',
      );
      await _upsert(
        api,
        folderId,
        'hongoyomi-reading-sessions.csv',
        bundle.sessionsCsv,
        'text/csv',
      );
      await _upsert(
        api,
        folderId,
        'hongoyomi-backup.json',
        bundle.backupJson,
        'application/json',
      );
      return account.email;
    } finally {
      client.close();
    }
  }

  Future<String> _findOrCreateFolder(drive.DriveApi api) async {
    final found = await api.files.list(
      q: "name = '$_folderName' and mimeType = 'application/vnd.google-apps.folder' and trashed = false",
      spaces: 'drive',
      $fields: 'files(id,name)',
    );
    final existing = found.files?.firstOrNull?.id;
    if (existing != null) return existing;
    final folder = await api.files.create(
      drive.File()
        ..name = _folderName
        ..mimeType = 'application/vnd.google-apps.folder',
      $fields: 'id',
    );
    final id = folder.id;
    if (id == null) throw StateError('Google Drive folder was not created.');
    return id;
  }

  Future<void> _upsert(
    drive.DriveApi api,
    String folderId,
    String name,
    String content,
    String mimeType,
  ) async {
    final escaped = name.replaceAll("'", "\\'");
    final found = await api.files.list(
      q: "name = '$escaped' and '$folderId' in parents and trashed = false",
      spaces: 'drive',
      $fields: 'files(id,name)',
    );
    final bytes = utf8.encode('\ufeff$content');
    final media = drive.Media(Stream.value(bytes), bytes.length);
    final existing = found.files?.firstOrNull?.id;
    if (existing == null) {
      await api.files.create(
        drive.File()
          ..name = name
          ..mimeType = mimeType
          ..parents = [folderId],
        uploadMedia: media,
        $fields: 'id',
      );
    } else {
      await api.files.update(
        drive.File()..mimeType = mimeType,
        existing,
        uploadMedia: media,
        $fields: 'id',
      );
    }
  }
}

class GoogleDriveNotConnectedException implements Exception {
  const GoogleDriveNotConnectedException();
}
