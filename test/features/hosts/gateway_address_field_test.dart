import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/app/theme/kimi_theme.dart';
import 'package:kimi_client/features/hosts/ui/gateway_address_field.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  const fieldKey = ValueKey('test-address-field');
  const previewKey = ValueKey('test-address-preview');
  const statusKey = ValueKey('test-address-status');

  Widget wrap({
    required TextEditingController controller,
    Future<bool> Function(String normalizedBaseUrl)? addressProbe,
  }) {
    return MaterialApp(
      theme: KimiTheme.light(),
      home: Scaffold(
        body: Padding(
          padding: const EdgeInsets.all(16),
          child: GatewayAddressField(
            asFormField: false,
            fieldKey: fieldKey,
            controller: controller,
            addressProbe: addressProbe,
            previewKey: previewKey,
            statusKey: statusKey,
          ),
        ),
      ),
    );
  }

  testWidgets('输入时显示补全预览，未传 probe 时不发探测', (tester) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(wrap(controller: controller));
    await tester.enterText(find.byKey(fieldKey), '192.168.31.47');
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.byKey(previewKey), findsOneWidget);
    expect(find.text('将连接到 http://192.168.31.47:18800'), findsOneWidget);
    expect(find.byKey(statusKey), findsNothing);
    // 完整标准地址不再重复显示预览。
    await tester.enterText(find.byKey(fieldKey), 'http://192.168.31.47:18800');
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.byKey(previewKey), findsNothing);
  });

  testWidgets('防抖 500ms 后探测：成功显示绿色勾，失败可点击重探', (tester) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    final probed = <String>[];
    var shouldSucceed = false;
    await tester.pumpWidget(
      wrap(
        controller: controller,
        addressProbe: (url) async {
          probed.add(url);
          return shouldSucceed;
        },
      ),
    );
    await tester.enterText(find.byKey(fieldKey), '192.168.31.47');
    await tester.pump(const Duration(milliseconds: 400));
    expect(probed, isEmpty);
    expect(find.byKey(statusKey), findsNothing);

    await tester.pump(const Duration(milliseconds: 150));
    await tester.pump();
    expect(probed, ['http://192.168.31.47:18800']);
    expect(find.byIcon(Icons.error_outline), findsOneWidget);
    expect(find.text('暂时连不上，点图标重试'), findsOneWidget);

    shouldSucceed = true;
    await tester.tap(find.byKey(statusKey));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));
    expect(probed, [
      'http://192.168.31.47:18800',
      'http://192.168.31.47:18800',
    ]);
    expect(find.byIcon(Icons.check_circle_outline), findsOneWidget);
    expect(find.text('暂时连不上，点图标重试'), findsNothing);
  });

  testWidgets('过期探测结果被丢弃（StrictMode 序号保护）', (tester) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    final first = Completer<bool>();
    final second = Completer<bool>();
    final calls = <String>[];
    await tester.pumpWidget(
      wrap(
        controller: controller,
        addressProbe: (url) {
          calls.add(url);
          return calls.length == 1 ? first.future : second.future;
        },
      ),
    );
    await tester.enterText(find.byKey(fieldKey), '192.168.1.8');
    await tester.pump(const Duration(milliseconds: 500));
    expect(calls, ['http://192.168.1.8:18800']);

    await tester.enterText(find.byKey(fieldKey), '192.168.1.9');
    await tester.pump(const Duration(milliseconds: 500));
    expect(calls, ['http://192.168.1.8:18800', 'http://192.168.1.9:18800']);

    second.complete(true);
    await tester.pump();
    expect(find.byIcon(Icons.check_circle_outline), findsOneWidget);

    first.complete(false);
    await tester.pump();
    expect(find.byIcon(Icons.check_circle_outline), findsOneWidget);
    expect(find.byIcon(Icons.error_outline), findsNothing);
  });

  testWidgets('探测进行中显示 18px 进度指示，dispose 不遗留异常', (tester) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    final completer = Completer<bool>();
    await tester.pumpWidget(
      wrap(controller: controller, addressProbe: (_) => completer.future),
    );
    await tester.enterText(find.byKey(fieldKey), 'localhost');
    await tester.pump(const Duration(milliseconds: 500));
    final progress = find.descendant(
      of: find.byKey(statusKey),
      matching: find.byType(CircularProgressIndicator),
    );
    expect(progress, findsOneWidget);
    expect(tester.getSize(progress).width, 18);
    expect(tester.getSize(progress).height, 18);
    expect(tester.getSize(progress), const Size(18, 18));

    await tester.pumpWidget(const SizedBox());
    completer.complete(true);
    await tester.pump(const Duration(milliseconds: 20));
    expect(tester.takeException(), isNull);
  });

  testWidgets('输入 IP 点号与预览/错误切换时焦点节点与 TextField State 保持不变', (tester) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: KimiTheme.light(),
        home: Scaffold(
          body: Column(
            children: [
              const TextField(key: ValueKey('other-field')),
              GatewayAddressField(
                fieldKey: fieldKey,
                controller: controller,
                previewKey: previewKey,
                addressProbe: (_) async => false,
              ),
            ],
          ),
        ),
      ),
    );
    final field = find.byKey(fieldKey);
    await tester.tap(field);
    await tester.pump();
    final initialFocus = FocusManager.instance.primaryFocus;
    expect(initialFocus, isNotNull);
    expect(initialFocus!.hasFocus, isTrue);
    final initialState = tester.state<State<TextField>>(field);

    for (final value in <String>[
      '1',
      '10',
      '100',
      '100.',
      '100.7',
      'nas.example.com',
      '192.168.31.47',
      'http://192.168.31.47:18800',
      '100.',
      '100.7.3.9',
    ]) {
      await tester.enterText(field, value);
      await tester.pump(const Duration(milliseconds: 20));
      expect(
        tester.state<State<TextField>>(field),
        same(initialState),
        reason: '输入 $value 不应重建 TextField',
      );
      expect(
        identical(FocusManager.instance.primaryFocus, initialFocus),
        isTrue,
        reason: '输入 $value 不应改变焦点节点',
      );
      expect(initialFocus.hasFocus, isTrue);
    }
  });

  testWidgets('suffix 槽位宽度固定且父组件换 probe 闭包不清探测状态', (tester) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    final completer = Completer<bool>();
    var calls = 0;
    Widget build(Future<bool> Function(String) probe) {
      return MaterialApp(
        theme: KimiTheme.light(),
        home: Scaffold(
          body: GatewayAddressField(
            fieldKey: fieldKey,
            statusKey: statusKey,
            controller: controller,
            addressProbe: probe,
          ),
        ),
      );
    }

    await tester.pumpWidget(
      build((_) {
        calls++;
        return completer.future;
      }),
    );
    await tester.enterText(find.byKey(fieldKey), 'localhost');
    await tester.pump(const Duration(milliseconds: 520));
    final spinnerWidth = tester.getSize(find.byKey(statusKey)).width;
    final inputBefore = tester.getSize(find.byKey(fieldKey)).width;
    expect(spinnerWidth, 18);

    await tester.pumpWidget(build((_) async => true));
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.getSize(find.byKey(statusKey)).width, spinnerWidth);
    expect(calls, 1);

    completer.complete(true);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));
    expect(find.byIcon(Icons.check_circle_outline), findsOneWidget);
    expect(tester.getSize(find.byKey(fieldKey)).width, inputBefore);
  });

  testWidgets('窄屏大字缩放下本地 IP 错误提示不横向溢出', (tester) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final controller = TextEditingController(text: '100.7');
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(
          size: Size(360, 740),
          textScaler: TextScaler.linear(1.35),
        ),
        child: MaterialApp(
          theme: KimiTheme.light(),
          home: Scaffold(
            body: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: GatewayAddressField(
                fieldKey: fieldKey,
                controller: controller,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    final err = find.byKey(const ValueKey('gateway-address-local-error'));
    expect(err, findsOneWidget);
    expect(tester.getRect(err).right, lessThanOrEqualTo(360));
    expect(tester.takeException(), isNull);
  });
}
