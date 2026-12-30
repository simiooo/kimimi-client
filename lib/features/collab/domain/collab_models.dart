/// 协同草稿同步共用模型与常量。
library;

import '../../../l10n/l10n.dart';

/// 房间协同同步状态（驱动 [CollabStatusChip] 与上层连接提示）。
enum CollabSyncStatus {
  /// 尚未开始/未连接过。
  idle,

  /// 正在握手或补齐远端状态。
  syncing,

  /// 已握手且本地与云端收敛。
  synced,

  /// 连接断开，本地草稿已持久化待重连补传。
  offline,

  /// 当前房间为只读（viewer），仅接收远端同步。
  readOnly,

  /// 连续握手失败或自愈需要关注。
  error,
}

extension CollabSyncStatusLabels on CollabSyncStatus {
  String localizedLabel(AppLocalizations l10n) {
    switch (this) {
      case CollabSyncStatus.idle:
        return l10n.collabSyncIdle;
      case CollabSyncStatus.syncing:
        return l10n.collabSyncSyncing;
      case CollabSyncStatus.synced:
        return l10n.collabSyncSynced;
      case CollabSyncStatus.offline:
        return l10n.collabSyncOffline;
      case CollabSyncStatus.readOnly:
        return l10n.collabSyncReadOnly;
      case CollabSyncStatus.error:
        return l10n.collabSyncError;
    }
  }
}

/// Gateway WS 信封类型与通道常量（对齐 `gateway/protocol/ws_types.go`）。
abstract final class CollabFrameTypes {
  static const String sync = 'collab.sync';
  static const String awareness = 'collab.awareness';
  static const String presence = 'presence.state';
  static const String draftBound = 'draft.bound';
  static const String response = 'response';

  static const String collabChannel = 'collab';
  static const String syncChannel = 'sync';
  static const String presenceChannel = 'presence';
  static const String systemChannel = 'system';
}

/// `collab.sync` 内层 y-protocols 消息类型。
abstract final class CollabSyncMessageTypes {
  static const int syncStep1 = 0;
  static const int syncStep2 = 1;
  static const int update = 2;
}

/// Gateway 错误码。
abstract final class CollabErrorCodes {
  static const int viewerReadOnly = 42010;
  static const String viewerReadOnlyReason = 'VIEWER_READ_ONLY';
}

/// 本地 Awareness state JSON 结构约定（跨端一致解析，写入文档）：
///
/// ```json
/// {
///   "user_id": "u_alice",
///   "name": "张三",
///   "color": "#1783FF",
///   "typing": true,
///   "selection": {"base": 1, "extent": 2},
///   "cursor_label": "main",
///   "ts": 1767225600000,
///   "user": {"id": "u_alice", "name": "张三", "color": "#1783FF"},
///   "cursor": {"anchor": 1, "head": 2}
/// }
/// ```
///
/// 顶层 `user_id`/`name`/`color`/`typing`/`selection`/`cursor_label` 为本客户端首选字段；
/// `user`/`cursor` 嵌套字段兼容 PLAN §6.4(B) 形态，解析时两种形态都接受。
/// `selection.base`/`selection.extent` 为输入框显示层 UTF-16 偏移（与
/// `String.length`/`TextSelection` 一致）。
abstract final class CollabAwarenessKeys {
  static const String userId = 'user_id';
  static const String name = 'name';
  static const String color = 'color';
  static const String typing = 'typing';
  static const String selection = 'selection';
  static const String cursorLabel = 'cursor_label';
  static const String user = 'user';
  static const String cursor = 'cursor';
  static const String ts = 'ts';
}

/// 协作者光标默认调色板（ARGB）。
const List<int> kCollaboratorColorPalette = <int>[
  0xFF1783FF,
  0xFF00C2A8,
  0xFFF5A524,
  0xFFE5484D,
  0xFF8E4EC6,
  0xFF35A854,
  0xFFE93D82,
  0xFF12A594,
];

/// 由稳定种子（clientId/userId）派生稳定的协作者颜色。
int collaboratorColorFor(Object seed) {
  final hash = _stableStringHash(seed.toString());
  return kCollaboratorColorPalette[hash % kCollaboratorColorPalette.length];
}

/// 解析十六进制字符串（`#RRGGBB`/`#AARRGGBB`/`0x...`）或整数 ARGB 为不透明 ARGB。
int? parseCollaboratorColor(Object? raw) {
  int? value;
  if (raw is int) {
    value = raw;
  } else if (raw is num) {
    value = raw.toInt();
  } else if (raw is String) {
    var text = raw.trim();
    if (text.isEmpty) return null;
    if (text.startsWith('#')) {
      text = text.substring(1);
    } else if (text.startsWith('0x') || text.startsWith('0X')) {
      text = text.substring(2);
    }
    final parsed = int.tryParse(text, radix: 16);
    if (parsed == null) return null;
    value = text.length <= 6 ? (0xFF000000 | parsed) : parsed;
  }
  if (value == null) return null;
  if ((value & 0xFF000000) == 0 && (value & 0x00FFFFFF) != 0) {
    value = 0xFF000000 | (value & 0x00FFFFFF);
  }
  return value & 0xFFFFFFFF;
}

/// ARGB 整数转为 `#RRGGBB` 字符串（写入 Awareness 用于跨端展示）。
String formatCollaboratorColor(int argb) {
  final rgb = argb & 0x00FFFFFF;
  return '#${rgb.toRadixString(16).padLeft(6, '0').toUpperCase()}';
}

int _stableStringHash(String input) {
  var hash = 0x811C9DC5;
  for (final unit in input.codeUnits) {
    hash ^= unit;
    hash = (hash * 0x01000193) & 0x7FFFFFFF;
  }
  return hash;
}
