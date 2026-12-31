import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:kimi_client/app/ui/gentle_sheet.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  Future<GoRouter> pumpRouter(WidgetTester tester) async {
    final router = GoRouter(
      initialLocation: '/one',
      routes: <RouteBase>[
        ShellRoute(
          builder: (context, state, shellChild) => Scaffold(body: shellChild),
          routes: <RouteBase>[
            GoRoute(
              path: '/one',
              builder: (context, state) => Builder(
                builder: (ctx) => TextButton(
                  onPressed: () => context.push('/two'),
                  child: const Text('to-two'),
                ),
              ),
            ),
            GoRoute(
              path: '/two',
              builder: (context, state) => Builder(
                builder: (ctx) => Column(
                  children: [
                    const Text('page-two-marker'),
                    TextButton(
                      onPressed: () => showGentleSheet<void>(
                        ctx,
                        child: Builder(
                          builder: (sctx) => Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Text('root-sheet-marker'),
                              TextButton(
                                onPressed: () => context.pop(),
                                child: const Text('sheet-go-pop'),
                              ),
                              TextButton(
                                onPressed: () => context.push('/three'),
                                child: const Text('sheet-go-push'),
                              ),
                            ],
                          ),
                        ),
                      ),
                      child: const Text('open-sheet'),
                    ),
                  ],
                ),
              ),
            ),
            GoRoute(
              path: '/three',
              builder: (context, state) =>
                  const Scaffold(body: Text('page-three-marker')),
            ),
          ],
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    for (var i = 0; i < 15; i++) {
      await tester.pump(const Duration(milliseconds: 30));
    }
    return router;
  }

  testWidgets('内层栈有两页时，根 sheet 内调用 go_router context.pop() 弹的是谁', (
    tester,
  ) async {
    final router = await pumpRouter(tester);
    await tester.tap(find.text('to-two'));
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 30));
    }
    expect(router.state.uri.path, '/two');

    await tester.tap(find.text('open-sheet'));
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 30));
    }
    expect(find.text('root-sheet-marker'), findsOneWidget);

    await tester.tap(find.text('sheet-go-pop'));
    for (var i = 0; i < 25; i++) {
      await tester.pump(const Duration(milliseconds: 30));
    }
    // ignore: avoid_print
    print(
      'AFTER_GO_POP uri=${router.state.uri.path} sheet=${find.text('root-sheet-marker').evaluate().length} page2=${find.text('page-two-marker').evaluate().length}',
    );
  });

  testWidgets('根 sheet 内 context.push 新页后再按系统返回的顺序', (tester) async {
    final router = await pumpRouter(tester);
    await tester.tap(find.text('to-two'));
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 30));
    }
    await tester.tap(find.text('open-sheet'));
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 30));
    }

    await tester.tap(find.text('sheet-go-push'));
    for (var i = 0; i < 25; i++) {
      await tester.pump(const Duration(milliseconds: 30));
    }
    // ignore: avoid_print
    print(
      'AFTER_PUSH uri=${router.state.uri.path} sheet=${find.text('root-sheet-marker').evaluate().length} p3=${find.text('page-three-marker').evaluate().length}',
    );

    await tester.binding.handlePopRoute();
    for (var i = 0; i < 25; i++) {
      await tester.pump(const Duration(milliseconds: 30));
    }
    // ignore: avoid_print
    print(
      'AFTER_BACK uri=${router.state.uri.path} sheet=${find.text('root-sheet-marker').evaluate().length} p3=${find.text('page-three-marker').evaluate().length}',
    );
  });
}
