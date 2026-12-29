import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/app/theme/kimi_theme.dart';
import 'package:path/path.dart' as p;
import 'package:kimi_client/core/db/database.dart';
import 'package:kimi_client/features/composer/composer_feature.dart';
import 'package:material_ui/material_ui.dart';

void configureTestDrift() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
}

const String kHostId = 'host-1';
const String kOwner = 'u_alice';
const String kSessionId = 'sess-1';
const String kWorkspaceId = 'ws-1';
const String kDraftUlid = '01DRAFT0000000000000000000';

/// 1x1 透明 PNG，作为测试图片字节。
final List<int> kTinyPngBytes = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==',
);

DraftScope sessionScope({
  String hostId = kHostId,
  String owner = kOwner,
  String sessionId = kSessionId,
  String agentId = 'main',
  String workspaceId = kWorkspaceId,
}) {
  return DraftScope.session(
    hostId: hostId,
    ownerUserKey: owner,
    sessionId: sessionId,
    agentId: agentId,
    workspaceId: workspaceId,
  );
}

DraftScope newDraftScope({
  String hostId = kHostId,
  String owner = kOwner,
  String workspaceId = kWorkspaceId,
  String draftUlid = kDraftUlid,
}) {
  return DraftScope.newDraft(
    hostId: hostId,
    ownerUserKey: owner,
    workspaceId: workspaceId,
    draftUlid: draftUlid,
  );
}

Future<Directory> createTempDir([String prefix = 'composer_test_']) async {
  return Directory.systemTemp.createTempSync(prefix);
}

Future<File> writeTempFile(Directory dir, String name, List<int> bytes) async {
  final file = File('${dir.path}${Platform.pathSeparator}$name');
  file.parent.createSync(recursive: true);
  file.writeAsBytesSync(bytes, flush: true);
  return file;
}

void deleteTempDirSync(Directory dir) {
  if (dir.existsSync()) dir.deleteSync(recursive: true);
}

/// 测试用同步文件实现：在 FakeAsync 的 widget test 中避免真实 IO Future 挂起。
class SyncDraftFileStore extends DraftFileStore {
  SyncDraftFileStore({required Directory root})
    : _root = root,
      super(rootDirectoryProvider: () async => root);

  final Directory _root;

  @override
  Future<Directory> rootDirectory() async => _root;

  @override
  Future<File> resolveFile(String relativePath) async {
    return File(p.join(_root.path, relativePath));
  }

  @override
  Future<bool> exists(String relativePath) async {
    if (relativePath.isEmpty) return false;
    return File(p.join(_root.path, relativePath)).existsSync();
  }

  @override
  Future<String> importFile({
    required File source,
    required String hostId,
    required String ownerUserKey,
    required String scopeKey,
    required String attId,
    required String originalName,
    String? suffix,
  }) async {
    final hash = scopeHash(
      hostId: hostId,
      ownerUserKey: ownerUserKey,
      scopeKey: scopeKey,
    );
    final ext = p.extension(originalName).toLowerCase();
    final safeExt = (ext.isEmpty || ext == '.') ? '.bin' : ext;
    final tail = suffix == null || suffix.isEmpty ? '' : '_$suffix';
    final relPath = p.join('draft_attachments', hash, '$attId$tail$safeExt');
    final dest = File(p.join(_root.path, relPath));
    dest.parent.createSync(recursive: true);
    source.copySync(dest.path);
    return relPath;
  }

  @override
  Future<String> saveEditedBytes({
    required Uint8List bytes,
    required String hostId,
    required String ownerUserKey,
    required String scopeKey,
    required String attId,
    required String editId,
  }) async {
    final hash = scopeHash(
      hostId: hostId,
      ownerUserKey: ownerUserKey,
      scopeKey: scopeKey,
    );
    final relPath = p.join(
      'draft_attachments',
      hash,
      '${attId}_edited_$editId.png',
    );
    final dest = File(p.join(_root.path, relPath));
    dest.parent.createSync(recursive: true);
    dest.writeAsBytesSync(bytes, flush: true);
    return relPath;
  }

  @override
  Future<String> importEditedFile({
    required File source,
    required String hostId,
    required String ownerUserKey,
    required String scopeKey,
    required String attId,
    required String editId,
  }) async {
    final hash = scopeHash(
      hostId: hostId,
      ownerUserKey: ownerUserKey,
      scopeKey: scopeKey,
    );
    final ext = p.extension(source.path).toLowerCase();
    final safeExt = (ext.isEmpty || ext == '.') ? '.bin' : ext;
    final relPath = p.join(
      'draft_attachments',
      hash,
      '${attId}_edited_$editId$safeExt',
    );
    final dest = File(p.join(_root.path, relPath));
    dest.parent.createSync(recursive: true);
    source.copySync(dest.path);
    return relPath;
  }

  @override
  Future<void> deleteRelative(String relativePath) async {
    if (relativePath.isEmpty) return;
    final file = File(p.join(_root.path, relativePath));
    if (file.existsSync()) file.deleteSync();
  }
}

DraftFileStore tempFileStore(Directory root) {
  return SyncDraftFileStore(root: root);
}

AppDatabase createMemoryDbSync() => AppDatabase(NativeDatabase.memory());

Future<AppDatabase> openMemoryDb() async {
  final db = AppDatabase(NativeDatabase.memory());
  await db.customSelect('SELECT 1').get();
  return db;
}

Future<AppDatabase> openFileDb(File file) async {
  final db = AppDatabase(NativeDatabase(file));
  await db.customSelect('SELECT 1').get();
  return db;
}

/// 固定步长有界 pump（避免无限动画导致 pumpAndSettle 超时）。
Future<void> pumpFrames(
  WidgetTester tester, {
  int frames = 12,
  Duration step = const Duration(milliseconds: 40),
}) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump(step);
  }
}

Widget wrapComposer(ComposerBar bar) {
  return MaterialApp(
    theme: KimiTheme.light(),
    home: Scaffold(
      body: Align(alignment: Alignment.bottomCenter, child: bar),
    ),
  );
}

class FakeImageSourcePicker implements ImageSourcePicker {
  List<PickedAttachment> images = <PickedAttachment>[];
  int calls = 0;
  bool? lastFromCamera;

  @override
  Future<List<PickedAttachment>> pickImages({bool fromCamera = false}) async {
    calls++;
    lastFromCamera = fromCamera;
    return images;
  }
}

class FakeFilePickerAdapter implements FilePickerAdapter {
  List<PickedAttachment> files = <PickedAttachment>[];
  int calls = 0;

  @override
  Future<List<PickedAttachment>> pickFiles() async {
    calls++;
    return files;
  }
}

class FakeMentionDataSource extends MentionDataSource {
  FakeMentionDataSource({Map<String, List<MentionCandidate>>? candidates})
    : candidates =
          candidates ??
          <String, List<MentionCandidate>>{
            'file': const <MentionCandidate>[
              MentionCandidate(
                kind: 'file',
                name: 'login.ts',
                path: 'src/auth/login.ts',
              ),
              MentionCandidate(
                kind: 'file',
                name: 'main.dart',
                path: 'lib/main.dart',
              ),
            ],
            'folder': const <MentionCandidate>[
              MentionCandidate(kind: 'folder', name: 'auth', path: 'src/auth/'),
              MentionCandidate(kind: 'folder', name: 'lib', path: 'lib/'),
            ],
            'skill': const <MentionCandidate>[
              MentionCandidate(
                kind: 'skill',
                name: 'review',
                path: 'skills/review',
                description: '代码审查',
              ),
            ],
            'session': const <MentionCandidate>[
              MentionCandidate(kind: 'session', name: '登录重构', path: 'sess-99'),
            ],
          };

  final Map<String, List<MentionCandidate>> candidates;
  final List<({String kind, String query})> queries =
      <({String kind, String query})>[];

  @override
  Future<List<MentionCandidate>> searchFiles(
    String query, {
    bool foldersOnly = false,
  }) async {
    final kind = foldersOnly ? 'folder' : 'file';
    queries.add((kind: kind, query: query));
    return _filter(kind, query);
  }

  @override
  Future<List<MentionCandidate>> searchSkills(String query) async {
    queries.add((kind: 'skill', query: query));
    return _filter('skill', query);
  }

  @override
  Future<List<MentionCandidate>> searchSessions(String query) async {
    queries.add((kind: 'session', query: query));
    return _filter('session', query);
  }

  List<MentionCandidate> _filter(String kind, String query) {
    final list = candidates[kind] ?? const <MentionCandidate>[];
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return list;
    return list
        .where(
          (candidate) =>
              candidate.name.toLowerCase().contains(q) ||
              candidate.path.toLowerCase().contains(q),
        )
        .toList(growable: false);
  }
}

class FakeSubmitHandler {
  final List<ComposerSubmitRequest> requests = <ComposerSubmitRequest>[];
  Completer<ComposerSubmitResult>? gate;
  Object? error;
  ComposerSubmitResult result = ComposerSubmitResult.success();
  final List<ComposerSubmitResult Function()> results =
      <ComposerSubmitResult Function()>[];

  Future<ComposerSubmitResult> call(ComposerSubmitRequest request) async {
    requests.add(request);
    final index = requests.length - 1;
    if (index < results.length) {
      return results[index]();
    }
    if (gate != null) {
      return gate!.future;
    }
    if (error != null) throw error!;
    return result;
  }
}
