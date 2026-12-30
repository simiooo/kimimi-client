import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/features/hosts/domain/host_auth_connection_status.dart';
import 'package:kimi_client/l10n/l10n.dart';

void main() {
  group('resolveHostAuthConnectionState', () {
    test('未连接优先，无论认证标记如何都返回 disconnected', () {
      expect(
        resolveHostAuthConnectionState(connected: false, authenticated: false),
        HostAuthConnectionState.disconnected,
      );
      expect(
        resolveHostAuthConnectionState(connected: false, authenticated: true),
        HostAuthConnectionState.disconnected,
      );
    });

    test('已连接未认证', () {
      expect(
        resolveHostAuthConnectionState(connected: true, authenticated: false),
        HostAuthConnectionState.connectedUnauthenticated,
      );
    });

    test('已连接已认证', () {
      expect(
        resolveHostAuthConnectionState(connected: true, authenticated: true),
        HostAuthConnectionState.connectedAuthenticated,
      );
    });
  });

  group('hostAuthConnectionLabel', () {
    test('中文三态文案', () {
      final l10n = L10n.forCode('zh');
      expect(
        hostAuthConnectionLabel(HostAuthConnectionState.disconnected, l10n),
        '未连接',
      );
      expect(
        hostAuthConnectionLabel(
          HostAuthConnectionState.connectedUnauthenticated,
          l10n,
        ),
        '已连接 · 未认证',
      );
      expect(
        hostAuthConnectionLabel(
          HostAuthConnectionState.connectedAuthenticated,
          l10n,
        ),
        '已连接 · 已认证',
      );
    });

    test('英文三态文案', () {
      final l10n = L10n.forCode('en');
      expect(
        hostAuthConnectionLabel(HostAuthConnectionState.disconnected, l10n),
        'Disconnected',
      );
      expect(
        hostAuthConnectionLabel(
          HostAuthConnectionState.connectedUnauthenticated,
          l10n,
        ),
        'Connected · Not signed in',
      );
      expect(
        hostAuthConnectionLabel(
          HostAuthConnectionState.connectedAuthenticated,
          l10n,
        ),
        'Connected · Signed in',
      );
    });
  });
}
