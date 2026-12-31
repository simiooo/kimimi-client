import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/core/api/exceptions.dart';
import 'package:kimi_client/core/api/models.dart';
import 'package:kimi_client/features/settings/presentation/admin_update_card.dart';
import 'package:material_ui/material_ui.dart';

import 'fake_admin_gateway_api.dart';
import 'settings_test_support.dart';

Future<void> pumpCard(
  WidgetTester tester,
  FakeAdminGatewayApi api, {
  VoidCallback? onUpdated,
}) async {
  setTestSurface(tester, const Size(420, 900));
  await tester.pumpWidget(
    buildTestApp(
      Scaffold(
        body: SingleChildScrollView(
          child: AdminUpdateCard(
            api: api,
            onUpdated: onUpdated,
            pollInterval: const Duration(milliseconds: 40),
            pollTimeout: const Duration(seconds: 30),
          ),
        ),
      ),
    ),
  );
  await pumpFrames(tester, frames: 4);
}

void main() {
  testWidgets(
    'check, confirm and update succeeds across restart network drop',
    (tester) async {
      var updatedCount = 0;
      final fake = FakeAdminGatewayApi()
        ..checkSelfUpdateResponse = <String, dynamic>{
          'current_version': '0.2.0-alpha.12',
          'latest_version': '0.2.0-alpha.13',
          'update_available': true,
          'platform_supported': true,
        }
        ..applySelfUpdateResponse = <String, dynamic>{
          'supervised': true,
          'current_version': '0.2.0-alpha.12',
          'state': 'queued',
          'started_at_ms': 1000,
        };
      await pumpCard(tester, fake, onUpdated: () => updatedCount++);
      fake.selfUpdateStatusScript.addAll(<Object>[
        GatewayApiException(ApiError.network(msg: 'connection reset')),
        <String, dynamic>{
          'supervised': true,
          'current_version': '0.2.0-alpha.13',
          'state': 'applying',
          'started_at_ms': 1000,
        },
        <String, dynamic>{
          'supervised': true,
          'current_version': '0.2.0-alpha.13',
          'state': 'succeeded',
          'started_at_ms': 1000,
        },
      ]);

      await tapVisible(
        tester,
        find.byKey(const ValueKey('admin-update-check-button')),
      );
      await pumpFrames(tester, frames: 4);
      expect(find.text('发现新版本 0.2.0-alpha.13'), findsOneWidget);

      await tapVisible(
        tester,
        find.byKey(const ValueKey('admin-update-apply-button')),
      );
      expect(find.text('更新电脑端后台服务'), findsOneWidget);
      await tester.tap(
        find.byKey(const ValueKey('admin-update-confirm-button')),
      );
      await pumpFrames(
        tester,
        frames: 20,
        step: const Duration(milliseconds: 50),
      );

      expect(find.text('已更新到 0.2.0-alpha.13'), findsOneWidget);
      expect(updatedCount, 1);
      expect(tester.takeException(), isNull);
      await disposeTree(tester);
    },
  );

  testWidgets('rollback shows restored version without throwing', (
    tester,
  ) async {
    final fake = FakeAdminGatewayApi()
      ..checkSelfUpdateResponse = <String, dynamic>{
        'current_version': '0.2.0-alpha.12',
        'latest_version': '0.2.0-alpha.13',
        'update_available': true,
        'platform_supported': true,
      }
      ..applySelfUpdateResponse = <String, dynamic>{
        'supervised': true,
        'current_version': '0.2.0-alpha.12',
        'state': 'queued',
        'started_at_ms': 1000,
      };
    await pumpCard(tester, fake);
    fake.selfUpdateStatusScript.add(<String, dynamic>{
      'supervised': true,
      'current_version': '0.2.0-alpha.12',
      'from_version': '0.2.0-alpha.12',
      'to_version': '0.2.0-alpha.13',
      'state': 'rolled_back',
      'detail': 'health check failed',
      'started_at_ms': 1000,
    });
    await tapVisible(
      tester,
      find.byKey(const ValueKey('admin-update-check-button')),
    );
    await pumpFrames(tester, frames: 3);
    await tapVisible(
      tester,
      find.byKey(const ValueKey('admin-update-apply-button')),
    );
    await tester.tap(find.byKey(const ValueKey('admin-update-confirm-button')));
    await pumpFrames(
      tester,
      frames: 10,
      step: const Duration(milliseconds: 50),
    );

    expect(find.text('新版本启动异常，已自动恢复原版本 0.2.0-alpha.12'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await disposeTree(tester);
  });

  testWidgets('unsupervised status shows command hint and hides check button', (
    tester,
  ) async {
    final fake = FakeAdminGatewayApi()
      ..selfUpdateStatusResponse = <String, dynamic>{
        'supervised': false,
        'current_version': '0.2.0-alpha.13',
        'state': 'idle',
      };
    await pumpCard(tester, fake);

    expect(find.text('未开启托管更新模式'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('admin-update-supervised-hint')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('admin-update-check-button')),
      findsNothing,
    );
    expect(tester.takeException(), isNull);
    await disposeTree(tester);
  });

  testWidgets('already applying status on open resumes polling automatically', (
    tester,
  ) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    final fake = FakeAdminGatewayApi()
      ..selfUpdateStatusResponse = <String, dynamic>{
        'supervised': true,
        'current_version': '0.2.0-alpha.12',
        'state': 'applying',
        'started_at_ms': now - 1000,
        'updated_at_ms': now,
      };
    fake.selfUpdateStatusScript.add(<String, dynamic>{
      'supervised': true,
      'current_version': '0.2.0-alpha.13',
      'state': 'succeeded',
      'started_at_ms': now - 1000,
      'updated_at_ms': now + 2000,
    });

    await pumpCard(tester, fake);
    expect(
      fake.applySelfUpdateBodies,
      isEmpty,
      reason: 'resumed polling must not issue a new apply',
    );
    await pumpFrames(
      tester,
      frames: 12,
      step: const Duration(milliseconds: 50),
    );

    expect(find.text('已更新到 0.2.0-alpha.13'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await disposeTree(tester);
  });
}
