import 'package:flutter_riverpod/flutter_riverpod.dart';

/// 当前前台正在被用户查看的会话（用于通知抑制与未读消除）。
class SessionViewingState {
  const SessionViewingState({
    this.appForeground = true,
    this.hostId,
    this.sessionId,
  });

  final bool appForeground;
  final String? hostId;
  final String? sessionId;

  /// App 在前台且当前可见会话恰为 `(hostId, sessionId)`。
  bool isViewing(String hostId, String sessionId) {
    final targetHost = hostId.trim();
    final targetSession = sessionId.trim();
    if (!appForeground) return false;
    if (targetHost.isEmpty || targetSession.isEmpty) return false;
    return this.hostId == targetHost && this.sessionId == targetSession;
  }

  @override
  bool operator ==(Object other) {
    return other is SessionViewingState &&
        other.appForeground == appForeground &&
        other.hostId == hostId &&
        other.sessionId == sessionId;
  }

  @override
  int get hashCode => Object.hash(appForeground, hostId, sessionId);

  @override
  String toString() =>
      'SessionViewingState(appForeground: $appForeground, hostId: $hostId, '
      'sessionId: $sessionId)';
}

final focusedSessionProvider =
    NotifierProvider<FocusedSessionNotifier, SessionViewingState>(
      FocusedSessionNotifier.new,
    );

class FocusedSessionNotifier extends Notifier<SessionViewingState> {
  @override
  SessionViewingState build() => const SessionViewingState();

  void setFocusedSession({
    required String? hostId,
    required String? sessionId,
  }) {
    final normalizedHost = (hostId ?? '').trim();
    final normalizedSession = (sessionId ?? '').trim();
    final next = SessionViewingState(
      appForeground: state.appForeground,
      hostId: normalizedSession.isEmpty ? null : normalizedHost,
      sessionId: normalizedSession.isEmpty ? null : normalizedSession,
    );
    if (next == state) return;
    state = next;
  }

  void clearFocusedSession({
    String? expectedHostId,
    String? expectedSessionId,
  }) {
    final expectedSession = (expectedSessionId ?? '').trim();
    if (expectedSession.isNotEmpty) {
      final expectedHost = (expectedHostId ?? '').trim();
      if (state.sessionId != expectedSession || state.hostId != expectedHost) {
        return;
      }
    }
    if (state.hostId == null && state.sessionId == null) return;
    state = SessionViewingState(appForeground: state.appForeground);
  }

  void setAppForeground(bool foreground) {
    if (state.appForeground == foreground) return;
    state = SessionViewingState(
      appForeground: foreground,
      hostId: state.hostId,
      sessionId: state.sessionId,
    );
  }
}
