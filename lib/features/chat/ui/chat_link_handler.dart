import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:kimi_protocol/wire.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../app/di/host_scoped_providers.dart';
import '../../../app/shell/session_navigation.dart';
import '../../../l10n/l10n.dart';
import '../../hosts/state/hosts_providers.dart';
import '../../preview/preview_feature.dart';

/// 聊天内 Markdown 链接的分类结果。
enum ChatLinkKind {
  session,
  file,
  folder,
  skill,
  plugin,
  anchor,
  external,
  unsupported,
}

/// 链接分类后的纯数据描述，不依赖 `BuildContext`，便于单测。
class ChatLinkClassification {
  const ChatLinkClassification({
    required this.kind,
    this.path,
    this.line,
    this.sessionId,
    this.uri,
    this.rawUrl,
  });

  final ChatLinkKind kind;
  final String? path;
  final int? line;
  final String? sessionId;
  final Uri? uri;
  final String? rawUrl;
}

final RegExp _schemePattern = RegExp(r'^([a-zA-Z][a-zA-Z0-9+.-]*):');
final RegExp _fragmentLinePattern = RegExp(r'^L?(\d+)$', caseSensitive: false);

String _safeDecode(String raw) {
  try {
    return Uri.decodeComponent(raw);
  } catch (_) {
    return raw;
  }
}

int? _lineFromFragment(String fragment) {
  final match = _fragmentLinePattern.firstMatch(fragment.trim());
  if (match == null) return null;
  final line = int.tryParse(match.group(1) ?? '');
  return line != null && line > 0 ? line : null;
}

/// 把 Markdown 链接 href 分类为内部文件、会话、外部 URL 等类型。
ChatLinkClassification classifyChatLink(String rawUrl) {
  final raw = rawUrl.trim();
  if (raw.isEmpty) {
    return const ChatLinkClassification(kind: ChatLinkKind.unsupported);
  }
  if (raw.startsWith('#') || raw.startsWith('?')) {
    return ChatLinkClassification(kind: ChatLinkKind.anchor, rawUrl: raw);
  }
  final sessionId = decodeSessionMention(raw);
  if (sessionId != null && sessionId.isNotEmpty) {
    return ChatLinkClassification(
      kind: ChatLinkKind.session,
      sessionId: sessionId,
      rawUrl: raw,
    );
  }
  final mentionKind = classifyMentionHref(raw);
  switch (mentionKind) {
    case MentionKind.skill:
      return ChatLinkClassification(
        kind: ChatLinkKind.skill,
        path: decodeSkillMention(raw).name,
        rawUrl: raw,
      );
    case MentionKind.plugin:
      return ChatLinkClassification(kind: ChatLinkKind.plugin, rawUrl: raw);
    case MentionKind.session:
      final fallback = decodeSessionMention(raw);
      return ChatLinkClassification(
        kind: fallback == null
            ? ChatLinkKind.unsupported
            : ChatLinkKind.session,
        sessionId: fallback,
        rawUrl: raw,
      );
    case MentionKind.file:
      return ChatLinkClassification(
        kind: ChatLinkKind.file,
        path: _safeDecode(mentionActionPath(raw)),
        line: mentionActionLine(raw),
        rawUrl: raw,
      );
    case MentionKind.folder:
      return ChatLinkClassification(
        kind: ChatLinkKind.folder,
        path: _safeDecode(mentionActionPath(raw)),
        rawUrl: raw,
      );
    case null:
      break;
  }
  if (raw.startsWith('//')) {
    return ChatLinkClassification(kind: ChatLinkKind.unsupported, rawUrl: raw);
  }
  final scheme = _schemePattern.firstMatch(raw)?.group(1)?.toLowerCase();
  if (scheme != null) {
    if (scheme == 'http' ||
        scheme == 'https' ||
        scheme == 'mailto' ||
        scheme == 'tel') {
      final uri = Uri.tryParse(raw);
      if (uri == null) {
        return ChatLinkClassification(
          kind: ChatLinkKind.unsupported,
          rawUrl: raw,
        );
      }
      return ChatLinkClassification(
        kind: ChatLinkKind.external,
        uri: uri,
        rawUrl: raw,
      );
    }
    if (scheme == 'file') {
      final uri = Uri.tryParse(raw);
      if (uri == null || uri.path.isEmpty) {
        return ChatLinkClassification(
          kind: ChatLinkKind.unsupported,
          rawUrl: raw,
        );
      }
      return ChatLinkClassification(
        kind: ChatLinkKind.file,
        path: _safeDecode(uri.path),
        line: _lineFromFragment(uri.fragment),
        rawUrl: raw,
      );
    }
    return ChatLinkClassification(kind: ChatLinkKind.unsupported, rawUrl: raw);
  }
  return ChatLinkClassification(kind: ChatLinkKind.unsupported, rawUrl: raw);
}

/// 外部链接启动器；生产调 `url_launcher`，测试用 override 记录 URI。
typedef ChatExternalLinkLauncher = Future<bool> Function(Uri uri);

final chatExternalLinkLauncherProvider = Provider<ChatExternalLinkLauncher>((
  ref,
) {
  return (Uri uri) async {
    try {
      return await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      return false;
    }
  };
});

/// 预览目标打开器；生产 push [PreviewPage]，测试用 override 记录 target。
typedef ChatPreviewTargetOpener = Future<void> Function(
  BuildContext context,
  PreviewTargetModel target,
  String hostId,
);

final chatPreviewTargetOpenerProvider = Provider<ChatPreviewTargetOpener>((
  ref,
) {
  return _openPreviewWithRoute;
});

Future<void> _openPreviewWithRoute(
  BuildContext context,
  PreviewTargetModel target,
  String hostId,
) async {
  if (!context.mounted) return;
  final container = ProviderScope.containerOf(context, listen: false);
  final profile = container.read(hostProfileProvider(hostId));
  final baseUrl = (profile?.preferredBaseUrl ?? '').trim();
  final hostApiClient = container.read(hostApiClientForHostProvider(hostId));
  final api = HttpPreviewApiClient(
    hostApiClient: hostApiClient,
    baseUrl: baseUrl.isEmpty ? null : baseUrl,
  );
  final controller = PreviewSessionController(
    initialTarget: target,
    api: api,
    previewBaseUrl: baseUrl,
  );
  final navigator = Navigator.of(context, rootNavigator: true);
  try {
    await navigator.push<void>(
      PreviewPage.route(
        controller: controller,
        onClose: () {
          if (navigator.mounted) navigator.maybePop();
        },
      ),
    );
  } finally {
    controller.dispose();
    api.close();
  }
}

String? _resolveHostId(BuildContext context, String? hostId) {
  final explicit = hostId?.trim();
  if (explicit != null && explicit.isNotEmpty) {
    try {
      final container = ProviderScope.containerOf(context, listen: false);
      final hosts = container.read(hostsNotifierProvider).hosts;
      if (hosts.isNotEmpty) {
        for (final host in hosts) {
          if (host.hostId == explicit) return host.hostId;
        }
        return null;
      }
    } catch (_) {}
    return explicit;
  }
  try {
    final container = ProviderScope.containerOf(context, listen: false);
    final hosts = container.read(hostsNotifierProvider).hosts;
    if (hosts.isNotEmpty) return hosts.first.hostId;
  } catch (_) {}
  return null;
}

void _showHint(BuildContext context, String message) {
  if (!context.mounted) return;
  final messenger = ScaffoldMessenger.maybeOf(context);
  messenger?.showSnackBar(
    SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
  );
}

/// 处理聊天内 Markdown 链接点击：内部文件走预览，外部链接走系统浏览器。
Future<void> handleChatLinkTap(
  BuildContext context,
  String rawUrl, {
  String? sessionId,
  String? workspaceId,
  String? hostId,
}) async {
  if (!context.mounted) return;
  final l10n = L10n.of(context);
  try {
    final link = classifyChatLink(rawUrl);
    switch (link.kind) {
      case ChatLinkKind.anchor:
        return;
      case ChatLinkKind.skill:
        _showHint(context, l10n.chatLinkSkillHint);
        return;
      case ChatLinkKind.plugin:
      case ChatLinkKind.unsupported:
        _showHint(context, l10n.chatLinkUnsupported);
        return;
      case ChatLinkKind.folder:
        _showHint(context, l10n.chatLinkFolderPreviewUnsupported);
        return;
      case ChatLinkKind.external:
        final uri = link.uri;
        if (uri == null) {
          _showHint(context, l10n.chatLinkUnsupported);
          return;
        }
        final container = ProviderScope.containerOf(context, listen: false);
        final launcher = container.read(chatExternalLinkLauncherProvider);
        final opened = await launcher(uri);
        if (!opened && context.mounted) {
          _showHint(context, l10n.chatLinkOpenFailed);
        }
        return;
      case ChatLinkKind.session:
        final targetSessionId = link.sessionId?.trim() ?? '';
        if (targetSessionId.isEmpty) {
          _showHint(context, l10n.chatLinkUnsupported);
          return;
        }
        if (!context.mounted) return;
        await context.push(
          sessionUri(sessionId: targetSessionId, hostId: hostId).toString(),
        );
        return;
      case ChatLinkKind.file:
        final path = link.path?.trim() ?? '';
        if (path.isEmpty) {
          _showHint(context, l10n.chatLinkCannotLocateFile);
          return;
        }
        final targetSessionId = sessionId?.trim();
        final targetWorkspaceId = workspaceId?.trim();
        final PreviewTargetModel target;
        if (targetSessionId != null && targetSessionId.isNotEmpty) {
          target = PreviewTargets.forSessionFile(
            targetSessionId,
            path,
            line: link.line,
          );
        } else if (targetWorkspaceId != null && targetWorkspaceId.isNotEmpty) {
          target = PreviewTargets.forWorkspaceFile(
            targetWorkspaceId,
            path,
            line: link.line,
          );
        } else {
          _showHint(context, l10n.chatLinkCannotLocateFile);
          return;
        }
        final resolvedHostId = _resolveHostId(context, hostId);
        if (resolvedHostId == null) {
          _showHint(context, l10n.chatLinkCannotLocateFile);
          return;
        }
        if (!context.mounted) return;
        final opener = ProviderScope.containerOf(
          context,
          listen: false,
        ).read(chatPreviewTargetOpenerProvider);
        try {
          await opener(context, target, resolvedHostId);
        } catch (_) {
          if (context.mounted) {
            _showHint(context, l10n.chatLinkPreviewFailed);
          }
        }
        return;
    }
  } catch (_) {
    if (context.mounted) _showHint(context, l10n.chatLinkOpenFailed);
  }
}
