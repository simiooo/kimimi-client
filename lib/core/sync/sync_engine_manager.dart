import 'dart:async';
// ignore_for_file: prefer_initializing_formals

import 'package:kimi_client/core/api/host_api_client.dart';
import 'package:kimi_client/core/connection/sync_transport.dart';
import 'package:kimi_client/core/db/database.dart';
import 'package:kimi_client/core/sync/local_outbox_replayer.dart';
import 'package:kimi_client/core/sync/sync_engine.dart';
import 'package:kimi_client/core/sync/sync_events.dart';

/// 按 `hostId` 管理多 Host 的 SyncEngine（数据库列强制带 `host_id`，
/// 游标/列表水位按 `(hostId, ownerUserKey)` 隔离，互不串数据）。
class HostSyncRegistry {
  HostSyncRegistry({required AppDatabase db}) : _db = db;

  final AppDatabase _db;
  final Map<String, SyncEngine> _engines = <String, SyncEngine>{};
  final Map<String, LocalOutboxReplayer> _replayers =
      <String, LocalOutboxReplayer>{};
  bool _disposed = false;

  bool get isDisposed => _disposed;

  int get hostCount => _engines.length;

  List<String> get hostIds => _engines.keys.toList(growable: false);

  SyncEngine engineFor(
    String hostId, {
    required String ownerUserKey,
    SyncTransport? transport,
    HostApiClient? apiClient,
    SyncListFetcher? listFetcher,
    Duration unsubscribeGrace = const Duration(seconds: 2),
    int Function()? nowMs,
  }) {
    if (_disposed) throw StateError('HostSyncRegistry is disposed');
    final existing = _engines[hostId];
    if (existing != null) {
      if (existing.ownerUserKey != ownerUserKey) {
        throw StateError(
          'HostSyncRegistry: host $hostId already bound to another owner',
        );
      }
      return existing;
    }
    final engine = SyncEngine(
      hostId: hostId,
      ownerUserKey: ownerUserKey,
      db: _db,
      transport: transport,
      apiClient: apiClient,
      listFetcher: listFetcher,
      unsubscribeGrace: unsubscribeGrace,
      nowMs: nowMs,
    );
    _engines[hostId] = engine;
    return engine;
  }

  SyncEngine? engineById(String hostId) => _engines[hostId];

  /// 为该 host 复用或创建 Outbox 重投器。
  LocalOutboxReplayer replayerFor(
    String hostId, {
    HostApiClient? apiClient,
    DirectPromptSender? directSender,
    Duration retryBase = const Duration(milliseconds: 500),
    Duration retryCap = const Duration(seconds: 30),
    int maxRetryAttempts = 5,
    int? randomSeed,
  }) {
    if (_disposed) throw StateError('HostSyncRegistry is disposed');
    final existing = _replayers[hostId];
    if (existing != null) return existing;
    final replayer = LocalOutboxReplayer(
      hostId: hostId,
      outboxRepository: LocalOutboxRepository(_db),
      apiClient: apiClient,
      directSender: directSender,
      retryBase: retryBase,
      retryCap: retryCap,
      maxRetryAttempts: maxRetryAttempts,
      randomSeed: randomSeed,
    );
    _replayers[hostId] = replayer;
    return replayer;
  }

  /// 将 WS `prompt_delivery` 事件喂给对应 host 的 Outbox 状态机。
  Future<void> applyPromptDelivery(
    String hostId,
    PromptDeliveryEvent event,
  ) async {
    final replayer = _replayers[hostId];
    if (replayer == null) return;
    await replayer.applyPromptDelivery(event);
  }

  Future<void> removeHost(String hostId) async {
    final engine = _engines.remove(hostId);
    final replayer = _replayers.remove(hostId);
    replayer?.dispose();
    if (engine != null) {
      await engine.dispose();
    }
  }

  Future<void> refreshAllLists({bool forceFull = false}) async {
    final engines = _engines.values.toList(growable: false);
    await Future.wait(
      engines.map(
        (engine) => engine.refreshList(forceFull: forceFull).catchError((_) {}),
      ),
    );
  }

  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    final engines = _engines.values.toList(growable: false);
    final replayers = _replayers.values.toList(growable: false);
    _engines.clear();
    _replayers.clear();
    for (final replayer in replayers) {
      replayer.dispose();
    }
    await Future.wait(engines.map((engine) => engine.dispose()));
  }
}
