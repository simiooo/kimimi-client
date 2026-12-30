import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/app/theme/kimi_theme.dart';
import 'package:kimi_client/features/onboarding/onboarding_feature.dart';
import 'package:kimi_client/l10n/l10n.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('onboarding renders English copy across all three acts', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        theme: KimiTheme.light(),
        locale: const Locale('en'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        home: MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: OnboardingFlowPage(onConnect: (_) async => true),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('Ideas, continued'), findsOneWidget);
    expect(find.text('Connect to your computer anytime'), findsOneWidget);
    expect(find.text('Start'), findsOneWidget);
    expect(find.text('Skip'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('onboarding_start')));
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('How do you want to connect?'), findsOneWidget);
    expect(find.text('Scan QR code'), findsOneWidget);
    expect(find.text('Paste link'), findsOneWidget);
    expect(find.text('Enter manually'), findsOneWidget);
    expect(find.text('Next'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('onboarding_next')));
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('Connect to your computer'), findsOneWidget);
    expect(find.text('Scan'), findsOneWidget);
    expect(find.text('Paste invite'), findsOneWidget);
    expect(find.text('Enter manually'), findsOneWidget);
    expect(
      find.text('Computer address, e.g. 192.168.1.8:18800'),
      findsOneWidget,
    );

    await tester.enterText(
      find.byKey(const ValueKey('onboarding_address_field')),
      '192.168.1.8:18800',
    );
    await tester.pump(const Duration(milliseconds: 200));
    expect(
      find.byKey(const ValueKey('onboarding_device_preview')),
      findsOneWidget,
    );
    expect(find.text('My computer'), findsOneWidget);
    expect(find.text('Connect'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
