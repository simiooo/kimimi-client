import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_protocol/kimi_protocol.dart';
import 'package:kimi_client/app/di/host_runtime.dart';
import 'package:kimi_client/app/di/host_session_hub.dart';
import 'package:kimi_client/core/connection/gateway_socket.dart';
import 'package:kimi_client/core/db/database.dart';

void main() {
  group('buildGatewayWsUri', () {
    test('converts schemes and normalizes /api/v1/ws path', () {
      expect(
        buildGatewayWsUri('http://192.168.1.5:18800').toString(),
        'ws://192.168.1.5:18800/api/v1/ws',
      );
      expect(
        buildGatewayWsUri('https://gw.example.com/').toString(),
        'wss://gw.example.com/api/v1/ws',
      );
      expect(
        buildGatewayWsUri('http://host:18800/prefix/').toString(),
        'ws://host:18800/prefix/api/v1/ws',
      );
      expect(
        buildGatewayWsUri('http://host:18800/api/v1').toString(),
        'ws://host:18800/api/v1/ws',
      );
      expect(
        buildGatewayWsUri('ws://host:18800/api/v1/ws').toString(),
        'ws://host:18800/api/v1/ws',
      );
    });
  });

  group('HostRuntimeManager', () {
    test('direct mode runtime has command adapter and manager reuse/dispose never closes db', () async {
      final db = AppDatabase(NativeDatabase.memory());
      final mgr = HostRuntimeManager(
        db: db,
        hub: HostSessionHub(db: db),
      );
      const cfg = HostRuntimeConfig(
        hostId: 'h1',
        mode: 'direct',
        baseUrl: 'http://127.0.0.1:1',
        ownerUserKey: 'u1',
      );
      final r1 = await mgr.acquire(config: cfg);
      final r1again = await mgr.acquire(config: cfg);
      expect(identical(r1, r1again), isTrue);
      expect(r1.socket, isNull);
      expect(r1.syncEngine, isNull);
      expect(r1.commandPort, isA<DirectKapCommandAdapter>());

      const cfgOtherUser = HostRuntimeConfig(
        hostId: 'h1',
        mode: 'direct',
        baseUrl: 'http://127.0.0.1:1',
        ownerUserKey: 'u2',
      );
      final r2 = await mgr.acquire(config: cfgOtherUser);
      expect(identical(r1, r2), isFalse);
      expect(r2.config.ownerUserKey, 'u2');

      await mgr.remove('h1');
      expect(mgr.runtimeFor('h1'), isNull);

      await mgr.dispose();
      await mgr.dispose();
      await db.customSelect('SELECT 1').get();
      await db.close();
    });

    test('gateway mode runtime constructs socket and sync engine and disposes cleanly without network start', () async {
      final db = AppDatabase(NativeDatabase.memory());
      final hub = HostSessionHub(db: db);
      const cfg = HostRuntimeConfig(
        hostId: 'hg',
        mode: 'gateway',
        baseUrl: 'ws://127.0.0.1:9',
        ownerUserKey: 'u1',
      );
      final rt = HostRuntime(
        config: cfg,
        hub: hub,
        db: db,
        socketFactory: (url) => GatewaySocket(
          urlBuilder: () => Uri.parse('ws://127.0.0.1:9/api/v1/ws'),
          listenConnectivity: false,
        ),
      );
      expect(rt.socket, isNotNull);
      expect(rt.syncEngine, isNotNull);
      expect(rt.commandPort, isA<GatewayCommandAdapter>());
      await rt.dispose();
      hub.dispose();
      await db.customSelect('SELECT 1').get();
      await db.close();
    });
  });
}
