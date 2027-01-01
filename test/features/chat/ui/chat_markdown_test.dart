import 'package:flutter_test/flutter_test.dart';
import 'package:gpt_markdown/gpt_markdown.dart';
import 'package:kimi_client/app/theme/kimi_theme.dart';
import 'package:kimi_client/features/chat/ui/chat_markdown.dart';
import 'package:material_ui/material_ui.dart';

import 'ui_test_support.dart';

Iterable<CodeTextSpan> _collectCodeSpans(InlineSpan span) sync* {
  if (span is CodeTextSpan) yield span;
  if (span is TextSpan) {
    for (final child in span.children ?? const <InlineSpan>[]) {
      yield* _collectCodeSpans(child);
    }
  }
}

void main() {
  testWidgets('ChatMarkdown 样式对齐黑白灰无边框规范且 390 宽不溢出', (tester) async {
    await setTestSurface(tester, const Size(390, 844));
    final tokens = KimiTokens.light();
    final longLine = 'final value = "${'very-long-token-' * 12}";';
    final markdown =
        '# 一级标题\n\n'
        '这是正文段落，含行内代码 `flutter test` 与 [链接](https://example.com)。\n\n'
        '## 二级标题\n\n'
        '> 引用块内容\n\n'
        '- 列表一\n'
        '- 列表二\n\n'
        '```dart\n'
        'void main() {\n'
        '  $longLine\n'
        '}\n'
        '```\n\n'
        '| 列 A | 列 B |\n'
        '| --- | --- |\n'
        '| 1 | 2 |\n\n'
        '---\n\n'
        '结尾。';

    await tester.pumpWidget(
      wrapTestApp(
        Scaffold(
          body: SingleChildScrollView(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: ChatMarkdown(markdown),
            ),
          ),
        ),
      ),
    );
    await pumpFrames(tester);
    expect(tester.takeException(), isNull);

    final theme = tester.widget<GptMarkdownTheme>(
      find.byType(GptMarkdownTheme),
    );
    final mdTheme = theme.gptThemeData;
    expect(mdTheme.h1?.fontSize, 20);
    expect(mdTheme.h1?.fontWeight, FontWeight.w600);
    expect(mdTheme.h2?.fontSize, 18);
    expect(mdTheme.h3?.fontSize, 16.5);
    expect(mdTheme.h4?.fontSize, 15);
    expect(mdTheme.autoAddDividerLineAfterH1, isFalse);
    expect(mdTheme.linkColor, const Color(0xFF0A5AD0));

    final sheet = mdTheme.styleSheet;
    expect(sheet.heading?.showDivider, isFalse);
    expect(sheet.blockQuote?.barWidth, 0);
    expect(sheet.blockQuote?.barColor, Colors.transparent);
    expect(sheet.blockQuote?.backgroundColor, Colors.transparent);
    final quoteCard = tester.widget<Container>(
      find.byKey(const Key('chat-blockquote-card')),
    );
    final quoteDecoration = quoteCard.decoration as ShapeDecoration;
    expect(quoteDecoration.color, tokens.bgElevated);
    final quoteShape = quoteDecoration.shape as RoundedSuperellipseBorder;
    expect(quoteShape.borderRadius.resolve(TextDirection.ltr).topLeft.x, 20);
    expect(sheet.blockQuote?.textStyle?.color, tokens.textSecondary);
    expect(sheet.link?.color, const Color(0xFF0A5AD0));
    expect(sheet.link?.decoration, TextDecoration.underline);
    expect(sheet.hr?.thickness, 1);
    expect(sheet.hr?.color, tokens.borderSubtle);
    expect(sheet.codeBlock?.borderColor, Colors.transparent);
    expect(sheet.codeBlock?.borderWidth, 0);
    expect(sheet.codeBlock?.borderRadius, const Radius.circular(24));

    final gptMarkdown = tester.widget<GptMarkdown>(find.byType(GptMarkdown));
    expect(gptMarkdown.style?.fontSize, 15);
    expect(gptMarkdown.style?.height, 1.6);
    expect(gptMarkdown.style?.color, tokens.textPrimary);
    expect(gptMarkdown.style?.fontWeight, FontWeight.w400);

    final inline = gptMarkdown.inlineCodeStyle!;
    expect(inline.fontFamily, 'monospace');
    expect(inline.fontFamilyPackage, isNull);
    expect(inline.fontSizeFactor, 0.92);
    expect(inline.fontWeight, FontWeight.w500);
    expect(inline.color, tokens.textPrimary);
    expect(inline.backgroundColor, Colors.transparent);
    expect(inline.borderColor, Colors.transparent);
    expect(inline.borderWidth, 0.0);
    expect(inline.borderRadius, Radius.zero);
    expect(inline.padding, const EdgeInsets.symmetric(horizontal: 1));

    final codeSpans = <CodeTextSpan>[];
    for (final rich in tester.widgetList<RichText>(
      find.byWidgetPredicate((widget) => widget is RichText),
    )) {
      codeSpans.addAll(_collectCodeSpans(rich.text));
    }
    expect(codeSpans, isNotEmpty);
    for (final span in codeSpans) {
      expect(span.codeStyle.borderWidth, 0.0);
      expect(span.codeStyle.borderColor, Colors.transparent);
      expect(span.codeStyle.backgroundColor, Colors.transparent);
      expect(span.codeStyle.fontFamily, 'monospace');
    }

    expect(find.byType(ChatCodeBlock), findsOneWidget);
    final blockContainers = tester.widgetList<Container>(
      find.descendant(
        of: find.byType(ChatCodeBlock),
        matching: find.byType(Container),
      ),
    );
    final shapeDecorations = blockContainers
        .map((container) => container.decoration)
        .whereType<ShapeDecoration>()
        .toList(growable: false);
    expect(shapeDecorations, isNotEmpty);
    expect(shapeDecorations.first.color, tokens.bgElevated);
    final shape = shapeDecorations.first.shape;
    expect(shape, isA<RoundedSuperellipseBorder>());
    expect(
      (shape as RoundedSuperellipseBorder).borderRadius,
      BorderRadius.circular(24),
    );
    expect(shape.side, BorderSide.none);
    for (final container in blockContainers) {
      final decoration = container.decoration;
      if (decoration is BoxDecoration) {
        expect(decoration.border, isNull);
      }
    }
  });
  testWidgets('主题输入不变时复用同一 GptMarkdownThemeData 实例', (tester) async {
    await setTestSurface(tester, const Size(390, 844));
    var tick = 0;
    late StateSetter setHostState;
    await tester.pumpWidget(
      wrapTestApp(
        StatefulBuilder(
          builder: (context, setState) {
            setHostState = setState;
            return Scaffold(
              body: Column(
                children: [Text('tick $tick'), ChatMarkdown('正文 $tick')],
              ),
            );
          },
        ),
      ),
    );
    await pumpFrames(tester);
    final before = tester
        .widget<GptMarkdownTheme>(find.byType(GptMarkdownTheme))
        .gptThemeData;
    setHostState(() => tick++);
    await tester.pump();
    final after = tester
        .widget<GptMarkdownTheme>(find.byType(GptMarkdownTheme))
        .gptThemeData;
    expect(identical(before, after), isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('ChatCodeBlock 复制/展开 key 稳定且展开态跨代码更新保留', (tester) async {
    await setTestSurface(tester, const Size(390, 844));
    final longCode = List<String>.generate(16, (i) => 'line $i').join('\n');
    var code = longCode;
    late StateSetter setHostState;
    await tester.pumpWidget(
      wrapTestApp(
        Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) {
              setHostState = setState;
              return SingleChildScrollView(
                child: ChatCodeBlock(language: 'dart', code: code),
              );
            },
          ),
        ),
      ),
    );
    await pumpFrames(tester);
    expect(find.byKey(const ValueKey('code-copy')), findsOneWidget);
    expect(find.byKey(const ValueKey('code-expand')), findsOneWidget);
    expect(
      find.byKey(ValueKey('code-copy-${longCode.hashCode}')),
      findsNothing,
    );
    expect(find.textContaining('line 15'), findsNothing);

    await tester.tap(find.byKey(const ValueKey('code-expand')));
    await tester.pump();
    expect(find.textContaining('line 15'), findsOneWidget);

    setHostState(() => code = '$longCode\nline 16');
    await tester.pump();
    expect(find.byKey(const ValueKey('code-copy')), findsOneWidget);
    expect(find.byKey(const ValueKey('code-expand')), findsOneWidget);
    expect(find.textContaining('line 16'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
