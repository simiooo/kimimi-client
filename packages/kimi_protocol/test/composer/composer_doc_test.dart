import 'dart:convert';
import 'dart:typed_data';

import 'package:kimi_protocol/composer.dart';
import 'package:test/test.dart';
import 'package:yjs_dart/yjs_dart.dart';

void main() {
  group('createComposerDoc', () {
    test('pre-creates all five shared types with correct types', () {
      final doc = createComposerDoc();
      addTearDown(doc.destroy);

      expect(
        kComposerSharedKeys,
        containsAll(<String>[
          'text',
          'attachment_order',
          'attachments',
          'command_state',
          'meta',
        ]),
      );
      expect(composerText(doc), isA<YText>());
      expect(composerAttachmentOrder(doc), isA<YArray<String>>());
      expect(composerAttachments(doc), isA<YMap<String>>());
      expect(composerCommandState(doc), isA<YMap<String>>());
      expect(composerMeta(doc), isA<YMap<String>>());
      expect(composerText(doc).length, 0);
      expect(composerAttachmentOrder(doc).length, 0);
    });
  });

  group('attachComposerUpdateListener', () {
    test('captures all four independent shared-type transactions', () {
      final doc = createComposerDoc();
      addTearDown(doc.destroy);

      final updates = <Uint8List>[];
      final origins = <Object?>[];
      final cancel = attachComposerUpdateListener(doc, (update, origin) {
        updates.add(update);
        origins.add(origin);
      });
      addTearDown(cancel);

      doc.transact((tr) {
        composerText(doc).insert(0, 'hello');
      }, 'tx-text');
      doc.transact((tr) {
        composerAttachments(doc).set(
            'att_1',
            jsonEncode(<String, Object?>{
              'attId': 'att_1',
              'kind': 'image',
              'name': 'a.png',
            }));
      }, 'tx-attachments');
      doc.transact((tr) {
        composerCommandState(doc).set('mode', jsonEncode('skill'));
      }, 'tx-command-state');
      doc.transact((tr) {
        composerAttachmentOrder(doc).push(<String>['att_1']);
      }, 'tx-attachment-order');

      expect(updates, hasLength(4));
      for (final update in updates) {
        expect(update, isNotEmpty);
      }
      expect(origins, <Object?>[
        'tx-text',
        'tx-attachments',
        'tx-command-state',
        'tx-attachment-order',
      ]);
    });

    test(
        'legacy 1-param listener receives zero callbacks (Observable swallows error)',
        () {
      final doc = createComposerDoc();
      addTearDown(doc.destroy);

      var legacyCalls = 0;
      // 故意写旧式 1 必选形参闭包：yjs_dart 发射 4 个实参，
      // Function.apply 抛 NoSuchMethodError 并被 Observable 吞掉，回调次数保持 0。
      doc.on('update', (Uint8List update) {
        legacyCalls++;
      });

      doc.transact((tr) {
        composerText(doc).insert(0, 'abc');
      }, 'legacy');

      expect(legacyCalls, 0);
      expect(composerText(doc).toString(), 'abc');
    });

    test('legacy 2-param listener also receives zero callbacks', () {
      final doc = createComposerDoc();
      addTearDown(doc.destroy);

      var legacyCalls = 0;
      doc.on('update', (Uint8List update, Object? origin) {
        legacyCalls++;
      });

      doc.transact((tr) {
        composerAttachments(doc).set('att_1', '{}');
      }, 'legacy-2');

      expect(legacyCalls, 0);
    });

    test('cancel function stops callbacks and is idempotent', () {
      final doc = createComposerDoc();
      addTearDown(doc.destroy);

      final updates = <Uint8List>[];
      final cancel = attachComposerUpdateListener(doc, (update, origin) {
        updates.add(update);
      });

      doc.transact((tr) {
        composerText(doc).insert(0, '1');
      }, 'tx-1');
      expect(updates, hasLength(1));

      cancel();
      cancel();
      doc.transact((tr) {
        composerText(doc).insert(1, '2');
      }, 'tx-2');
      expect(updates, hasLength(1));
    });

    test('listener catches exceptions from callback and keeps firing', () {
      final doc = createComposerDoc();
      addTearDown(doc.destroy);

      var calls = 0;
      final cancel = attachComposerUpdateListener(doc, (update, origin) {
        calls++;
        throw StateError('callback boom');
      });
      addTearDown(cancel);

      expect(
        () => doc.transact((tr) {
          composerText(doc).insert(0, 'a');
        }, 'tx-1'),
        returnsNormally,
      );
      expect(calls, 1);

      expect(
        () => doc.transact((tr) {
          composerText(doc).insert(1, 'b');
        }, 'tx-2'),
        returnsNormally,
      );
      expect(calls, 2);
    });

    test('captured updates replay into a fresh doc preserving all fields', () {
      final source = createComposerDoc();
      addTearDown(source.destroy);

      final replay = <Uint8List>[];
      final cancel = attachComposerUpdateListener(source, (update, origin) {
        replay.add(Uint8List.fromList(update));
      });
      addTearDown(cancel);

      source.transact((tr) {
        composerText(source).insert(0, '中文🖼️');
        composerAttachments(source).set('att_1', '{"attId":"att_1"}');
        composerCommandState(source).set('mode', '"normal"');
        composerAttachmentOrder(source).push(<String>['att_1']);
        composerMeta(source).set('schema_version', '1');
      }, 'tx-all');

      expect(replay, hasLength(1));
      final target = createComposerDoc();
      addTearDown(target.destroy);
      for (final update in replay) {
        applyComposerUpdate(target, update, 'replay');
      }
      expect(composerText(target).toString(), '中文🖼️');
      expect(composerAttachments(target).get('att_1'), '{"attId":"att_1"}');
      expect(composerCommandState(target).get('mode'), '"normal"');
      expect(composerAttachmentOrder(target).toArray(), <String>['att_1']);
      expect(composerMeta(target).get('schema_version'), '1');
    });
  });

  group('applyComposerUpdate / encodeComposerFullUpdate', () {
    test('round-trips full five-type document across docs', () {
      final docA = createComposerDoc();
      addTearDown(docA.destroy);
      final attachmentJson = jsonEncode(<String, Object?>{
        'attId': 'att_01',
        'kind': 'image',
        'mime_type': 'image/png',
        'size': 1234,
        'name': '截图.png',
        'width': 800,
        'height': 600,
      });

      docA.transact((tr) {
        composerText(docA).insert(0, '你好🖼️Hello');
        composerAttachments(docA).set('att_01', attachmentJson);
        composerAttachmentOrder(docA).push(<String>['att_01', 'att_02']);
        composerCommandState(docA).set(
          'selected_skills',
          jsonEncode(<String>['review']),
        );
        composerMeta(docA).set('schema_version', '1');
      }, 'local');

      final full = encodeComposerFullUpdate(docA);
      expect(full, isNotEmpty);

      final docB = createComposerDoc();
      addTearDown(docB.destroy);
      applyComposerUpdate(docB, full, 'gateway-sync');

      expect(docB.getText('text'), isA<YText>());
      expect(docB.getArray<String>('attachment_order'), isA<YArray<String>>());
      expect(docB.getMap<String>('attachments'), isA<YMap<String>>());
      expect(docB.getMap<String>('command_state'), isA<YMap<String>>());
      expect(docB.getMap<String>('meta'), isA<YMap<String>>());

      expect(composerText(docB).toString(), '你好🖼️Hello');
      expect(composerText(docB).length, '你好🖼️Hello'.length);
      expect(composerAttachments(docB).get('att_01'), attachmentJson);
      final decoded =
          jsonDecode(composerAttachments(docB).get('att_01')!) as Map;
      expect(decoded['name'], '截图.png');
      expect(decoded['width'], 800);
      expect(
        composerAttachmentOrder(docB).toArray(),
        <String>['att_01', 'att_02'],
      );
      expect(
        composerCommandState(docB).get('selected_skills'),
        jsonEncode(<String>['review']),
      );
      expect(composerMeta(docB).get('schema_version'), '1');
    });

    test('concurrent edits converge after bidirectional applyUpdate', () {
      final docA = createComposerDoc();
      final docB = createComposerDoc();
      addTearDown(docA.destroy);
      addTearDown(docB.destroy);

      docA.transact((tr) {
        composerText(docA).insert(0, 'A端');
        composerAttachments(docA).set('att_a', '{"attId":"att_a"}');
      }, 'local-a');
      docB.transact((tr) {
        composerText(docB).insert(0, 'B端');
        composerAttachments(docB).set('att_b', '{"attId":"att_b"}');
      }, 'local-b');

      final updateA = encodeComposerFullUpdate(docA);
      final updateB = encodeComposerFullUpdate(docB);
      applyComposerUpdate(docA, updateB, 'gateway-sync');
      applyComposerUpdate(docB, updateA, 'gateway-sync');

      expect(composerText(docA).toString(), composerText(docB).toString());
      expect(composerText(docA).toString().length, 4);
      expect(composerText(docA).toString(), contains('A端'));
      expect(composerText(docA).toString(), contains('B端'));
      expect(composerAttachments(docA).get('att_a'), '{"attId":"att_a"}');
      expect(composerAttachments(docA).get('att_b'), '{"attId":"att_b"}');
      expect(composerAttachments(docB).get('att_a'), '{"attId":"att_a"}');
      expect(composerAttachments(docB).get('att_b'), '{"attId":"att_b"}');

      // 重复应用同一 update 幂等。
      final before = composerText(docA).toString();
      applyComposerUpdate(docA, updateB, 'gateway-sync');
      expect(composerText(docA).toString(), before);
    });

    test('applyComposerUpdate emits update with remote origin', () {
      final docA = createComposerDoc();
      final docB = createComposerDoc();
      addTearDown(docA.destroy);
      addTearDown(docB.destroy);

      docA.transact((tr) {
        composerText(docA).insert(0, 'remote');
      }, 'local');

      final origins = <Object?>[];
      final cancel = attachComposerUpdateListener(docB, (update, origin) {
        expect(update, isNotEmpty);
        origins.add(origin);
      });
      addTearDown(cancel);

      applyComposerUpdate(docB, encodeComposerFullUpdate(docA), 'gateway-sync');
      expect(origins, <Object?>['gateway-sync']);
      expect(composerText(docB).toString(), 'remote');
    });

    test('state vector changes after local edit', () {
      final doc = createComposerDoc();
      addTearDown(doc.destroy);

      final before = encodeComposerStateVector(doc);
      doc.transact((tr) {
        composerText(doc).insert(0, 'x');
      }, 'local');
      final after = encodeComposerStateVector(doc);
      expect(after, isNotEmpty);
      expect(after, isNot(equals(before)));
    });
  });

  group('applyLocalWireTextDiff', () {
    test(
        'replaces emoji and Chinese using UTF-16 indices without splitting surrogates',
        () {
      final doc = createComposerDoc();
      addTearDown(doc.destroy);

      const emoji = '🖼️';
      final wire = '你好$emoji世界';
      expect(emoji.length, 3);
      expect(wire.indexOf(emoji), 2);

      applyLocalWireTextDiff(
        doc,
        wireStart: 0,
        deleteLength: 0,
        insertText: wire,
      );
      expect(composerText(doc).toString(), wire);

      final start = wire.indexOf(emoji);
      applyLocalWireTextDiff(
        doc,
        wireStart: start,
        deleteLength: emoji.length,
        insertText: '📷',
      );
      expect(composerText(doc).toString(), '你好📷世界');
      // 代理对完整性：📷 占 2 个 code unit。
      expect(composerText(doc).toString().codeUnitAt(2), 0xD83D);
      expect(composerText(doc).toString().codeUnitAt(3), 0xDCF7);
    });

    test('inserts between Chinese and emoji without corrupting neighbors', () {
      final doc = createComposerDoc();
      addTearDown(doc.destroy);

      applyLocalWireTextDiff(
        doc,
        wireStart: 0,
        deleteLength: 0,
        insertText: '你好🖼️世界',
      );
      applyLocalWireTextDiff(
        doc,
        wireStart: 2,
        deleteLength: 0,
        insertText: '！',
      );
      expect(composerText(doc).toString(), '你好！🖼️世界');
      applyLocalWireTextDiff(
        doc,
        wireStart: 3,
        deleteLength: 3,
        insertText: '',
      );
      expect(composerText(doc).toString(), '你好！世界');
    });

    test('delete-only and insert-only diff work and emit exactly one update',
        () {
      final doc = createComposerDoc();
      addTearDown(doc.destroy);

      applyLocalWireTextDiff(
        doc,
        wireStart: 0,
        deleteLength: 0,
        insertText: 'abcdef',
      );

      final updates = <Uint8List>[];
      final origins = <Object?>[];
      final cancel = attachComposerUpdateListener(doc, (update, origin) {
        updates.add(update);
        origins.add(origin);
      });
      addTearDown(cancel);

      applyLocalWireTextDiff(
        doc,
        wireStart: 1,
        deleteLength: 3,
        insertText: 'X',
        origin: 'local-test',
      );
      expect(composerText(doc).toString(), 'aXef');
      expect(updates, hasLength(1));
      expect(updates.single, isNotEmpty);
      expect(origins, <Object?>['local-test']);

      applyLocalWireTextDiff(doc,
          wireStart: 0, deleteLength: 0, insertText: '!');
      expect(composerText(doc).toString(), '!aXef');
      expect(updates, hasLength(2));
    });

    test('clamps out-of-range start and deleteLength', () {
      final doc = createComposerDoc();
      addTearDown(doc.destroy);

      applyLocalWireTextDiff(
        doc,
        wireStart: 0,
        deleteLength: 0,
        insertText: 'abc',
      );
      applyLocalWireTextDiff(
        doc,
        wireStart: 99,
        deleteLength: 10,
        insertText: 'Z',
      );
      expect(composerText(doc).toString(), 'abcZ');
      applyLocalWireTextDiff(
        doc,
        wireStart: -5,
        deleteLength: 2,
        insertText: 'A',
      );
      expect(composerText(doc).toString(), 'AcZ');
    });
  });
}
