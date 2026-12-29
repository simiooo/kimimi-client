import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/features/hosts/domain/host_address_selector.dart';
import 'package:kimi_client/features/hosts/domain/host_models.dart';

HostProbeResult okProbe({
  int latencyMs = 20,
  String? instanceId = 'gw-1',
  bool isGateway = true,
}) {
  return HostProbeResult(
    reachable: true,
    isGateway: isGateway,
    gatewayInstanceId: instanceId,
    latencyMs: latencyMs,
  );
}

HostProbeResult downProbe(String message) =>
    HostProbeResult.unreachable(message);

void main() {
  const lan = 'http://192.168.31.47:18800';
  const pub = 'https://home.example.com';
  const selector = HostAddressSelector();

  group('HostAddressSelector.selectBestAddress', () {
    test('prefers LAN when both reachable with comparable latency', () {
      final selection = selector.selectBestAddress(
        lanUrl: lan,
        publicUrl: pub,
        currentUrl: null,
        lanProbe: okProbe(latencyMs: 25),
        publicProbe: okProbe(latencyMs: 40),
        nowMs: 1000,
      );
      expect(selection.mismatch, isFalse);
      expect(selection.url, lan);
      expect(selection.kind, HostAddressKind.lan);
      expect(selection.latencyMs, 25);
    });

    test(
      'LAN down switches to public immediately even inside dwell window',
      () {
        final selection = selector.selectBestAddress(
          lanUrl: lan,
          publicUrl: pub,
          currentUrl: lan,
          lanProbe: downProbe('timeout'),
          publicProbe: okProbe(latencyMs: 80),
          nowMs: 5000,
          lastSwitchAtMs: 4900,
        );
        expect(selection.url, pub);
        expect(selection.kind, HostAddressKind.public);
        expect(selection.switched, isTrue);
      },
    );

    test(
      'stays on current address within 30s dwell even if other RTT better',
      () {
        final selection = selector.selectBestAddress(
          lanUrl: lan,
          publicUrl: pub,
          currentUrl: lan,
          lanProbe: okProbe(latencyMs: 120),
          publicProbe: okProbe(latencyMs: 20),
          nowMs: 10000,
          lastSwitchAtMs: 1000,
        );
        // 9s < 30s 驻留期，保持 LAN。
        expect(selection.url, lan);
        expect(selection.kind, HostAddressKind.lan);
        expect(selection.switched, isFalse);
      },
    );

    test('switches to faster route after dwell window has elapsed', () {
      final selection = selector.selectBestAddress(
        lanUrl: lan,
        publicUrl: pub,
        currentUrl: lan,
        lanProbe: okProbe(latencyMs: 120),
        publicProbe: okProbe(latencyMs: 20),
        nowMs: 40000,
        lastSwitchAtMs: 1000,
      );
      // 39s >= 30s，且公网显著更快（超过 LAN 30ms 加成）。
      expect(selection.url, pub);
      expect(selection.kind, HostAddressKind.public);
      expect(selection.switched, isTrue);
    });

    test('LAN bonus keeps LAN preferred when latency gap is small', () {
      final selection = selector.selectBestAddress(
        lanUrl: lan,
        publicUrl: pub,
        currentUrl: null,
        lanProbe: okProbe(latencyMs: 60),
        publicProbe: okProbe(latencyMs: 40),
        nowMs: 1000,
      );
      expect(selection.url, lan);
      expect(selection.kind, HostAddressKind.lan);
    });

    test('returns no address when both are unreachable', () {
      final selection = selector.selectBestAddress(
        lanUrl: lan,
        publicUrl: pub,
        currentUrl: pub,
        lanProbe: downProbe('lan down'),
        publicProbe: downProbe('pub down'),
        nowMs: 1000,
      );
      expect(selection.hasAddress, isFalse);
      expect(selection.url, isNull);
      expect(selection.kind, isNull);
      expect(selection.switched, isTrue);
    });

    test('single public address works when LAN is not configured', () {
      final selection = selector.selectBestAddress(
        lanUrl: null,
        publicUrl: pub,
        currentUrl: null,
        lanProbe: null,
        publicProbe: okProbe(latencyMs: 35),
        nowMs: 1000,
      );
      expect(selection.url, pub);
      expect(selection.kind, HostAddressKind.public);
    });

    test('mismatched gatewayInstanceId returns mismatch marker and no url', () {
      final selection = selector.selectBestAddress(
        lanUrl: lan,
        publicUrl: pub,
        currentUrl: lan,
        lanProbe: okProbe(instanceId: 'gw-home'),
        publicProbe: okProbe(instanceId: 'gw-office'),
        nowMs: 1000,
      );
      expect(selection.mismatch, isTrue);
      expect(selection.hasAddress, isFalse);
      expect(selection.url, isNull);
      expect(selection.errorMessage, contains('不同的网关实例'));
    });

    test('same gatewayInstanceId passes validation', () {
      expect(
        () => validateDualAddresses(
          lanProbe: okProbe(instanceId: 'gw-same'),
          publicProbe: okProbe(instanceId: 'gw-same'),
        ),
        returnsNormally,
      );
    });

    test('missing instanceId on one side does not trigger mismatch', () {
      expect(
        () => validateDualAddresses(
          lanProbe: okProbe(instanceId: 'gw-same'),
          publicProbe: okProbe(instanceId: null, isGateway: false),
        ),
        returnsNormally,
      );
      expect(
        () => validateDualAddresses(
          lanProbe: downProbe('down'),
          publicProbe: okProbe(instanceId: 'gw-other'),
        ),
        returnsNormally,
      );
    });

    test('validateDualAddresses throws DualAddressMismatchException', () {
      expect(
        () => validateDualAddresses(
          lanProbe: okProbe(instanceId: 'a'),
          publicProbe: okProbe(instanceId: 'b'),
        ),
        throwsA(isA<DualAddressMismatchException>()),
      );
    });

    test('custom dwell duration is respected', () {
      const custom = HostAddressSelector(
        minDwellDuration: Duration(seconds: 5),
      );
      final selection = custom.selectBestAddress(
        lanUrl: lan,
        publicUrl: pub,
        currentUrl: lan,
        lanProbe: okProbe(latencyMs: 120),
        publicProbe: okProbe(latencyMs: 20),
        nowMs: 1000 + 5001,
        lastSwitchAtMs: 1000,
      );
      expect(selection.url, pub);
    });
  });
}
