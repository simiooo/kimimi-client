import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/app/theme/kimi_theme.dart';
import 'package:kimi_client/features/chat/domain/conversation_domain.dart';
import 'package:kimi_client/features/chat/ui/chat_ui.dart';
import 'package:kimi_client/l10n/gen/app_localizations_en.dart';
import 'package:kimi_client/l10n/gen/app_localizations_zh.dart';
import 'package:kimi_client/l10n/l10n.dart';
import 'package:material_ui/material_ui.dart';

import 'ui_test_support.dart';

Widget _localizedApp({required Locale locale, required Widget home}) {
  return MaterialApp(
    theme: KimiTheme.light(),
    locale: locale,
    supportedLocales: AppLocalizations.supportedLocales,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    home: home,
  );
}

ConversationState _activityState() {
  return ConversationState(
    turns: <ChatTurn>[
      makeTurn(
        items: <ChatItem>[
          toolItem(
            itemId: 't1',
            status: 'ended',
            stage: 'executing',
            input: const <String, dynamic>{'command': 'echo hi'},
            fields: const <String, dynamic>{'duration_ms': 14000},
          ),
          assistantItem(itemId: 'sep', text: 'next'),
          toolItem(
            itemId: 't2',
            status: 'ended',
            stage: 'executing',
            input: const <String, dynamic>{'command': 'ls'},
          ),
          toolItem(
            itemId: 't3',
            status: 'ended',
            stage: 'executing',
            input: const <String, dynamic>{'command': 'pwd'},
          ),
          toolItem(
            itemId: 't4',
            status: 'ended',
            stage: 'executing',
            input: const <String, dynamic>{'command': 'whoami'},
          ),
        ],
      ),
    ],
  );
}

void main() {
  test('chat ARB en and zh copy differs and is non-empty', () {
    final en = AppLocalizationsEn();
    final zh = AppLocalizationsZh();

    expect(en.chatActivityRanCommand(1), 'Ran 1 command');
    expect(en.chatActivityRanCommands(3), 'Ran 3 commands');
    expect(zh.chatActivityRanCommand(1), isNotEmpty);
    expect(zh.chatActivityRanCommands(3), isNotEmpty);
    expect(zh.chatActivityRanCommands(3), isNot(en.chatActivityRanCommands(3)));

    expect(en.chatPhaseThinking, isNotEmpty);
    expect(zh.chatPhaseThinking, isNotEmpty);
    expect(en.chatPhaseThinking, isNot(zh.chatPhaseThinking));

    expect(en.chatContextUsageTitle, 'Context');
    expect(en.chatApprovalAllowOnce, 'Allow once');
    expect(en.chatInputHint, 'Message');
    expect(zh.chatContextUsageTitle, isNotEmpty);
    expect(zh.chatApprovalAllowOnce, isNotEmpty);
    expect(zh.chatInputHint, isNotEmpty);
    expect(zh.chatContextUsageTitle, isNot(en.chatContextUsageTitle));
  });

  testWidgets('English locale renders Ran 1 command and Ran 3 commands', (
    tester,
  ) async {
    await setTestSurface(tester, const Size(390, 844));
    await tester.pumpWidget(
      _localizedApp(
        locale: const Locale('en'),
        home: ChatDetailPage(
          sessionId: 's1',
          title: 'T',
          state: _activityState(),
        ),
      ),
    );
    await pumpFrames(tester);
    expect(find.text('Ran 1 command · 14s'), findsOneWidget);
    expect(find.text('Ran 3 commands'), findsOneWidget);
    expect(find.textContaining('执行了'), findsNothing);
  });

  testWidgets('Chinese locale keeps original activity titles', (tester) async {
    await setTestSurface(tester, const Size(390, 844));
    await tester.pumpWidget(
      _localizedApp(
        locale: const Locale('zh'),
        home: ChatDetailPage(
          sessionId: 's1',
          title: 'T',
          state: _activityState(),
        ),
      ),
    );
    await pumpFrames(tester);
    expect(find.text('执行了 1 条命令 · 14s'), findsOneWidget);
    expect(find.text('执行了 3 条命令'), findsOneWidget);
    expect(find.text('Ran 1 command · 14s'), findsNothing);
  });

  testWidgets('ConversationStatusBar follows en and zh locale', (tester) async {
    await setTestSurface(tester, const Size(390, 200));
    final state = const ConversationState();
    final status = ConversationStatus(phase: ConversationPhase.thinking);

    await tester.pumpWidget(
      _localizedApp(
        locale: const Locale('en'),
        home: Scaffold(
          body: ConversationStatusBar(status: status, state: state, nowMs: 0),
        ),
      ),
    );
    await pumpFrames(tester);
    expect(find.text('Thinking…'), findsOneWidget);

    await tester.pumpWidget(
      _localizedApp(
        locale: const Locale('zh'),
        home: Scaffold(
          body: ConversationStatusBar(status: status, state: state, nowMs: 0),
        ),
      ),
    );
    await pumpFrames(tester);
    expect(find.text('思考中…'), findsOneWidget);
  });
}
