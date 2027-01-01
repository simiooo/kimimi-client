import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/features/chat/domain/conversation_domain.dart';
import 'package:kimi_client/l10n/l10n.dart';

void main() {
  final l10n = L10n.forCode('en');

  group('normalizeToolName / bashToolNames', () {
    test('小写并去除下划线、连字符与空白', () {
      expect(normalizeToolName('Str_Replace'), 'strreplace');
      expect(normalizeToolName('Run-Command'), 'runcommand');
      expect(normalizeToolName('  Bash Tool  '), 'bashtool');
      expect(bashToolNames.contains(normalizeToolName('Bash')), isTrue);
      expect(bashToolNames.contains(normalizeToolName('Run_Command')), isTrue);
    });
  });

  group('firstLineOf', () {
    test('默认跳过前导空行并裁剪首行', () {
      expect(firstLineOf('\n  \n  first line  \nsecond'), 'first line');
      expect(firstLineOf('single'), 'single');
      expect(firstLineOf('   \n\t\n'), '');
      expect(firstLineOf(''), '');
    });

    test('skipBlankLines=false 保留首行为空时回退的既有语义', () {
      expect(
        firstLineOf('\n\n  first  \nsecond', skipBlankLines: false),
        'first',
      );
      expect(firstLineOf('single line', skipBlankLines: false), 'single line');
      expect(firstLineOf('  \n  ', skipBlankLines: false), '');
      expect(firstLineOf('', skipBlankLines: false), '');
    });
  });

  group('toolSummaryOf', () {
    test('str_replace 归一化后走 edit 分支输出路径与增删统计', () {
      const item = ToolCallItem(
        itemId: 't-1',
        status: 'ended',
        name: 'Str_Replace',
        input: <String, dynamic>{'file_path': 'lib/foo.dart'},
        fields: <String, dynamic>{'lines_added': 2, 'lines_removed': 1},
      );
      expect(toolSummaryOf(item, l10n), 'lib/foo.dart +2 -1');
    });

    test('流式未闭合 input_text 仍能容错提取命令首行', () {
      const item = ToolCallItem(
        itemId: 't-2',
        status: 'running',
        name: 'Bash',
        stage: 'input',
        inputText: '{"command":"echo hi',
      );
      expect(toolSummaryOf(item, l10n), '\$ echo hi');
    });

    test('inputText 完整 JSON 与结构化 input 给出相同摘要', () {
      const fromText = ToolCallItem(
        itemId: 't-3',
        status: 'ended',
        name: 'Read',
        inputText: '{"file_path":"lib/main.dart","offset":10,"limit":20}',
      );
      const fromInput = ToolCallItem(
        itemId: 't-4',
        status: 'ended',
        name: 'Read',
        input: <String, dynamic>{
          'file_path': 'lib/main.dart',
          'offset': 10,
          'limit': 20,
        },
      );
      expect(toolSummaryOf(fromText, l10n), 'lib/main.dart:10-29');
      expect(toolSummaryOf(fromInput, l10n), 'lib/main.dart:10-29');
    });
  });
}
