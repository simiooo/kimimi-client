// ignore_for_file: prefer_initializing_formals
import '../../../core/api/exceptions.dart';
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
    String? Function()? sessionIdProvider,
  }) : _client = client,
       _rootsProvider = rootsProvider ?? (() => const <String>[]),
       _sessionIdProvider = sessionIdProvider;

  final HostApiClient? _client;
  final List<String> Function() _rootsProvider;
  final String? Function()? _sessionIdProvider;

  final Map<String, Future<List<String>>> _sessionRootsCache =
      <String, Future<List<String>>>{};

  String? get _sessionId {
    final value = _sessionIdProvider?.call()?.trim() ?? '';
    return value.isEmpty ? null : value;
  }

  List<String> _cleanRoots(Iterable<String> raw) {
    final seen = <String>{};
    final out = <String>[];
    for (final item in raw) {
      final trimmed = item.trim();
      if (trimmed.isNotEmpty && seen.add(trimmed)) out.add(trimmed);
      if (out.length >= 32) break;
    }
    return out;
  }

  Future<List<String>> _resolveRoots() async {
    final direct = _cleanRoots(_rootsProvider());
    if (direct.isNotEmpty) return direct;
    final sid = _sessionId;
    if (sid == null) return const <String>[];
    return _sessionRootsCache.putIfAbsent(sid, () async {
      try {
        final client = _client;
        if (client == null) return const <String>[];
        final response = await client.get(
          '/api/v1/sessions/${Uri.encodeComponent(sid)}',
        );
        final data = response.data;
        if (data is! Map) return const <String>[];
        final cwd = data['cwd']?.toString() ?? '';
        final root = data['workspace_root']?.toString() ?? '';
        return _cleanRoots(<String>[cwd, root]);
      } catch (_) {
        return const <String>[];
      }
    });
  }

  @override
  Future<List<MentionCandidate>> searchFiles(
    String query, {
    bool foldersOnly = false,
  }) async {
    final client = _client;
    if (client == null) return const <MentionCandidate>[];
    final roots = await _resolveRoots();
    // 上游 roots schema 要求 min(1)，空 roots 会被拒为 40001；宁可返回空也不发非法请求。
    if (roots.isEmpty) return const <MentionCandidate>[];
    final body = <String, dynamic>{
      'roots': roots,
      'query': query,
      'limit': 50,
      'stream': false,
    };
    final response = await _postSuggest(client, body);
    final items = _extractList(response);
    final out = <MentionCandidate>[];
    for (final raw in items) {
      if (raw is! Map) continue;
      final map = Map<String, dynamic>.from(raw);
      final path = (map['path'] ?? '').toString();
      if (path.isEmpty) continue;
      final kind = (map['kind'] ?? '').toString();
      final isFolder =
          kind == 'directory' || kind == 'folder' || path.endsWith('/');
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
    final sid = _sessionId;
    List<dynamic> items;
    if (sid != null) {
      try {
        final response = await client.get(
          '/api/v1/sessions/${Uri.encodeComponent(sid)}/skills',
        );
        items = _extractList(response.data);
      } on GatewayApiException catch (error) {
        if (error.httpStatus != 404) rethrow;
        final response = await client.get('/api/v1/skills');
        items = _extractList(response.data);
      }
    } else {
      // /api/v1/skills 不支持 roots/query 参数（严格上游会拒 40001），不带非法参数再本地过滤。
      final response = await client.get('/api/v1/skills');
      items = _extractList(response.data);
    }
    final needle = query.trim().toLowerCase();
    final out = <MentionCandidate>[];
    for (final raw in items) {
      if (raw is! Map) continue;
      final map = Map<String, dynamic>.from(raw);
      if (map['enabled'] == false) continue;
      final name = (map['name'] ?? '').toString().trim();
      if (name.isEmpty) continue;
      final desc = (map['description'] ?? '').toString();
      if (needle.isNotEmpty &&
          !name.toLowerCase().contains(needle) &&
          !desc.toLowerCase().contains(needle)) {
        continue;
      }
      out.add(
        MentionCandidate(
          kind: 'skill',
          name: name,
          path: (map['path'] ?? name).toString(),
          description: desc,
        ),
      );
      if (out.length >= 50) break;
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
        'page_size': 30,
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

  Future<dynamic> _postSuggest(
    HostApiClient client,
    Map<String, dynamic> body,
  ) async {
    try {
      final response = await client.post('/api/v1/fs:suggest', data: body);
      return response.data;
    } on GatewayApiException catch (error) {
      if (error.httpStatus != 404) rethrow;
      final fallback = await client.post('/api/v1/fs::suggest', data: body);
      return fallback.data;
    }
  }

  List<dynamic> _extractList(dynamic data) {
    if (data is List) return data;
    if (data is Map) {
      final map = Map<String, dynamic>.from(data);
      final candidates =
          map['items'] ??
          map['suggestions'] ??
          map['sessions'] ??
          map['skills'];
      if (candidates is List) return candidates;
    }
    return const <dynamic>[];
  }
}
