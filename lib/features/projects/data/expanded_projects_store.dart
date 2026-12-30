import 'dart:convert';

import '../../../core/db/daos.dart';

/// 项目卡片展开状态持久化抽象。
abstract class ProjectExpandedStore {
  Future<Set<String>> readExpanded();

  Future<void> writeExpanded(Set<String> keys);
}

/// 基于本机设置表 `user_local_settings` 的展开状态持久化实现。
///
/// 单条 key `projects_expanded_v1`（`hostId` 固定为空串，跨电脑共享同一用户
/// 偏好）；value 为 `{"version":1,"keys":[...]}`，存 `hostId\\u0001workspaceId`
/// 复合 key，上限截断 300 条防无限膨胀。
class SettingsProjectExpandedStore implements ProjectExpandedStore {
  SettingsProjectExpandedStore(this._repo, this.ownerUserKey);

  static const String settingKey = 'projects_expanded_v1';
  static const int maxKeys = 300;
  static const int _version = 1;

  final SettingsRepository _repo;
  final String ownerUserKey;

  @override
  Future<Set<String>> readExpanded() async {
    try {
      final raw = await _repo.getSetting(
        key: settingKey,
        ownerUserKey: ownerUserKey,
        hostId: '',
      );
      if (raw == null || raw.trim().isEmpty) return <String>{};
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return <String>{};
      final list = decoded['keys'];
      if (list is! List) return <String>{};
      return <String>{
        for (final entry in list)
          if (entry is String && entry.trim().isNotEmpty) entry,
      };
    } catch (_) {
      return <String>{};
    }
  }

  @override
  Future<void> writeExpanded(Set<String> keys) async {
    final cleaned = <String>[
      for (final key in keys)
        if (key.trim().isNotEmpty) key,
    ];
    final capped = cleaned.length > maxKeys
        ? cleaned.sublist(cleaned.length - maxKeys)
        : cleaned;
    final payload = jsonEncode(<String, Object>{
      'version': _version,
      'keys': capped,
    });
    await _repo.upsertSetting(
      key: settingKey,
      ownerUserKey: ownerUserKey,
      hostId: '',
      value: payload,
      nowMs: DateTime.now().millisecondsSinceEpoch,
    );
  }
}

/// 内存展开状态存储（测试默认与 `appServicesProvider` 未装配时的兜底）。
class InMemoryProjectExpandedStore implements ProjectExpandedStore {
  InMemoryProjectExpandedStore([Set<String>? initial])
    : _keys = <String>{...?initial};

  final Set<String> _keys;

  @override
  Future<Set<String>> readExpanded() async => <String>{..._keys};

  @override
  Future<void> writeExpanded(Set<String> keys) async {
    _keys
      ..clear()
      ..addAll(keys.where((key) => key.trim().isNotEmpty));
  }
}
