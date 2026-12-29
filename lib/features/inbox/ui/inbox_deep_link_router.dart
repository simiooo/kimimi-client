/// 深链路由小类：校验已知主机后分发到会话跳转或错误回调。
library;

import '../domain/inbox_deep_link.dart';

class InboxDeepLinkRouter {
  InboxDeepLinkRouter({
    required this.knownHostIds,
    required this.onOpenSession,
    this.onOpenDeepLink,
    this.onUnknownHost,
    this.onInvalid,
    this.allowedSchemes = const <String>[inboxDeepLinkScheme],
  });

  /// 本机已添加的主机 ID 列表（白名单）。
  final Iterable<String> knownHostIds;

  final void Function(InboxOpenSessionIntent intent) onOpenSession;
  final void Function(DeepLinkParseResult result)? onOpenDeepLink;
  final void Function(DeepLinkParseResult result)? onUnknownHost;
  final void Function(DeepLinkParseResult result)? onInvalid;
  final Iterable<String> allowedSchemes;

  DeepLinkParseResult route(String rawLink) {
    final result = parseSessionDeepLinkDetailed(
      rawLink,
      knownHostIds: knownHostIds,
      allowedSchemes: allowedSchemes,
    );
    onOpenDeepLink?.call(result);
    if (result.isOk) {
      onOpenSession(result.deepLink!.toIntent());
    } else if (result.isUnknownHost) {
      onUnknownHost?.call(result);
    } else {
      onInvalid?.call(result);
    }
    return result;
  }
}
