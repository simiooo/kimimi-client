import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/features/composer/domain/draft_scope.dart';
import 'package:kimi_client/features/drafts/drafts_feature.dart';

void main() {
  group('parseDraftScopeKey', () {
    test('解析主会话草稿 s:{sid}:a:main', () {
      final parts = parseDraftScopeKey('s:sess-123456:a:main');
      expect(parts.kind, DraftScopeKind.session);
      expect(parts.sessionId, 'sess-123456');
      expect(parts.agentId, 'main');
      expect(parts.isSideChat, isFalse);
      expect(parts.workspaceId, isNull);
      expect(parts.draftUlid, isNull);
    });

    test('解析侧聊草稿保留非 main agentId', () {
      final parts = parseDraftScopeKey('s:sess-1:a:btw_agent_9');
      expect(parts.kind, DraftScopeKind.session);
      expect(parts.sessionId, 'sess-1');
      expect(parts.agentId, 'btw_agent_9');
      expect(parts.isSideChat, isTrue);
    });

    test('空 agentId 回退 main', () {
      final parts = parseDraftScopeKey('s:sess-2:a:');
      expect(parts.kind, DraftScopeKind.session);
      expect(parts.sessionId, 'sess-2');
      expect(parts.agentId, 'main');
    });

    test('解析新建会话草稿 n:{workspace}:{draft_ulid}', () {
      final parts = parseDraftScopeKey('n:ws-1:01DRAFT0000000000000000000');
      expect(parts.kind, DraftScopeKind.newSession);
      expect(parts.workspaceId, 'ws-1');
      expect(parts.draftUlid, '01DRAFT0000000000000000000');
      expect(parts.sessionId, isNull);
      expect(parts.agentId, 'main');
    });

    test('畸形与未知字符串回退 unknown', () {
      for (final key in <String>[
        '',
        's:',
        's:only-session',
        's::a:main',
        's:sess:a:',
        's:sess:extra:a:main',
        's:sess:a:btw:extra',
        'n:',
        'n:ws',
        'n::ulid',
        'n:ws:',
        'n:ws:ulid:extra',
        'p:ws-1',
        'garbage',
      ]) {
        final parts = parseDraftScopeKey(key);
        if (key == 's:sess:a:') {
          // 空 agent 仍视为合法主会话（默认 main）。
          expect(parts.kind, DraftScopeKind.session);
          expect(parts.agentId, 'main');
          continue;
        }
        expect(parts.kind, DraftScopeKind.unknown, reason: 'key=$key');
        expect(parts.sessionId, isNull, reason: 'key=$key');
        expect(parts.agentId, 'main', reason: 'key=$key');
      }
    });
  });

  group('staged JSON 解析与时间格式化', () {
    test('解析附件数组与 map 形式及畸形容错', () {
      final listSummary = parseStagedAttachmentSummary(
        jsonEncode(<Map<String, dynamic>>[
          {'attId': 'a1', 'kind': 'image', 'name': 'p.png'},
          {'attId': 'a2', 'kind': 'image', 'name': 'q.png'},
          {'attId': 'a3', 'kind': 'file', 'name': 'doc.pdf'},
          {'attId': 'a4', 'kind': 'video', 'name': 'v.mp4'},
        ]),
      );
      expect(listSummary.count, 4);
      expect(listSummary.imageCount, 2);
      expect(listSummary.fileCount, 1);
      expect(listSummary.videoCount, 1);

      final mapNested = parseStagedAttachmentSummary(
        jsonEncode(<String, dynamic>{
          'attachments': [
            {'attId': 'a1', 'kind': 'file'},
          ],
        }),
      );
      expect(mapNested.count, 1);
      expect(mapNested.fileCount, 1);

      final mapById = parseStagedAttachmentSummary(
        jsonEncode(<String, dynamic>{
          'a1': {'kind': 'image'},
          'a2': {'kind': 'file'},
        }),
      );
      expect(mapById.count, 2);
      expect(mapById.imageCount, 1);
      expect(mapById.fileCount, 1);

      expect(parseStagedAttachmentSummary(null).count, 0);
      expect(parseStagedAttachmentSummary('not-json').count, 0);
      expect(parseStagedAttachmentSummary('"text"').count, 0);
    });

    test('解析 stagedConfig 短标签并容错', () {
      expect(
        parseStagedConfigLabel(
          jsonEncode(<String, dynamic>{'delivery': 'queue'}),
        ),
        isNull,
      );
      expect(
        parseStagedConfigLabel(
          jsonEncode(<String, dynamic>{'command_label': '/review'}),
        ),
        '/review',
      );
      expect(
        parseStagedConfigLabel(
          jsonEncode(<String, dynamic>{'model': 'kimi-k2'}),
        ),
        'kimi-k2',
      );
      expect(
        parseStagedConfigLabel(
          jsonEncode(<String, dynamic>{
            'command': {'label': '/compact'},
          }),
        ),
        '/compact',
      );
      expect(parseStagedConfigLabel(null), isNull);
      expect(parseStagedConfigLabel('{bad'), isNull);
    });

    test('格式化草稿更新时间', () {
      final now = DateTime(2026, 12, 30, 15, 30);
      final todayMs = DateTime(2026, 12, 30, 9, 5).millisecondsSinceEpoch;
      final yesterdayMs = DateTime(2026, 12, 29, 22, 10).millisecondsSinceEpoch;
      final sameYearMs = DateTime(2026, 3, 2, 8, 7).millisecondsSinceEpoch;
      final lastYearMs = DateTime(2025, 12, 31, 23, 59).millisecondsSinceEpoch;
      expect(formatDraftUpdatedTime(todayMs, now: now), '今天 09:05');
      expect(formatDraftUpdatedTime(yesterdayMs, now: now), '昨天 22:10');
      expect(formatDraftUpdatedTime(sameYearMs, now: now), '03-02 08:07');
      expect(formatDraftUpdatedTime(lastYearMs, now: now), '2025-12-31 23:59');
      expect(formatDraftUpdatedTime(0, now: now), '');
    });
  });

  group('mergeDraftBoxItems 与 DraftBoxItem.toDraftScope', () {
    DraftBoxItem localItem({
      required String scopeKey,
      required String preview,
      int updatedAtMs = 1000,
      String mode = 'personal',
    }) {
      return DraftBoxItem(
        hostId: 'h1',
        ownerUserKey: 'u1',
        scopeKey: scopeKey,
        roomKey: DraftScopeKeys.roomKey(
          mode: mode,
          ownerUserKey: 'u1',
          scopeKey: scopeKey,
        ),
        preview: preview,
        mode: mode,
        createdAtMs: updatedAtMs,
        updatedAtMs: updatedAtMs,
      );
    }

    test('按 scopeKey 去重：本地优先、空预览可被更新云端补充、云端独有标记来源', () {
      final locals = <DraftBoxItem>[
        localItem(
          scopeKey: 's:sess-1:a:main',
          preview: '本地预览 A',
          updatedAtMs: 1000,
        ),
        localItem(scopeKey: 's:sess-2:a:main', preview: '', updatedAtMs: 500),
      ];
      final merged = mergeDraftBoxItems(
        localItems: locals,
        cloudDrafts: <Map<String, dynamic>>[
          <String, dynamic>{
            'scope_key': 's:sess-1:a:main',
            'scope_type': 'session',
            'session_id': 'sess-1',
            'preview_text': '云端预览 A',
            'updated_at_ms': 5000,
            'shared': false,
          },
          <String, dynamic>{
            'scope_key': 's:sess-2:a:main',
            'scope_type': 'session',
            'session_id': 'sess-2',
            'preview_text': '云端补充 B',
            'updated_at_ms': 2000,
            'shared': false,
          },
          <String, dynamic>{
            'scope_key': 'n:ws-1:cloudonly',
            'scope_type': 'new_session',
            'workspace_id': 'ws-1',
            'draft_ulid': 'cloudonly',
            'preview_text': '云端独有 C',
            'attachment_count': 2,
            'updated_at_ms': 4000,
            'shared': true,
            'title': '云端标题',
          },
          <String, dynamic>{'scope_key': '', 'preview_text': '无 scope 忽略'},
        ],
        hostId: 'h1',
        ownerUserKey: 'u1',
      );
      expect(merged, hasLength(3));
      expect(merged.map((e) => e.scopeKey).toSet().length, 3);
      final a = merged.firstWhere((e) => e.scopeKey == 's:sess-1:a:main');
      expect(a.preview, '本地预览 A');
      expect(a.updatedAtMs, 1000);
      expect(a.origin, DraftBoxOrigin.local);
      final b = merged.firstWhere((e) => e.scopeKey == 's:sess-2:a:main');
      expect(b.preview, '云端补充 B');
      expect(b.updatedAtMs, 500);
      expect(b.origin, DraftBoxOrigin.local);
      final c = merged.firstWhere((e) => e.scopeKey == 'n:ws-1:cloudonly');
      expect(c.origin, DraftBoxOrigin.cloud);
      expect(c.isCloudOnly, isTrue);
      expect(c.isShared, isTrue);
      expect(c.attachmentCount, 2);
      expect(c.cloudTitle, '云端标题');
      expect(merged.map((e) => e.scopeKey).toList(), <String>[
        'n:ws-1:cloudonly',
        's:sess-1:a:main',
        's:sess-2:a:main',
      ]);
    });

    test('toDraftScope 解析会话、侧聊、新建与畸形回退', () {
      final session = localItem(
        scopeKey: 's:sess-1:a:main',
        preview: 'hi',
        mode: 'shared',
      );
      final sessionScope = session.toDraftScope();
      expect(sessionScope.isNewDraft, isFalse);
      expect(sessionScope.sessionId, 'sess-1');
      expect(sessionScope.agentId, 'main');
      expect(sessionScope.mode, 'shared');
      expect(sessionScope.roomKey, 'shared:s:sess-1:a:main');

      final sideChat = localItem(
        scopeKey: 's:sess-1:a:btw-7',
        preview: 'side',
      ).toDraftScope();
      expect(sideChat.sessionId, 'sess-1');
      expect(sideChat.agentId, 'btw-7');

      final newDraft = localItem(
        scopeKey: 'n:ws-9:01DRAFT',
        preview: 'new',
      ).toDraftScope();
      expect(newDraft.isNewDraft, isTrue);
      expect(newDraft.workspaceId, 'ws-9');
      expect(newDraft.draftUlid, '01DRAFT');
      expect(newDraft.scopeKey, 'n:ws-9:01DRAFT');

      final unknown = localItem(scopeKey: 'weird-key', preview: '?');
      expect(unknown.parts.kind, DraftScopeKind.unknown);
      final fallback = unknown.toDraftScope();
      expect(fallback.scopeKey, 'weird-key');
      expect(fallback.sessionId, isNull);
      expect(fallback.draftUlid, isNull);
    });
  });
}
