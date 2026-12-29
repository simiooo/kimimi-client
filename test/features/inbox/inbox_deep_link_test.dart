import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/features/inbox/domain/inbox_deep_link.dart';
import 'package:kimi_client/features/inbox/domain/inbox_models.dart';

const List<String> _known = <String>['h1', 'h2'];

void main() {
  group('buildSessionDeepLink / parseSessionDeepLink round-trip', () {
    test('规范格式 round-trip（含中文与特殊字符 ID 编码安全）', () {
      const sessionId = '会话 1&x=2?y#z';
      final link = buildSessionDeepLink(
        hostId: 'h1',
        sessionId: sessionId,
        workspaceId: 'ws 1',
        interactionId: 'int 1',
        focusInteraction: true,
      );
      expect(link.startsWith('kimiapp://session/'), isTrue);
      expect(link.contains('host_id=h1'), isTrue);
      expect(link.contains('focus=interaction'), isTrue);
      // `?`、`#` 等 query/fragment 分隔符必须被编码，不能破坏 URI 结构。
      expect(link.contains('%3F'), isTrue);
      expect(link.contains('#'), isFalse);

      final result = parseSessionDeepLinkDetailed(link, knownHostIds: _known);
      expect(result.isOk, isTrue);
      final deepLink = result.deepLink!;
      expect(deepLink.hostId, 'h1');
      expect(deepLink.sessionId, sessionId);
      expect(deepLink.workspaceId, 'ws 1');
      expect(deepLink.interactionId, 'int 1');
      expect(deepLink.focusInteraction, isTrue);
      expect(result.intent!.focusInteraction, isTrue);
    });

    test('纯函数 parseSessionDeepLink 对合法链接返回对象', () {
      final link = buildSessionDeepLink(
        hostId: 'h2',
        sessionId: 'session_1',
        workspaceId: 'w1',
      );
      final parsed = parseSessionDeepLink(link, knownHostIds: _known);
      expect(parsed, isNotNull);
      expect(parsed!.hostId, 'h2');
      expect(parsed.sessionId, 'session_1');
      expect(parsed.workspaceId, 'w1');
      expect(parsed.interactionId, isNull);
      expect(parsed.focusInteraction, isFalse);
    });

    test('兼容 kimiapp://host/<hostId>/session/<sessionId> 路径形式', () {
      final result = parseSessionDeepLinkDetailed(
        'kimiapp://host/h1/session/s1?workspace_id=w9&interaction_id=i2&focus=interaction',
        knownHostIds: _known,
      );
      expect(result.isOk, isTrue);
      expect(result.deepLink!.hostId, 'h1');
      expect(result.deepLink!.sessionId, 's1');
      expect(result.deepLink!.workspaceId, 'w9');
      expect(result.deepLink!.interactionId, 'i2');
      expect(result.deepLink!.focusInteraction, isTrue);
    });

    test('兼容 PLAN 中 kimiapp://h/<hostId>/s/<sessionId> 简写形式', () {
      final result = parseSessionDeepLinkDetailed(
        'kimiapp://h/h2/s/session_7',
        knownHostIds: _known,
      );
      expect(result.isOk, isTrue);
      expect(result.deepLink!.hostId, 'h2');
      expect(result.deepLink!.sessionId, 'session_7');
      expect(result.deepLink!.focusInteraction, isFalse);
    });

    test('忽略多余未知 query 参数', () {
      final result = parseSessionDeepLinkDetailed(
        'kimiapp://session/s1?host_id=h1&foo=bar&token=evil',
        knownHostIds: _known,
      );
      expect(result.isOk, isTrue);
      expect(result.deepLink!.hostId, 'h1');
      expect(result.deepLink!.sessionId, 's1');
    });
  });

  group('深链安全规则', () {
    test('未知 hostId 返回 unknownHost 且不生成 intent', () {
      final result = parseSessionDeepLinkDetailed(
        'kimiapp://session/s1?host_id=unknown-host',
        knownHostIds: _known,
      );
      expect(result.status, DeepLinkParseStatus.unknownHost);
      expect(result.isUnknownHost, isTrue);
      expect(result.unknownHostId, 'unknown-host');
      expect(result.deepLink, isNull);
      expect(result.intent, isNull);
      expect(
        parseSessionDeepLink(
          'kimiapp://session/s1?host_id=unknown-host',
          knownHostIds: _known,
        ),
        isNull,
      );
    });

    test('路径形式的主机不在白名单时返回 unknownHost', () {
      final result = parseSessionDeepLinkDetailed(
        'kimiapp://host/evil/session/s1',
        knownHostIds: _known,
      );
      expect(result.isUnknownHost, isTrue);
      expect(result.unknownHostId, 'evil');
      expect(result.intent, isNull);
    });

    test('拒绝非白名单 scheme（https/javascript/kimiapp.evil）', () {
      final cases = <String>[
        'https://session/s1?host_id=h1',
        'http://session/s1?host_id=h1',
        'javascript:alert(1)',
        'kimiapp.evil://session/s1?host_id=h1',
        'file:///session/s1?host_id=h1',
        'not-a-uri',
        '',
      ];
      for (final raw in cases) {
        final result = parseSessionDeepLinkDetailed(raw, knownHostIds: _known);
        expect(result.isInvalid, isTrue, reason: 'expected invalid for "$raw"');
        expect(result.intent, isNull, reason: 'raw=$raw');
        expect(parseSessionDeepLink(raw, knownHostIds: _known), isNull);
      }
    });

    test('拒绝路径穿越与非法 sessionId/hostId', () {
      final cases = <String>[
        'kimiapp://session/..?host_id=h1',
        'kimiapp://session/..%2Fsecret?host_id=h1',
        'kimiapp://session/a/b?host_id=h1',
        'kimiapp://session/a..b?host_id=h1',
        'kimiapp://session/?host_id=h1',
        'kimiapp://session/s1',
        'kimiapp://session/s1?host_id=..',
        'kimiapp://session/s1?host_id=h1&host_id=h2',
        'kimiapp://session/s1?HOST_ID=h1',
        'kimiapp://host/h1/other/s1',
        'kimiapp://host/h1/session/s1?host_id=h2',
        'kimiapp://user@session/s1?host_id=h1',
      ];
      for (final raw in cases) {
        final result = parseSessionDeepLinkDetailed(raw, knownHostIds: _known);
        expect(result.isInvalid, isTrue, reason: 'expected invalid for "$raw"');
      }
    });

    test('sessionId 超过 256 字符或含控制字符被拒绝', () {
      final tooLong = 'a' * 257;
      expect(
        parseSessionDeepLinkDetailed(
          'kimiapp://session/$tooLong?host_id=h1',
          knownHostIds: _known,
        ).isInvalid,
        isTrue,
      );
      expect(
        parseSessionDeepLinkDetailed(
          'kimiapp://session/s1%00x?host_id=h1',
          knownHostIds: _known,
        ).isInvalid,
        isTrue,
      );
      expect(
        parseSessionDeepLinkDetailed(
          'kimiapp://session/s1%0Ax?host_id=h1',
          knownHostIds: _known,
        ).isInvalid,
        isTrue,
      );
    });

    test('自定义 allowedSchemes 白名单生效', () {
      final result = parseSessionDeepLinkDetailed(
        'kimi-test://session/s1?host_id=h1',
        knownHostIds: _known,
        allowedSchemes: const <String>['kimi-test'],
      );
      expect(result.isOk, isTrue);
      final rejected = parseSessionDeepLinkDetailed(
        'kimiapp://session/s1?host_id=h1',
        knownHostIds: _known,
        allowedSchemes: const <String>['kimi-test'],
      );
      expect(rejected.isInvalid, isTrue);
    });
  });

  group('InboxOpenSessionIntent 与通知 payload', () {
    test('intent 生成深链并可重新解析', () {
      const intent = InboxOpenSessionIntent(
        hostId: 'h1',
        sessionId: 's1',
        workspaceId: 'w1',
        interactionId: 'i1',
        focusInteraction: true,
      );
      final parsed = parseSessionDeepLink(
        intent.deepLink,
        knownHostIds: _known,
      );
      expect(parsed, isNotNull);
      expect(parsed!.toIntent(), intent);
    });

    test('InboxItem 生成的深链包含对应 hostId 与 sessionId', () {
      final item = InboxItem(
        hostId: 'h2',
        hostName: '公司工作站',
        sessionId: 'session_1',
        workspaceId: 'ws2',
        interactionId: 'int-2',
        isPendingApproval: true,
        pendingApprovalCount: 1,
        updatedAtMs: 1000,
      );
      final link = item.buildDeepLink();
      expect(link, contains('host_id=h2'));
      expect(link, contains('session_1'));
      final parsed = parseSessionDeepLink(link, knownHostIds: _known)!;
      expect(parsed.hostId, 'h2');
      expect(parsed.sessionId, 'session_1');
      expect(parsed.interactionId, 'int-2');
      expect(parsed.focusInteraction, isTrue);
    });
  });
}
