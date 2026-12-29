import 'dart:io';
import 'dart:math' as math;

import 'package:kimi_client/features/attachments/attachments_feature.dart';

import 'simulated_attachment_server.dart';

const String kTestToken = 'test-token';
const String kHostId = 'host-1';
const String kOwnerKey = 'u_alice';
const String kScopeKey = 's:sess-1:a:main';

List<int> sampleBytes(int length) {
  return List<int>.generate(length, (i) => (i * 37 + 11) % 251);
}

AttachmentUploadConfig testUploadConfig({
  int chunkSize = 64,
  bool alwaysQueryFirst = true,
  bool queryBeforeRetry = true,
  bool sendFullFileSha256 = true,
  int maxChunkRetries = 5,
  Duration retryBaseDelay = const Duration(milliseconds: 5),
  Duration retryMaxDelay = const Duration(milliseconds: 20),
  Duration chunkTimeout = const Duration(seconds: 2),
  Duration queryTimeout = const Duration(seconds: 2),
  Duration transferPollInterval = const Duration(milliseconds: 15),
  Duration transferPollMaxInterval = const Duration(milliseconds: 30),
  Duration transferPollTimeout = const Duration(seconds: 2),
  int maxOffsetMismatchCount = 5,
  int maxTransferFailedRetriggers = 1,
  int maxConcurrent = 3,
  int thumbCacheCapacity = 40,
}) {
  return AttachmentUploadConfig(
    chunkSize: chunkSize,
    alwaysQueryFirst: alwaysQueryFirst,
    queryBeforeRetry: queryBeforeRetry,
    sendFullFileSha256: sendFullFileSha256,
    maxChunkRetries: maxChunkRetries,
    retryBaseDelay: retryBaseDelay,
    retryMaxDelay: retryMaxDelay,
    chunkTimeout: chunkTimeout,
    queryTimeout: queryTimeout,
    transferPollInterval: transferPollInterval,
    transferPollMaxInterval: transferPollMaxInterval,
    transferPollTimeout: transferPollTimeout,
    maxOffsetMismatchCount: maxOffsetMismatchCount,
    maxTransferFailedRetriggers: maxTransferFailedRetriggers,
    maxConcurrent: maxConcurrent,
    thumbCacheCapacity: thumbCacheCapacity,
  );
}

GatewayAttachmentApi testAttachmentApi(
  SimulatedAttachmentServer server, {
  String? token = kTestToken,
}) {
  return GatewayAttachmentApi(
    baseUrl: 'http://gateway.test',
    tokenProvider: () => token,
    httpClientAdapter: server,
  );
}

UploadTaskRequest testUploadRequest({
  required String filePath,
  int? totalSizeBytes,
  String attId = 'att_1',
  String? clientFileId,
  String fileName = 'photo.png',
  String mimeType = 'image/png',
  String kind = 'image',
  String? customName,
  String? sourcePathOnHost,
  AttachmentUploadMode mode = AttachmentUploadMode.gateway,
  int? expiresInSec,
}) {
  return UploadTaskRequest(
    clientFileId: clientFileId ?? 'cf_$attId',
    attId: attId,
    hostId: kHostId,
    ownerUserKey: kOwnerKey,
    scopeKey: kScopeKey,
    sessionId: 'sess-1',
    filePath: filePath,
    fileName: fileName,
    mimeType: mimeType,
    kind: kind,
    totalSizeBytes: totalSizeBytes,
    customName: customName,
    sourcePathOnHost: sourcePathOnHost,
    mode: mode,
    expiresInSec: expiresInSec,
  );
}

/// 在指定目录写真实临时文件并返回 [File]。
File writeSampleFile(Directory dir, String name, List<int> bytes) {
  final file = File('${dir.path}${Platform.pathSeparator}$name');
  file.writeAsBytesSync(bytes, flush: true);
  return file;
}

bool containsSublist(List<int> haystack, List<int> needle) {
  if (needle.isEmpty) return true;
  if (needle.length > haystack.length) return false;
  final maxStart = haystack.length - needle.length;
  for (var start = 0; start <= maxStart; start++) {
    var matched = true;
    for (var i = 0; i < needle.length; i++) {
      if (haystack[start + i] != needle[i]) {
        matched = false;
        break;
      }
    }
    if (matched) return true;
  }
  return false;
}

/// 确定性伪随机（仅用于可复现的抖动测试，不依赖真实随机）。
math.Random seededRandom() => math.Random(42);

/// 始终返回抖动上界（Full Jitter 最大档）的确定性随机源，便于断言退避时长。
class MaxJitterRandom implements math.Random {
  const MaxJitterRandom();

  @override
  bool nextBool() => true;

  @override
  double nextDouble() => 1.0;

  @override
  int nextInt(int max) => max <= 1 ? 0 : max - 1;
}
