import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/app/theme/kimi_theme.dart';
import 'package:kimi_client/app/ui/kimimi_ui_kit.dart';

Widget _wrap(
  Widget child, {
  Size size = const Size(390, 844),
  bool disableAnimations = false,
}) {
  return MaterialApp(
    theme: KimiTheme.light(),
    home: MediaQuery(
      data: MediaQueryData(size: size, disableAnimations: disableAnimations),
      child: Scaffold(body: child),
    ),
  );
}

void main() {
  group('PressableScale', () {
    testWidgets('scales down on press and returns on release', (tester) async {
      var taps = 0;
      await tester.pumpWidget(
        _wrap(
          Center(
            child: PressableScale(
              onTap: () => taps++,
              child: const SizedBox(
                width: 120,
                height: 52,
                child: Text('press-me'),
              ),
            ),
          ),
        ),
      );
      expect(
        tester.widget<AnimatedScale>(find.byType(AnimatedScale)).scale,
        1.0,
      );
      final gesture = await tester.startGesture(
        tester.getCenter(find.byType(PressableScale)),
      );
      await tester.pump();
      expect(
        tester.widget<AnimatedScale>(find.byType(AnimatedScale)).scale,
        0.96,
      );
      await gesture.up();
      await tester.pump();
      expect(
        tester.widget<AnimatedScale>(find.byType(AnimatedScale)).scale,
        1.0,
      );
      expect(taps, 1);
      await tester.pump(const Duration(milliseconds: 200));
    });

    testWidgets('disabled ignores taps and dims opacity', (tester) async {
      var taps = 0;
      await tester.pumpWidget(
        _wrap(
          Center(
            child: PressableScale(
              enabled: false,
              onTap: () => taps++,
              child: const SizedBox(
                width: 120,
                height: 52,
                child: Text('disabled'),
              ),
            ),
          ),
        ),
      );
      expect(
        tester.widget<AnimatedOpacity>(find.byType(AnimatedOpacity)).opacity,
        0.5,
      );
      await tester.tap(find.text('disabled'));
      await tester.pump(const Duration(milliseconds: 200));
      expect(taps, 0);
    });

    testWidgets('long press fires callback', (tester) async {
      var longs = 0;
      await tester.pumpWidget(
        _wrap(
          Center(
            child: PressableScale(
              onLongPress: () => longs++,
              child: const SizedBox(
                width: 120,
                height: 52,
                child: Text('hold'),
              ),
            ),
          ),
        ),
      );
      await tester.longPress(find.text('hold'));
      await tester.pump(const Duration(milliseconds: 200));
      expect(longs, 1);
    });
  });

  group('SpringSegmented', () {
    testWidgets('tapping second segment fires onChanged once and moves pill', (
      tester,
    ) async {
      var selected = 'a';
      final changes = <String>[];
      await tester.pumpWidget(
        _wrap(
          Center(
            child: SizedBox(
              width: 300,
              child: StatefulBuilder(
                builder: (context, setState) {
                  return SpringSegmented<String>(
                    selected: selected,
                    onChanged: (value) {
                      changes.add(value);
                      setState(() => selected = value);
                    },
                    options: const [
                      SegmentOption(value: 'a', label: '甲'),
                      SegmentOption(value: 'b', label: '乙', icon: Icons.bolt),
                      SegmentOption(value: 'c', label: '丙'),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      );
      const indicatorKey = ValueKey('spring_segmented_indicator');
      expect(
        tester.widget<AnimatedAlign>(find.byKey(indicatorKey)).alignment,
        const Alignment(-1, 0),
      );
      await tester.tap(find.text('乙'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(changes, ['b']);
      expect(
        tester.widget<AnimatedAlign>(find.byKey(indicatorKey)).alignment,
        const Alignment(0, 0),
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('single option does not divide by zero', (tester) async {
      await tester.pumpWidget(
        _wrap(
          Center(
            child: SizedBox(
              width: 200,
              child: SpringSegmented<String>(
                selected: 'only',
                onChanged: (_) {},
                options: const [SegmentOption(value: 'only', label: '唯一')],
              ),
            ),
          ),
        ),
      );
      final indicator = tester.widget<AnimatedAlign>(
        find.byKey(const ValueKey('spring_segmented_indicator')),
      );
      expect(indicator.alignment, const Alignment(0, 0));
      expect(tester.takeException(), isNull);
    });

    testWidgets('does not overflow at 390 and 280 widths', (tester) async {
      const options = [
        SegmentOption(value: 'scan', label: '扫码'),
        SegmentOption(value: 'paste', label: '粘贴邀请'),
        SegmentOption(value: 'manual', label: '手动输入'),
        SegmentOption(value: 'more', label: '更多选项'),
      ];
      for (final width in [390.0, 280.0]) {
        await tester.pumpWidget(
          _wrap(
            Center(
              child: SizedBox(
                width: width,
                child: SpringSegmented<String>(
                  compact: true,
                  selected: 'paste',
                  onChanged: (_) {},
                  options: options,
                ),
              ),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 300));
        expect(tester.takeException(), isNull);
      }
    });
  });

  group('IconPillAction', () {
    testWidgets('icon-only mode renders no text', (tester) async {
      await tester.pumpWidget(
        _wrap(
          Center(
            child: IconPillAction(icon: Icons.add, onTap: () {}),
          ),
        ),
      );
      expect(find.byType(Text), findsNothing);
      expect(find.byIcon(Icons.add), findsOneWidget);
      final size = tester.getSize(find.byType(IconPillAction));
      expect(size.width, greaterThanOrEqualTo(44));
      expect(size.height, greaterThanOrEqualTo(44));
    });

    testWidgets('renders numeric badge and 99+ cap', (tester) async {
      await tester.pumpWidget(
        _wrap(
          const Center(
            child: IconPillAction(
              icon: Icons.inbox_outlined,
              label: '消息',
              badgeCount: 7,
            ),
          ),
        ),
      );
      expect(find.byKey(const ValueKey('icon_pill_badge')), findsOneWidget);
      expect(find.text('7'), findsOneWidget);
      expect(find.text('消息'), findsOneWidget);

      await tester.pumpWidget(
        _wrap(
          const Center(
            child: IconPillAction(icon: Icons.inbox_outlined, badgeCount: 120),
          ),
        ),
      );
      expect(find.text('99+'), findsOneWidget);
    });

    testWidgets('renders dot and fires tap callback', (tester) async {
      var taps = 0;
      await tester.pumpWidget(
        _wrap(
          Center(
            child: IconPillAction(
              icon: Icons.notifications_none_rounded,
              showDot: true,
              tooltip: '通知',
              onTap: () => taps++,
            ),
          ),
        ),
      );
      expect(find.byKey(const ValueKey('icon_pill_dot')), findsOneWidget);
      expect(find.byTooltip('通知'), findsOneWidget);
      await tester.tap(find.byType(IconPillAction));
      await tester.pump(const Duration(milliseconds: 200));
      expect(taps, 1);
    });
  });

  group('StaggerIn', () {
    testWidgets('fades and slides into final state', (tester) async {
      await tester.pumpWidget(
        _wrap(
          const Center(
            child: StaggerIn(
              index: 2,
              child: SizedBox(width: 100, height: 40, child: Text('item')),
            ),
          ),
        ),
      );
      final fadeFinder = find.descendant(
        of: find.byType(StaggerIn),
        matching: find.byType(FadeTransition),
      );
      final slideFinder = find.descendant(
        of: find.byType(StaggerIn),
        matching: find.byType(SlideTransition),
      );
      expect(
        tester.widget<FadeTransition>(fadeFinder).opacity.value,
        lessThan(0.01),
      );
      expect(
        tester.widget<SlideTransition>(slideFinder).position.value,
        const Offset(0, 0.04),
      );
      await tester.pump(const Duration(milliseconds: 500));
      expect(tester.widget<FadeTransition>(fadeFinder).opacity.value, 1.0);
      expect(
        tester.widget<SlideTransition>(slideFinder).position.value,
        Offset.zero,
      );
    });

    testWidgets('disableAnimations shows final state immediately', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(
          const Center(
            child: StaggerIn(
              index: 6,
              child: SizedBox(width: 100, height: 40, child: Text('item')),
            ),
          ),
          disableAnimations: true,
        ),
      );
      final fadeFinder = find.descendant(
        of: find.byType(StaggerIn),
        matching: find.byType(FadeTransition),
      );
      final slideFinder = find.descendant(
        of: find.byType(StaggerIn),
        matching: find.byType(SlideTransition),
      );
      expect(tester.widget<FadeTransition>(fadeFinder).opacity.value, 1.0);
      expect(
        tester.widget<SlideTransition>(slideFinder).position.value,
        Offset.zero,
      );
      await tester.pumpWidget(_wrap(const SizedBox.shrink()));
      expect(tester.takeException(), isNull);
    });
  });

  group('RhythmBentoGrid', () {
    testWidgets('featured card spans full row and small cards pair up', (
      tester,
    ) async {
      const spacing = 10.0;
      await tester.pumpWidget(
        _wrap(
          Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: 390,
              child: RhythmBentoGrid(
                spacing: spacing,
                children: [
                  for (var i = 0; i < 5; i++)
                    Container(key: ValueKey('bento_$i'), color: Colors.blue),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 500));

      final featured = tester.getSize(find.byKey(const ValueKey('bento_0')));
      final small1 = tester.getSize(find.byKey(const ValueKey('bento_1')));
      final small2 = tester.getSize(find.byKey(const ValueKey('bento_2')));
      final small3 = tester.getSize(find.byKey(const ValueKey('bento_3')));
      final small4 = tester.getSize(find.byKey(const ValueKey('bento_4')));

      expect(featured.width, closeTo(390, 0.5));
      expect(small1.width, closeTo((390 - spacing) / 2, 0.5));
      expect(featured.width, closeTo(small1.width * 2 + spacing, 0.5));
      expect(small2.width, closeTo(small1.width, 0.5));
      expect(small3.width, closeTo(small1.width, 0.5));
      expect(small4.width, closeTo(small1.width, 0.5));

      final p1 = tester.getTopLeft(find.byKey(const ValueKey('bento_1')));
      final p2 = tester.getTopLeft(find.byKey(const ValueKey('bento_2')));
      final p3 = tester.getTopLeft(find.byKey(const ValueKey('bento_3')));
      final p4 = tester.getTopLeft(find.byKey(const ValueKey('bento_4')));
      expect(p1.dy, closeTo(p2.dy, 0.5));
      expect(p1.dx, closeTo(0, 0.5));
      expect(p2.dx, closeTo(small1.width + spacing, 0.5));
      expect(p3.dy, closeTo(p3.dy, 0.5));
      expect(p3.dy, greaterThan(p1.dy));
      expect(p3.dy, closeTo(p4.dy, 0.5));
      expect(p4.dx, closeTo(p2.dx, 0.5));
      expect(
        tester.getTopLeft(find.byKey(const ValueKey('bento_0'))).dy,
        lessThan(p1.dy),
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('rhythmPeriod highlights every Nth card when featured empty', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(
          Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: 390,
              child: RhythmBentoGrid(
                rhythmPeriod: 4,
                featuredIndices: const <int>{},
                animateEntrance: false,
                children: [
                  for (var i = 0; i < 4; i++)
                    Container(key: ValueKey('p_$i'), color: Colors.green),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      final p0 = tester.getSize(find.byKey(const ValueKey('p_0')));
      final p1 = tester.getSize(find.byKey(const ValueKey('p_1')));
      expect(p0.width, closeTo(390, 0.5));
      expect(p1.width, lessThan(p0.width));
    });
  });

  group('GentleSheet', () {
    testWidgets('shows handle, title and bottom bar, close pops', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(
          Builder(
            builder: (context) => Center(
              child: ElevatedButton(
                onPressed: () {
                  showGentleSheet<void>(
                    context,
                    titleRow: const Text('标题'),
                    bottomBar: ElevatedButton(
                      onPressed: () {},
                      child: const Text('主按钮'),
                    ),
                    child: const Text('内容'),
                  );
                },
                child: const Text('打开'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('打开'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byKey(const ValueKey('gentle_sheet_handle')), findsOneWidget);
      expect(find.text('标题'), findsOneWidget);
      expect(find.text('内容'), findsOneWidget);
      expect(find.text('主按钮'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('gentle_sheet_close')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('内容'), findsNothing);
    });
  });

  group('StatusBreathDot', () {
    testWidgets('static mode does not animate', (tester) async {
      await tester.pumpWidget(
        _wrap(const Center(child: StatusBreathDot(animate: false))),
      );
      expect(
        find.descendant(
          of: find.byType(StatusBreathDot),
          matching: find.byType(AnimatedBuilder),
        ),
        findsNothing,
      );
      await tester.pump(const Duration(seconds: 2));
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(_wrap(const SizedBox.shrink()));
      expect(tester.takeException(), isNull);
    });

    testWidgets('animated mode repeats and disposes cleanly', (tester) async {
      await tester.pumpWidget(_wrap(const Center(child: StatusBreathDot())));
      expect(
        find.descendant(
          of: find.byType(StatusBreathDot),
          matching: find.byType(AnimatedBuilder),
        ),
        findsOneWidget,
      );
      await tester.pump(const Duration(milliseconds: 800));
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(_wrap(const SizedBox.shrink()));
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.takeException(), isNull);
    });

    testWidgets('disableAnimations renders static dot', (tester) async {
      await tester.pumpWidget(
        _wrap(const Center(child: StatusBreathDot()), disableAnimations: true),
      );
      expect(
        find.descendant(
          of: find.byType(StatusBreathDot),
          matching: find.byType(AnimatedBuilder),
        ),
        findsNothing,
      );
    });
  });

  group('FluidExpand', () {
    testWidgets('collapses to zero height, blocks taps and expands back', (
      tester,
    ) async {
      var expanded = false;
      var taps = 0;
      late StateSetter setOuter;
      const expandKey = ValueKey('expand');
      await tester.pumpWidget(
        _wrap(
          Align(
            alignment: Alignment.topCenter,
            child: StatefulBuilder(
              builder: (context, setState) {
                setOuter = setState;
                return SizedBox(
                  width: 300,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      FluidExpand(
                        key: expandKey,
                        expanded: expanded,
                        child: GestureDetector(
                          onTap: () => taps++,
                          child: const SizedBox(
                            width: 200,
                            height: 40,
                            child: Text('hidden-content'),
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.text('hidden-content'), findsOneWidget);
      expect(tester.getSize(find.byKey(expandKey)).height, 0);
      final ignore = tester.widget<IgnorePointer>(
        find.descendant(
          of: find.byKey(expandKey),
          matching: find.byType(IgnorePointer),
        ),
      );
      expect(ignore.ignoring, isTrue);
      final semantics = tester.widget<ExcludeSemantics>(
        find.descendant(
          of: find.byKey(expandKey),
          matching: find.byType(ExcludeSemantics),
        ),
      );
      expect(semantics.excluding, isTrue);
      await tester.tap(find.text('hidden-content'), warnIfMissed: false);
      await tester.pump();
      expect(taps, 0);

      setOuter(() => expanded = true);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.getSize(find.byKey(expandKey)).height, closeTo(40, 0.5));
      await tester.tap(find.text('hidden-content'));
      await tester.pump();
      expect(taps, 1);

      setOuter(() => expanded = false);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.getSize(find.byKey(expandKey)).height, 0);
    });
  });
}
