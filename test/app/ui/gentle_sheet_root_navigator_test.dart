import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:kimi_client/app/theme/kimi_theme.dart';
import 'package:kimi_client/app/ui/gentle_sheet.dart';
import 'package:kimi_client/l10n/l10n.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('ShellRoute 内打开的 GentleSheet 与遮罩盖在壳层悬浮工具栏之上', (tester) async {
    var toolbarTaps = 0;
    final router = GoRouter(
      initialLocation: '/tab1',
      routes: <RouteBase>[
        ShellRoute(
          builder: (context, state, child) => Scaffold(
            extendBody: true,
            body: Stack(
              children: <Widget>[
                Positioned.fill(child: child),
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 12,
                  child: Center(
                    child: Material(
                      key: const ValueKey('shell-floating-toolbar'),
                      color: Colors.white,
                      shape: const StadiumBorder(),
                      child: SizedBox(
                        width: 240,
                        height: 56,
                        child: InkWell(
                          onTap: () => toolbarTaps++,
                          child: const Center(child: Text('Tab')),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          routes: <RouteBase>[
            GoRoute(
              path: '/tab1',
              builder: (context, state) => Center(
                child: ElevatedButton(
                  key: const ValueKey('open-gentle-sheet'),
                  onPressed: () => showGentleSheet<void>(
                    context,
                    titleRow: const Text('菜单标题'),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: const <Widget>[
                        SizedBox(height: 120),
                        ListTile(title: Text('底部菜单项')),
                      ],
                    ),
                  ),
                  child: const Text('打开菜单'),
                ),
              ),
            ),
          ],
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      MaterialApp.router(
        theme: KimiTheme.light(),
        routerConfig: router,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('open-gentle-sheet')));
    await tester.pumpAndSettle();

    final sheetButton = find.text('底部菜单项');
    expect(sheetButton, findsOneWidget);
    final toolbarCenter = tester.getCenter(
      find.byKey(const ValueKey('shell-floating-toolbar')),
    );

    await tester.tapAt(toolbarCenter);
    await tester.pumpAndSettle();
    expect(toolbarTaps, 0);
    expect(find.text('底部菜单项'), findsOneWidget);

    await tester.tapAt(const Offset(12, 24));
    await tester.pumpAndSettle();
    expect(toolbarTaps, 0);
    expect(find.text('底部菜单项'), findsNothing);
  });
}
