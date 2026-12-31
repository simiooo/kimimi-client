import 'dart:async';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:kimi_client/app/services/app_services.dart';
import 'package:kimi_client/core/api/host_api_client.dart';
import 'package:kimi_client/core/db/database.dart';
import 'package:kimi_client/features/auth/auth_feature.dart';
import 'package:kimi_client/features/hosts/hosts_feature.dart';
import 'package:kimi_client/features/onboarding/onboarding_feature.dart';
import 'package:kimi_client/features/projects/projects_feature.dart';
import 'package:kimi_client/features/sessions/sessions_feature.dart';
import 'package:kimi_protocol/kimi_protocol.dart';

class FakeHostProbeClient implements HostProbeClient {
  final List<String> probedUrls = <String>[];

  @override
  Future<HostProbeResult> probe(
    String baseUrl, {
    String? bearerToken,
    Duration timeout = const Duration(seconds: 4),
  }) async {
    probedUrls.add(baseUrl);
    return const HostProbeResult(
      reachable: true,
      isGateway: true,
      gatewayInstanceId: 'gw-test',
      latencyMs: 5,
    );
  }
}

class FakeCommandPort implements SessionCommandPort {
  int createSessionCalls = 0;
  final List<Map<String, dynamic>> createSessionArgs = <Map<String, dynamic>>[];
  final List<SendPromptInput> sentPrompts = <SendPromptInput>[];
  final List<StopInput> stopInputs = <StopInput>[];
  final List<Map<String, dynamic>> compactCalls = <Map<String, dynamic>>[];
  final List<AgentConfigPatch> agentConfigPatches = <AgentConfigPatch>[];
  final List<({String sessionId, String turnId, String? idempotencyKey})>
  undoCalls = [];
  final List<ForkInput> forkInputs = <ForkInput>[];
  final List<({String sessionId, bool pinned})> pinCalls = [];
  final List<({String sessionId, String title, String? idempotencyKey})>
  renameCalls = [];
  final List<String> archiveCalls = <String>[];
  final List<String> restoreCalls = <String>[];
  final List<String> deleteCalls = <String>[];

  String createSessionResult = 'session_created_1';
  Object? createSessionError;
  Object? sendPromptError;
  bool sendPromptSubmitted = true;
  Object? compactError;
  Object? setAgentConfigError;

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
    createSessionArgs.add(<String, dynamic>{
      'workspaceId': workspaceId,
      'draftUlid': draftUlid,
      'title': title,
      'idempotencyKey': idempotencyKey,
    });
    if (createSessionError != null) throw createSessionError!;
    return createSessionResult;
  }

  @override
  Future<SendPromptResult> sendPrompt(SendPromptInput input) async {
    sentPrompts.add(input);
    if (sendPromptError != null) throw sendPromptError!;
    return SendPromptResult(
      promptId: input.promptId,
      state: sendPromptSubmitted
          ? PromptDeliveryState.submitted
          : PromptDeliveryState.failed,
      submitted: sendPromptSubmitted,
      acceptedAs: 'turn',
      jobId: 'job_1',
    );
  }

  @override
  Future<StopResult> stopSession(StopInput input) async {
    stopInputs.add(input);
    return const StopResult(
      cancelled: true,
      withdrawnCount: 0,
      gatewayOutboxPendingCount: 0,
    );
  }

  @override
  Future<List<String>> undo({
    required String sessionId,
    required String turnId,
    String agentId = 'main',
    String? idempotencyKey,
  }) async {
    undoCalls.add((
      sessionId: sessionId,
      turnId: turnId,
      idempotencyKey: idempotencyKey,
    ));
    return <String>[turnId];
  }

  @override
  Future<CompactAck> compact({
    required String sessionId,
    String? instruction,
    String? promptId,
    String? idempotencyKey,
  }) async {
    compactCalls.add(<String, dynamic>{
      'sessionId': sessionId,
      'instruction': instruction,
      'promptId': promptId,
      'idempotencyKey': idempotencyKey,
    });
    if (compactError != null) throw compactError!;
    return CompactAck(acceptedAs: 'compact', promptId: promptId ?? '');
  }

  @override
  Future<QueueOrderResult> orderQueue(QueueOrderInput input) async {
    return const QueueOrderResult(applied: true);
  }

  @override
  Future<bool> abortQueuedPrompt({
    required String sessionId,
    required String promptId,
    String agentId = 'main',
  }) async {
    return true;
  }

  @override
  Future<bool> steerQueuedPrompt({
    required String sessionId,
    required List<String> promptIds,
  }) async {
    return true;
  }

  @override
  Future<Map<String, dynamic>> renameSession({
    required String sessionId,
    required String title,
    String? idempotencyKey,
  }) async {
    renameCalls.add((
      sessionId: sessionId,
      title: title,
      idempotencyKey: idempotencyKey,
    ));
    return <String, dynamic>{'id': sessionId, 'title': title};
  }

  @override
  Future<void> archiveSession(String sessionId) async {
    archiveCalls.add(sessionId);
  }

  @override
  Future<void> restoreSession(String sessionId) async {
    restoreCalls.add(sessionId);
  }

  @override
  Future<void> deleteSession(
    String sessionId, {
    bool removeWorktree = false,
  }) async {
    deleteCalls.add(sessionId);
  }

  @override
  Future<void> setPin({required String sessionId, required bool pinned}) async {
    pinCalls.add((sessionId: sessionId, pinned: pinned));
  }

  @override
  Future<Map<String, dynamic>> setAgentConfig({
    required String sessionId,
    required AgentConfigPatch patch,
    String agentId = 'main',
  }) async {
    agentConfigPatches.add(patch);
    if (setAgentConfigError != null) throw setAgentConfigError!;
    return <String, dynamic>{'ok': true};
  }

  @override
  Future<Map<String, dynamic>?> reconcilePrompt({
    required String sessionId,
    required String promptId,
    String agentId = 'main',
  }) async {
    return null;
  }

  @override
  Future<ForkResult> forkSession(ForkInput input) async {
    forkInputs.add(input);
    return ForkResult(
      sessionId: 'forked_session_1',
      parentSessionId: input.sessionId,
    );
  }
}

class FakeProjectsDataSource implements ProjectsDataSource {
  List<ProjectItem> projects = <ProjectItem>[];
  int listCalls = 0;

  @override
  Future<List<ProjectItem>> listProjects({
    bool includeArchived = false,
    String? query,
  }) async {
    listCalls++;
    return projects
        .where((project) => includeArchived || !project.archived)
        .toList(growable: false);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError(
    'FakeProjectsDataSource.${invocation.memberName}',
  );
}

class FakeSessionsListDataSource implements SessionsListDataSource {
  List<SessionListItem> items = <SessionListItem>[];
  int fetchCalls = 0;
  int markReadCalls = 0;

  @override
  Future<SessionsFetchResult> fetchSessions({
    required String workspaceId,
    bool includeArchived = false,
    String? query,
    String? pageToken,
    int? pageSize,
  }) async {
    fetchCalls++;
    return SessionsFetchResult(items: items);
  }

  @override
  Future<void> markRead(String sessionId) async {
    markReadCalls++;
  }
}

class TestHarness {
  TestHarness({
    required this.db,
    required this.services,
    required this.secureStore,
    required this.authStore,
    required this.probe,
  });

  final AppDatabase db;
  final AppServices services;
  final InMemorySecureCredentialStore secureStore;
  final InMemoryAuthCredentialStore authStore;

  final FakeHostProbeClient probe;

  Future<void> addHost({
    required String hostId,
    String name = '家中电脑',
    String baseUrl = 'http://127.0.0.1:18800',
    HostMode mode = HostMode.gateway,
  }) async {
    await HostProfileRepository(db).upsertHost(
      hostId: hostId,
      name: name,
      mode: mode.wireValue,
      nowMs: DateTime.now().millisecondsSinceEpoch,
      lanBaseUrl: baseUrl,
      activeBaseUrl: baseUrl,
    );
  }

  Future<void> dispose() async {
    await services.dispose();
    await db.close();
  }
}

Future<TestHarness> createTestHarness({
  bool onboardingCompleted = false,
  List<({String hostId, String name, String baseUrl, HostMode mode})>? hosts,
  String localeMode = 'zh',
  AuthApi Function(String normalizedBaseUrl)? authApiBuilder,
}) async {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  final db = AppDatabase(NativeDatabase.memory());
  final secureStore = InMemorySecureCredentialStore();
  final authStore = InMemoryAuthCredentialStore();
  final probe = FakeHostProbeClient();
  final services = AppServices.create(
    db: db,
    secureCredentialStore: secureStore,
    authCredentialStore: authStore,
    onboardingPrefs: SettingsOnboardingPrefsStore(SettingsRepository(db)),
    hostProbeClient: probe,
    enableNetworkIO: false,
    authApiBuilder: authApiBuilder,
  );
  if (onboardingCompleted) {
    await SettingsOnboardingPrefsStore(SettingsRepository(db)).setCompleted();
  }
  await SettingsRepository(db).upsertSetting(
    key: 'app_locale_mode',
    ownerUserKey: 'device',
    hostId: 'global',
    value: localeMode,
    nowMs: DateTime.now().millisecondsSinceEpoch,
  );
  final harness = TestHarness(
    db: db,
    services: services,
    secureStore: secureStore,
    authStore: authStore,
    probe: probe,
  );
  final hostList =
      hosts ??
      <({String hostId, String name, String baseUrl, HostMode mode})>[
        (
          hostId: 'h1',
          name: '家中电脑',
          baseUrl: 'http://127.0.0.1:18800',
          mode: HostMode.gateway,
        ),
      ];
  for (final host in hostList) {
    await harness.addHost(
      hostId: host.hostId,
      name: host.name,
      baseUrl: host.baseUrl,
      mode: host.mode,
    );
  }
  return harness;
}

HostApiClient makeFakeApiClient(dynamic adapter) {
  return HostApiClient(
    baseUrl: 'http://127.0.0.1:18800',
    httpClientAdapter: adapter,
  );
}

Future<void> pumpUntil(
  dynamic tester,
  bool Function() condition, {
  int maxSteps = 80,
  Duration step = const Duration(milliseconds: 20),
  String reason = 'condition',
}) async {
  for (var i = 0; i < maxSteps; i++) {
    await tester.pump(step);
    if (condition()) return;
  }
  throw StateError('Timed out waiting for: $reason');
}
