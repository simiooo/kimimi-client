import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:kimi_client/app/shell/app_shell.dart';
import 'package:kimi_client/features/notifications/notifications_feature.dart';

Uri sessionUri({
  required String sessionId,
  String? hostId,
  String? workspaceId,
  String? interactionId,
  String? title,
  String? agentId,
  String? projectName,
}) {
  final query = <String, String>{
    if (hostId != null && hostId.trim().isNotEmpty) 'hostId': hostId.trim(),
    if (workspaceId != null && workspaceId.trim().isNotEmpty)
      'workspaceId': workspaceId.trim(),
    if (interactionId != null && interactionId.trim().isNotEmpty)
      'interactionId': interactionId.trim(),
    if (title != null && title.trim().isNotEmpty) 'title': title.trim(),
    if (agentId != null && agentId.trim().isNotEmpty && agentId != 'main')
      'agentId': agentId.trim(),
    if (projectName != null && projectName.trim().isNotEmpty)
      'projectName': projectName.trim(),
  };
  return Uri(
    pathSegments: <String>['session', sessionId],
    queryParameters: query.isEmpty ? null : query,
  );
}

Future<void> openSessionRoute(
  WidgetRef ref,
  BuildContext context, {
  required String sessionId,
  String? hostId,
  String? workspaceId,
  String? interactionId,
  String? title,
  String? agentId,
  String? projectName,
  ShellTab? tab,
}) async {
  if (tab != null) ref.read(shellActiveTabProvider.notifier).select(tab);
  final normalizedHostId = hostId?.trim();
  if (normalizedHostId != null && normalizedHostId.isNotEmpty) {
    try {
      ref
          .read(notificationsControllerProvider.notifier)
          .markSessionRead(normalizedHostId, sessionId);
    } catch (_) {}
  }
  final uri = sessionUri(
    sessionId: sessionId,
    hostId: normalizedHostId,
    workspaceId: workspaceId,
    interactionId: interactionId,
    title: title,
    agentId: agentId,
    projectName: projectName,
  );
  await context.push(uri.toString());
}
