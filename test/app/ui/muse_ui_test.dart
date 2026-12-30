import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/app/theme/kimi_theme.dart';
import 'package:kimi_client/app/ui/muse_ui.dart';
import 'package:kimi_client/l10n/l10n.dart';
import 'package:material_ui/material_ui.dart';

Widget _wrap(Widget child, {Locale locale = const Locale('zh')}) {
  return MaterialApp(
    theme: KimiTheme.light(),
    locale: locale,
    supportedLocales: AppLocalizations.supportedLocales,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    home: child,
  );
}

void main() {
  group('formatRelativeElapsed', () {
    final now = DateTime(2026, 12, 30, 15, 0, 0);
    final l10n = L10n.forCode('zh');

    test('按经过时间输出刚刚/分钟/小时/昨天/天/日期', () {
      expect(
        formatRelativeElapsed(
          now.millisecondsSinceEpoch - 20 * 1000,
          l10n,
          now: now,
        ),
        '刚刚',
      );
      expect(
        formatRelativeElapsed(
          now.millisecondsSinceEpoch - 5 * 60 * 1000,
          l10n,
          now: now,
        ),
        '5 分钟前',
      );
      expect(
        formatRelativeElapsed(
          now.millisecondsSinceEpoch - 3 * 3600 * 1000,
          l10n,
          now: now,
        ),
        '3 小时前',
      );
      expect(
        formatRelativeElapsed(
          now.millisecondsSinceEpoch - 30 * 3600 * 1000,
          l10n,
          now: now,
        ),
        '昨天',
      );
      expect(
        formatRelativeElapsed(
          now.millisecondsSinceEpoch - 3 * 86400 * 1000,
          l10n,
          now: now,
        ),
        '3 天前',
      );
      final old = DateTime(2026, 12, 1);
      expect(
        formatRelativeElapsed(old.millisecondsSinceEpoch, l10n, now: now),
        '12月1日',
      );
      expect(formatRelativeElapsed(0, l10n, now: now), '');
    });
  });

  testWidgets('MuseScaffold 无 AppBar 标题且悬浮返回按钮可点击', (tester) async {
    await tester.pumpWidget(
      _wrap(
        Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => MuseScaffold(
                    child: ListView(
                      key: const ValueKey('muse-list'),
                      children: const [Text('内容项')],
                    ),
                    headerActions: [
                      MusePlainIconButton(
                        key: const ValueKey('act'),
                        icon: Icons.add,
                        onPressed: () {},
                      ),
                    ],
                  ),
                ),
              ),
              child: const Text('打开'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('打开'));
    await tester.pumpAndSettle();

    expect(find.byType(AppBar), findsNothing);
    expect(find.byType(BackButton), findsOneWidget);
    final listTop = tester
        .getTopLeft(find.byKey(const ValueKey('muse-list')))
        .dy;
    final backBottom = tester.getBottomLeft(find.byType(BackButton)).dy;
    expect(listTop, greaterThanOrEqualTo(backBottom));

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text('打开'), findsOneWidget);
  });

  testWidgets('MuseGroupCard 与 MuseMenuRow 无边框超大圆角且回调可触发', (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      _wrap(
        Scaffold(
          body: Center(
            child: MuseGroupCard(
              child: MuseMenuRow(
                key: const ValueKey('row'),
                icon: Icons.archive_outlined,
                title: '已归档',
                onTap: () => taps++,
              ),
            ),
          ),
        ),
      ),
    );
    final material = tester.widget<Material>(
      find
          .descendant(
            of: find.byType(MuseGroupCard),
            matching: find.byType(Material),
          )
          .first,
    );
    expect(material.shape, isA<RoundedSuperellipseBorder>());
    final shape = material.shape! as RoundedSuperellipseBorder;
    expect(shape.side.style, BorderStyle.none);
    expect(
      (shape.borderRadius as BorderRadius).topLeft.x,
      greaterThanOrEqualTo(28),
    );
    await tester.tap(find.byKey(const ValueKey('row')));
    expect(taps, 1);
  });
}
