import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:kimi_client/app/ui/gentle_sheet.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  Future<GoRouter> pumpRouter(WidgetTester tester, Widget child) async {
    final router = GoRouter(
      initialLocation: '/detail',
      routes: <RouteBase>[
        ShellRoute(
          builder: (context, state, shellChild) => Scaffold(body: shellChild),
          routes: <RouteBase>[
            GoRoute(path: '/detail', builder: (context, state) => child),
          ],
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 30));
    }
    return router;
  }

  testWidgets('系统返回：根级 showGentleSheet 打开时先关弹层不回退页面', (tester) async {
    final router = await pumpRouter(
      tester,
      Builder(
        builder: (ctx) => TextButton(
          onPressed: () =>
              showGentleSheet<void>(ctx, child: const Text('sheet-body')),
          child: const Text('open'),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    for (var i = 0; i < 15; i++) {
      await tester.pump(const Duration(milliseconds: 30));
    }
    expect(find.text('sheet-body'), findsOneWidget);

    await tester.binding.handlePopRoute();
    for (var i = 0; i < 15; i++) {
      await tester.pump(const Duration(milliseconds: 30));
    }
    expect(find.text('sheet-body'), findsNothing);
    expect(router.state.uri.path, '/detail');
  });

  testWidgets('系统返回：未指定 useRootNavigator 的 showDialog 打开时是否关闭对话框', (
    tester,
  ) async {
    final router = await pumpRouter(
      tester,
      Builder(
        builder: (ctx) => TextButton(
          onPressed: () => showDialog<void>(
            context: ctx,
            builder: (dctx) => const AlertDialog(content: Text('dlg-body')),
          ),
          child: const Text('open'),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    for (var i = 0; i < 15; i++) {
      await tester.pump(const Duration(milliseconds: 30));
    }
    expect(find.text('dlg-body'), findsOneWidget);

    await tester.binding.handlePopRoute();
    for (var i = 0; i < 15; i++) {
      await tester.pump(const Duration(milliseconds: 30));
    }
    expect(find.text('dlg-body'), findsNothing);
    expect(router.state.uri.path, '/detail');
  });

  testWidgets('系统返回：sheet 内弹确认框后连续返回逐层关闭且不跳路由', (tester) async {
    final router = await pumpRouter(
      tester,
      Builder(
        builder: (ctx) => TextButton(
          onPressed: () => showGentleSheet<void>(
            ctx,
            child: Builder(
              builder: (sctx) => TextButton(
                onPressed: () => showDialog<bool>(
                  context: sctx,
                  builder: (dctx) => AlertDialog(
                    content: const Text('confirm-body'),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.of(dctx).pop(true),
                        child: const Text('ok'),
                      ),
                    ],
                  ),
                ),
                child: const Text('open-confirm'),
              ),
            ),
          ),
          child: const Text('open'),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    for (var i = 0; i < 15; i++) {
      await tester.pump(const Duration(milliseconds: 30));
    }
    await tester.tap(find.text('open-confirm'));
    for (var i = 0; i < 15; i++) {
      await tester.pump(const Duration(milliseconds: 30));
    }
    expect(find.text('confirm-body'), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pump();
    for (var i = 0; i < 15; i++) {
      await tester.pump(const Duration(milliseconds: 30));
    }
    expect(find.text('confirm-body'), findsNothing);
    expect(find.text('open-confirm'), findsOneWidget);

    await tester.binding.handlePopRoute();
    for (var i = 0; i < 15; i++) {
      await tester.pump(const Duration(milliseconds: 30));
    }
    expect(find.text('open-confirm'), findsNothing);
    expect(router.state.uri.path, '/detail');
  });

  testWidgets('底层页面有未保存 PopScope 拦截时，根级弹层返回先关弹层且不触发页面拦截', (tester) async {
    var pagePopBlockedCount = 0;
    final router = GoRouter(
      initialLocation: '/guard',
      routes: <RouteBase>[
        GoRoute(
          path: '/guard',
          builder: (context, state) => PopScope(
            canPop: false,
            onPopInvokedWithResult: (didPop, result) {
              if (!didPop) pagePopBlockedCount++;
            },
            child: Builder(
              builder: (ctx) => TextButton(
                onPressed: () => showDialog<void>(
                  context: ctx,
                  useRootNavigator: true,
                  builder: (dctx) =>
                      const AlertDialog(content: Text('root-dlg')),
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.text('open'));
    for (var i = 0; i < 15; i++) {
      await tester.pump(const Duration(milliseconds: 30));
    }
    expect(find.text('root-dlg'), findsOneWidget);

    await tester.binding.handlePopRoute();
    for (var i = 0; i < 15; i++) {
      await tester.pump(const Duration(milliseconds: 30));
    }
    expect(find.text('root-dlg'), findsNothing);
    expect(pagePopBlockedCount, 0, reason: '底层页面 PopScope 不应拦截弹层返回');
    expect(router.state.uri.path, '/guard');
  });
}
