import 'package:kimi_client/core/api/exceptions.dart';
import 'package:kimi_client/core/api/models.dart';
import 'package:kimi_client/features/settings/data/admin_gateway_api.dart';

GatewayApiException adminForbiddenException() {
  return GatewayApiException(
    ApiError.fromEnvelope(
      code: 42010,
      msg: 'forbidden: admin only',
      httpStatus: 403,
    ),
  );
}

GatewayApiException processBusyException(List<dynamic> busySessions) {
  return GatewayApiException(
    ApiError.fromEnvelope(
      code: 40901,
      msg: 'PROCESS_BUSY',
      httpStatus: 409,
      details: <String, dynamic>{
        'reason': 'PROCESS_BUSY',
        'busy_sessions': busySessions,
      },
    ),
  );
}

GatewayApiException rateLimitedException() {
  return GatewayApiException(
    ApiError.fromEnvelope(
      code: 42900,
      msg: 'too many export requests',
      httpStatus: 429,
    ),
  );
}

GatewayApiException genericAdminError(String message) {
  return GatewayApiException(
    ApiError.fromEnvelope(code: 50001, msg: message, httpStatus: 500),
  );
}

class FakeAdminGatewayApi implements AdminGatewayApi {
  final List<String> calls = <String>[];

  Map<String, dynamic> overviewResponse = <String, dynamic>{
    'gateway': <String, dynamic>{
      'version': 'v1.4.0',
      'instance_id': 'inst-1',
      'uptime_sec': 3661,
    },
    'process': <String, dynamic>{
      'state': 'active',
      'mode': 'managed',
      'pid': 4321,
      'uptime_sec': 3661,
      'probes': <String, dynamic>{
        'startup': <String, dynamic>{'state': 'passing'},
        'liveness': <String, dynamic>{'state': 'passing'},
        'readiness': <String, dynamic>{'state': 'failing'},
      },
      'upstream': <String, dynamic>{'ws_connected': true},
    },
    'online_clients': 3,
    'outbox_backlog': 4,
    'outbox_failed': 2,
    'db_size_mb': 12.5,
    'cache_size_mb': 8,
    'disk_available_mb': 512,
  };
  Object? overviewError;
  int overviewCalls = 0;

  // Process
  Map<String, dynamic> processResponse = <String, dynamic>{
    'state': 'active',
    'mode': 'managed',
    'pid': 4321,
    'uptime_sec': 3661,
    'restart_total': 2,
    'probes': <String, dynamic>{
      'startup': <String, dynamic>{'state': 'passing'},
      'liveness': <String, dynamic>{'state': 'passing'},
      'readiness': <String, dynamic>{'state': 'passing'},
    },
    'upstream': <String, dynamic>{
      'ws_connected': true,
      'server_version': '0.9.1',
      'rtt_ms': 42,
    },
  };
  List<Map<String, dynamic>> processQueue = <Map<String, dynamic>>[];
  Future<Map<String, dynamic>> Function()? processHandler;
  Object? processError;
  int processCalls = 0;

  Future<Map<String, dynamic>> Function()? startHandler;
  Map<String, dynamic> startResponse = <String, dynamic>{
    'state': 'active',
    'mode': 'managed',
    'pid': 4321,
  };
  Object? startError;
  int startCalls = 0;

  final List<int> stopGraceCalls = <int>[];
  Map<String, dynamic> stopResponse = <String, dynamic>{
    'state': 'inactive',
    'mode': 'managed',
  };
  Object? stopError;

  final List<bool> restartAllowCalls = <bool>[];
  final List<Object> restartOutcomes = <Object>[];
  Map<String, dynamic> restartResponse = <String, dynamic>{
    'state': 'active',
    'mode': 'managed',
    'pid': 4321,
  };
  Object? restartError;

  final List<int> logsTailCalls = <int>[];
  List<Map<String, dynamic>> logsResponse = <Map<String, dynamic>>[
    <String, dynamic>{
      'ts_ms': 1735689600000,
      'level': 'info',
      'source': 'gateway',
      'line': 'gateway started',
    },
    <String, dynamic>{
      'ts_ms': 1735689601000,
      'level': 'error',
      'source': 'supervisor',
      'line': 'upstream disconnected',
    },
  ];
  Object? logsError;

  int connectionsCalls = 0;
  List<Map<String, dynamic>> connectionsResponse = <Map<String, dynamic>>[];
  Object? connectionsError;
  final List<({String connId, bool revoke})> disconnectCalls =
      <({String connId, bool revoke})>[];
  Object? disconnectError;

  final List<({int limit, int? beforeId})> eventsCalls =
      <({int limit, int? beforeId})>[];
  Map<String, dynamic> Function({required int limit, int? beforeId})?
  eventsHandler;
  Map<String, dynamic> eventsResponse = <String, dynamic>{
    'events': <dynamic>[],
    'next_before_id': 0,
  };
  Object? eventsError;

  int exportCalls = 0;
  final List<Object> exportOutcomes = <Object>[];
  Map<String, dynamic> exportResponse = <String, dynamic>{
    'id': 'diag-123',
    'download_url': '/api/v1/admin/diagnostics/diag-123/download',
    'expires_at_ms': 4102444800000,
  };

  final List<String> downloadCalls = <String>[];
  List<int> downloadResponse = <int>[80, 75, 3, 4, 9, 9];
  Object? downloadError;

  final List<String> resubscribeCalls = <String>[];
  Map<String, dynamic> resubscribeResponse = <String, dynamic>{
    'resubscribed': true,
  };
  Object? resubscribeError;

  int queuesCalls = 0;
  Map<String, dynamic> Function()? queuesHandler;
  Map<String, dynamic> queuesResponse = <String, dynamic>{
    'queues': <dynamic>[],
    'failed_jobs': <dynamic>[],
  };
  Object? queuesError;

  final List<String> retryCalls = <String>[];
  Object? retryError;

  static Map<String, dynamic> _copy(Map<String, dynamic> source) {
    return Map<String, dynamic>.from(source);
  }

  @override
  Future<Map<String, dynamic>> overview() async {
    calls.add('overview');
    overviewCalls++;
    final error = overviewError;
    if (error != null) throw error;
    return _copy(overviewResponse);
  }

  @override
  Future<Map<String, dynamic>> process() async {
    calls.add('process');
    processCalls++;
    final handler = processHandler;
    if (handler != null) return handler();
    if (processQueue.isNotEmpty) return _copy(processQueue.removeAt(0));
    final error = processError;
    if (error != null) throw error;
    return _copy(processResponse);
  }

  @override
  Future<Map<String, dynamic>> startProcess() async {
    calls.add('startProcess');
    startCalls++;
    final handler = startHandler;
    if (handler != null) return handler();
    final error = startError;
    if (error != null) throw error;
    return _copy(startResponse);
  }

  @override
  Future<Map<String, dynamic>> stopProcess({int gracePeriodSec = 10}) async {
    calls.add('stopProcess:$gracePeriodSec');
    stopGraceCalls.add(gracePeriodSec);
    final error = stopError;
    if (error != null) throw error;
    return _copy(stopResponse);
  }

  @override
  Future<Map<String, dynamic>> restartProcess({
    int? gracePeriodSec,
    bool allowInterruptRunning = false,
  }) async {
    calls.add('restartProcess:$allowInterruptRunning');
    restartAllowCalls.add(allowInterruptRunning);
    if (restartOutcomes.isNotEmpty) {
      final outcome = restartOutcomes.removeAt(0);
      if (outcome is Map) return Map<String, dynamic>.from(outcome);
      throw outcome;
    }
    final error = restartError;
    if (error != null) throw error;
    return _copy(restartResponse);
  }

  @override
  Future<List<Map<String, dynamic>>> processLogs({int tail = 200}) async {
    calls.add('processLogs:$tail');
    logsTailCalls.add(tail);
    final error = logsError;
    if (error != null) throw error;
    return logsResponse
        .map((entry) => Map<String, dynamic>.from(entry))
        .toList(growable: false);
  }

  @override
  Future<List<Map<String, dynamic>>> connections() async {
    calls.add('connections');
    connectionsCalls++;
    final error = connectionsError;
    if (error != null) throw error;
    return connectionsResponse
        .map((entry) => Map<String, dynamic>.from(entry))
        .toList(growable: false);
  }

  @override
  Future<Map<String, dynamic>> disconnectConnection(
    String connId, {
    bool revokeRefreshTokens = false,
  }) async {
    calls.add('disconnectConnection:$connId:$revokeRefreshTokens');
    disconnectCalls.add((connId: connId, revoke: revokeRefreshTokens));
    final error = disconnectError;
    if (error != null) throw error;
    return <String, dynamic>{
      'conn_id': connId,
      'disconnected': true,
      'revoked_refresh_tokens': revokeRefreshTokens,
    };
  }

  @override
  Future<Map<String, dynamic>> events({int limit = 100, int? beforeId}) async {
    calls.add('events:$limit:$beforeId');
    eventsCalls.add((limit: limit, beforeId: beforeId));
    final handler = eventsHandler;
    if (handler != null) {
      return Map<String, dynamic>.from(
        handler(limit: limit, beforeId: beforeId),
      );
    }
    final error = eventsError;
    if (error != null) throw error;
    return _copy(eventsResponse);
  }

  @override
  Future<Map<String, dynamic>> diagnosticsExport() async {
    calls.add('diagnosticsExport');
    exportCalls++;
    if (exportOutcomes.isNotEmpty) {
      final outcome = exportOutcomes.removeAt(0);
      if (outcome is Map) return Map<String, dynamic>.from(outcome);
      throw outcome;
    }
    return _copy(exportResponse);
  }

  @override
  Future<List<int>> downloadDiagnostics(String downloadUrl) async {
    calls.add('downloadDiagnostics:$downloadUrl');
    downloadCalls.add(downloadUrl);
    final error = downloadError;
    if (error != null) throw error;
    return List<int>.from(downloadResponse);
  }

  @override
  Future<Map<String, dynamic>> resubscribeSession(String sessionId) async {
    calls.add('resubscribeSession:$sessionId');
    resubscribeCalls.add(sessionId);
    final error = resubscribeError;
    if (error != null) throw error;
    return <String, dynamic>{'session_id': sessionId, ...resubscribeResponse};
  }

  @override
  Future<Map<String, dynamic>> queues() async {
    calls.add('queues');
    queuesCalls++;
    final handler = queuesHandler;
    if (handler != null) return Map<String, dynamic>.from(handler());
    final error = queuesError;
    if (error != null) throw error;
    return _copy(queuesResponse);
  }

  @override
  Future<Map<String, dynamic>> retryRiverJob(String riverJobId) async {
    calls.add('retryRiverJob:$riverJobId');
    retryCalls.add(riverJobId);
    final error = retryError;
    if (error != null) throw error;
    return <String, dynamic>{
      'river_job_id': riverJobId,
      'retried': true,
      'state': 'available',
    };
  }

  Map<String, dynamic> selfUpdateStatusResponse = <String, dynamic>{
    'supervised': true,
    'current_version': '0.2.0-alpha.12',
    'state': 'idle',
  };
  Map<String, dynamic> checkSelfUpdateResponse = <String, dynamic>{
    'current_version': '0.2.0-alpha.12',
    'latest_version': '0.2.0-alpha.12',
    'update_available': false,
    'platform_supported': true,
  };
  Map<String, dynamic> applySelfUpdateResponse = <String, dynamic>{};
  Object? selfUpdateStatusError;
  Object? checkSelfUpdateError;
  Object? applySelfUpdateError;
  int selfUpdateStatusCalls = 0;
  final List<Object> selfUpdateStatusScript = <Object>[];
  final List<Map<String, dynamic>> applySelfUpdateBodies =
      <Map<String, dynamic>>[];

  @override
  Future<Map<String, dynamic>> selfUpdateStatus() async {
    selfUpdateStatusCalls++;
    calls.add('selfUpdateStatus');
    if (selfUpdateStatusScript.isNotEmpty) {
      final next = selfUpdateStatusScript.removeAt(0);
      if (next is Map<String, dynamic> Function()) return next();
      if (next is Exception) throw next;
      if (next is Error) throw next;
      return Map<String, dynamic>.from(next as Map<String, dynamic>);
    }
    final err = selfUpdateStatusError;
    if (err != null) throw err;
    return Map<String, dynamic>.from(selfUpdateStatusResponse);
  }

  @override
  Future<Map<String, dynamic>> checkSelfUpdate() async {
    calls.add('checkSelfUpdate');
    final err = checkSelfUpdateError;
    if (err != null) throw err;
    return Map<String, dynamic>.from(checkSelfUpdateResponse);
  }

  @override
  Future<Map<String, dynamic>> applySelfUpdate({
    String version = 'latest',
  }) async {
    applySelfUpdateBodies.add(<String, dynamic>{'version': version});
    calls.add('applySelfUpdate');
    final err = applySelfUpdateError;
    if (err != null) throw err;
    return applySelfUpdateResponse.isEmpty
        ? Map<String, dynamic>.from(selfUpdateStatusResponse)
        : Map<String, dynamic>.from(applySelfUpdateResponse);
  }
}
