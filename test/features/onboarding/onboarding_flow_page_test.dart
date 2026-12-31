import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/app/theme/kimi_theme.dart';
import 'package:kimi_client/app/ui/kimimi_ui_kit.dart';
import 'package:kimi_client/features/onboarding/onboarding_feature.dart';
import 'package:material_ui/material_ui.dart';

Widget _app(Widget home, {bool disableAnimations = false}) {
  return MaterialApp(
    theme: KimiTheme.light(),
    home: MediaQuery(
      data: MediaQueryData(disableAnimations: disableAnimations),
      child: home,
    ),
  );
}

Future<void> _setSize(WidgetTester tester, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Future<void> _tapAndAdvance(
  WidgetTester tester,
  Finder finder, {
  Duration duration = const Duration(milliseconds: 450),
}) async {
  await tester.tap(finder);
  await tester.pump();
  await tester.pump(duration);
}

Future<void> _goToConnectStep(WidgetTester tester) async {
  await _tapAndAdvance(tester, find.byKey(const ValueKey('onboarding_start')));
}

Finder _methodCard(String method) =>
    find.byKey(ValueKey('onboarding_method_$method'));

Future<void> _selectMethod(WidgetTester tester, String method) async {
  await tester.tap(_methodCard(method));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
}

Finder _methodSegmented() => find.byWidgetPredicate(
  (widget) => widget is SpringSegmented<OnboardingConnectMethod>,
);

const _addressKey = ValueKey('onboarding_address_field');

void main() {
  group('OnboardingFlowPage 两幕流程', () {
    testWidgets(
      'navigates both acts, switches method inline, keeps input on back',
      (tester) async {
        await _setSize(tester, const Size(390, 844));
        final drafts = <OnboardingConnectDraft>[];
        await tester.pumpWidget(
          _app(
            OnboardingFlowPage(
              onConnect: (draft) async {
                drafts.add(draft);
                return true;
              },
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 400));

        // 第 1 幕
        expect(find.text('灵感，接着聊'), findsOneWidget);
        expect(find.text('开始'), findsOneWidget);
        expect(find.byKey(const ValueKey('onboarding_back')), findsNothing);
        expect(find.byKey(const ValueKey('onboarding_skip')), findsOneWidget);
        expect(
          find.byKey(const ValueKey('onboarding_paste_entry')),
          findsNothing,
        );

        // 第 2 幕（合并后的连接页）
        await _tapAndAdvance(
          tester,
          find.byKey(const ValueKey('onboarding_start')),
        );
        expect(find.text('怎么连这台电脑？'), findsOneWidget);
        expect(_methodCard('scan'), findsOneWidget);
        expect(_methodCard('paste'), findsOneWidget);
        expect(_methodCard('manual'), findsOneWidget);
        expect(find.byKey(const ValueKey('onboarding_back')), findsOneWidget);
        expect(find.byKey(const ValueKey('onboarding_skip')), findsOneWidget);
        expect(find.byKey(const ValueKey('onboarding_next')), findsNothing);
        expect(_methodSegmented(), findsNothing);
        // 默认选中手动输入：分段选中项为实蓝底（与灰底高对比），同屏直接展示地址输入框
        final selectedMaterial = tester.widget<Material>(
          find
              .ancestor(
                of: _methodCard('manual'),
                matching: find.byType(Material),
              )
              .first,
        );
        expect(selectedMaterial.color, KimiTokens.light().brand);
        expect(
          find.byKey(const ValueKey('onboarding_method_hint_manual')),
          findsOneWidget,
        );
        expect(find.byKey(_addressKey), findsOneWidget);

        await _selectMethod(tester, 'scan');
        final scanMaterial = tester.widget<Material>(
          find
              .ancestor(
                of: _methodCard('scan'),
                matching: find.byType(Material),
              )
              .first,
        );
        expect(scanMaterial.color, KimiTokens.light().brand);
        expect(
          find.byKey(const ValueKey('onboarding_method_hint_scan')),
          findsOneWidget,
        );
        expect(find.text('扫一扫'), findsOneWidget);
        expect(find.byKey(_addressKey), findsNothing);
        expect(drafts, isEmpty);

        await _selectMethod(tester, 'manual');
        expect(find.byKey(_addressKey), findsOneWidget);

        await tester.enterText(find.byKey(_addressKey), '192.168.1.8:18800');
        await tester.pump(const Duration(milliseconds: 200));
        expect(
          find.byKey(const ValueKey('onboarding_address_preview')),
          findsOneWidget,
        );
        expect(drafts, isEmpty);

        // 同屏切换方式无网络调用、无数据写入，地址保留
        await _selectMethod(tester, 'scan');
        expect(find.text('扫一扫'), findsOneWidget);
        await _selectMethod(tester, 'paste');
        expect(find.text('粘贴链接或邀请码'), findsOneWidget);
        await _selectMethod(tester, 'manual');
        expect(
          tester.widget<TextField>(find.byKey(_addressKey)).controller!.text,
          '192.168.1.8:18800',
        );
        expect(find.byKey(const ValueKey('onboarding_next')), findsNothing);
        expect(_methodSegmented(), findsNothing);
        expect(drafts, isEmpty);

        // 返回第 1 幕再前进，输入保留
        await _tapAndAdvance(
          tester,
          find.byKey(const ValueKey('onboarding_back')),
        );
        expect(find.text('灵感，接着聊'), findsOneWidget);
        await _tapAndAdvance(
          tester,
          find.byKey(const ValueKey('onboarding_start')),
        );
        expect(
          tester.widget<TextField>(find.byKey(_addressKey)).controller!.text,
          '192.168.1.8:18800',
        );
        expect(
          find.byKey(const ValueKey('onboarding_address_preview')),
          findsOneWidget,
        );
        expect(drafts, isEmpty);
      },
    );

    testWidgets('第 1 步底部不出现粘贴入口按钮', (tester) async {
      await _setSize(tester, const Size(390, 844));
      await tester.pumpWidget(
        _app(OnboardingFlowPage(onConnect: (_) async => true)),
      );
      await tester.pump(const Duration(milliseconds: 400));
      expect(
        find.byKey(const ValueKey('onboarding_paste_entry')),
        findsNothing,
      );
      expect(
        find.descendant(
          of: find.byType(Scaffold),
          matching: find.byIcon(Icons.content_paste_rounded),
        ),
        findsNothing,
      );
      expect(find.byKey(const ValueKey('onboarding_start')), findsOneWidget);
    });

    testWidgets('skip button calls onSkip', (tester) async {
      await _setSize(tester, const Size(390, 844));
      var skipCalls = 0;
      await tester.pumpWidget(
        _app(
          OnboardingFlowPage(
            onConnect: (_) async => true,
            onSkip: () => skipCalls++,
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.byKey(const ValueKey('onboarding_skip')));
      await tester.pump();
      expect(skipCalls, 1);
    });

    testWidgets('skip without onSkip persists completion and calls onDone', (
      tester,
    ) async {
      await _setSize(tester, const Size(390, 844));
      final prefs = InMemoryOnboardingPrefsStore();
      var doneCalls = 0;
      await tester.pumpWidget(
        _app(
          OnboardingFlowPage(
            onConnect: (_) async => true,
            prefsStore: prefs,
            onDone: () => doneCalls++,
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.byKey(const ValueKey('onboarding_skip')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(await prefs.isCompleted(), isTrue);
      expect(doneCalls, 1);
    });
  });

  group('OnboardingFlowPage 连接与预览', () {
    testWidgets('double tap connect only triggers probe once and writes once', (
      tester,
    ) async {
      await _setSize(tester, const Size(390, 844));
      final prefs = InMemoryOnboardingPrefsStore();
      final probeCompleter = Completer<bool>();
      var probeCalls = 0;
      var connectCalls = 0;
      var doneCalls = 0;
      OnboardingConnectDraft? received;
      await tester.pumpWidget(
        _app(
          OnboardingFlowPage(
            prefsStore: prefs,
            onDone: () => doneCalls++,
            probeConnection: (draft) {
              probeCalls++;
              return probeCompleter.future;
            },
            onConnect: (draft) async {
              connectCalls++;
              received = draft;
              return true;
            },
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 400));
      await _goToConnectStep(tester);

      await tester.enterText(find.byKey(_addressKey), '192.168.1.8:18800');
      await tester.pump(const Duration(milliseconds: 200));
      expect(
        find.byKey(const ValueKey('onboarding_address_preview')),
        findsOneWidget,
      );
      expect(connectCalls, 0);

      const actionKey = ValueKey('onboarding_primary_action');
      await tester.tap(find.byKey(actionKey));
      await tester.pump();
      await tester.tap(find.byKey(actionKey), warnIfMissed: false);
      await tester.pump();
      expect(probeCalls, 1);
      expect(connectCalls, 0);
      expect(find.text('连接中…'), findsOneWidget);

      probeCompleter.complete(true);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(connectCalls, 1);
      expect(received, isNotNull);
      expect(received!.baseUrl, 'http://192.168.1.8:18800');
      expect(received!.mode, 'gateway');
      expect(received!.isInvite, isFalse);
      expect(received!.nickname, '我的电脑');
      expect(await prefs.isCompleted(), isTrue);
      expect(doneCalls, 1);

      await tester.tap(find.byKey(actionKey), warnIfMissed: false);
      await tester.pump(const Duration(milliseconds: 100));
      expect(probeCalls, 1);
      expect(connectCalls, 1);
      expect(doneCalls, 1);
    });

    testWidgets('probe failure shows hint, keeps address and allows retry', (
      tester,
    ) async {
      await _setSize(tester, const Size(390, 844));
      final prefs = InMemoryOnboardingPrefsStore();
      var probeCalls = 0;
      var connectCalls = 0;
      await tester.pumpWidget(
        _app(
          OnboardingFlowPage(
            prefsStore: prefs,
            probeConnection: (draft) async {
              probeCalls++;
              return probeCalls > 1;
            },
            onConnect: (draft) async {
              connectCalls++;
              return true;
            },
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 400));
      await _goToConnectStep(tester);

      await tester.enterText(find.byKey(_addressKey), '192.168.1.8:18800');
      await tester.pump(const Duration(milliseconds: 200));
      const actionKey = ValueKey('onboarding_primary_action');

      await tester.tap(find.byKey(actionKey));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('暂时连不上，检查一下网络后再试'), findsOneWidget);
      expect(probeCalls, 1);
      expect(connectCalls, 0);
      expect(await prefs.isCompleted(), isFalse);
      expect(
        tester.widget<TextField>(find.byKey(_addressKey)).controller!.text,
        '192.168.1.8:18800',
      );
      final button = tester.widget<FilledButton>(find.byKey(actionKey));
      expect(button.onPressed, isNotNull);

      await tester.tap(find.byKey(actionKey));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(probeCalls, 2);
      expect(connectCalls, 1);
      expect(await prefs.isCompleted(), isTrue);
    });

    testWidgets('onConnect failure keeps draft for retry then succeeds', (
      tester,
    ) async {
      await _setSize(tester, const Size(390, 844));
      final prefs = InMemoryOnboardingPrefsStore();
      final drafts = <OnboardingConnectDraft>[];
      var doneCalls = 0;
      await tester.pumpWidget(
        _app(
          OnboardingFlowPage(
            prefsStore: prefs,
            onDone: () => doneCalls++,
            onConnect: (draft) async {
              drafts.add(draft);
              return drafts.length > 1;
            },
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 400));
      await _goToConnectStep(tester);

      await tester.enterText(find.byKey(_addressKey), '192.168.1.8:18800');
      await tester.pump(const Duration(milliseconds: 200));
      const actionKey = ValueKey('onboarding_primary_action');

      await tester.tap(find.byKey(actionKey));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(drafts.length, 1);
      expect(find.text('暂时连不上，检查一下网络后再试'), findsOneWidget);
      expect(await prefs.isCompleted(), isFalse);
      expect(doneCalls, 0);
      expect(
        tester.widget<TextField>(find.byKey(_addressKey)).controller!.text,
        '192.168.1.8:18800',
      );

      await tester.tap(find.byKey(actionKey));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(drafts.length, 2);
      expect(drafts[1].baseUrl, drafts[0].baseUrl);
      expect(await prefs.isCompleted(), isTrue);
      expect(doneCalls, 1);
    });

    testWidgets('advanced options expose nickname and direct mode', (
      tester,
    ) async {
      await _setSize(tester, const Size(390, 844));
      final drafts = <OnboardingConnectDraft>[];
      await tester.pumpWidget(
        _app(
          OnboardingFlowPage(
            onConnect: (draft) async {
              drafts.add(draft);
              return true;
            },
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 400));
      await _goToConnectStep(tester);

      await tester.tap(
        find.byKey(const ValueKey('onboarding_advanced_toggle')),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.enterText(
        find.byKey(const ValueKey('onboarding_nickname_field')),
        '书房主机',
      );
      await tester.enterText(find.byKey(_addressKey), '192.168.1.8:18800');
      await tester.pump(const Duration(milliseconds: 200));
      expect(
        tester
            .widget<TextField>(
              find.byKey(const ValueKey('onboarding_nickname_field')),
            )
            .controller!
            .text,
        '书房主机',
      );

      await tester.tap(find.text('直连'));
      await tester.pump(const Duration(milliseconds: 300));

      await tester.tap(find.byKey(const ValueKey('onboarding_primary_action')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(drafts.length, 1);
      expect(drafts[0].nickname, '书房主机');
      expect(drafts[0].mode, 'direct');
    });
  });

  group('OnboardingFlowPage 邀请分支', () {
    testWidgets('paste from clipboard parses invite and calls onInviteLink', (
      tester,
    ) async {
      await _setSize(tester, const Size(390, 844));
      final prefs = InMemoryOnboardingPrefsStore();
      String? outBaseUrl;
      String? outCode;
      var connectCalls = 0;
      await tester.pumpWidget(
        _app(
          OnboardingFlowPage(
            prefsStore: prefs,
            readClipboard: () async => 'kimiapp://invite?url=http%3A%2F%2F192.168.1.8%3A18800&code=ABC123',
            onConnect: (draft) async {
              connectCalls++;
              return true;
            },
            onInviteLink: (baseUrl, code) {
              outBaseUrl = baseUrl;
              outCode = code;
            },
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 400));
      await _goToConnectStep(tester);
      await _selectMethod(tester, 'paste');
      await tester.tap(find.byKey(const ValueKey('onboarding_paste_box')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('接受邀请'), findsOneWidget);
      expect(find.text('接受邀请'), findsOneWidget);
      expect(find.text('接受邀请'), findsOneWidget);

      await tester.tap(find.text('接受邀请'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(outBaseUrl, 'http://192.168.1.8:18800');
      expect(outCode, 'ABC123');
      expect(connectCalls, 0);
      expect(await prefs.isCompleted(), isTrue);
    });

    testWidgets('粘贴链接卡片内粘贴框读取剪贴板并触发邀请', (tester) async {
      await _setSize(tester, const Size(390, 844));
      String? outBaseUrl;
      String? outCode;
      await tester.pumpWidget(
        _app(
          OnboardingFlowPage(
            onConnect: (_) async => true,
            readClipboard: () async => 'kimiapp://invite?url=https%3A%2F%2Fkimi.example.com&code=XYZ789',
            onInviteLink: (baseUrl, code) {
              outBaseUrl = baseUrl;
              outCode = code;
            },
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 400));
      await _goToConnectStep(tester);

      await _selectMethod(tester, 'paste');
      await tester.tap(find.byKey(const ValueKey('onboarding_paste_box')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('接受邀请'), findsOneWidget);

      await tester.tap(find.text('接受邀请'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(outBaseUrl, 'https://kimi.example.com');
      expect(outCode, 'XYZ789');
    });

    testWidgets('scan returns invite link and routes to invite preview', (
      tester,
    ) async {
      await _setSize(tester, const Size(390, 844));
      String? outBaseUrl;
      String? outCode;
      var scanCalls = 0;
      await tester.pumpWidget(
        _app(
          OnboardingFlowPage(
            onConnect: (_) async => true,
            onScanQr: (context) async {
              scanCalls++;
              return '{"url": "http://192.168.1.9:18800", "code": "QR001"}';
            },
            onInviteLink: (baseUrl, code) {
              outBaseUrl = baseUrl;
              outCode = code;
            },
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 400));
      await _goToConnectStep(tester);

      await _selectMethod(tester, 'scan');
      expect(scanCalls, 0);
      await tester.tap(find.text('扫一扫'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(scanCalls, 1);
      expect(find.text('接受邀请'), findsOneWidget);

      await tester.tap(find.text('接受邀请'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(outBaseUrl, 'http://192.168.1.9:18800');
      expect(outCode, 'QR001');
    });
  });

  group('OnboardingFlowPage 文案与尺寸', () {
    const bannedWords = <String>[
      'host',
      'gateway',
      'token',
      'url',
      'baseurl',
      'cli',
      'crdt',
      'acl',
      '上游',
    ];

    void expectNoJargon(WidgetTester tester, String act) {
      for (final widget in tester.widgetList<Text>(find.byType(Text))) {
        final data = widget.data ?? widget.textSpan?.toPlainText() ?? '';
        final lower = data.toLowerCase();
        for (final word in bannedWords) {
          expect(
            lower.contains(word),
            isFalse,
            reason: '$act 出现技术黑话 "$word"：$data',
          );
        }
      }
      for (final field in tester.widgetList<TextField>(
        find.byType(TextField),
      )) {
        final hint = field.decoration?.hintText ?? '';
        final lower = hint.toLowerCase();
        for (final word in bannedWords) {
          expect(
            lower.contains(word),
            isFalse,
            reason: '$act 输入框 hint 出现技术黑话 "$word"：$hint',
          );
        }
      }
    }

    testWidgets('two acts contain zero technical jargon', (tester) async {
      await _setSize(tester, const Size(390, 844));
      await tester.pumpWidget(
        _app(
          OnboardingFlowPage(
            onConnect: (_) async => true,
            readClipboard: () async => 'kimiapp://invite?url=http%3A%2F%2F192.168.1.8%3A18800&code=ABC123',
            onInviteLink: (baseUrl, code) {},
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 400));
      expectNoJargon(tester, '第 1 幕');

      await _tapAndAdvance(
        tester,
        find.byKey(const ValueKey('onboarding_start')),
      );
      expectNoJargon(tester, '第 2 幕');

      await tester.tap(
        find.byKey(const ValueKey('onboarding_advanced_toggle')),
      );
      await tester.pump(const Duration(milliseconds: 300));
      expectNoJargon(tester, '第 2 幕高级选项');

      await tester.enterText(find.byKey(_addressKey), '192.168.1.8:18800');
      await tester.pump(const Duration(milliseconds: 200));
      expectNoJargon(tester, '第 2 幕设备预览');

      await _selectMethod(tester, 'paste');
      expectNoJargon(tester, '第 2 幕粘贴链接');

      await tester.tap(find.byKey(const ValueKey('onboarding_paste_box')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expectNoJargon(tester, '第 2 幕邀请预览');

      await _selectMethod(tester, 'scan');
      expectNoJargon(tester, '第 2 幕扫码');
    });

    for (final size in const [
      Size(320, 640),
      Size(390, 844),
      Size(1400, 1000),
    ]) {
      testWidgets(
        'renders all acts at ${size.width.toInt()}x${size.height.toInt()} without overflow',
        (tester) async {
          await _setSize(tester, size);
          await tester.pumpWidget(
            _app(
              OnboardingFlowPage(
                onConnect: (_) async => true,
                readClipboard: () async => 'kimiapp://invite?url=http%3A%2F%2F192.168.1.8%3A18800&code=ABC123',
                onInviteLink: (baseUrl, code) {},
              ),
            ),
          );
          await tester.pump(const Duration(milliseconds: 400));
          expect(tester.takeException(), isNull);

          await _tapAndAdvance(
            tester,
            find.byKey(const ValueKey('onboarding_start')),
          );
          expect(tester.takeException(), isNull);

          await tester.enterText(find.byKey(_addressKey), '192.168.1.8:18800');
          await tester.pump(const Duration(milliseconds: 200));
          await tester.tap(
            find.byKey(const ValueKey('onboarding_advanced_toggle')),
          );
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 300));
          expect(tester.takeException(), isNull);

          await _selectMethod(tester, 'scan');
          expect(tester.takeException(), isNull);

          await _selectMethod(tester, 'paste');
          await tester.tap(find.byKey(const ValueKey('onboarding_paste_box')));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 300));
          expect(tester.takeException(), isNull);
        },
      );
    }

    testWidgets('works with disableAnimations enabled', (tester) async {
      await _setSize(tester, const Size(390, 844));
      final drafts = <OnboardingConnectDraft>[];
      await tester.pumpWidget(
        _app(
          OnboardingFlowPage(
            onConnect: (draft) async {
              drafts.add(draft);
              return true;
            },
          ),
          disableAnimations: true,
        ),
      );
      await tester.pump(const Duration(milliseconds: 50));

      await _tapAndAdvance(
        tester,
        find.byKey(const ValueKey('onboarding_start')),
        duration: const Duration(milliseconds: 10),
      );
      expect(find.text('怎么连这台电脑？'), findsOneWidget);

      await tester.enterText(find.byKey(_addressKey), '192.168.1.8:18800');
      await tester.pump(const Duration(milliseconds: 50));
      expect(
        find.byKey(const ValueKey('onboarding_address_preview')),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('onboarding_primary_action')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(drafts.length, 1);
    });
  });

  group('OnboardingFlowPage 手势与连接方式', () {
    testWidgets('水平手势左右滑动切换两幕，圆点点击与底部按钮同步', (tester) async {
      await _setSize(tester, const Size(390, 844));
      await tester.pumpWidget(
        _app(OnboardingFlowPage(onConnect: (_) async => true)),
      );
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('灵感，接着聊'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('onboarding_progress_0')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('onboarding_progress_1')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('onboarding_progress_2')), findsNothing);

      await tester.fling(find.byType(PageView), const Offset(-320, 0), 1000);
      await tester.pumpAndSettle();
      expect(find.text('怎么连这台电脑？'), findsOneWidget);
      expect(find.byKey(const ValueKey('onboarding_next')), findsNothing);
      expect(
        find.byKey(const ValueKey('onboarding_primary_action')),
        findsOneWidget,
      );

      await tester.fling(find.byType(PageView), const Offset(320, 0), 1000);
      await tester.pumpAndSettle();
      expect(find.text('灵感，接着聊'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('onboarding_progress_tap_1')));
      await tester.pumpAndSettle();
      expect(find.text('怎么连这台电脑？'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('onboarding_primary_action')),
        findsOneWidget,
      );
    });

    testWidgets('第 2 幕连接页内点方式卡立即切换同屏输入体', (tester) async {
      await _setSize(tester, const Size(390, 844));
      await tester.pumpWidget(
        _app(OnboardingFlowPage(onConnect: (_) async => true)),
      );
      await tester.pump(const Duration(milliseconds: 400));
      await _tapAndAdvance(
        tester,
        find.byKey(const ValueKey('onboarding_start')),
      );

      // 扫码连接：方式卡与扫码输入体同屏，无下一步按钮、无重复方式分段
      await _selectMethod(tester, 'scan');
      expect(_methodCard('scan'), findsOneWidget);
      expect(find.text('扫一扫'), findsOneWidget);
      expect(find.byKey(_addressKey), findsNothing);
      expect(find.byKey(const ValueKey('onboarding_next')), findsNothing);
      expect(_methodSegmented(), findsNothing);

      // 粘贴链接：同屏展示粘贴框
      await _selectMethod(tester, 'paste');
      expect(_methodCard('paste'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('onboarding_paste_box')),
        findsOneWidget,
      );
      expect(find.byKey(_addressKey), findsNothing);
      expect(find.byKey(const ValueKey('onboarding_next')), findsNothing);
      expect(_methodSegmented(), findsNothing);

      // 手动输入：同屏展示地址输入框
      await _selectMethod(tester, 'manual');
      expect(_methodCard('manual'), findsOneWidget);
      expect(find.byKey(_addressKey), findsOneWidget);
      expect(find.byKey(const ValueKey('onboarding_next')), findsNothing);
      expect(_methodSegmented(), findsNothing);
    });

    testWidgets('手势滑页与手动切步不会丢失已选方式与输入地址', (tester) async {
      await _setSize(tester, const Size(390, 844));
      await tester.pumpWidget(
        _app(OnboardingFlowPage(onConnect: (_) async => true)),
      );
      await tester.pump(const Duration(milliseconds: 400));
      await _goToConnectStep(tester);
      await tester.enterText(find.byKey(_addressKey), '192.168.1.8');
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('将连接到 http://192.168.1.8:18800'), findsOneWidget);

      await tester.fling(find.byType(PageView), const Offset(320, 0), 1000);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('灵感，接着聊'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('onboarding_method_hint_manual')),
        findsNothing,
      );

      await tester.fling(find.byType(PageView), const Offset(-320, 0), 1000);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('怎么连这台电脑？'), findsOneWidget);
      expect(
        tester.widget<TextField>(find.byKey(_addressKey)).controller!.text,
        '192.168.1.8',
      );
      expect(
        find.byKey(const ValueKey('onboarding_method_hint_manual')),
        findsOneWidget,
      );
    });
  });

  group('OnboardingFlowPage 初始化链接与连接完成回调', () {
    const bootstrapLink =
        'kimiapp://bootstrap?url=http%3A%2F%2F192.168.1.8%3A18800&token=K7M9-2Q4X';

    testWidgets('粘贴初始化链接调用 onBootstrapLink 并传入地址与初始化码', (tester) async {
      await _setSize(tester, const Size(390, 844));
      final calls = <(String, String)>[];
      await tester.pumpWidget(
        _app(
          OnboardingFlowPage(
            onConnect: (_) async => true,
            readClipboard: () async => bootstrapLink,
            onBootstrapLink: (baseUrl, token) async {
              calls.add((baseUrl, token));
            },
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 400));
      await _goToConnectStep(tester);
      await _selectMethod(tester, 'paste');
      await tester.tap(find.byKey(const ValueKey('onboarding_paste_box')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(calls, [('http://192.168.1.8:18800', 'K7M9-2Q4X')]);
    });

    testWidgets('无 onBootstrapLink 时暂存初始化码并在连接草稿中带出', (tester) async {
      await _setSize(tester, const Size(390, 844));
      final drafts = <OnboardingConnectDraft>[];
      await tester.pumpWidget(
        _app(
          OnboardingFlowPage(
            onConnect: (draft) async {
              drafts.add(draft);
              return true;
            },
            readClipboard: () async => bootstrapLink,
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 400));
      await _goToConnectStep(tester);
      await _selectMethod(tester, 'paste');
      await tester.tap(find.byKey(const ValueKey('onboarding_paste_box')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('怎么连这台电脑？'), findsOneWidget);
      expect(
        tester.widget<TextField>(find.byKey(_addressKey)).controller!.text,
        'http://192.168.1.8:18800',
      );
      await tester.tap(find.byKey(const ValueKey('onboarding_primary_action')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(drafts, hasLength(1));
      expect(drafts.single.baseUrl, 'http://192.168.1.8:18800');
      expect(drafts.single.bootstrapToken, 'K7M9-2Q4X');
    });

    testWidgets('扫码识别 kimi-gateway://bootstrap 兼容链接', (tester) async {
      await _setSize(tester, const Size(390, 844));
      final calls = <(String, String)>[];
      await tester.pumpWidget(
        _app(
          OnboardingFlowPage(
            onConnect: (_) async => true,
            onScanQr: (context) async =>
                'kimi-gateway://bootstrap?baseUrl=192.168.1.9&code=ABCD-EFGH',
            onBootstrapLink: (baseUrl, token) async {
              calls.add((baseUrl, token));
            },
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 400));
      await _goToConnectStep(tester);
      await _selectMethod(tester, 'scan');
      await tester.tap(find.text('扫一扫'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(calls, [('http://192.168.1.9:18800', 'ABCD-EFGH')]);
    });

    testWidgets('onConnectFinished 存在时替代 onDone 并带上草稿', (tester) async {
      await _setSize(tester, const Size(390, 844));
      var doneCalls = 0;
      final finished = <OnboardingConnectDraft>[];
      await tester.pumpWidget(
        _app(
          OnboardingFlowPage(
            onDone: () => doneCalls++,
            onConnectFinished: finished.add,
            onConnect: (draft) async => true,
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 400));
      await _goToConnectStep(tester);
      await tester.enterText(find.byKey(_addressKey), '192.168.1.8');
      await tester.pump(const Duration(milliseconds: 200));
      await tester.tap(find.byKey(const ValueKey('onboarding_primary_action')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(doneCalls, 0);
      expect(finished, hasLength(1));
      expect(finished.single.baseUrl, 'http://192.168.1.8:18800');
    });

    testWidgets('扫码识别 HTTP /connect#b= 初始化二维码并回调地址与初始化码', (tester) async {
      await _setSize(tester, const Size(390, 844));
      final calls = <(String, String)>[];
      await tester.pumpWidget(
        _app(
          OnboardingFlowPage(
            onConnect: (_) async => true,
            onScanQr: (context) async =>
                'http://192.168.1.8:18800/connect#b=K7M9-2Q4X',
            onBootstrapLink: (baseUrl, token) async {
              calls.add((baseUrl, token));
            },
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 400));
      await _goToConnectStep(tester);
      await _selectMethod(tester, 'scan');
      await tester.tap(find.text('扫一扫'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(calls, [('http://192.168.1.8:18800', 'K7M9-2Q4X')]);
    });

    testWidgets('扫码识别 HTTP /connect#i= 邀请二维码并展示邀请预览', (tester) async {
      await _setSize(tester, const Size(390, 844));
      String? outBaseUrl;
      String? outCode;
      await tester.pumpWidget(
        _app(
          OnboardingFlowPage(
            onConnect: (_) async => true,
            onScanQr: (context) async =>
                'http://192.168.1.8:18800/connect#i=ABCD1234efgh',
            onInviteLink: (baseUrl, code) {
              outBaseUrl = baseUrl;
              outCode = code;
            },
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 400));
      await _goToConnectStep(tester);
      await _selectMethod(tester, 'scan');
      await tester.tap(find.text('扫一扫'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('接受邀请'), findsOneWidget);
      expect(find.text('接受邀请'), findsOneWidget);

      await tester.tap(find.text('接受邀请'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(outBaseUrl, 'http://192.168.1.8:18800');
      expect(outCode, 'ABCD1234efgh');
    });
  });
}
