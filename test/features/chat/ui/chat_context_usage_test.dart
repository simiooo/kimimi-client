import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/app/theme/kimi_theme.dart';
import 'package:kimi_client/features/chat/domain/conversation_domain.dart';
import 'package:kimi_client/features/chat/ui/chat_ui.dart';
import 'package:kimi_protocol/kimi_protocol.dart';
import 'package:material_ui/material_ui.dart';

import 'ui_test_support.dart';

void main() {
  group('ContextUsageRing 百分比与颜色分档', () {
    testWidgets('23%/65%/86% 分别映射主色/琥珀/红，max=0 显示 --', (tester) async {
      ContextUsage usage(int used, int max) => ContextUsage.fromWsContext(
        <String, dynamic>{'context_tokens': used, 'max_context_tokens': max},
      );

      await tester.pumpWidget(
        wrapScaffold(
          Column(
            children: [
              ContextUsageRing(usage: usage(23, 100)),
              ContextUsageRing(usage: usage(65, 100)),
              ContextUsageRing(usage: usage(86, 100)),
              ContextUsageRing(usage: usage(60, 100)),
              ContextUsageRing(usage: usage(85, 100)),
              ContextUsageRing(usage: usage(500, 0)),
            ],
          ),
        ),
      );
      await pumpFrames(tester);
      final tokens = KimiTokens.of(
        tester.element(find.byType(ContextUsageRing).first),
      );
      final rings = tester
          .widgetList<ContextUsageRing>(find.byType(ContextUsageRing))
          .toList();
      expect(rings[0].resolveColor(tokens), tokens.brand);
      expect(rings[1].resolveColor(tokens), tokens.warning);
      expect(rings[2].resolveColor(tokens), tokens.danger);
      expect(rings[3].resolveColor(tokens), tokens.warning);
      expect(rings[4].resolveColor(tokens), tokens.warning);
      expect(rings[5].resolveColor(tokens), tokens.textTertiary);

      expect(find.text('23%'), findsOneWidget);
      expect(find.text('65%'), findsOneWidget);
      expect(find.text('86%'), findsOneWidget);
      expect(find.text('--'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('ChatDetailPage 上下文入口与面板', () {
    testWidgets('点击 ContextRing 打开 ContextUsageSheet 并展示占用摘要', (tester) async {
      await setTestSurface(tester, const Size(390, 844));
      await tester.pumpWidget(
        wrapTestApp(
          ChatDetailPage(
            sessionId: 's1',
            title: 'T',
            state: const ConversationState(
              contextTokens: 46000,
              maxContextTokens: 200000,
              model: 'faux/test-model',
            ),
          ),
        ),
      );
      await pumpFrames(tester);
      expect(find.byKey(const Key('context-usage-ring-label')), findsOneWidget);
      expect(find.text('23%'), findsOneWidget);

      await tester.tap(find.byKey(const Key('context-usage-ring')));
      await pumpFrames(
        tester,
        frames: 20,
        step: const Duration(milliseconds: 20),
      );
      expect(find.byKey(const Key('context-sheet-title')), findsOneWidget);
      expect(find.text('46000 / 200000 tokens'), findsOneWidget);
      expect(find.text('剩余可用 154000 tokens'), findsOneWidget);
      expect(find.text('23%'), findsWidgets);
      expect(
        find.byKey(const Key('context-items-unavailable')),
        findsOneWidget,
      );
      expect(find.text('上下文明细暂不可用'), findsOneWidget);
      await tester.tap(find.byKey(const Key('context-usage-close')));
      await pumpFrames(
        tester,
        frames: 20,
        step: const Duration(milliseconds: 20),
      );
      expect(find.byKey(const Key('context-sheet-title')), findsNothing);
    });

    testWidgets('上下文条目加载失败→点击重试→成功展示条目', (tester) async {
      loadCalls = 0;
      await setTestSurface(tester, const Size(390, 844));
      await tester.pumpWidget(
        wrapScaffold(
          SizedBox(
            height: 760,
            child: ContextUsageSheet(
              usage: ContextUsage.fromWsContext(const <String, dynamic>{
                'context_tokens': 34000,
                'max_context_tokens': 200000,
              }),
              loadContextItems: () async {
                loadCalls++;
                if (loadCalls == 1) {
                  throw Exception('network down');
                }
                return <Map<String, dynamic>>[
                  <String, dynamic>{
                    'role': 'system',
                    'type': 'system',
                    'tokens': 1200,
                    'preview': '系统提示摘要',
                  },
                  <String, dynamic>{
                    'role': 'user',
                    'tokens': 800,
                    'text': '用户输入文本',
                  },
                ];
              },
            ),
          ),
        ),
      );
      await pumpFrames(tester);
      expect(loadCalls, 1);
      expect(find.byKey(const Key('context-items-error')), findsOneWidget);
      expect(find.textContaining('条目加载失败'), findsOneWidget);
      await tester.tap(find.byKey(const Key('context-items-retry-button')));
      await pumpFrames(tester);
      expect(loadCalls, 2);
      expect(find.byKey(const Key('context-items-list')), findsOneWidget);
      expect(find.text('系统提示摘要'), findsOneWidget);
      expect(find.text('用户输入文本'), findsOneWidget);
      expect(find.text('1.2k'), findsOneWidget);
      expect(find.text('系统提示词'), findsOneWidget);
      expect(find.text('用户消息'), findsOneWidget);
    });

    testWidgets('只看模型可见上下文开关调用回调并过滤压缩前历史', (tester) async {
      await setTestSurface(tester, const Size(390, 844));
      final toggles = <bool>[];
      final controller = ChatViewController(
        initialState: ConversationState(
          contextTokens: 1000,
          maxContextTokens: 10000,
          turns: <ChatTurn>[
            makeTurn(
              turnId: 'turn-1',
              ordinal: 0,
              items: <ChatItem>[
                userItem(itemId: 'u-pre', text: 'PRE_COMPACTION_MSG'),
              ],
            ),
            makeTurn(
              turnId: 'turn-2',
              ordinal: 1,
              items: <ChatItem>[
                compactionItem(itemId: 'c1'),
                userItem(itemId: 'u-post', text: 'POST_COMPACTION_MSG'),
              ],
            ),
          ],
        ),
      );
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        wrapTestApp(
          ChatDetailPage(
            sessionId: 's1',
            title: 'T',
            controller: controller,
            onShowModelContextOnlyChanged: toggles.add,
          ),
        ),
      );
      await pumpFrames(tester);
      expect(find.text('PRE_COMPACTION_MSG'), findsOneWidget);
      expect(find.text('POST_COMPACTION_MSG'), findsOneWidget);

      await tester.tap(find.byKey(const Key('context-usage-ring')));
      await pumpFrames(
        tester,
        frames: 20,
        step: const Duration(milliseconds: 20),
      );
      await tester.tap(find.byKey(const Key('context-model-only-switch')));
      await pumpFrames(tester);
      expect(toggles, [true]);
      expect(controller.showModelContextOnly, isTrue);
      final switchTile = tester.widget<SwitchListTile>(
        find.byKey(const Key('context-model-only-switch')),
      );
      expect(switchTile.value, isTrue);

      await tester.tap(find.byKey(const Key('context-usage-close')));
      await pumpFrames(
        tester,
        frames: 20,
        step: const Duration(milliseconds: 20),
      );
      expect(find.text('PRE_COMPACTION_MSG'), findsNothing);
      expect(find.text('POST_COMPACTION_MSG'), findsOneWidget);
    });

    testWidgets('maxContextTokens=0 时面板显示 -- 且不崩溃', (tester) async {
      await setTestSurface(tester, const Size(390, 844));
      await tester.pumpWidget(
        wrapScaffold(
          SizedBox(
            height: 700,
            child: ContextUsageSheet(
              usage: ContextUsage.fromWsContext(const <String, dynamic>{
                'context_tokens': 500,
                'max_context_tokens': 0,
              }),
            ),
          ),
        ),
      );
      await pumpFrames(tester);
      expect(find.text('500 / -- tokens'), findsOneWidget);
      expect(find.text('--'), findsOneWidget);
      expect(find.text('上下文上限未知，仅展示已用 token'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Compact 确认说明、提交中防连点与 accepted_as queue 提示', (tester) async {
      await setTestSurface(tester, const Size(390, 844));
      final completer = Completer<CompactAck>();
      var calls = 0;
      String? capturedInstruction;
      await tester.pumpWidget(
        wrapScaffold(
          SizedBox(
            height: 760,
            child: ContextUsageSheet(
              usage: ContextUsage.fromWsContext(const <String, dynamic>{
                'context_tokens': 1000,
                'max_context_tokens': 10000,
              }),
              onCompact: (instruction) {
                calls++;
                capturedInstruction = instruction;
                return completer.future;
              },
            ),
          ),
        ),
      );
      await pumpFrames(tester);
      await tester.tap(find.byKey(const Key('compact-button')));
      await pumpFrames(
        tester,
        frames: 12,
        step: const Duration(milliseconds: 20),
      );
      expect(find.byKey(const Key('compact-confirm-dialog')), findsOneWidget);
      expect(find.text('压缩后会话历史保留但模型上下文将精简'), findsOneWidget);
      await tester.enterText(
        find.byKey(const Key('compact-instruction-field')),
        '保留未完成步骤',
      );
      await tester.tap(find.byKey(const Key('compact-confirm-button')));
      await pumpFrames(
        tester,
        frames: 12,
        step: const Duration(milliseconds: 20),
      );
      expect(calls, 1);
      expect(capturedInstruction, '保留未完成步骤');
      expect(find.byKey(const Key('compact-submitting-text')), findsOneWidget);
      final compactButton = tester.widget<FilledButton>(
        find.byKey(const Key('compact-button')),
      );
      expect(compactButton.onPressed, isNull);
      await tester.tap(
        find.byKey(const Key('compact-button')),
        warnIfMissed: false,
      );
      await pumpFrames(tester);
      expect(calls, 1);
      completer.complete(const CompactAck(acceptedAs: 'queue', promptId: 'p1'));
      await pumpFrames(tester);
      expect(find.text('已加入压缩队列'), findsOneWidget);
      expect(find.byKey(const Key('compact-submitting-text')), findsNothing);
    });

    testWidgets('Compact accepted_as compact 显示已开始压缩；失败内联错误可重试', (
      tester,
    ) async {
      await setTestSurface(tester, const Size(390, 844));
      var calls = 0;
      await tester.pumpWidget(
        wrapScaffold(
          SizedBox(
            height: 760,
            child: ContextUsageSheet(
              usage: ContextUsage.fromWsContext(const <String, dynamic>{
                'context_tokens': 1000,
                'max_context_tokens': 10000,
              }),
              onCompact: (instruction) async {
                calls++;
                if (calls == 1) {
                  throw Exception('compact failed');
                }
                return const CompactAck(acceptedAs: 'compact', promptId: 'p2');
              },
            ),
          ),
        ),
      );
      await pumpFrames(tester);
      await tester.tap(find.byKey(const Key('compact-button')));
      await pumpFrames(
        tester,
        frames: 12,
        step: const Duration(milliseconds: 20),
      );
      await tester.tap(find.byKey(const Key('compact-confirm-button')));
      await pumpFrames(
        tester,
        frames: 12,
        step: const Duration(milliseconds: 20),
      );
      expect(calls, 1);
      expect(find.byKey(const Key('compact-error-message')), findsOneWidget);
      expect(find.textContaining('压缩失败'), findsOneWidget);
      await tester.tap(find.byKey(const Key('compact-retry-button')));
      await pumpFrames(tester);
      expect(calls, 2);
      expect(find.text('已开始压缩'), findsOneWidget);
    });
  });

  group('模型与 thinking 选择', () {
    const models = <ModelOption>[
      ModelOption(
        id: 'kimi-k2',
        label: 'Kimi K2',
        supportEfforts: <String>['off', 'low', 'high'],
        defaultEffort: 'low',
      ),
      ModelOption(
        id: 'faux/test-model',
        label: 'Test Model',
        supportEfforts: <String>['off', 'on', 'medium'],
        defaultEffort: 'medium',
      ),
    ];

    testWidgets('ModelThinkingPickerSheet 选择 model 与 thinking 后返回结果', (
      tester,
    ) async {
      await setTestSurface(tester, const Size(390, 844));
      ModelThinkingSelection? result;
      await tester.pumpWidget(
        wrapTestApp(
          Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                key: const Key('open-model-picker'),
                onPressed: () async {
                  result = await showModelThinkingPickerSheet(
                    context,
                    models: models,
                    initialSelection: const ModelThinkingSelection(
                      modelId: 'kimi-k2',
                      thinking: 'low',
                    ),
                  );
                },
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.byKey(const Key('open-model-picker')));
      await pumpFrames(
        tester,
        frames: 20,
        step: const Duration(milliseconds: 20),
      );
      expect(find.byKey(const Key('model-picker-title')), findsOneWidget);
      expect(
        find.byKey(const ValueKey('model-option-kimi-k2')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('model-option-faux/test-model')),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const Key('model-picker-thinking-row')));
      await pumpFrames(tester);
      expect(find.byKey(const ValueKey('thinking-option-low')), findsOneWidget);
      expect(
        find.byKey(const ValueKey('thinking-option-high')),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const Key('model-picker-thinking-row')));
      await pumpFrames(tester);
      await tester.tap(
        find.byKey(const ValueKey('model-option-faux/test-model')),
      );
      await pumpFrames(tester);
      await tester.tap(find.byKey(const Key('model-picker-thinking-row')));
      await pumpFrames(tester);
      expect(find.byKey(const ValueKey('thinking-option-on')), findsOneWidget);
      expect(find.byKey(const ValueKey('thinking-option-high')), findsNothing);
      await tester.tap(find.byKey(const ValueKey('thinking-option-on')));
      await pumpFrames(tester);
      await tester.tap(find.byKey(const Key('model-picker-confirm')));
      await pumpFrames(
        tester,
        frames: 20,
        step: const Duration(milliseconds: 20),
      );
      expect(
        result,
        const ModelThinkingSelection(
          modelId: 'faux/test-model',
          thinking: 'on',
        ),
      );
    });

    testWidgets('页面模型 pill 显示 model/thinking，onOpenModelPicker 优先回调', (
      tester,
    ) async {
      await setTestSurface(tester, const Size(390, 844));
      var pickerOpened = 0;
      await tester.pumpWidget(
        wrapTestApp(
          ChatDetailPage(
            sessionId: 's1',
            title: 'T',
            modelOptions: models,
            onOpenModelPicker: () => pickerOpened++,
            state: const ConversationState(
              model: 'faux/test-model',
              thinking: 'on',
            ),
          ),
        ),
      );
      await pumpFrames(tester);
      expect(find.text('faux/test-model · thinking: on'), findsOneWidget);
      await tester.tap(find.byKey(const Key('chat-model-pill')));
      await pumpFrames(tester);
      expect(pickerOpened, 1);

      ModelThinkingSelection? changed;
      await tester.pumpWidget(
        wrapTestApp(
          ChatDetailPage(
            sessionId: 's1',
            title: 'T',
            modelOptions: models,
            onModelThinkingChanged: (value) => changed = value,
            state: const ConversationState(model: 'kimi-k2', thinking: 'low'),
          ),
        ),
      );
      await pumpFrames(tester);
      await tester.tap(find.byKey(const Key('chat-model-pill')));
      await pumpFrames(
        tester,
        frames: 20,
        step: const Duration(milliseconds: 20),
      );
      await tester.tap(
        find.byKey(const ValueKey('model-option-faux/test-model')),
      );
      await pumpFrames(tester);
      await tester.tap(find.byKey(const Key('model-picker-thinking-row')));
      await pumpFrames(tester);
      await tester.tap(find.byKey(const ValueKey('thinking-option-medium')));
      await pumpFrames(tester);
      await tester.tap(find.byKey(const Key('model-picker-confirm')));
      await pumpFrames(
        tester,
        frames: 20,
        step: const Duration(milliseconds: 20),
      );
      expect(
        changed,
        const ModelThinkingSelection(
          modelId: 'faux/test-model',
          thinking: 'medium',
        ),
      );
    });
  });
}

int loadCalls = 0;
