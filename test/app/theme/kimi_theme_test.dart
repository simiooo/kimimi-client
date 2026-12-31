import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/app/theme/kimi_theme.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  group('KimiTokens', () {
    test('light tokens expose non-null distinct palette values', () {
      final tokens = KimiTokens.light();
      expect(tokens.bgCanvas, const Color(0xFFF5F5F5));
      expect(tokens.bgSurface, const Color(0xFFF5F5F5));
      expect(tokens.brand, const Color(0xFF1783FF));
      expect(tokens.brandSoft, const Color(0xFFE8F3FF));
      expect(tokens.success, const Color(0xFF0E7A38));
      expect(tokens.warning, const Color(0xFF96590A));
      expect(tokens.danger, const Color(0xFFC0392B));
      expect(tokens.thinking, const Color(0xFF8250DF));
      expect(tokens.collaboratorColors.length, 8);
      expect(tokens.bgCanvas, isNot(tokens.bgElevated));
      expect(tokens.brand, isNot(tokens.danger));
      expect(tokens.textPrimary, isNot(tokens.textSecondary));
      expect(tokens.radiusSm, 16);
      expect(tokens.radiusPill, 999);
      expect(tokens.space1, 4);
      expect(tokens.space8, 32);
      expect(tokens.fontXs, 12);
      expect(tokens.fontXl, 18);
    });

    test('dark tokens map dark stylesheet variables and differ from light', () {
      final light = KimiTokens.light();
      final dark = KimiTokens.dark();
      expect(dark.bgCanvas, const Color(0xFF121212));
      expect(dark.bgSurface, const Color(0xFF1F1F1F));
      expect(dark.bgElevated, const Color(0xFF1F1F1F));
      expect(dark.brand, const Color(0xFF1A88FF));
      expect(dark.danger, const Color(0xFFF85149));
      expect(dark.collaboratorColors.length, 8);
      expect(dark.bgCanvas, isNot(light.bgCanvas));
      expect(dark.textPrimary, isNot(light.textPrimary));
      expect(dark.toolCardBg, isNot(light.toolCardBg));
    });

    test('copyWith replaces only provided fields', () {
      final base = KimiTokens.light();
      final copy = base.copyWith(brand: const Color(0xFF000000), space4: 20);
      expect(copy.brand, const Color(0xFF000000));
      expect(copy.space4, 20);
      expect(copy.bgCanvas, base.bgCanvas);
      expect(copy.radiusLg, base.radiusLg);
      expect(copy.collaboratorColors, base.collaboratorColors);
    });

    test('lerp interpolates colors and doubles without throwing', () {
      final light = KimiTokens.light();
      final dark = KimiTokens.dark();
      expect(light.lerp(null, 0.5), same(light));
      final mid = light.lerp(dark, 0.5);
      expect(mid.brand, Color.lerp(light.brand, dark.brand, 0.5));
      expect(mid.space4, 16);
      expect(mid.collaboratorColors.length, 8);
      expect(mid.collaboratorColors.first, isNotNull);
      expect(light.lerp(dark, 0).brand, light.brand);
      expect(light.lerp(dark, 1).brand, dark.brand);
      expect(
        light
            .copyWith(fontBase: 20)
            .lerp(dark.copyWith(fontBase: 10), 0.5)
            .fontBase,
        15,
      );
    });

    test('forBrightness returns matching token sets', () {
      expect(
        KimiTokens.forBrightness(Brightness.light).brand,
        KimiTokens.light().brand,
      );
      expect(
        KimiTokens.forBrightness(Brightness.dark).brand,
        KimiTokens.dark().brand,
      );
    });

    testWidgets(
      'KimiTokens.of falls back without throwing when extension missing',
      (tester) async {
        late KimiTokens resolved;
        await tester.pumpWidget(
          MaterialApp(
            home: Builder(
              builder: (context) {
                resolved = KimiTokens.of(context);
                return const SizedBox();
              },
            ),
          ),
        );
        expect(resolved.brand, KimiTokens.light().brand);
      },
    );

    testWidgets('KimiTokens.of reads theme extension from KimiTheme.light', (
      tester,
    ) async {
      late KimiTokens resolved;
      await tester.pumpWidget(
        MaterialApp(
          theme: KimiTheme.light(),
          home: Builder(
            builder: (context) {
              resolved = KimiTokens.of(context);
              return const SizedBox();
            },
          ),
        ),
      );
      expect(resolved.brand, const Color(0xFF1783FF));
      expect(resolved.bgCanvas, const Color(0xFFF5F5F5));
    });
  });

  group('KimiTheme', () {
    test('light and dark ThemeData map tokens into Material 3 components', () {
      final light = KimiTheme.light();
      expect(light.useMaterial3, isTrue);
      expect(light.brightness, Brightness.light);
      expect(light.scaffoldBackgroundColor, KimiTokens.light().bgCanvas);
      expect(light.colorScheme.primary, KimiTokens.light().brand);
      expect(light.extension<KimiTokens>(), isNotNull);
      expect(light.appBarTheme.elevation, 0);
      expect(light.appBarTheme.scrolledUnderElevation, 0);
      expect(light.dividerTheme.thickness, 1);
      expect(light.bottomSheetTheme.showDragHandle, isFalse);
      expect(light.bottomSheetTheme.shape, isA<RoundedSuperellipseBorder>());
      final inputTheme = light.inputDecorationTheme;
      final focused = inputTheme.focusedBorder as OutlineInputBorder;
      expect(focused.borderSide.style, BorderStyle.none);
      final filled = light.filledButtonTheme.style!;
      expect(filled.minimumSize!.resolve({})!.height, greaterThanOrEqualTo(40));
      expect(light.colorScheme.primary, KimiTokens.light().brand);
      expect(light.colorScheme.onPrimary, Colors.white);
      expect(
        light.textTheme.bodyMedium?.fontFamilyFallback,
        contains('PingFang SC'),
      );

      final dark = KimiTheme.dark();
      expect(dark.brightness, Brightness.dark);
      expect(dark.scaffoldBackgroundColor, KimiTokens.dark().bgCanvas);
      expect(dark.colorScheme.surface, KimiTokens.dark().bgElevated);
      expect(
        dark.extension<KimiTokens>()!.bgSurface,
        KimiTokens.dark().bgSurface,
      );
    });

    testWidgets('light theme smoke renders scaffold with tokens', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: KimiTheme.light(),
          home: Scaffold(
            appBar: AppBar(title: const Text('主题测试')),
            body: const Center(child: Text('hello kimi')),
          ),
        ),
      );
      expect(find.text('主题测试'), findsOneWidget);
      expect(find.text('hello kimi'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('dark theme smoke renders scaffold with tokens', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: KimiTheme.dark(),
          darkTheme: KimiTheme.dark(),
          themeMode: ThemeMode.dark,
          home: const Scaffold(body: Center(child: Text('dark ok'))),
        ),
      );
      expect(find.text('dark ok'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('filled button theme renders >= 40dp height', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: KimiTheme.light(),
          home: Scaffold(
            body: Center(
              child: FilledButton(
                key: const ValueKey('primary-button'),
                onPressed: () {},
                child: const Text('主按钮'),
              ),
            ),
          ),
        ),
      );
      expect(
        tester.getSize(find.byKey(const ValueKey('primary-button'))).height,
        greaterThanOrEqualTo(40),
      );
    });
  });
}
