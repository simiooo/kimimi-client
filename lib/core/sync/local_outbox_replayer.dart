import 'dart:async';
// ignore_for_file: prefer_initializing_formals
import 'dart:convert';
import 'dart:math' as math;

import 'package:kimi_client/core/api/envelope.dart';
import 'package:kimi_client/core/api/exceptions.dart';
import 'package:kimi_client/core/api/host_api_client.dart';
import 'package:kimi_client/core/api/models.dart';
import 'package:kimi_client/core/db/database.dart';
import 'package:kimi_client/core/sync/sync_events.dart';

enum OutboxSendOutcomeKind {
  submitted,
  acceptedByGateway,
  retryableFailure,
  permanentFailure,
}

class OutboxSendOutcome {
  const OutboxSendOutcome._(
    this.kind, {
    this.errorCode,
    this.message,
    this.jobId,
    this.acceptedAs,
    this.deliveryState,
  });

  factory OutboxSendOutcome.submitted({
    String? jobId,
    String? acceptedAs,
    String? deliveryState,
  }) {
    return OutboxSendOutcome._(
      OutboxSendOutcomeKind.submitted,
      jobId: jobId,
      acceptedAs: acceptedAs,
      deliveryState: deliveryState,
    );
  }

  factory OutboxSendOutcome.acceptedByGateway({
    required String jobId,
    String? acceptedAs,
    String? deliveryState,
  }) {
    return OutboxSendOutcome._(
      OutboxSendOutcomeKind.acceptedByGateway,
      jobId: jobId,
      acceptedAs: acceptedAs,
      deliveryState: deliveryState,
    );
  }

  factory OutboxSendOutcome.retryable({int? errorCode, String? message}) {
    return OutboxSendOutcome._(
      OutboxSendOutcomeKind.retryableFailure,
      errorCode: errorCode,
      message: message,
    );
  }

  factory OutboxSendOutcome.permanent({int? errorCode, String? message}) {
    return OutboxSendOutcome._(
      OutboxSendOutcomeKind.permanentFailure,
      errorCode: errorCode,
      message: message,
    );
  }

  final OutboxSendOutcomeKind kind;
  final int? errorCode;
  final String? message;
  final String? jobId;
  final String? acceptedAs;
  final String? deliveryState;

  bool get isSuccess =>
      kind == OutboxSendOutcomeKind.submitted ||
      kind == OutboxSendOutcomeKind.acceptedByGateway;

  bool get isRetryable => kind == OutboxSendOutcomeKind.retryableFailure;

  bool get isPermanent => kind == OutboxSendOutcomeKind.permanentFailure;

  @override
  String toString() =>
      'OutboxSendOutcome(${kind.name}, code: $errorCode, msg: $message)';
}

/// 已组装的投递请求（网关模式发 REST，直连模式交回调适配）。
class OutboxRecoveryRequest {
  const OutboxRecoveryRequest({
    required this.hostId,
    required this.promptId,
    required this.sessionId,
    required this.agentId,
    required this.payloadSource,
    required this.body,
    this.row,
  });

  final String hostId;
  final String promptId;
  final String sessionId;
  final String agentId;
  final String payloadSource;
  final Map<String, dynamic> body;
  final LocalOutboxRow? row;

  /// 幂等键与 `prompt_id` 同值，永不重新生成。
  String get idempotencyKey => promptId;
}

typedef DirectPromptSender = Future<OutboxSendOutcome> Function(
  OutboxRecoveryRequest request,
);

/// 本地 Outbox 恢复/重投器（PLAN §22.17(F)）。
///
/// 铁律：
/// - 重投一律 `payload_source = fixed_payload`（不二次消费共享草稿房间）；
/// - `prompt_id` 与 `Idempotency-Key` 沿用落库值，绝不重新生成 ULID；
/// - 同 `promptId` 单飞，最多一个在飞请求；
/// - 网络类异常保持可重试并按 Full Jitter 指数退避；
/// - 服务端明确 4xx 业务拒绝置 `failed` 终态并记录错误码。
class LocalOutboxReplayer {
  LocalOutboxReplayer({
    required this.hostId,
    required LocalOutboxRepository outboxRepository,
    HostApiClient? apiClient,
    DirectPromptSender? directSender,
    Duration retryBase = const Duration(milliseconds: 500),
    Duration retryCap = const Duration(seconds: 30),
    int maxRetryAttempts = 5,
    math.Random? random,
    int? randomSeed,
    int Function()? nowMs,
  }) : _outbox = outboxRepository,
       _apiClient = apiClient,
       _directSender = directSender,
       _retryBase = retryBase,
       _retryCap = retryCap,
       _maxRetryAttempts = maxRetryAttempts < 1 ? 1 : maxRetryAttempts,
       _random = random ?? math.Random(randomSeed),
       _nowMs = nowMs ?? (() => DateTime.now().millisecondsSinceEpoch);

  static const List<String> allowedPayloadFields = <String>[
    'client_yjs_update',
    'content',
    'skills',
    'delivery',
    'metadata',
  ];

  final String hostId;
  final LocalOutboxRepository _outbox;
  final HostApiClient? _apiClient;
  final DirectPromptSender? _directSender;
  final Duration _retryBase;
  final Duration _retryCap;
  final int _maxRetryAttempts;
  final math.Random _random;
  final int Function() _nowMs;

  final Map<String, Future<OutboxSendOutcome>> _inFlight =
      <String, Future<OutboxSendOutcome>>{};
  final Map<String, Timer> _retryTimers = <String, Timer>{};
  final Map<String, int> _retryAttempts = <String, int>{};
  bool _disposed = false;

  bool get isDisposed => _disposed;

  int get inFlightCount => _inFlight.length;

  int get pendingRetryCount => _retryTimers.length;

  /// 扫描恢复集合（`queued_local` / `sending_to_gateway`）并重投；
  /// 同 `promptId` 并发触发只发一次在飞请求。
  Future<void> replayPending() async {
    if (_disposed) return;
    final rows = await _outbox.listPendingForRecovery(hostId: hostId);
    final started = <Future<void>>[];
    for (final row in rows) {
      if (_disposed) break;
      if (_inFlight.containsKey(row.promptId)) continue;
      final timer = _retryTimers.remove(row.promptId);
      timer?.cancel();
      _retryAttempts.remove(row.promptId);
      started.add(
        _startRow(
          row,
        ).then<void>((_) {}, onError: (Object error, StackTrace stackTrace) {}),
      );
    }
    await Future.wait(started);
  }

  Future<OutboxSendOutcome> _startRow(LocalOutboxRow row) {
    return _singleFlight(row.promptId, () => _replayRowOnce(row));
  }

  Future<OutboxSendOutcome> _singleFlight(
    String promptId,
    Future<OutboxSendOutcome> Function() action,
  ) {
    final existing = _inFlight[promptId];
    if (existing != null) return existing;
    late final Future<OutboxSendOutcome> future;
    future = Future<OutboxSendOutcome>.sync(action).whenComplete(() {
      if (identical(_inFlight[promptId], future)) {
        _inFlight.remove(promptId);
      }
    });
    _inFlight[promptId] = future;
    return future;
  }

  Future<OutboxSendOutcome> _replayRowOnce(LocalOutboxRow snapshot) async {
    if (_disposed) {
      return OutboxSendOutcome.retryable(message: 'replayer disposed');
    }
    final row = await _outbox.getByPromptId(
      hostId: hostId,
      promptId: snapshot.promptId,
    );
    if (row == null) {
      return OutboxSendOutcome.permanent(message: 'outbox row missing');
    }
    if (!OutboxDeliveryStates.recovery.contains(row.deliveryState)) {
      return row.deliveryState == OutboxDeliveryStates.submitted
          ? OutboxSendOutcome.submitted(
              jobId: row.jobId,
              deliveryState: OutboxDeliveryStates.submitted,
            )
          : OutboxSendOutcome.permanent(
              errorCode: row.lastErrorCode,
              message: 'outbox row not recoverable (${row.deliveryState})',
            );
    }
    final claimed = await _outbox.transitionState(
      hostId: hostId,
      promptId: row.promptId,
      fromState: row.deliveryState,
      toState: OutboxDeliveryStates.sendingToGateway,
      nowMs: _nowMs(),
    );
    if (!claimed) {
      return OutboxSendOutcome.retryable(message: 'row claimed by another');
    }
    final request = _buildRequestFromRow(row);
    final outcome = await _deliver(request);
    if (_disposed) return outcome;
    await _applyOutcomeToRow(row, outcome);
    return outcome;
  }

  OutboxRecoveryRequest _buildRequestFromRow(LocalOutboxRow row) {
    final scope = _parseScopeKey(row.scopeKey);
    final frozen = _decodeFrozenPayload(row.frozenPayloadJson);
    final body = _buildBody(
      promptId: row.promptId,
      payloadSource: OutboxPayloadSources.fixedPayload,
      agentId: _stringOrNull(frozen['agent_id']) ?? scope.agentId,
      payload: frozen,
      fallbackDelivery: row.delivery,
    );
    return OutboxRecoveryRequest(
      hostId: hostId,
      promptId: row.promptId,
      sessionId: scope.sessionId,
      agentId: _stringOrNull(frozen['agent_id']) ?? scope.agentId,
      payloadSource: OutboxPayloadSources.fixedPayload,
      body: body,
      row: row,
    );
  }

  Map<String, dynamic> _buildBody({
    required String promptId,
    required String payloadSource,
    required String agentId,
    required Map<String, dynamic> payload,
    String? fallbackDelivery,
  }) {
    final body = <String, dynamic>{
      'prompt_id': promptId,
      'payload_source': payloadSource,
      'agent_id': agentId,
    };
    for (final field in allowedPayloadFields) {
      if (payload.containsKey(field) && payload[field] != null) {
        body[field] = payload[field];
      }
    }
    if (!body.containsKey('delivery') &&
        fallbackDelivery != null &&
        fallbackDelivery.isNotEmpty) {
      body['delivery'] = fallbackDelivery;
    }
    return body;
  }

  Future<OutboxSendOutcome> _deliver(OutboxRecoveryRequest request) async {
    final direct = _directSender;
    if (direct != null) {
      try {
        return await direct(request);
      } catch (error) {
        if (error is GatewayApiException) {
          return _classifyGatewayError(error);
        }
        return OutboxSendOutcome.retryable(message: error.toString());
      }
    }
    final client = _apiClient;
    if (client == null) {
      throw StateError(
        'LocalOutboxReplayer requires apiClient or directSender',
      );
    }
    try {
      final response = await client.post(
        '/api/v1/sessions/${Uri.encodeComponent(request.sessionId)}/prompts:commit',
        data: request.body,
        headers: <String, String>{'Idempotency-Key': request.idempotencyKey},
        extra: <String, dynamic>{
          // Outbox 自身负责重试退避，关闭 HostApiClient 内部写重试，避免双层叠加。
          HostApiClient.extraIdempotentWrite: false,
        },
      );
      return _parseCommitResponse(response);
    } on GatewayApiException catch (error) {
      return _classifyGatewayError(error);
    } catch (error) {
      return OutboxSendOutcome.retryable(message: error.toString());
    }
  }

  OutboxSendOutcome _parseCommitResponse(EnvelopeResponse response) {
    final data = response.dataMap ?? const <String, dynamic>{};
    final state = _stringOrNull(data['state']);
    final jobId = _stringOrNull(data['job_id']);
    final acceptedAs = _stringOrNull(data['accepted_as']);
    final deliveryState = _stringOrNull(data['delivery_state']);
    if (state == 'dispatching' ||
        (jobId != null && jobId.isNotEmpty && state != 'submitted')) {
      return OutboxSendOutcome.acceptedByGateway(
        jobId: jobId ?? '',
        acceptedAs: acceptedAs,
        deliveryState: deliveryState,
      );
    }
    return OutboxSendOutcome.submitted(
      jobId: jobId,
      acceptedAs: acceptedAs,
      deliveryState: deliveryState,
    );
  }

  OutboxSendOutcome _classifyGatewayError(GatewayApiException error) {
    if (error.isCancelled) {
      return OutboxSendOutcome.retryable(
        errorCode: error.code,
        message: error.msg,
      );
    }
    if (_isRetryableError(error)) {
      return OutboxSendOutcome.retryable(
        errorCode: error.code,
        message: error.msg,
      );
    }
    return OutboxSendOutcome.permanent(
      errorCode: error.code,
      message: error.msg,
    );
  }

  bool _isRetryableError(GatewayApiException error) {
    if (error.isNeverAutoRetry) return false;
    final kind = error.kind;
    if (kind == ApiErrorKind.cancelled) return false;
    if (kind == ApiErrorKind.unauthorized || kind == ApiErrorKind.forbidden) {
      return false;
    }
    if (kind == ApiErrorKind.rateLimitedBan) return false;
    if (kind == ApiErrorKind.rateLimited) return true;
    return isTransientNetworkFailure(error.error);
  }

  Future<void> _applyOutcomeToRow(
    LocalOutboxRow row,
    OutboxSendOutcome outcome,
  ) async {
    final now = _nowMs();
    switch (outcome.kind) {
      case OutboxSendOutcomeKind.submitted:
        _clearRetry(row.promptId);
        await _outbox.transitionState(
          hostId: hostId,
          promptId: row.promptId,
          fromState: OutboxDeliveryStates.sendingToGateway,
          toState: OutboxDeliveryStates.submitted,
          nowMs: now,
          jobId: outcome.jobId ?? row.jobId,
        );
        return;
      case OutboxSendOutcomeKind.acceptedByGateway:
        _clearRetry(row.promptId);
        await _outbox.transitionState(
          hostId: hostId,
          promptId: row.promptId,
          fromState: OutboxDeliveryStates.sendingToGateway,
          toState: OutboxDeliveryStates.acceptedByGateway,
          nowMs: now,
          jobId: outcome.jobId ?? row.jobId,
        );
        return;
      case OutboxSendOutcomeKind.permanentFailure:
        _clearRetry(row.promptId);
        await _outbox.transitionState(
          hostId: hostId,
          promptId: row.promptId,
          fromState: OutboxDeliveryStates.sendingToGateway,
          toState: OutboxDeliveryStates.failed,
          nowMs: now,
          lastErrorCode: outcome.errorCode,
        );
        return;
      case OutboxSendOutcomeKind.retryableFailure:
        await _outbox.transitionState(
          hostId: hostId,
          promptId: row.promptId,
          fromState: OutboxDeliveryStates.sendingToGateway,
          toState: OutboxDeliveryStates.queuedLocal,
          nowMs: now,
          lastErrorCode: outcome.errorCode,
        );
        _scheduleRetry(row.promptId);
        return;
    }
  }

  void _scheduleRetry(String promptId) {
    if (_disposed) return;
    final attempts = (_retryAttempts[promptId] ?? 0) + 1;
    _retryAttempts[promptId] = attempts;
    if (attempts >= _maxRetryAttempts) {
      // 留待下次重连/重启恢复，绝不永久失败。
      return;
    }
    final delay = fullJitterBackoff(
      attempt: attempts - 1,
      base: _retryBase,
      cap: _retryCap,
      random: _random,
    );
    _retryTimers.remove(promptId)?.cancel();
    _retryTimers[promptId] = Timer(delay, () {
      _retryTimers.remove(promptId);
      if (_disposed) return;
      if (_inFlight.containsKey(promptId)) return;
      unawaited(_retryFromTimer(promptId));
    });
  }

  Future<void> _retryFromTimer(String promptId) async {
    final row = await _outbox.getByPromptId(hostId: hostId, promptId: promptId);
    if (row == null || _disposed) return;
    if (!OutboxDeliveryStates.recovery.contains(row.deliveryState)) return;
    try {
      await _startRow(row);
    } catch (_) {
      // 单次重试失败已进入状态机/下次重连恢复。
    }
  }

  void _clearRetry(String promptId) {
    _retryTimers.remove(promptId)?.cancel();
    _retryAttempts.remove(promptId);
  }

  /// 在线首次发送入口：默认 `payload_source = consume_room`
  /// （由服务端原子合并并消费共享草稿房间）。
  ///
  /// 若本地已有该 `prompt_id` 的 outbox 行且处于恢复态，则复用行中
  /// `first_payload_source` 与 `frozen_payload_json` 并推进状态机。
  Future<OutboxSendOutcome> sendFirstTime({
    required String hostId,
    required String sessionId,
    required String promptId,
    Map<String, dynamic> payload = const <String, dynamic>{},
    String agentId = 'main',
    String payloadSource = OutboxPayloadSources.consumeRoom,
  }) {
    if (this.hostId != hostId) {
      return Future<OutboxSendOutcome>.error(
        ArgumentError('hostId mismatch: ${this.hostId} != $hostId'),
      );
    }
    return _singleFlight(promptId, () async {
      final existingRow = await _outbox.getByPromptId(
        hostId: hostId,
        promptId: promptId,
      );
      if (existingRow != null &&
          OutboxDeliveryStates.recovery.contains(existingRow.deliveryState)) {
        final claimed = await _outbox.transitionState(
          hostId: hostId,
          promptId: promptId,
          fromState: existingRow.deliveryState,
          toState: OutboxDeliveryStates.sendingToGateway,
          nowMs: _nowMs(),
        );
        if (!claimed) {
          return OutboxSendOutcome.retryable(message: 'row claimed');
        }
        final frozen = _decodeFrozenPayload(existingRow.frozenPayloadJson);
        final scope = _parseScopeKey(existingRow.scopeKey);
        final effectiveSource = existingRow.firstPayloadSource.isNotEmpty
            ? existingRow.firstPayloadSource
            : payloadSource;
        final effectiveAgent =
            _stringOrNull(frozen['agent_id']) ?? scope.agentId;
        final body = _buildBody(
          promptId: promptId,
          payloadSource: effectiveSource,
          agentId: effectiveAgent,
          payload: payload.isEmpty ? frozen : payload,
          fallbackDelivery: existingRow.delivery,
        );
        final request = OutboxRecoveryRequest(
          hostId: hostId,
          promptId: promptId,
          sessionId: scope.sessionId,
          agentId: effectiveAgent,
          payloadSource: effectiveSource,
          body: body,
          row: existingRow,
        );
        final outcome = await _deliver(request);
        if (!_disposed) {
          await _applyOutcomeToRow(existingRow, outcome);
        }
        return outcome;
      }
      final effectiveAgent = _stringOrNull(payload['agent_id']) ?? agentId;
      final body = _buildBody(
        promptId: promptId,
        payloadSource: payloadSource,
        agentId: effectiveAgent,
        payload: payload,
      );
      final request = OutboxRecoveryRequest(
        hostId: hostId,
        promptId: promptId,
        sessionId: sessionId,
        agentId: effectiveAgent,
        payloadSource: payloadSource,
        body: body,
      );
      return _deliver(request);
    });
  }

  /// 应用 WS `prompt_delivery` 事件，推进 `accepted_by_gateway` → 终态。
  Future<void> applyPromptDelivery(PromptDeliveryEvent event) async {
    final row = await _outbox.getByPromptId(
      hostId: hostId,
      promptId: event.promptId,
    );
    if (row == null) return;
    if (event.state == 'submitted') {
      await _transitionFromCurrent(
        row,
        OutboxDeliveryStates.submitted,
        jobId: row.jobId,
      );
    } else if (event.state == 'failed') {
      await _transitionFromCurrent(
        row,
        OutboxDeliveryStates.failed,
        lastErrorCode: event.errorCode,
      );
    } else if (event.state == 'withdrawn' ||
        event.state == 'expired_to_draft') {
      await _transitionFromCurrent(
        row,
        OutboxDeliveryStates.withdrawn,
        lastErrorCode: event.errorCode,
      );
    }
  }

  Future<void> _transitionFromCurrent(
    LocalOutboxRow row,
    String toState, {
    String? jobId,
    int? lastErrorCode,
  }) async {
    if (!OutboxDeliveryStates.nonTerminal.contains(row.deliveryState)) return;
    await _outbox.transitionState(
      hostId: hostId,
      promptId: row.promptId,
      fromState: row.deliveryState,
      toState: toState,
      nowMs: _nowMs(),
      jobId: jobId,
      lastErrorCode: lastErrorCode,
    );
  }

  Map<String, dynamic> _decodeFrozenPayload(String raw) {
    if (raw.trim().isEmpty) return <String, dynamic>{};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) return Map<String, dynamic>.from(decoded);
    } catch (_) {
      // 损坏快照按空载荷处理，交给服务端 40001 明确拒绝。
    }
    return <String, dynamic>{};
  }

  ({String sessionId, String agentId}) _parseScopeKey(String scopeKey) {
    if (scopeKey.startsWith('s:')) {
      final rest = scopeKey.substring(2);
      final marker = rest.indexOf(':a:');
      if (marker >= 0) {
        return (
          sessionId: rest.substring(0, marker),
          agentId: rest.substring(marker + 3),
        );
      }
      final colon = rest.indexOf(':');
      if (colon >= 0) {
        return (
          sessionId: rest.substring(0, colon),
          agentId: rest.substring(colon + 1),
        );
      }
      return (sessionId: rest, agentId: 'main');
    }
    return (sessionId: scopeKey, agentId: 'main');
  }

  String? _stringOrNull(dynamic raw) {
    if (raw == null) return null;
    if (raw is String) return raw;
    return raw.toString();
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    for (final timer in _retryTimers.values) {
      timer.cancel();
    }
    _retryTimers.clear();
    _retryAttempts.clear();
  }
}
