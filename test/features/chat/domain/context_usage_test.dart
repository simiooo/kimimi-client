import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/features/chat/domain/conversation_domain.dart';

void main() {
  group('ContextUsage.fromWsContext', () {
    test('解析 context 帧并计算百分比/剩余/阈值/缓冲区', () {
      final usage = ContextUsage.fromWsContext(<String, dynamic>{
        'type': 'context',
        'session_id': 's1',
        'agent_id': 'main',
        'context_tokens': 45200,
        'max_context_tokens': 200000,
      });
      expect(usage.usedTokens, 45200);
      expect(usage.maxTokens, 200000);
      expect(usage.percentage, 23);
      expect(usage.remainingTokens, 154800);
      // ratio: ceil(200000 * 0.85) = 170000; reserved: 200000 - 50000 = 150000
      expect(usage.autoCompactThresholdTokens, 150000);
      expect(usage.autoCompactBufferTokens, 50000);
      expect(usage.freeTokens, 104800);
      expect(usage.hasMax, isTrue);
      expect(usage.segments, isEmpty);
    });

    test('maxTokens 为 0 时安全除零保护', () {
      final usage = ContextUsage.fromWsContext(<String, dynamic>{
        'context_tokens': 1200,
        'max_context_tokens': 0,
      });
      expect(usage.maxTokens, 0);
      expect(usage.usedTokens, 1200);
      expect(usage.percentage, 0);
      expect(usage.hasMax, isFalse);
      expect(usage.freeTokens, 0);
      expect(usage.autoCompactBufferTokens, 0);
      expect(usage.remainingTokens, 0);
    });

    test('缺省 max_context_tokens 时 max 为 0 不抛异常', () {
      final usage = ContextUsage.fromWsContext(<String, dynamic>{
        'context_tokens': 300,
      });
      expect(usage.usedTokens, 300);
      expect(usage.maxTokens, 0);
      expect(usage.percentage, 0);
    });

    test('used 超过 max 时百分比 clamp 到 100', () {
      final usage = ContextUsage.fromWsContext(<String, dynamic>{
        'context_tokens': 250000,
        'max_context_tokens': 200000,
      });
      expect(usage.percentage, 100);
      expect(usage.remainingTokens, 0);
      expect(usage.freeTokens, 0);
    });

    test('used=0 百分比为 0', () {
      final usage = ContextUsage.fromWsContext(<String, dynamic>{
        'context_tokens': 0,
        'max_context_tokens': 200000,
      });
      expect(usage.percentage, 0);
      expect(usage.freeTokens, 150000);
    });

    test('loopControl 自定义 ratio/reserved 生效（蛇形键）', () {
      final usage = ContextUsage.fromWsContext(
        <String, dynamic>{
          'context_tokens': 10000,
          'max_context_tokens': 100000,
        },
        loopControl: <String, dynamic>{
          'compaction_trigger_ratio': 0.9,
          'reserved_context_size': 20000,
        },
      );
      // ratio: 90000; reserved: 80000 → threshold 80000, buffer 20000
      expect(usage.autoCompactThresholdTokens, 80000);
      expect(usage.autoCompactBufferTokens, 20000);
      expect(usage.freeTokens, 70000);
      expect(usage.percentage, 10);
    });

    test('loopControl 驼峰键生效且非法 ratio 回落 0.85', () {
      final camel = ContextUsage.fromWsContext(
        <String, dynamic>{'context_tokens': 5000, 'max_context_tokens': 100000},
        loopControl: <String, dynamic>{
          'compactionTriggerRatio': 0.6,
          'reservedContextSize': 30000,
        },
      );
      // ratio 60000; reserved 70000 → threshold 60000, buffer 40000
      expect(camel.autoCompactThresholdTokens, 60000);
      expect(camel.autoCompactBufferTokens, 40000);
      expect(camel.freeTokens, 55000);

      final invalid = ContextUsage.fromWsContext(
        <String, dynamic>{'context_tokens': 0, 'max_context_tokens': 10000},
        loopControl: <String, dynamic>{'compaction_trigger_ratio': 1.5},
      );
      // 回落 0.85 → 8500；reserved 50000 不小于 max，reservedThreshold=10000
      expect(invalid.autoCompactThresholdTokens, 8500);
      expect(invalid.autoCompactBufferTokens, 1500);
    });
  });

  group('ContextUsage.fromSummaryJson', () {
    Map<String, dynamic> summaryFixture() {
      return <String, dynamic>{
        'session_id': 's1',
        'agent_id': 'main',
        'captured_at': 1767002400000,
        'model': 'k2.5',
        'tokens': <String, dynamic>{'used': 45200, 'max': 200000},
        'groups': <Map<String, dynamic>>[
          <String, dynamic>{'role': 'system', 'count': 1, 'tokens': 8000},
          <String, dynamic>{'role': 'definition', 'count': 12, 'tokens': 5000},
          <String, dynamic>{'role': 'user', 'count': 3, 'tokens': 7000},
          <String, dynamic>{'role': 'reminder', 'count': 2, 'tokens': 2000},
          <String, dynamic>{'role': 'skill', 'count': 1, 'tokens': 1500},
          <String, dynamic>{'role': 'assistant', 'count': 4, 'tokens': 6000},
          <String, dynamic>{'role': 'tool', 'count': 6, 'tokens': 14500},
          <String, dynamic>{'role': 'compaction', 'count': 1, 'tokens': 1200},
        ],
      };
    }

    test('解析 tokens/groups 8 类角色与中文标签', () {
      final usage = ContextUsage.fromSummaryJson(summaryFixture());
      expect(usage.usedTokens, 45200);
      expect(usage.maxTokens, 200000);
      expect(usage.percentage, 23);
      expect(usage.model, 'k2.5');
      expect(usage.capturedAtMs, 1767002400000);
      expect(usage.segments.length, 8);
      final labels = <String, String>{
        for (final segment in usage.segments) segment.roleKey: segment.label,
      };
      expect(labels, <String, String>{
        'system': '系统提示词',
        'definition': '工具定义',
        'user': '用户消息',
        'reminder': '系统提醒',
        'skill': '技能',
        'assistant': '模型回复',
        'tool': '工具结果',
        'compaction': '压缩摘要',
      });
      final colors = <String, String>{
        for (final segment in usage.segments) segment.roleKey: segment.colorTag,
      };
      expect(colors['system'], 'system');
      expect(colors['compaction'], 'compaction');
      final total = usage.segments.fold<int>(
        0,
        (sum, segment) => sum + segment.tokens,
      );
      expect(total, 45200);
      expect(usage.segments.first.count, 1);
      expect(usage.segments[1].count, 12);
    });

    test('未知 role 兜底显示「其他」且 colorTag=unknown', () {
      final usage = ContextUsage.fromSummaryJson(<String, dynamic>{
        'tokens': <String, dynamic>{'used': 100, 'max': 1000},
        'groups': <Map<String, dynamic>>[
          <String, dynamic>{'role': 'future_role', 'count': 1, 'tokens': 100},
        ],
      });
      final segment = usage.segments.single;
      expect(segment.label, '其他');
      expect(segment.colorTag, 'unknown');
      expect(segment.roleKey, 'future_role');
    });

    test('tokens.max 缺失时回退 maxContextTokens 参数', () {
      final summary = summaryFixture();
      (summary['tokens'] as Map<String, dynamic>).remove('max');
      final usage = ContextUsage.fromSummaryJson(
        summary,
        maxContextTokens: 128000,
      );
      expect(usage.maxTokens, 128000);
      expect(usage.percentage, 36); // ceil(45200 / 128000 * 100) = 36
    });

    test('loopControl 参数参与阈值计算', () {
      final usage = ContextUsage.fromSummaryJson(
        summaryFixture(),
        loopControl: <String, dynamic>{
          'compaction_trigger_ratio': 0.7,
          'reserved_context_size': 40000,
        },
      );
      // ratio 140000; reserved 160000 → threshold 140000, buffer 60000
      expect(usage.autoCompactThresholdTokens, 140000);
      expect(usage.autoCompactBufferTokens, 60000);
      expect(usage.freeTokens, 94800);
    });

    test('畸形 summary 字段类型不抛异常', () {
      final usage = ContextUsage.fromSummaryJson(<String, dynamic>{
        'tokens': 'bad',
        'groups': 'not-a-list',
      });
      expect(usage.usedTokens, 0);
      expect(usage.maxTokens, 0);
      expect(usage.percentage, 0);
      expect(usage.segments, isEmpty);
    });

    test('空 groups 与 used=0', () {
      final usage = ContextUsage.fromSummaryJson(<String, dynamic>{
        'tokens': <String, dynamic>{'used': 0, 'max': 1000},
        'groups': <dynamic>[],
      });
      expect(usage.percentage, 0);
      expect(usage.segments, isEmpty);
      expect(usage.autoCompactThresholdTokens, 850);
      expect(usage.autoCompactBufferTokens, 150);
    });
  });

  group('ContextBucketItem 与角色表', () {
    test('ContextBucketItem.fromJson 解析 contextItemSummarySchema', () {
      final item = ContextBucketItem.fromJson(<String, dynamic>{
        'id': 'ctx-1',
        'role': 'assistant',
        'segment': 'tool_call',
        'name': 'Bash',
        'sequence': 3,
        'preview': 'ls -la',
        'tokens': 420,
        'has_media': true,
      });
      expect(item.id, 'ctx-1');
      expect(item.role, 'assistant');
      expect(item.segment, 'tool_call');
      expect(item.name, 'Bash');
      expect(item.sequence, 3);
      expect(item.preview, 'ls -la');
      expect(item.tokens, 420);
      expect(item.hasMedia, isTrue);
      final json = item.toJson();
      expect(json['has_media'], isTrue);
      expect(json['segment'], 'tool_call');
    });

    test('listFromItemsResponse 分别解析 items 与 tools 分页响应', () {
      final response = <String, dynamic>{
        'summary': <String, dynamic>{
          'tokens': <String, dynamic>{'used': 1000, 'max': 200000},
        },
        'tools': <Map<String, dynamic>>[
          <String, dynamic>{
            'id': 'tool-def-1',
            'role': 'definition',
            'name': 'Bash',
            'preview': 'Run shell commands',
            'tokens': 300,
            'has_media': false,
          },
        ],
        'items': <Map<String, dynamic>>[
          <String, dynamic>{
            'id': 'item-1',
            'role': 'user',
            'preview': 'hello',
            'tokens': 50,
            'has_media': false,
          },
          <String, dynamic>{
            'id': 'item-2',
            'role': 'tool',
            'segment': 'tool_call',
            'name': 'Read',
            'sequence': 1,
            'preview': 'file content',
            'tokens': 650,
            'has_media': true,
          },
        ],
        'total': 2,
        'has_more': true,
      };
      final items = ContextBucketItem.listFromItemsResponse(response);
      expect(items.length, 2);
      expect(items[0].id, 'item-1');
      expect(items[1].hasMedia, isTrue);
      final tools = ContextBucketItem.listFromItemsResponse(
        response,
        tools: true,
      );
      expect(tools.single.id, 'tool-def-1');
      expect(tools.single.role, 'definition');
    });

    test('8 类角色描述表完整且标签精确', () {
      expect(contextRoleDescriptors.keys.toSet(), <String>{
        'system',
        'definition',
        'user',
        'reminder',
        'skill',
        'assistant',
        'tool',
        'compaction',
      });
      expect(contextRoleDescriptorOf('system').label, '系统提示词');
      expect(contextRoleDescriptorOf('definition').label, '工具定义');
      expect(contextRoleDescriptorOf('user').label, '用户消息');
      expect(contextRoleDescriptorOf('reminder').label, '系统提醒');
      expect(contextRoleDescriptorOf('skill').label, '技能');
      expect(contextRoleDescriptorOf('assistant').label, '模型回复');
      expect(contextRoleDescriptorOf('tool').label, '工具结果');
      expect(contextRoleDescriptorOf('compaction').label, '压缩摘要');
      expect(contextRoleDescriptorOf('mystery').label, '其他');
    });

    test('ContextSegment toJson 输出角色键与色板 tag', () {
      const segment = ContextSegment(
        roleKey: 'tool',
        label: '工具结果',
        tokens: 1200,
        count: 3,
        colorTag: 'tool',
      );
      final json = segment.toJson();
      expect(json['role'], 'tool');
      expect(json['label'], '工具结果');
      expect(json['tokens'], 1200);
      expect(json['count'], 3);
      expect(json['color_tag'], 'tool');
    });
  });
}
