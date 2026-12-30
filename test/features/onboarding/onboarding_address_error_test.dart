import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/features/onboarding/onboarding_feature.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  Future<void> setPhone(WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  testWidgets(
    'incomplete IP shows error UI, no fake preview and disabled connect',
    (tester) async {
      await setPhone(tester);
      await tester.pumpWidget(
        MaterialApp(
          home: OnboardingFlowPage(
            onConnect: (_) async => true,
            addressProbe: (_) async => true,
            pageTransitionDuration: Duration.zero,
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.byKey(const ValueKey('onboarding_start')));
      await tester.pump(const Duration(milliseconds: 100));

      await tester.enterText(
        find.byKey(const ValueKey('onboarding_address_field')),
        '192.168',
      );
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.textContaining('IP 地址没输完整'), findsOneWidget);
      expect(find.textContaining('http://192.168:18800'), findsNothing);
      expect(
        find.byKey(const ValueKey('onboarding_device_preview')),
        findsNothing,
      );
      final btn = tester.widget<FilledButton>(
        find.byKey(const ValueKey('onboarding_primary_action')),
      );
      expect(btn.onPressed, isNull);

      await tester.enterText(
        find.byKey(const ValueKey('onboarding_address_field')),
        '192.168.1.20',
      );
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 100));
        if (find.text('连接正常').evaluate().isNotEmpty) break;
      }
      expect(find.textContaining('IP 地址没输完整'), findsNothing);
      expect(
        find.byKey(const ValueKey('onboarding_device_preview')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('onboarding_preview_badge')),
        findsOneWidget,
      );
      expect(find.text('预览'), findsOneWidget);
      expect(find.text('连接正常'), findsOneWidget);
    },
  );

  testWidgets('unreachable address shows unreachable badge in preview card', (
    tester,
  ) async {
    await setPhone(tester);
    await tester.pumpWidget(
      MaterialApp(
        home: OnboardingFlowPage(
          onConnect: (_) async => true,
          addressProbe: (_) async => false,
          pageTransitionDuration: Duration.zero,
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.byKey(const ValueKey('onboarding_start')));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.enterText(
      find.byKey(const ValueKey('onboarding_address_field')),
      '192.168.1.20',
    );
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      if (find.text('连不上').evaluate().isNotEmpty) break;
    }
    expect(find.text('连不上'), findsWidgets);
    expect(find.text('连接正常'), findsNothing);
  });
}
