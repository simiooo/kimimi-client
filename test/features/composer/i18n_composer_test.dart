import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/features/composer/composer_feature.dart';
import 'package:kimi_client/l10n/l10n.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('英文 locale 下模型思考面板显示英文文案', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        home: const Scaffold(body: ModelThinkingSheet(models: [])),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Model & thinking level'), findsOneWidget);
    expect(find.text('Select model'), findsOneWidget);
    expect(find.text('Thinking level'), findsOneWidget);
    expect(find.text('Confirm'), findsOneWidget);
  });

  testWidgets('无 delegate 时回落中文文案', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: ModelThinkingSheet(models: [])),
      ),
    );
    await tester.pump();

    expect(find.text('模型与思考等级'), findsOneWidget);
    expect(find.text('选择模型'), findsOneWidget);
    expect(find.text('思考等级'), findsOneWidget);
    expect(find.text('确定'), findsOneWidget);
  });

  test('AppLocalizationsEn 关键文案非空且为英文', () {
    final en = L10n.forCode('en');
    expect(en.navProjects, 'Projects');
    expect(en.compInputHint, isNotEmpty);
    expect(en.compUploadFailed, isNotEmpty);
    expect(en.attNetworkTimeout('timeout'), contains('timeout'));
    expect(en.collabOnlineCount(2), contains('2'));
    expect(en.routeRequestFailedWithCode(500), contains('500'));
  });
}
