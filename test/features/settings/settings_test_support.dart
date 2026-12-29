import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/app/theme/kimi_theme.dart';
import 'package:material_ui/material_ui.dart';

Widget buildTestApp(Widget home) {
  return MaterialApp(theme: KimiTheme.light(), home: home);
}

void setTestSurface(WidgetTester tester, Size logicalSize) {
  tester.view.physicalSize = logicalSize;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
}

Future<void> pumpFrames(
  WidgetTester tester, {
  int frames = 8,
  Duration step = const Duration(milliseconds: 20),
}) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump(step);
  }
}

Future<void> disposeTree(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump();
}

Future<void> tapVisible(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pump(const Duration(milliseconds: 20));
  await tester.tap(finder);
  await tester.pump(const Duration(milliseconds: 20));
}

Future<void> scrollToAndTap(WidgetTester tester, Finder finder) async {
  if (finder.evaluate().isEmpty) {
    await tester.scrollUntilVisible(
      finder,
      200,
      scrollable: find.byType(Scrollable).first,
    );
  }
  await tapVisible(tester, finder);
}

bool buttonEnabled(WidgetTester tester, Key key) {
  final widget = tester.widget<ButtonStyleButton>(find.byKey(key));
  return widget.onPressed != null;
}
