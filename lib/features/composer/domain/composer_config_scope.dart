import '../../../core/db/database.dart';
import '../../../l10n/l10n.dart';

/// 会话配置的 4 级继承作用域（细粒度在前：对话 → 项目 → 电脑 → 全局）。
enum ComposerConfigScope { session, project, host, global }

const List<ComposerConfigScope> kComposerScopeInheritanceOrder =
    <ComposerConfigScope>[
      ComposerConfigScope.session,
      ComposerConfigScope.project,
      ComposerConfigScope.host,
      ComposerConfigScope.global,
    ];

extension ComposerConfigScopeLabels on ComposerConfigScope {
  String label(AppLocalizations l10n) {
    return switch (this) {
      ComposerConfigScope.session => l10n.scopeLabelSession,
      ComposerConfigScope.project => l10n.scopeLabelProject,
      ComposerConfigScope.host => l10n.scopeLabelHost,
      ComposerConfigScope.global => l10n.scopeLabelGlobal,
    };
  }

  static ComposerConfigScope fromName(String? raw) {
    for (final s in ComposerConfigScope.values) {
      if (s.name == raw) return s;
    }
    return ComposerConfigScope.session;
  }
}

/// 从 [scope] 开始向上一级（session → project → host → global）解析有效值。
/// 返回 `(value, source)`；四级均未设置时 `value == null, source == null`。
({String? value, ComposerConfigScope? source}) resolveScopedValueFor(
  ComposerConfigScope scope,
  Map<ComposerConfigScope, String?> values,
) {
  final startIndex = kComposerScopeInheritanceOrder.indexOf(scope);
  for (var i = startIndex; i < kComposerScopeInheritanceOrder.length; i++) {
    final s = kComposerScopeInheritanceOrder[i];
    final v = values[s]?.trim();
    if (v != null && v.isNotEmpty) {
      return (value: v, source: s);
    }
  }
  return (value: null, source: null);
}

/// 计算手动修改某作用域后的级联写入集合（纯函数、有限 4 元素循环，绝不死循环）。
///
/// 规则（按用户指定策略）：
/// - 对话档手动修改：同时写「对话」与「项目」两级；随后向上检查电脑、全局，
///   某级尚无默认值则补写，遇到已设置默认值的父级即停止；
/// - 项目档手动修改：写「项目」，再向上补电脑/全局中未设置的级别；
/// - 电脑档手动修改：写「电脑」，向上补全局（若未设置）；
/// - 全局档手动修改：只写全局。
Map<ComposerConfigScope, String> computeScopeCascadeWrites({
  required ComposerConfigScope changedScope,
  required String value,
  required Map<ComposerConfigScope, String?> currentValues,
}) {
  final writes = <ComposerConfigScope, String>{changedScope: value};
  if (changedScope == ComposerConfigScope.session) {
    writes[ComposerConfigScope.project] = value;
  }
  final startIndex = switch (changedScope) {
    ComposerConfigScope.session || ComposerConfigScope.project => 2,
    ComposerConfigScope.host => 3,
    ComposerConfigScope.global => kComposerScopeInheritanceOrder.length,
  };
  for (var i = startIndex; i < kComposerScopeInheritanceOrder.length; i++) {
    final scope = kComposerScopeInheritanceOrder[i];
    final existing = currentValues[scope]?.trim();
    if (existing == null || existing.isEmpty) {
      writes[scope] = value;
    } else {
      break;
    }
  }
  return writes;
}

/// 基于 `user_local_settings` 的四级配置本地持久化。
class ScopedComposerConfigStore {
  ScopedComposerConfigStore(AppDatabase db, {required this.ownerUserKey})
    : _repo = SettingsRepository(db);

  final SettingsRepository _repo;
  final String ownerUserKey;

  static const List<String> fields = <String>[
    'model',
    'thinking',
    'permission',
  ];

  String _key(
    String field,
    ComposerConfigScope scope,
    String hostId,
    String workspaceId,
    String? sessionId,
  ) {
    final scopePart = switch (scope) {
      ComposerConfigScope.global => 'g',
      ComposerConfigScope.host => 'h:$hostId',
      ComposerConfigScope.project => 'p:$hostId:$workspaceId',
      ComposerConfigScope.session => 's:$hostId:${sessionId ?? ''}',
    };
    return 'composer_cfg.v1.$field.$scopePart';
  }

  Future<Map<ComposerConfigScope, String?>> loadField({
    required String field,
    required String hostId,
    required String workspaceId,
    String? sessionId,
  }) async {
    final out = <ComposerConfigScope, String?>{};
    for (final scope in ComposerConfigScope.values) {
      if (scope == ComposerConfigScope.session &&
          (sessionId == null || sessionId.isEmpty)) {
        out[scope] = null;
        continue;
      }
      out[scope] = await _repo.getSetting(
        key: _key(field, scope, hostId, workspaceId, sessionId),
        ownerUserKey: ownerUserKey,
      );
    }
    return out;
  }

  Future<void> saveField({
    required String field,
    required ComposerConfigScope scope,
    required String? value,
    required String hostId,
    required String workspaceId,
    String? sessionId,
  }) async {
    if (scope == ComposerConfigScope.session &&
        (sessionId == null || sessionId.isEmpty)) {
      return;
    }
    final key = _key(field, scope, hostId, workspaceId, sessionId);
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    if (value == null || value.trim().isEmpty) {
      await _repo.deleteSetting(key: key, ownerUserKey: ownerUserKey);
    } else {
      await _repo.upsertSetting(
        key: key,
        ownerUserKey: ownerUserKey,
        value: value.trim(),
        nowMs: nowMs,
      );
    }
  }
}
