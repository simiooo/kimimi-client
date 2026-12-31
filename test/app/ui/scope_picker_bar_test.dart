import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/app/theme/kimi_theme.dart';
import 'package:kimi_client/app/ui/scope_picker_bar.dart';
import 'package:kimi_client/features/composer/domain/composer_config_scope.dart';
import 'package:kimi_client/features/composer/domain/composer_models.dart';
import 'package:kimi_client/features/composer/ui/model_thinking_sheet.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('ScopePickerBar 切换作用域回调与清除自定义回调', (tester) async {
    ComposerConfigScope? selectedScope;
    var cleared = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: KimiTheme.light(),
        home: Scaffold(
          body: ScopePickerBar(
            selected: ComposerConfigScope.session,
            hasOverride: true,
            onChanged: (s) => selectedScope = s,
            onClear: () => cleared = true,
          ),
        ),
      ),
    );

    await tester.tap(find.byKey(const ValueKey('scope-tab-project')));
    await tester.pump();
    expect(selectedScope, ComposerConfigScope.project);

    await tester.tap(find.byKey(const Key('scope-follow-parent-button')));
    await tester.pump();
    expect(cleared, isTrue);
  });

  testWidgets('模型面板切到项目档并确定后通过 showModelThinkingSheet 返回对应 scope', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    ModelThinkingSelection? result;

    await tester.pumpWidget(
      MaterialApp(
        theme: KimiTheme.light(),
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async {
                result = await showModelThinkingSheet(
                  context,
                  models: const <ComposerModelOption>[
                    ComposerModelOption(modelId: 'm-global'),
                    ComposerModelOption(modelId: 'm-proj'),
                  ],
                  currentModel: 'm-global',
                  currentThinking: 'high',
                  enableScopePicker: true,
                  initialScope: 'global',
                  scopeValues: const <String, ModelThinkingSelection>{
                    'project': ModelThinkingSelection(
                      modelId: 'm-proj',
                      thinking: 'low',
                      scope: 'project',
                    ),
                  },
                  scopeHasOverride: const <String>{'project'},
                );
              },
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.tap(find.text('open'));
    for (var i = 0; i < 25; i++) {
      await tester.pump(const Duration(milliseconds: 30));
    }

    await tester.tap(find.byKey(const ValueKey('scope-tab-project')));
    await tester.pump();
    final confirmFinder = find.byKey(const Key('model-thinking-confirm'));
    await tester.ensureVisible(confirmFinder);
    await tester.pump();
    await tester.tap(confirmFinder);
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 40));
    }

    expect(result, isNotNull);
    expect(result!.modelId, 'm-proj');
    expect(result!.thinking, 'low');
    expect(result!.scope, 'project');
    expect(tester.takeException(), isNull);
  });
}
