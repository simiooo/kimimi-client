// ignore_for_file: prefer_initializing_formals
import '../../../core/api/host_api_client.dart';
import '../domain/composer_models.dart';

/// Mention 面板数据源抽象（四 Tab：文件 / 文件夹 / 技能 / 会话）。
abstract class MentionDataSource {
  Future<List<MentionCandidate>> searchFiles(
    String query, {
    bool foldersOnly = false,
  });

  Future<List<MentionCandidate>> searchSkills(String query);

  Future<List<MentionCandidate>> searchSessions(String query);

  /// 键盘式统一入口：`kind` ∈ `file` / `folder` / `skill` / `session`。
  Future<List<MentionCandidate>> search(String kind, String query) {
    switch (kind) {
      case 'folder':
        return searchFiles(query, foldersOnly: true);
      case 'skill':
        return searchSkills(query);
      case 'session':
        return searchSessions(query);
      default:
        return searchFiles(query);
    }
  }
}

/// 回调式数据源，便于测试与总装层直接注入。
class CallbackMentionDataSource extends MentionDataSource {
  CallbackMentionDataSource({
    required this.onSearchFiles,
    required this.onSearchSkills,
    required this.onSearchSessions,
  });

  /// 单回调形式：`kind` ∈ `file` / `folder` / `skill` / `session`。
  CallbackMentionDataSource.fromSingle(
    Future<List<MentionCandidate>> Function(String kind, String query) onSearch,
  ) : onSearchFiles = ((query, foldersOnly) =>
          onSearch(foldersOnly ? 'folder' : 'file', query)),
      onSearchSkills = ((query) => onSearch('skill', query)),
      onSearchSessions = ((query) => onSearch('session', query));

  final Future<List<MentionCandidate>> Function(String query, bool foldersOnly)
  onSearchFiles;
  final Future<List<MentionCandidate>> Function(String query) onSearchSkills;
  final Future<List<MentionCandidate>> Function(String query) onSearchSessions;

  @override
  Future<List<MentionCandidate>> searchFiles(
    String query, {
    bool foldersOnly = false,
  }) => onSearchFiles(query, foldersOnly);

  @override
  Future<List<MentionCandidate>> searchSkills(String query) =>
      onSearchSkills(query);

  @override
  Future<List<MentionCandidate>> searchSessions(String query) =>
      onSearchSessions(query);
}

/// 默认数据源：接受可选 [HostApiClient] 走 Gateway 代理 HTTP。
///
/// 未注入 client 时返回空列表（离线/未配置时面板仍可打开）。
class HostMentionDataSource extends MentionDataSource {
  HostMentionDataSource({
    HostApiClient? client,
    List<String> Function()? rootsProvider,
    List<String> Function()? skillsRootsProvider,
  }) : _client = client,
       _rootsProvider = rootsProvider ?? (() => const <String>[]),
       _skillsRootsProvider = skillsRootsProvider ?? (() => const <String>[]);

  final HostApiClient? _client;
  final List<String> Function() _rootsProvider;
  final List<String> Function() _skillsRootsProvider;

  @override
  Future<List<MentionCandidate>> searchFiles(
    String query, {
    bool foldersOnly = false,
  }) async {
    final client = _client;
    if (client == null) return const <MentionCandidate>[];
    final response = await client.post(
      '/api/v1/fs::suggest',
      data: <String, dynamic>{
        'roots': _rootsProvider(),
        'query': query,
        'limit': 50,
        'stream': false,
      },
    );
    final items = _extractList(response.data);
    final out = <MentionCandidate>[];
    for (final raw in items) {
      if (raw is! Map) continue;
      final map = Map<String, dynamic>.from(raw);
      final path = (map['path'] ?? '').toString();
      if (path.isEmpty) continue;
      final kind = (map['kind'] ?? '').toString();
      final isFolder = kind == 'folder' || path.endsWith('/');
      if (foldersOnly != isFolder) continue;
      out.add(
        MentionCandidate(
          kind: isFolder ? 'folder' : 'file',
          name: (map['name'] ?? path.split('/').last).toString(),
          path: path,
        ),
      );
    }
    return out;
  }

  @override
  Future<List<MentionCandidate>> searchSkills(String query) async {
    final client = _client;
    if (client == null) return const <MentionCandidate>[];
    final response = await client.get(
      '/api/v1/skills',
      queryParameters: <String, dynamic>{
        if (_skillsRootsProvider().isNotEmpty)
          'roots': _skillsRootsProvider().join(','),
        if (query.trim().isNotEmpty) 'query': query.trim(),
      },
    );
    final items = _extractList(response.data);
    final out = <MentionCandidate>[];
    for (final raw in items) {
      if (raw is! Map) continue;
      final map = Map<String, dynamic>.from(raw);
      final name = (map['name'] ?? '').toString();
      if (name.isEmpty) continue;
      out.add(
        MentionCandidate(
          kind: 'skill',
          name: name,
          path: (map['path'] ?? name).toString(),
          description: (map['description'] ?? '').toString(),
        ),
      );
    }
    return out;
  }

  @override
  Future<List<MentionCandidate>> searchSessions(String query) async {
    final client = _client;
    if (client == null) return const <MentionCandidate>[];
    final response = await client.get(
      '/api/v1/sessions',
      queryParameters: <String, dynamic>{
        if (query.trim().isNotEmpty) 'query': query.trim(),
        'fields': 'id,title',
      },
    );
    final items = _extractList(response.data);
    final out = <MentionCandidate>[];
    for (final raw in items) {
      if (raw is! Map) continue;
      final map = Map<String, dynamic>.from(raw);
      final id = (map['id'] ?? map['session_id'] ?? '').toString();
      if (id.isEmpty) continue;
      out.add(
        MentionCandidate(
          kind: 'session',
          name: (map['title'] ?? id).toString(),
          path: id,
        ),
      );
    }
    return out;
  }

  List<dynamic> _extractList(dynamic data) {
    if (data is List) return data;
    if (data is Map) {
      final map = Map<String, dynamic>.from(data);
      final candidates = map['items'] ?? map['suggestions'] ?? map['sessions'];
      if (candidates is List) return candidates;
    }
    return const <dynamic>[];
  }
}
