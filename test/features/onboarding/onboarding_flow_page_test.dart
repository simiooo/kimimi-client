import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/app/theme/kimi_theme.dart';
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
  await _tapAndAdvance(tester, find.byKey(const ValueKey('onboarding_next')));
}

const _addressKey = ValueKey('onboarding_address_field');

void main() {
  group('OnboardingFlowPage 三幕流程', () {
    testWidgets(
      'navigates all acts, highlights capability, keeps input on back',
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

        // 第 2 幕
        await _tapAndAdvance(
          tester,
          find.byKey(const ValueKey('onboarding_start')),
        );
        expect(find.text('怎么连这台电脑？'), findsOneWidget);
        expect(find.text('扫码连接'), findsOneWidget);
        expect(find.text('粘贴链接'), findsOneWidget);
        expect(find.text('手动输入'), findsOneWidget);
        expect(find.byKey(const ValueKey('onboarding_back')), findsOneWidget);
        expect(find.byKey(const ValueKey('onboarding_skip')), findsOneWidget);
        // 默认选中手动输入
        expect(find.byIcon(Icons.check_circle), findsOneWidget);
        expect(
          find.byKey(const ValueKey('onboarding_method_hint_manual')),
          findsOneWidget,
        );

        await tester.tap(find.text('扫码连接'));
        await tester.pump(const Duration(milliseconds: 200));
        expect(find.byIcon(Icons.check_circle), findsOneWidget);
        expect(
          find.byKey(const ValueKey('onboarding_method_hint_scan')),
          findsOneWidget,
        );
        expect(drafts, isEmpty);

        await tester.tap(find.text('手动输入'));
        await tester.pump(const Duration(milliseconds: 200));

        // 第 3 幕
        await _tapAndAdvance(
          tester,
          find.byKey(const ValueKey('onboarding_next')),
        );
        expect(find.text('连上电脑'), findsOneWidget);
        expect(find.byKey(const ValueKey('onboarding_skip')), findsNothing);
        expect(find.text('扫码'), findsOneWidget);
        expect(find.text('粘贴邀请'), findsOneWidget);
        expect(find.text('手动输入'), findsOneWidget);

        await tester.enterText(find.byKey(_addressKey), '192.168.1.8:18800');
        await tester.pump(const Duration(milliseconds: 200));
        expect(
          find.byKey(const ValueKey('onboarding_device_preview')),
          findsOneWidget,
        );
        expect(find.text('我的电脑'), findsOneWidget);
        expect(
          find.byKey(const ValueKey('onboarding_preview_address')),
          findsOneWidget,
        );
        expect(drafts, isEmpty);

        // 分段切换无网络调用、无数据写入
        await tester.tap(find.text('扫码'));
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.text('扫一扫'), findsOneWidget);
        await tester.tap(find.text('粘贴邀请'));
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.text('粘贴链接或邀请码'), findsOneWidget);
        await tester.tap(find.text('手动输入'));
        await tester.pump(const Duration(milliseconds: 300));
        expect(
          tester.widget<TextField>(find.byKey(_addressKey)).controller!.text,
          '192.168.1.8:18800',
        );
        expect(drafts, isEmpty);

        // 返回上一幕再前进，输入保留
        await _tapAndAdvance(
          tester,
          find.byKey(const ValueKey('onboarding_back')),
        );
        expect(find.text('怎么连这台电脑？'), findsOneWidget);
        await _tapAndAdvance(
          tester,
          find.byKey(const ValueKey('onboarding_next')),
        );
        expect(
          tester.widget<TextField>(find.byKey(_addressKey)).controller!.text,
          '192.168.1.8:18800',
        );
        expect(
          find.byKey(const ValueKey('onboarding_device_preview')),
          findsOneWidget,
        );
        expect(drafts, isEmpty);
      },
    );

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
        find.byKey(const ValueKey('onboarding_device_preview')),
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
        find.descendant(
          of: find.byKey(const ValueKey('onboarding_device_preview')),
          matching: find.text('书房主机'),
        ),
        findsOneWidget,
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

      await _tapAndAdvance(
        tester,
        find.byKey(const ValueKey('onboarding_paste_entry')),
      );
      expect(
        find.byKey(const ValueKey('onboarding_invite_preview')),
        findsOneWidget,
      );
      expect(find.text('收到一份邀请'), findsOneWidget);
      expect(find.text('接受邀请'), findsOneWidget);

      await tester.tap(find.text('接受邀请'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(outBaseUrl, 'http://192.168.1.8:18800');
      expect(outCode, 'ABC123');
      expect(connectCalls, 0);
      expect(await prefs.isCompleted(), isTrue);
    });

    testWidgets('paste segment box reads clipboard and triggers invite', (
      tester,
    ) async {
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

      await tester.tap(find.text('粘贴邀请'));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.byKey(const ValueKey('onboarding_paste_box')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('收到一份邀请'), findsOneWidget);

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

      await tester.tap(find.text('扫码'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(scanCalls, 0);
      await tester.tap(find.text('扫一扫'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(scanCalls, 1);
      expect(find.text('收到一份邀请'), findsOneWidget);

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

    testWidgets('three acts contain zero technical jargon', (tester) async {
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

      await _tapAndAdvance(
        tester,
        find.byKey(const ValueKey('onboarding_next')),
      );
      expectNoJargon(tester, '第 3 幕');

      await tester.tap(
        find.byKey(const ValueKey('onboarding_advanced_toggle')),
      );
      await tester.pump(const Duration(milliseconds: 300));
      expectNoJargon(tester, '第 3 幕高级选项');

      await tester.enterText(find.byKey(_addressKey), '192.168.1.8:18800');
      await tester.pump(const Duration(milliseconds: 200));
      expectNoJargon(tester, '第 3 幕设备预览');

      await tester.tap(find.text('粘贴邀请'));
      await tester.pump(const Duration(milliseconds: 300));
      expectNoJargon(tester, '第 3 幕粘贴邀请');

      await tester.tap(find.byKey(const ValueKey('onboarding_paste_box')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expectNoJargon(tester, '第 3 幕邀请预览');

      await tester.tap(find.text('扫码'));
      await tester.pump(const Duration(milliseconds: 300));
      expectNoJargon(tester, '第 3 幕扫码');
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

          await _tapAndAdvance(
            tester,
            find.byKey(const ValueKey('onboarding_next')),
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

          await tester.tap(find.text('扫码'));
          await tester.pump(const Duration(milliseconds: 300));
          expect(tester.takeException(), isNull);

          await tester.tap(find.text('粘贴邀请'));
          await tester.pump(const Duration(milliseconds: 300));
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

      await _tapAndAdvance(
        tester,
        find.byKey(const ValueKey('onboarding_next')),
        duration: const Duration(milliseconds: 10),
      );
      await tester.enterText(find.byKey(_addressKey), '192.168.1.8:18800');
      await tester.pump(const Duration(milliseconds: 50));
      expect(
        find.byKey(const ValueKey('onboarding_device_preview')),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('onboarding_primary_action')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(drafts.length, 1);
    });
  });

  group('OnboardingFlowPage 手势与连接方式', () {
    testWidgets('水平手势左右滑动切换三幕，圆点点击与底部按钮同步', (tester) async {
      await _setSize(tester, const Size(390, 844));
      await tester.pumpWidget(
        _app(OnboardingFlowPage(onConnect: (_) async => true)),
      );
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('灵感，接着聊'), findsOneWidget);

      await tester.fling(find.byType(PageView), const Offset(-320, 0), 1000);
      await tester.pumpAndSettle();
      expect(find.text('怎么连这台电脑？'), findsOneWidget);
      expect(find.byKey(const ValueKey('onboarding_next')), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('onboarding_progress_tap_2')));
      await tester.pumpAndSettle();
      expect(find.text('连上电脑'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('onboarding_primary_action')),
        findsOneWidget,
      );

      await tester.fling(find.byType(PageView), const Offset(320, 0), 1000);
      await tester.pumpAndSettle();
      expect(find.text('怎么连这台电脑？'), findsOneWidget);

      await tester.fling(find.byType(PageView), const Offset(320, 0), 1000);
      await tester.pumpAndSettle();
      expect(find.text('灵感，接着聊'), findsOneWidget);
    });

    testWidgets('第 2 幕选连接方式卡后第 3 幕展示对应输入体', (tester) async {
      await _setSize(tester, const Size(390, 844));
      await tester.pumpWidget(
        _app(OnboardingFlowPage(onConnect: (_) async => true)),
      );
      await tester.pump(const Duration(milliseconds: 400));
      await _tapAndAdvance(
        tester,
        find.byKey(const ValueKey('onboarding_start')),
      );

      // 扫码连接
      await tester.tap(find.byKey(const ValueKey('onboarding_method_scan')));
      await tester.pump(const Duration(milliseconds: 200));
      await _tapAndAdvance(
        tester,
        find.byKey(const ValueKey('onboarding_next')),
      );
      expect(find.text('扫一扫'), findsOneWidget);
      expect(find.byKey(_addressKey), findsNothing);

      // 返回选择粘贴链接
      await _tapAndAdvance(
        tester,
        find.byKey(const ValueKey('onboarding_back')),
      );
      await tester.tap(find.byKey(const ValueKey('onboarding_method_paste')));
      await tester.pump(const Duration(milliseconds: 200));
      await _tapAndAdvance(
        tester,
        find.byKey(const ValueKey('onboarding_next')),
      );
      expect(
        find.byKey(const ValueKey('onboarding_paste_box')),
        findsOneWidget,
      );
      expect(find.byKey(_addressKey), findsNothing);

      // 返回选择手动输入
      await _tapAndAdvance(
        tester,
        find.byKey(const ValueKey('onboarding_back')),
      );
      await tester.tap(find.byKey(const ValueKey('onboarding_method_manual')));
      await tester.pump(const Duration(milliseconds: 200));
      await _tapAndAdvance(
        tester,
        find.byKey(const ValueKey('onboarding_next')),
      );
      expect(find.byKey(_addressKey), findsOneWidget);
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
      expect(find.text('怎么连这台电脑？'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('onboarding_method_hint_manual')),
        findsOneWidget,
      );

      await tester.fling(find.byType(PageView), const Offset(-320, 0), 1000);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(
        tester.widget<TextField>(find.byKey(_addressKey)).controller!.text,
        '192.168.1.8',
      );
      expect(
        find.byKey(const ValueKey('onboarding_method_hint_manual')),
        findsNothing,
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
      await _tapAndAdvance(
        tester,
        find.byKey(const ValueKey('onboarding_paste_entry')),
      );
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
      await _tapAndAdvance(
        tester,
        find.byKey(const ValueKey('onboarding_paste_entry')),
      );
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('连上电脑'), findsOneWidget);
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
      await tester.tap(find.text('扫码'));
      await tester.pump(const Duration(milliseconds: 300));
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
  });
}
