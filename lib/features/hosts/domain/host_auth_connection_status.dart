import 'package:kimi_client/l10n/l10n.dart';

enum HostAuthConnectionState {
  disconnected,
  connectedUnauthenticated,
  connectedAuthenticated,
}

String hostAuthConnectionLabel(
  HostAuthConnectionState state,
  AppLocalizations l10n,
) {
  switch (state) {
    case HostAuthConnectionState.disconnected:
      return l10n.hostStatusDisconnected;
    case HostAuthConnectionState.connectedUnauthenticated:
      return l10n.hostStatusConnectedUnauthenticated;
    case HostAuthConnectionState.connectedAuthenticated:
      return l10n.hostStatusConnectedAuthenticated;
  }
}

HostAuthConnectionState resolveHostAuthConnectionState({
  required bool connected,
  required bool authenticated,
}) {
  if (!connected) return HostAuthConnectionState.disconnected;
  if (!authenticated) return HostAuthConnectionState.connectedUnauthenticated;
  return HostAuthConnectionState.connectedAuthenticated;
}
