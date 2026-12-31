import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:kimi_client/app/ui/minimum_visible.dart';

void main() {
  testWidgets('出现后至少保持 minVisible 时长，期间恢复则完全不消失', (tester) async {
    var visible = false;
    late StateSetter setHost;

    await tester.pumpWidget(
      StatefulBuilder(
        builder: (context, s) {
          setHost = s;
          return MaterialApp(
            home: Scaffold(
              body: MinimumVisible(
                visible: visible,
                minVisible: const Duration(milliseconds: 300),
                child: SizedBox(
                  key: const ValueKey('probe'),
                  width: 40,
                  height: 40,
                ),
              ),
            ),
          );
        },
      ),
    );

    expect(find.byKey(const ValueKey('probe')), findsNothing);

    setHost(() => visible = true);
    await tester.pump(const Duration(milliseconds: 20));
    expect(find.byKey(const ValueKey('probe')), findsOneWidget);

    // 仅显示 50ms 后尝试关闭 -> 最小展示时长未到，不消失。
    setHost(() => visible = false);
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.byKey(const ValueKey('probe')), findsOneWidget);

    // 再间隔 60ms 内恢复为显示 -> 隐藏计时取消，全程未卸载。
    await tester.pump(const Duration(milliseconds: 60));
    setHost(() => visible = true);
    await tester.pump(const Duration(milliseconds: 20));
    expect(find.byKey(const ValueKey('probe')), findsOneWidget);

    // 持续显示后再请求关闭：延迟窗口内仍保持，窗口结束后消失。
    await tester.pump(const Duration(milliseconds: 310));
    setHost(() => visible = false);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.byKey(const ValueKey('probe')), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 110));
    expect(find.byKey(const ValueKey('probe')), findsNothing);
  });
}
