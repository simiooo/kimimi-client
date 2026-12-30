import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/app/services/session_workspace_service.dart';
import 'package:kimi_client/core/api/host_api_client.dart';
import 'package:kimi_client/features/attachments/attachments_feature.dart';
import 'package:kimi_client/features/composer/composer_feature.dart';

import '../../core/api/fake_http_client_adapter.dart';
import '../assembly/support/assembly_support.dart';

class _FakeUploadCoordinator extends AttachmentUploadCoordinator {
  _FakeUploadCoordinator({this.failFirstAttempt = false})
    : super(
        api: GatewayAttachmentApi(
          baseUrl: 'http://127.0.0.1:18800',
          tokenProvider: () => 'test-token',
        ),
      );

  final bool failFirstAttempt;
  final List<String> startedIds = <String>[];
  final Map<String, int> attemptsByAtt = <String, int>{};
  final Set<String> _activeAtts = <String>{};

  @override
  bool isUploading(String attId, {String? hostId}) {
    return _activeAtts.contains(attId);
  }

  @override
  bool cancel(String attId, {String? hostId}) {
    return _activeAtts.remove(attId);
  }

  @override
  Future<AttachmentUploadResult> startUploadForComposerAttachment({
    required ComposerDraftController controller,
    required ComposerAttachment attachment,
    AttachmentUploadMode mode = AttachmentUploadMode.gateway,
    String? filePathOverride,
    int? expiresInSec,
  }) async {
    final attId = attachment.attId;
    startedIds.add(attId);
    final attempt = (attemptsByAtt[attId] ?? 0) + 1;
    attemptsByAtt[attId] = attempt;
    _activeAtts.add(attId);
    await controller.updateAttachmentUploadState(
      attId: attId,
      state: AttachmentUploadStates.uploading,
      progress: 0.2,
    );
    final shouldFail = failFirstAttempt && attempt == 1;
    if (shouldFail) {
      await controller.updateAttachmentUploadState(
        attId: attId,
        state: AttachmentUploadStates.failed,
        errorMessage: 'network down',
      );
      _activeAtts.remove(attId);
      return AttachmentUploadResult.failure(
        attId: attId,
        clientFileId: attachment.clientFileId,
        errorMessage: 'network down',
      );
    }
    final fileId = 'up_$attId';
    await controller.updateAttachmentUploadState(
      attId: attId,
      state: 'ready',
      upstreamFileId: fileId,
    );
    _activeAtts.remove(attId);
    return AttachmentUploadResult.success(
      attId: attId,
      clientFileId: attachment.clientFileId,
      upstreamFileId: fileId,
    );
  }
}

HostApiClient _apiClient() {
  final adapter = FakeHttpClientAdapter();
  adapter.fallback = (request) {
    return FakeHttpClientAdapter.responseJson(<String, dynamic>{
      'code': 0,
      'msg': 'ok',
      'data': request.uri.path.endsWith('prompts:commit')
          ? <String, dynamic>{'state': 'accepted', 'accepted_as': 'turn'}
          : <String, dynamic>{},
    });
  };
  return HostApiClient(
    baseUrl: 'http://127.0.0.1:18800',
    httpClientAdapter: adapter,
  );
}

Future<void> _waitUntil(bool Function() condition) async {
  final deadline = DateTime.now().add(const Duration(seconds: 3));
  while (!condition()) {
    if (DateTime.now().isAfter(deadline)) {
      throw StateError('waitUntil timed out');
    }
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('残留 uploading 附件在服务初始化后自动重传并结束在 ready', () async {
    final harness = await createTestHarness(onboardingCompleted: true);
    addTearDown(harness.dispose);
    final tempDir = await Directory.systemTemp.createTemp('ws_att_recover_');
    addTearDown(() async {
      if (await tempDir.exists()) await tempDir.delete(recursive: true);
    });
    final fileStore = DraftFileStore(
      rootDirectoryProvider: () async => tempDir,
    );
    final seedScope = DraftScope.session(
      hostId: 'h1',
      ownerUserKey: 'device',
      sessionId: 's1',
      agentId: 'main',
      workspaceId: 'ws1',
    );
    final seeder = ComposerDraftController(
      scope: seedScope,
      database: harness.db,
      fileStore: fileStore,
    );
    await seeder.load();
    final source = File('${tempDir.path}/photo.png')
      ..writeAsBytesSync(<int>[137, 80, 78, 71]);
    final seeded = await seeder.addAttachmentFromPath(source.path);
    await seeder.updateAttachmentUploadState(
      attId: seeded!.attId,
      state: AttachmentUploadStates.uploading,
      progress: 0.4,
    );
    seeder.dispose();
    await seeder.awaitPersistence();

    final coordinator = _FakeUploadCoordinator();
    final controller = SessionWorkspaceController(
      deps: SessionWorkspaceDeps(
        db: harness.db,
        hostId: 'h1',
        baseUrl: 'http://127.0.0.1:18800',
        mode: 'gateway',
        ownerUserKey: 'device',
        workspaceId: 'ws1',
        commandPort: FakeCommandPort(),
        apiClient: _apiClient(),
        sessionId: 's1',
        loadTurns: (_, _) async => const <Map<String, dynamic>>[],
        createAttachmentCoordinator: () => coordinator,
        createDraftController: (scope) => ComposerDraftController(
          scope: scope,
          database: harness.db,
          fileStore: fileStore,
        ),
        enableRealtime: false,
        enableAttachments: true,
      ),
    );
    await controller.initialize();
    addTearDown(() async {
      if (!controller.isDisposed) controller.dispose();
      await Future<void>.delayed(const Duration(milliseconds: 20));
    });

    await _waitUntil(
      () =>
          controller.draftController != null &&
          controller.draftController!.attachments.isNotEmpty &&
          controller.draftController!.attachments.first.isReadyForSend,
    );
    expect(coordinator.startedIds, contains(seeded.attId));
    expect(
      controller.draftController!.attachments.single.uploadState,
      AttachmentUploadStates.readyUpstream,
    );
    expect(controller.draftController!.attachments.single.isUploading, isFalse);
  });

  test('失败附件 retryUpload 重新走完整上传并在成功后清除失败态', () async {
    final harness = await createTestHarness(onboardingCompleted: true);
    addTearDown(harness.dispose);
    final tempDir = await Directory.systemTemp.createTemp('ws_att_retry_');
    addTearDown(() async {
      if (await tempDir.exists()) await tempDir.delete(recursive: true);
    });
    final fileStore = DraftFileStore(
      rootDirectoryProvider: () async => tempDir,
    );
    final coordinator = _FakeUploadCoordinator(failFirstAttempt: true);
    final controller = SessionWorkspaceController(
      deps: SessionWorkspaceDeps(
        db: harness.db,
        hostId: 'h1',
        baseUrl: 'http://127.0.0.1:18800',
        mode: 'gateway',
        ownerUserKey: 'device',
        workspaceId: 'ws1',
        commandPort: FakeCommandPort(),
        apiClient: _apiClient(),
        sessionId: 's1',
        loadTurns: (_, _) async => const <Map<String, dynamic>>[],
        createAttachmentCoordinator: () => coordinator,
        createDraftController: (scope) => ComposerDraftController(
          scope: scope,
          database: harness.db,
          fileStore: fileStore,
        ),
        enableRealtime: false,
        enableAttachments: true,
      ),
    );
    await controller.initialize();
    addTearDown(() async {
      if (!controller.isDisposed) controller.dispose();
      await Future<void>.delayed(const Duration(milliseconds: 20));
    });

    final draft = controller.draftController!;
    final source = File('${tempDir.path}/note.txt')..writeAsStringSync('hi');
    final added = await draft.addAttachmentFromPath(source.path);
    final attId = added!.attId;

    await _waitUntil(() => draft.attachments.single.hasUploadError);
    expect(coordinator.attemptsByAtt[attId], 1);

    await controller.retryUpload(attId);
    await _waitUntil(() => draft.attachments.single.isReadyForSend);
    expect(coordinator.attemptsByAtt[attId], 2);
    expect(
      draft.attachments.single.uploadState,
      AttachmentUploadStates.readyUpstream,
    );
    expect(draft.attachments.single.hasUploadError, isFalse);
  });

  test('新建草稿选择的模型跨页面重建恢复，并在首发创建会话后下发到会话', () async {
    final harness = await createTestHarness(onboardingCompleted: true);
    addTearDown(harness.dispose);
    final tempDir = await Directory.systemTemp.createTemp('ws_model_draft_');
    addTearDown(() async {
      if (await tempDir.exists()) await tempDir.delete(recursive: true);
    });
    final fileStore = DraftFileStore(
      rootDirectoryProvider: () async => tempDir,
    );
    final port = FakeCommandPort();
    SessionWorkspaceDeps buildDeps() => SessionWorkspaceDeps(
      db: harness.db,
      hostId: 'h1',
      baseUrl: 'http://127.0.0.1:18800',
      mode: 'gateway',
      ownerUserKey: 'device',
      workspaceId: 'ws1',
      commandPort: port,
      apiClient: _apiClient(),
      sessionId: null,
      draftUlid: 'draft_model_ulid_1',
      loadTurns: (_, _) async => const <Map<String, dynamic>>[],
      createDraftController: (scope) => ComposerDraftController(
        scope: scope,
        database: harness.db,
        fileStore: fileStore,
      ),
      enableRealtime: false,
      enableAttachments: false,
    );

    final first = SessionWorkspaceController(deps: buildDeps());
    await first.initialize();
    await first.updateModelThinking(modelId: 'kimi/K4', thinking: 'low');
    expect(first.draftController!.selectedModel, 'kimi/K4');
    expect(port.agentConfigPatches, isEmpty);
    first.dispose();
    await Future<void>.delayed(const Duration(milliseconds: 30));

    final reopened = SessionWorkspaceController(deps: buildDeps());
    await reopened.initialize();
    addTearDown(() async {
      if (!reopened.isDisposed) reopened.dispose();
      await Future<void>.delayed(const Duration(milliseconds: 20));
    });
    final draft = reopened.draftController!;
    expect(draft.selectedModel, 'kimi/K4');
    expect(draft.selectedThinking, 'low');
    expect(reopened.state.model, 'kimi/K4');

    draft.applyDisplayEdit('用新模型回答', baseOffset: 7);
    await draft.flush();
    final snapshot = draft.snapshotForSend(promptId: 'p_model_1');
    final result = await reopened.submitPrompt(
      ComposerSubmitRequest(
        promptId: 'p_model_1',
        scope: draft.scope,
        wireText: snapshot.wireText,
        displayText: snapshot.displayText,
        content: snapshot.content,
        skills: snapshot.skillsJson.isEmpty ? null : snapshot.skillsJson,
        delivery: snapshot.delivery,
        clientYjsUpdate: snapshot.fullUpdateBase64,
        attachments: snapshot.attachments,
        commandState: snapshot.commandState,
      ),
    );
    expect(result.isSuccess, isTrue, reason: result.errorMessage);
    expect(port.createSessionCalls, 1);
    expect(port.agentConfigPatches, hasLength(1));
    expect(port.agentConfigPatches.single.model, 'kimi/K4');
    expect(port.agentConfigPatches.single.thinking, 'low');
  });
}
