import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/app/theme/kimi_theme.dart';
import 'package:material_ui/material_ui.dart';

double _contrastRatio(Color fg, Color bg) {
  final l1 = fg.computeLuminance();
  final l2 = bg.computeLuminance();
  final lighter = l1 > l2 ? l1 : l2;
  final darker = l1 > l2 ? l2 : l1;
  return (lighter + 0.05) / (darker + 0.05);
}

Future<({Color bg, Color fg})> _buttonColors(
  WidgetTester tester,
  String key,
) async {
  final button = find.byKey(ValueKey(key));
  final material = find
      .descendant(of: button, matching: find.byType(Material))
      .first;
  final bg = tester.widget<Material>(material).color!;
  final text = find.descendant(of: button, matching: find.byType(Text)).first;
  final fg = DefaultTextStyle.of(tester.element(text)).style.color!;
  return (bg: bg, fg: fg);
}

void main() {
  for (final entry in <String, ThemeData>{
    'light': KimiTheme.light(),
    'dark': KimiTheme.dark(),
  }.entries) {
    testWidgets('${entry.key} 主题下实心、tonal 与自定义前景按钮对比度配对正确', (tester) async {
      final theme = entry.value;
      final tokens = theme.extension<KimiTokens>()!;
      final scheme = theme.colorScheme;

      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: Scaffold(
            body: Column(
              children: [
                FilledButton(
                  key: const Key('btn-filled'),
                  onPressed: () {},
                  child: const Text('实心按钮'),
                ),
                FilledButton.tonal(
                  key: const Key('btn-tonal'),
                  onPressed: () {},
                  child: const Text('浅底按钮'),
                ),
                FilledButton.tonalIcon(
                  key: const Key('btn-tonal-icon'),
                  onPressed: () {},
                  style: FilledButton.styleFrom(
                    foregroundColor: tokens.textPrimary,
                  ),
                  icon: const Icon(Icons.close_rounded),
                  label: const Text('关闭模式'),
                ),
                ElevatedButton(
                  key: const Key('btn-elevated'),
                  onPressed: () {},
                  child: const Text('凸起按钮'),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pump();

      final filled = await _buttonColors(tester, 'btn-filled');
      expect(filled.bg, scheme.primary);
      expect(filled.fg, scheme.onPrimary);
      expect(_contrastRatio(filled.fg, filled.bg), greaterThanOrEqualTo(3.0));

      for (final key in <String>['btn-tonal', 'btn-tonal-icon']) {
        final tonal = await _buttonColors(tester, key);
        expect(tonal.bg, isNot(tokens.brand));
        expect(tonal.bg, scheme.secondaryContainer);
        expect(tonal.fg, scheme.onSecondaryContainer);
        expect(_contrastRatio(tonal.fg, tonal.bg), greaterThanOrEqualTo(4.5));
      }

      final elevated = await _buttonColors(tester, 'btn-elevated');
      expect(
        _contrastRatio(elevated.fg, elevated.bg),
        greaterThanOrEqualTo(4.5),
      );
    });
  }
}
