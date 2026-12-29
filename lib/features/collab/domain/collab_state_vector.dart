// ignore_for_file: depend_on_referenced_packages
import 'dart:typed_data';

import 'package:yjs_dart/yjs_dart.dart';

/// 解码 Yjs V1 state vector 字节为 `clientID -> clock`。
///
/// 格式：`varUint(count)` 后接 `count` 组 `varUint(clientID), varUint(clock)`。
Map<int, int> decodeCollaboratorStateVector(List<int> bytes) {
  if (bytes.isEmpty) return <int, int>{};
  final decoder = createDecoder(
    bytes is Uint8List ? bytes : Uint8List.fromList(bytes),
  );
  final count = readVarUint(decoder);
  final result = <int, int>{};
  for (var i = 0; i < count; i++) {
    final clientId = readVarUint(decoder);
    final clock = readVarUint(decoder);
    result[clientId] = clock;
  }
  return result;
}

/// [serverSv] 是否已被 [localSv] 覆盖（本地缺失的客户端结构为 0）。
///
/// 注意：本地有尚未上云的新内容时本地 state vector 天然比服务端大，
/// 因此判据是「服务端的每个 clientID 时钟都不高于本地」，而不是相等。
bool isStateVectorSubset(List<int> serverSv, List<int> localSv) {
  try {
    final server = decodeCollaboratorStateVector(serverSv);
    if (server.isEmpty) return true;
    final local = decodeCollaboratorStateVector(localSv);
    for (final entry in server.entries) {
      final localClock = local[entry.key];
      if (localClock == null || localClock < entry.value) return false;
    }
    return true;
  } catch (_) {
    return false;
  }
}
