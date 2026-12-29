import 'dart:async';

import 'package:kimi_client/features/sessions/sessions_feature.dart';
import 'package:kimi_protocol/kimi_protocol.dart';

class FakeSessionCommandPort implements SessionCommandPort {
  int createSessionCalls = 0;
  final List<String> createDraftUlids = <String>[];
  final List<String> renameCalls = <String>[];
  final List<String?> renameIdempotencyKeys = <String?>[];
  final List<({String sessionId, bool pinned})> setPinCalls =
      <({String sessionId, bool pinned})>[];
  final List<ForkInput> forkInputs = <ForkInput>[];
  final List<String> archiveCalls = <String>[];
  final List<String> restoreCalls = <String>[];
  final List<String> deleteCalls = <String>[];

  Object? renameError;
  Object? setPinError;
  Object? forkError;
  Object? archiveError;
  Object? restoreError;
  Object? deleteError;

  Completer<void>? renameGate;
  Completer<void>? deleteGate;
  Completer<void>? archiveGate;

  ForkResult? forkResult;

  @override
  Future<String> createSession({
    required String workspaceId,
    required String draftUlid,
    String? title,
    String? cwd,
    List<String>? additionalDirs,
    String? agentId,
    String? idempotencyKey,
  }) async {
    createSessionCalls++;
    createDraftUlids.add(draftUlid);
    return 'created-session';
  }

  @override
  Future<Map<String, dynamic>> renameSession({
    required String sessionId,
    required String title,
    String? idempotencyKey,
  }) async {
    renameCalls.add(title);
    renameIdempotencyKeys.add(idempotencyKey);
    if (renameGate != null) await renameGate!.future;
    if (renameError != null) throw renameError!;
    return <String, dynamic>{'id': sessionId, 'title': title};
  }

  @override
  Future<void> setPin({required String sessionId, required bool pinned}) async {
    setPinCalls.add((sessionId: sessionId, pinned: pinned));
    if (setPinError != null) throw setPinError!;
  }

  @override
  Future<ForkResult> forkSession(ForkInput input) async {
    forkInputs.add(input);
    if (forkError != null) throw forkError!;
    return forkResult ??
        ForkResult(
          sessionId: 'forked-session',
          parentSessionId: input.sessionId,
          jobId: null,
        );
  }

  @override
  Future<void> archiveSession(String sessionId) async {
    archiveCalls.add(sessionId);
    if (archiveGate != null) await archiveGate!.future;
    if (archiveError != null) throw archiveError!;
  }

  @override
  Future<void> restoreSession(String sessionId) async {
    restoreCalls.add(sessionId);
    if (restoreError != null) throw restoreError!;
  }

  @override
  Future<void> deleteSession(
    String sessionId, {
    bool removeWorktree = false,
  }) async {
    deleteCalls.add(sessionId);
    if (deleteGate != null) await deleteGate!.future;
    if (deleteError != null) throw deleteError!;
  }

  @override
  Future<SendPromptResult> sendPrompt(SendPromptInput input) {
    throw UnimplementedError();
  }

  @override
  Future<StopResult> stopSession(StopInput input) {
    throw UnimplementedError();
  }

  @override
  Future<List<String>> undo({
    required String sessionId,
    required String turnId,
    String agentId = 'main',
    String? idempotencyKey,
  }) {
    throw UnimplementedError();
  }

  @override
  Future<CompactAck> compact({
    required String sessionId,
    String? instruction,
    String? promptId,
    String? idempotencyKey,
  }) {
    throw UnimplementedError();
  }

  @override
  Future<QueueOrderResult> orderQueue(QueueOrderInput input) {
    throw UnimplementedError();
  }

  @override
  Future<bool> abortQueuedPrompt({
    required String sessionId,
    required String promptId,
    String agentId = 'main',
  }) {
    throw UnimplementedError();
  }

  @override
  Future<bool> steerQueuedPrompt({
    required String sessionId,
    required List<String> promptIds,
  }) {
    throw UnimplementedError();
  }

  @override
  Future<Map<String, dynamic>> setAgentConfig({
    required String sessionId,
    required AgentConfigPatch patch,
    String agentId = 'main',
  }) {
    throw UnimplementedError();
  }

  @override
  Future<Map<String, dynamic>?> reconcilePrompt({
    required String sessionId,
    required String promptId,
    String agentId = 'main',
  }) {
    throw UnimplementedError();
  }
}

typedef SessionsFetchArgs = ({
  String workspaceId,
  bool includeArchived,
  String? query,
  String? pageToken,
  int? pageSize,
});

class FakeSessionsListDataSource implements SessionsListDataSource {
  FakeSessionsListDataSource({
    List<SessionListItem>? items,
    this.hasMore = false,
    this.nextPageToken,
  }) : items = <SessionListItem>[...?items];

  List<SessionListItem> items;
  List<SessionListItem> pageTwoItems = <SessionListItem>[];
  bool hasMore;
  String? nextPageToken;
  bool pageTwoHasMore = false;
  String? pageTwoNextToken;

  int fetchCalls = 0;
  int markReadCalls = 0;
  final List<SessionsFetchArgs> fetchArgs = <SessionsFetchArgs>[];
  final List<String> markReadSessionIds = <String>[];

  int failFetchTimes = 0;
  Object fetchError = Exception('load failed');
  int failMarkReadTimes = 0;
  Object markReadError = Exception('mark read failed');

  Completer<void>? fetchGate;
  List<SessionsFetchResult>? scriptedResults;

  @override
  Future<SessionsFetchResult> fetchSessions({
    required String workspaceId,
    bool includeArchived = false,
    String? query,
    String? pageToken,
    int? pageSize,
  }) async {
    fetchCalls++;
    fetchArgs.add((
      workspaceId: workspaceId,
      includeArchived: includeArchived,
      query: query,
      pageToken: pageToken,
      pageSize: pageSize,
    ));
    if (fetchGate != null) await fetchGate!.future;
    if (failFetchTimes > 0) {
      failFetchTimes--;
      throw fetchError;
    }
    final scripted = scriptedResults;
    if (scripted != null && scripted.isNotEmpty) {
      return scripted.removeAt(0);
    }
    if (pageToken != null && pageToken == nextPageToken) {
      return SessionsFetchResult(
        items: pageTwoItems,
        hasMore: pageTwoHasMore,
        nextPageToken: pageTwoNextToken,
      );
    }
    return SessionsFetchResult(
      items: items,
      hasMore: hasMore,
      nextPageToken: nextPageToken,
    );
  }

  @override
  Future<void> markRead(String sessionId) async {
    markReadCalls++;
    markReadSessionIds.add(sessionId);
    if (failMarkReadTimes > 0) {
      failMarkReadTimes--;
      throw markReadError;
    }
  }
}

typedef RecordedTransportCall = ({
  String method,
  String path,
  Object? body,
  Map<String, String>? headers,
  Map<String, String>? queryParameters,
});

/// 记录请求并返回预置响应的 TransportSender 假实现。
class FakeTransport {
  FakeTransport({this.handler, List<TransportResponse>? responses})
    : _responses = <TransportResponse>[...?responses];

  TransportResponse Function(RecordedTransportCall call)? handler;
  final List<TransportResponse> _responses;
  Object? error;
  final List<RecordedTransportCall> calls = <RecordedTransportCall>[];

  Future<TransportResponse> send(
    String method,
    String path, {
    Object? body,
    Map<String, String>? headers,
    Map<String, String>? queryParameters,
    Duration? timeout,
  }) async {
    final call = (
      method: method,
      path: path,
      body: body,
      headers: headers,
      queryParameters: queryParameters,
    );
    calls.add(call);
    if (error != null) throw error!;
    if (handler != null) return handler!(call);
    if (_responses.isNotEmpty) return _responses.removeAt(0);
    return TransportResponse(
      statusCode: 200,
      body: <String, dynamic>{
        'code': 0,
        'msg': 'ok',
        'data': <String, dynamic>{},
      },
    );
  }
}

TransportResponse okEnvelope(Object? data) {
  return TransportResponse(
    statusCode: 200,
    body: <String, dynamic>{'code': 0, 'msg': 'ok', 'data': data},
  );
}

TransportResponse errorEnvelope({
  int code = 40001,
  String msg = 'failed',
  int statusCode = 400,
  Map<String, dynamic>? details,
}) {
  return TransportResponse(
    statusCode: statusCode,
    body: <String, dynamic>{'code': code, 'msg': msg, 'details': ?details},
  );
}
