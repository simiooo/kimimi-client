import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/core/db/database.dart';
import 'package:kimi_client/features/composer/composer_feature.dart';
import 'package:kimi_protocol/kimi_protocol.dart';
import 'package:material_ui/material_ui.dart';

import 'test_support.dart';

void main() {
  configureTestDrift();
  late Directory tempDir;
  late File dbFile;
  late DraftFileStore fileStore;

  setUp(() async {
    tempDir = await createTempDir();
    dbFile = File('${tempDir.path}/composer.sqlite');
    fileStore = tempFileStore(tempDir);
  });

  tearDown(() async {
    deleteTempDirSync(tempDir);
  });

  ComposerDraftController newController(
    AppDatabase db,
    DraftScope scope, {
    Duration throttle = const Duration(milliseconds: 20),
  }) {
    return ComposerDraftController(
      scope: scope,
      database: db,
      fileStore: fileStore,
      throttle: throttle,
      selectionDebounce: const Duration(milliseconds: 10),
    );
  }

  group('跨进程恢复（新建 AppDatabase 重新打开文件）', () {
    test('文本 + mention + 附件元数据 + command_state + 光标 + 发送方式全恢复', () async {
      final scope = sessionScope();
      var db = await openFileDb(dbFile);
      var controller = newController(db, scope);
      await controller.load();

      controller.applyDisplayEdit('请检查 ', baseOffset: 4, extentOffset: 4);
      final cursor = controller.insertMention(
        const MentionCandidate(
          kind: 'file',
          name: 'login.ts',
          path: 'src/auth/login.ts',
        ),
        displayOffset: 4,
      );
      expect(cursor, greaterThan(4));
      expect(controller.displayText, '请检查 @login.ts');
      expect(controller.wireText, contains('[login.ts](src/auth/login.ts)'));

      final imageFile = await writeTempFile(
        tempDir,
        'photo.png',
        kTinyPngBytes,
      );
      final attachment = await controller.addAttachmentFromPath(
        imageFile.path,
        name: 'photo.png',
      );
      expect(attachment, isNotNull);
      await controller.updateAttachmentUploadState(
        attId: attachment!.attId,
        state: 'ready_upstream',
        upstreamFileId: 'file_up_1',
      );
      final specFile = await writeTempFile(
        tempDir,
        'spec.txt',
        utf8.encode('hello'),
      );
      await controller.addAttachmentFromPath(specFile.path);
      controller.selectSkill(
        name: 'review',
        path: 'skills/review',
        sourceKind: 'project',
        args: 'src/auth',
      );
      await controller.setSendMode(RunningSendMode.steer);
      controller.recordSelection(2, 2);
      await controller.flush();
      controller.dispose();
      await controller.awaitPersistence();
      await db.close();

      // 模拟杀进程后重开：全新 AppDatabase 实例 + 新 Controller。
      db = await openFileDb(dbFile);
      final restored = newController(db, scope);
      await restored.load();
      expect(restored.displayText, '请检查 @login.ts');
      expect(restored.wireText, contains('[login.ts](src/auth/login.ts)'));
      expect(
        restored.segments.any((s) => s.kind == ComposerSegmentKind.mention),
        isTrue,
      );
      expect(restored.attachments, hasLength(2));
      expect(restored.attachments.first.displayName, 'photo.png');
      expect(restored.attachments.first.isImage, isTrue);
      expect(
        restored.attachments.first.uploadState,
        AttachmentUploadStates.readyUpstream,
      );
      expect(restored.attachments.first.upstreamFileId, 'file_up_1');
      expect(restored.attachments.last.displayName, 'spec.txt');
      expect(restored.commandState.mode, ComposerCommandModes.skill);
      expect(restored.commandState.selectedSkills.single.name, 'review');
      expect(restored.commandState.selectedSkills.single.args, 'src/auth');
      expect(restored.commandState.displayLabel, '/skill:review');
      expect(restored.sendMode, RunningSendMode.steer);
      expect(restored.selectionBase, 2);
      expect(restored.selectionExtent, 2);

      restored.dispose();
      await restored.awaitPersistence();
      await db.close();
    });
  });

  group('多用户隔离与多会话切换', () {
    test('同 scopeKey 不同 owner 互不读取，切回原用户草稿原样恢复', () async {
      final db = await openMemoryDb();
      final alice = sessionScope(owner: 'u_alice');
      final bob = sessionScope(owner: 'u_bob');
      final cAlice = newController(db, alice);
      await cAlice.load();
      cAlice.applyDisplayEdit('alice 的秘密草稿', baseOffset: 10);
      await cAlice.flush();
      cAlice.dispose();
      await cAlice.awaitPersistence();

      final cBob = newController(db, bob);
      await cBob.load();
      expect(cBob.displayText, isEmpty);
      cBob.applyDisplayEdit('bob 的草稿', baseOffset: 5);
      await cBob.flush();
      cBob.dispose();
      await cBob.awaitPersistence();

      final cAlice2 = newController(db, alice);
      await cAlice2.load();
      expect(cAlice2.displayText, 'alice 的秘密草稿');
      expect(cAlice2.selectionBase, 10);
      cAlice2.dispose();
      await cAlice2.awaitPersistence();

      final cBob2 = newController(db, bob);
      await cBob2.load();
      expect(cBob2.displayText, 'bob 的草稿');
      cBob2.dispose();
      await cBob2.awaitPersistence();
      await db.close();
    });

    test('A 会话未发送输入 → 切 B 输入 → 切回 A 原文字与光标仍在（含新建草稿）', () async {
      final db = await openMemoryDb();
      final scopeA = sessionScope(sessionId: 'sess-a');
      final scopeB = sessionScope(sessionId: 'sess-b');
      final draftScope = newDraftScope();

      final cA = newController(db, scopeA);
      await cA.load();
      cA.applyDisplayEdit('会话 A 未发送内容', baseOffset: 4);
      await cA.flush();
      cA.dispose();
      await cA.awaitPersistence();

      final cB = newController(db, scopeB);
      await cB.load();
      expect(cB.displayText, isEmpty);
      cB.applyDisplayEdit('会话 B 内容', baseOffset: 3);
      await cB.flush();
      cB.dispose();
      await cB.awaitPersistence();

      final cDraft = newController(db, draftScope);
      await cDraft.load();
      cDraft.applyDisplayEdit('新建会话草稿', baseOffset: 6);
      await cDraft.flush();
      cDraft.dispose();
      await cDraft.awaitPersistence();

      final cA2 = newController(db, scopeA);
      await cA2.load();
      expect(cA2.displayText, '会话 A 未发送内容');
      expect(cA2.selectionBase, 4);
      cA2.dispose();
      await cA2.awaitPersistence();

      final cDraft2 = newController(db, draftScope);
      await cDraft2.load();
      expect(cDraft2.displayText, '新建会话草稿');
      expect(cDraft2.selectionBase, 6);
      cDraft2.dispose();
      await cDraft2.awaitPersistence();
      await db.close();
    });
  });

  group('yjs 铁律与不丢最后一个字', () {
    test('快速输入 100 字符后立即 dispose，重建后 100 字符一个不少', () async {
      final db = await openMemoryDb();
      final scope = sessionScope();
      final controller = newController(
        db,
        scope,
        throttle: const Duration(milliseconds: 200),
      );
      await controller.load();
      final buffer = StringBuffer();
      for (var i = 0; i < 100; i++) {
        buffer.write(String.fromCharCode(65 + (i % 26)));
        final text = buffer.toString();
        controller.applyDisplayEdit(
          text,
          baseOffset: text.length,
          extentOffset: text.length,
        );
      }
      final expected = buffer.toString();
      controller.dispose();
      await controller.awaitPersistence();

      final restored = newController(db, scope);
      await restored.load();
      expect(restored.displayText, expected);
      expect(restored.displayText.length, 100);
      restored.dispose();
      await restored.awaitPersistence();
      await db.close();
    });

    test('快照与本地增量回放后 applyUpdate 不崩且内容一致', () async {
      final db = await openMemoryDb();
      final scope = sessionScope();
      final repo = DraftRepository(db);
      final controller = newController(db, scope);
      await controller.load();
      controller.applyDisplayEdit('第一段', baseOffset: 3);
      await controller.flush();
      // 再写一条未经 compact 的增量日志（直接 append 到当前 doc）。
      controller.applyDisplayEdit('第一段第二段', baseOffset: 8);
      await controller.flush();
      // 手动追加一条增量并用全新 doc 回放验证五类型预建。
      final updates = await repo.loadLocalUpdates(
        hostId: kHostId,
        ownerUserKey: kOwner,
        scopeKey: scope.scopeKey,
      );
      final row = await repo.getDraftState(
        hostId: kHostId,
        ownerUserKey: kOwner,
        scopeKey: scope.scopeKey,
      );
      expect(row, isNotNull);
      final doc = createComposerDoc();
      applyComposerUpdate(doc, row!.snapshotBlob, 'snapshot');
      for (final entry in updates) {
        applyComposerUpdate(doc, entry.updateBlob, 'update');
      }
      expect(composerText(doc).toString(), '第一段第二段');
      expect(composerAttachments(doc), isNotNull);
      expect(composerAttachmentOrder(doc), isNotNull);
      expect(composerCommandState(doc), isNotNull);
      expect(composerMeta(doc), isNotNull);
      doc.destroy();
      controller.dispose();
      await controller.awaitPersistence();
      await db.close();
    });
  });

  group('mention / token 边界 / 光标吸附 / IME / 远端合并', () {
    test('删除 mention 局部时整颗 token 删除且 wire 无残缺', () async {
      final db = await openMemoryDb();
      final controller = newController(db, sessionScope());
      await controller.load();
      controller.applyDisplayEdit('看 ', baseOffset: 2);
      controller.insertMention(
        const MentionCandidate(
          kind: 'file',
          name: 'login.ts',
          path: 'src/auth/login.ts',
        ),
        displayOffset: 2,
      );
      final afterToken = controller.displayText.length;
      controller.applyDisplayEdit(
        '${controller.displayText} 这里',
        baseOffset: afterToken,
        extentOffset: afterToken,
      );
      expect(controller.displayText, '看 @login.ts 这里');
      expect(controller.wireText, contains('[login.ts](src/auth/login.ts)'));
      // 光标吸附：token 区间（display 2..11）内偏移 4 靠近左边界。
      controller.recordSelection(4, 4);
      expect(controller.selectionBase, 2);

      // 删除 token 后半部分（只删掉 'ts'）。
      final partialDelete = controller.displayText.replaceFirst(
        '@login.ts',
        '@login.',
      );
      controller.applyDisplayEdit(
        partialDelete,
        baseOffset: partialDelete.length,
      );
      expect(controller.wireText.contains('src/auth/login.ts'), isFalse);
      expect(controller.wireText.contains('](src/'), isFalse);
      controller.dispose();
      await controller.awaitPersistence();
      await db.close();
    });

    test('cursor snap 进 token 时不会落到 token 内部', () async {
      final db = await openMemoryDb();
      final controller = newController(db, sessionScope());
      await controller.load();
      controller.insertMention(
        const MentionCandidate(
          kind: 'file',
          name: 'main.dart',
          path: 'lib/main.dart',
        ),
        displayOffset: 0,
      );
      final tokenEnd = controller.displayText.length;
      controller.recordSelection(4, 4);
      expect(controller.selectionBase, 0);
      controller.recordSelection(tokenEnd - 1, tokenEnd - 1);
      expect(controller.selectionBase, tokenEnd);
      controller.dispose();
      await controller.awaitPersistence();
      await db.close();
    });

    test('IME composing 期间暂存远端 update，结束后合并双方文本', () async {
      final db = await openMemoryDb();
      final controller = newController(db, sessionScope());
      await controller.load();
      controller.applyDisplayEdit('你好', baseOffset: 2);
      final oldValue = TextEditingValue(
        text: '你好',
        selection: TextSelection.collapsed(offset: 2),
      );
      final composingValue = TextEditingValue(
        text: '你好ni',
        selection: TextSelection.collapsed(offset: 4),
        composing: TextRange(start: 2, end: 4),
      );
      controller.handleEditingValueChanged(oldValue, composingValue);
      expect(controller.displayText, '你好ni');

      final remoteDoc = createComposerDoc();
      applyLocalWireTextDiff(
        remoteDoc,
        wireStart: 0,
        deleteLength: 0,
        insertText: '远端',
        origin: 'remote-test',
      );
      controller.applyRemoteUpdate(encodeComposerFullUpdate(remoteDoc));
      // composing 未结束，远端 update 被暂存，不破坏正在拼写的 "ni"。
      expect(controller.hasDeferredRemoteUpdates, isTrue);
      expect(controller.displayText, '你好ni');

      final composingDone = TextEditingValue(
        text: '你好ni',
        selection: TextSelection.collapsed(offset: 4),
      );
      controller.handleEditingValueChanged(composingValue, composingDone);
      expect(controller.hasDeferredRemoteUpdates, isFalse);
      expect(controller.displayText, contains('你好ni'));
      expect(controller.displayText, contains('远端'));
      remoteDoc.destroy();
      controller.dispose();
      await controller.awaitPersistence();
      await db.close();
    });

    test('远端在光标前插入文本时本地光标逻辑位置保持不乱跳', () async {
      final db = await openMemoryDb();
      final controller = newController(db, sessionScope());
      await controller.load();
      controller.applyDisplayEdit('abc', baseOffset: 1, extentOffset: 1);
      expect(controller.selectionBase, 1);

      final remoteDoc = createComposerDoc();
      applyComposerUpdate(
        remoteDoc,
        encodeComposerFullUpdate(controller.doc),
        'sync',
      );
      applyLocalWireTextDiff(
        remoteDoc,
        wireStart: 0,
        deleteLength: 0,
        insertText: 'XYZ',
        origin: 'remote-test',
      );
      controller.applyRemoteUpdate(encodeComposerFullUpdate(remoteDoc));
      expect(controller.displayText, 'XYZabc');
      // 原光标在 a|bc，远端在更前面插入 3 个字符后应平移为 XYZa|bc (offset 4)。
      expect(controller.selectionBase, 4);
      expect(controller.selectionExtent, 4);

      // 远端只改附件（文本不变）不移动光标。
      final remoteDoc2 = createComposerDoc();
      applyComposerUpdate(
        remoteDoc2,
        encodeComposerFullUpdate(remoteDoc),
        'sync',
      );
      final atts = composerAttachments(remoteDoc2);
      final order = composerAttachmentOrder(remoteDoc2);
      remoteDoc2.transact((tr) {
        atts.set(
          'att-remote',
          '{"attId":"att-remote","kind":"file","name":"r.txt"}',
        );
        order.insert(0, <String>['att-remote']);
      }, 'remote-test');
      controller.applyRemoteUpdate(encodeComposerFullUpdate(remoteDoc2));
      expect(controller.displayText, 'XYZabc');
      expect(controller.selectionBase, 4);
      remoteDoc.destroy();
      remoteDoc2.destroy();
      controller.dispose();
      await controller.awaitPersistence();
      await db.close();
    });
  });

  group('command_state 与 Gateway assemble.go 对齐', () {
    test('技能/内置命令写入正确键名并跨实例恢复', () async {
      final db = await openMemoryDb();
      final scope = sessionScope();
      final controller = newController(db, scope);
      await controller.load();

      controller.selectSkill(
        name: 'review',
        path: 'skills/review',
        sourceKind: 'project',
        args: 'src',
      );
      final cmdMap = composerCommandState(controller.doc);
      expect(cmdMap.get('mode'), 'skill');
      final decodedSkills =
          jsonDecode(cmdMap.get('selected_skills')!) as List<dynamic>;
      expect(decodedSkills.single, <String, dynamic>{
        'name': 'review',
        'path': 'skills/review',
        'sourceKind': 'project',
        'args': 'src',
      });
      expect(cmdMap.get('command_display_label'), '/skill:review');
      expect(cmdMap.has('active_builtin_action'), isFalse);

      // 已选技能时选内置命令互斥：拒绝写入，绝不静默清空技能。
      expect(
        controller.trySelectBuiltinAction('compact', draftArg: '保留数据库迁移'),
        isFalse,
      );
      expect(cmdMap.get('mode'), 'skill');
      expect(controller.commandState.selectedSkills.single.name, 'review');
      expect(cmdMap.has('active_builtin_action'), isFalse);

      controller.clearCommandState();
      expect(controller.commandState.mode, ComposerCommandModes.normal);

      controller.selectBuiltinAction('compact', draftArg: '保留数据库迁移');
      expect(cmdMap.get('mode'), 'builtin_action');
      expect(cmdMap.get('selected_skills'), '[]');
      final actionJson = jsonDecode(
        cmdMap.get('active_builtin_action')!,
      ) as Map<String, dynamic>;
      expect(actionJson, <String, dynamic>{
        'action': 'compact',
        'draft_arg': '保留数据库迁移',
      });
      expect(cmdMap.get('command_display_label'), '/compact');

      controller.setBuiltinActionArg('新指令');
      final updated = jsonDecode(
        cmdMap.get('active_builtin_action')!,
      ) as Map<String, dynamic>;
      expect(updated['draft_arg'], '新指令');
      await controller.flush();
      controller.dispose();
      await controller.awaitPersistence();

      final restored = newController(db, scope);
      await restored.load();
      expect(restored.commandState.mode, ComposerCommandModes.builtinAction);
      expect(restored.commandState.builtinAction, 'compact');
      expect(restored.commandState.builtinActionDraftArg, '新指令');
      expect(restored.commandState.isBuiltinActionMode, isTrue);
      restored.clearCommandState();
      expect(restored.commandState.mode, ComposerCommandModes.normal);
      final restoredMap = composerCommandState(restored.doc);
      expect(restoredMap.get('selected_skills'), '[]');
      expect(restoredMap.has('active_builtin_action'), isFalse);
      expect(restoredMap.has('command_display_label'), isFalse);
      restored.dispose();
      await restored.awaitPersistence();
      await db.close();
    });

    test('发送方式 queue/steer 持久化到 SettingsRepository 跨实例恢复', () async {
      final db = await openMemoryDb();
      final scope = sessionScope();
      final c1 = newController(db, scope);
      await c1.load();
      expect(c1.sendMode, RunningSendMode.queue);
      await c1.setSendMode(RunningSendMode.steer);
      c1.dispose();
      await c1.awaitPersistence();

      final c2 = newController(db, scope);
      await c2.load();
      expect(c2.sendMode, RunningSendMode.steer);
      c2.dispose();
      await c2.awaitPersistence();
      await db.close();
    });
  });

  group('附件与图片', () {
    test('选入立即复制私有目录；删除清理表行与列表；失败重传状态变化', () async {
      final db = await openMemoryDb();
      final scope = sessionScope();
      final controller = newController(db, scope);
      await controller.load();
      final source = await writeTempFile(tempDir, 'pic.png', kTinyPngBytes);
      final added = await controller.addAttachmentFromPath(source.path);
      expect(added, isNotNull);
      expect(added!.isImage, isTrue);
      expect(added.originalLocalPath, startsWith('draft_attachments/'));

      final privateFile = await fileStore.resolveFile(added.originalLocalPath);
      expect(await privateFile.exists(), isTrue);
      expect(await privateFile.readAsBytes(), kTinyPngBytes);

      // 本地附件表行存在，共享 Y.Doc 不含私有路径。
      final rows = await DraftAttachmentRepository(db).listForScope(
        hostId: kHostId,
        ownerUserKey: kOwner,
        scopeKey: scope.scopeKey,
      );
      expect(rows.keys, contains(added.attId));
      final shared = composerAttachments(controller.doc).get(added.attId)!;
      expect(shared.contains('original_local_path'), isFalse);
      expect(shared.contains('local'), isFalse);

      // 上传失败 -> 重传置回 local_only 交由扫描器重新调度，而非卡在 uploading。
      await controller.updateAttachmentUploadState(
        attId: added.attId,
        state: 'failed',
        errorMessage: 'network down',
      );
      expect(controller.attachments.single.hasUploadError, isTrue);
      expect(controller.attachments.single.errorMessage, 'network down');
      await controller.retryAttachmentUpload(added.attId);
      expect(
        controller.attachments.single.uploadState,
        AttachmentUploadStates.localOnly,
      );
      expect(controller.attachments.single.uploadProgress, isNull);
      expect(controller.attachments.single.errorMessage, isNull);

      await controller.updateAttachmentUploadState(
        attId: added.attId,
        state: 'uploading',
        progress: 0.6,
      );
      expect(controller.attachments.single.uploadProgress, 0.6);

      await controller.removeAttachment(added.attId);
      expect(controller.attachments, isEmpty);
      expect(composerAttachments(controller.doc).has(added.attId), isFalse);
      expect(composerAttachmentOrder(controller.doc).toArray(), isEmpty);
      final rowsAfter = await DraftAttachmentRepository(db).listForScope(
        hostId: kHostId,
        ownerUserKey: kOwner,
        scopeKey: scope.scopeKey,
      );
      expect(rowsAfter, isEmpty);
      controller.dispose();
      await controller.awaitPersistence();
      await db.close();
    });

    test('图片编辑另存 edited_local_path，母本字节不变；预览/发送优先使用编辑结果', () async {
      final db = await openMemoryDb();
      final controller = newController(db, sessionScope());
      await controller.load();
      final source = await writeTempFile(tempDir, 'orig.png', kTinyPngBytes);
      final att = (await controller.addAttachmentFromPath(source.path))!;
      final originalPrivate = await fileStore.resolveFile(
        att.originalLocalPath,
      );
      final originalBytes = await originalPrivate.readAsBytes();

      final editedSource = await writeTempFile(
        tempDir,
        'edited.png',
        kTinyPngBytes + <int>[1, 2, 3],
      );
      await controller.applyEditedImage(
        attId: att.attId,
        editedFilePath: editedSource.path,
      );
      final updated = controller.attachments.single;
      expect(updated.hasEditedImage, isTrue);
      expect(updated.editedLocalPath, isNotNull);
      expect(updated.editedLocalPath, isNot(att.originalLocalPath));
      expect(updated.effectiveLocalRelPath, updated.editedLocalPath);
      expect(await originalPrivate.readAsBytes(), originalBytes);

      await controller.updateAttachmentUploadState(
        attId: att.attId,
        state: 'ready',
        upstreamFileId: 'file_1',
      );
      final snapshot = controller.snapshotForSend();
      expect(
        snapshot.attachments.single.effectiveLocalRelPath,
        updated.editedLocalPath,
      );
      expect(snapshot.attachments.single.isReadyForSend, isTrue);

      await controller.restoreOriginalImage(att.attId);
      expect(controller.attachments.single.hasEditedImage, isFalse);
      expect(
        controller.attachments.single.effectiveLocalRelPath,
        att.originalLocalPath,
      );
      expect(await originalPrivate.readAsBytes(), originalBytes);
      controller.dispose();
      await controller.awaitPersistence();
      await db.close();
    });

    test('附件未就绪时 snapshotForSend 标记 pending；就绪后内容块按 assemble 规则组装', () async {
      final db = await openMemoryDb();
      final controller = newController(db, sessionScope());
      await controller.load();
      controller.applyDisplayEdit('看看这张图', baseOffset: 5);
      final source = await writeTempFile(tempDir, 'a.png', kTinyPngBytes);
      final att = (await controller.addAttachmentFromPath(source.path))!;
      final pending = controller.snapshotForSend();
      expect(pending.hasPendingAttachments, isTrue);
      expect(pending.canSend, isFalse);

      await controller.updateAttachmentUploadState(
        attId: att.attId,
        state: 'ready_upstream',
        upstreamFileId: 'file_img',
      );
      controller.selectSkill(
        name: 'review',
        path: 'skills/review',
        args: 'src',
      );
      final ready = controller.snapshotForSend();
      expect(ready.hasPendingAttachments, isFalse);
      expect(ready.canSend, isTrue);
      expect(ready.delivery, RunningSendMode.queue);
      expect(ready.content.first, <String, dynamic>{
        'type': 'text',
        'text': '看看这张图',
      });
      expect(ready.content[1], <String, dynamic>{
        'type': 'image',
        'source': <String, dynamic>{'kind': 'file', 'file_id': 'file_img'},
      });
      expect(ready.skillsJson.single, <String, dynamic>{
        'name': 'review',
        'path': 'skills/review',
        'args': 'src',
      });
      expect(ready.fullUpdateBase64, isNotEmpty);
      controller.dispose();
      await controller.awaitPersistence();
      await db.close();
    });
  });

  group('发送消费与新建草稿绑定', () {
    test('返回 updatedDocState 时保留远端新补充而非残留已发送文字', () async {
      final db = await openMemoryDb();
      final scope = sessionScope();
      final controller = newController(db, scope);
      await controller.load();
      controller.applyDisplayEdit('草稿文本', baseOffset: 4);
      final requestSnap = controller.snapshotForSend(promptId: 'prompt-1');

      // 模拟 Gateway：先合并客户端状态，再有协作者在发送在途写入「远端补充」，
      // 最后原子消费已发送文本，返回消费后全量 state。
      final serverDoc = createComposerDoc();
      applyComposerUpdate(
        serverDoc,
        base64Decode(requestSnap.fullUpdateBase64),
        'client-update',
      );
      final collaboratorDoc = createComposerDoc();
      applyLocalWireTextDiff(
        collaboratorDoc,
        wireStart: 0,
        deleteLength: 0,
        insertText: '远端补充',
        origin: 'collab',
      );
      applyComposerUpdate(
        serverDoc,
        encodeComposerFullUpdate(collaboratorDoc),
        'collab-update',
      );
      final text = composerText(serverDoc);
      expect(text.toString(), contains('草稿文本'));
      serverDoc.transact((tr) {
        final index = text.toString().indexOf('草稿文本');
        text.delete(index, '草稿文本'.length);
      }, 'consume');
      final updatedBase64 = base64Encode(encodeComposerFullUpdate(serverDoc));
      collaboratorDoc.destroy();
      serverDoc.destroy();

      final request = ComposerSubmitRequest(
        promptId: 'prompt-1',
        scope: scope,
        wireText: requestSnap.wireText,
        displayText: requestSnap.displayText,
        content: requestSnap.content,
        skills: null,
        delivery: requestSnap.delivery,
        clientYjsUpdate: requestSnap.fullUpdateBase64,
        attachments: requestSnap.attachments,
        commandState: requestSnap.commandState,
      );
      await controller.applySendSuccess(
        request: request,
        updatedDocStateBase64: updatedBase64,
      );
      expect(controller.displayText, '远端补充');
      controller.dispose();
      await controller.awaitPersistence();
      await db.close();
    });

    test('Direct/本地模式无 updatedDocState 时乐观清空文本与已消费附件', () async {
      final db = await openMemoryDb();
      final controller = newController(db, sessionScope());
      await controller.load();
      controller.applyDisplayEdit('要发送的文字', baseOffset: 6);
      final source = await writeTempFile(tempDir, 'f.txt', utf8.encode('x'));
      final att = (await controller.addAttachmentFromPath(source.path))!;
      await controller.updateAttachmentUploadState(
        attId: att.attId,
        state: 'ready',
        upstreamFileId: 'file_1',
      );
      final snap = controller.snapshotForSend(promptId: 'prompt-2');
      final request = ComposerSubmitRequest(
        promptId: 'prompt-2',
        scope: controller.scope,
        wireText: snap.wireText,
        displayText: snap.displayText,
        content: snap.content,
        skills: null,
        delivery: snap.delivery,
        clientYjsUpdate: snap.fullUpdateBase64,
        attachments: snap.attachments,
        commandState: snap.commandState,
      );
      await controller.applySendSuccess(request: request);
      expect(controller.displayText, isEmpty);
      expect(controller.attachments, isEmpty);
      expect(controller.wireText, isEmpty);
      controller.dispose();
      await controller.awaitPersistence();
      await db.close();
    });

    test('新建草稿 migrateToSession 合并目标已有草稿、迁移附件并标记归档', () async {
      final db = await openMemoryDb();
      final draftScope = newDraftScope();
      final targetScope = sessionScope(sessionId: 'sess-new');
      final drafts = DraftRepository(db);

      // 目标正式会话已有草稿。
      final targetController = newController(db, targetScope);
      await targetController.load();
      targetController.applyDisplayEdit('目标已有文字', baseOffset: 6);
      await targetController.flush();
      targetController.dispose();
      await targetController.awaitPersistence();

      final controller = newController(db, draftScope);
      await controller.load();
      controller.applyDisplayEdit('新会话草稿', baseOffset: 5);
      final source = await writeTempFile(
        tempDir,
        'draft.txt',
        utf8.encode('d'),
      );
      final att = (await controller.addAttachmentFromPath(source.path))!;
      await controller.flush();

      DraftScope? boundScope;
      String? roomKey;
      controller.onDraftBound = (scope) => boundScope = scope;
      controller.onRoomChanged = (key, mode, scope) => roomKey = key;
      await controller.migrateToSession('sess-new');

      expect(controller.scope.scopeKey, 's:sess-new:a:main');
      expect(controller.scope.sessionId, 'sess-new');
      expect(controller.scope.draftUlid, kDraftUlid);
      expect(controller.displayText, contains('新会话草稿'));
      expect(controller.displayText, contains('目标已有文字'));
      expect(boundScope?.scopeKey, 's:sess-new:a:main');
      expect(roomKey, 'personal:$kOwner:s:sess-new:a:main');

      final oldRow = await drafts.getDraftState(
        hostId: kHostId,
        ownerUserKey: kOwner,
        scopeKey: draftScope.scopeKey,
      );
      expect(oldRow?.archivedBoundSessionId, 'sess-new');
      final listed = await drafts.listDraftsForUser(
        hostId: kHostId,
        ownerUserKey: kOwner,
      );
      expect(listed.any((d) => d.scopeKey == draftScope.scopeKey), isFalse);
      expect(listed.any((d) => d.scopeKey == targetScope.scopeKey), isTrue);

      final newRows = await DraftAttachmentRepository(db).listForScope(
        hostId: kHostId,
        ownerUserKey: kOwner,
        scopeKey: targetScope.scopeKey,
      );
      expect(newRows.keys, contains(att.attId));
      final oldRows = await DraftAttachmentRepository(db).listForScope(
        hostId: kHostId,
        ownerUserKey: kOwner,
        scopeKey: draftScope.scopeKey,
      );
      expect(oldRows, isEmpty);

      final mergedText = controller.displayText;
      controller.dispose();
      await controller.awaitPersistence();

      // 切走再切回正式会话输入框状态一致。
      final reopened = newController(db, targetScope);
      await reopened.load();
      expect(reopened.displayText, mergedText);
      expect(reopened.attachments.map((a) => a.attId), contains(att.attId));
      reopened.dispose();
      await reopened.awaitPersistence();
      await db.close();
    });
  });

  group('草稿模式与 flush 保护', () {
    test('setDraftMode 更新 roomKey 并持久化恢复', () async {
      final db = await openMemoryDb();
      final scope = sessionScope();
      final controller = newController(db, scope);
      await controller.load();
      controller.applyDisplayEdit('共享草稿', baseOffset: 2);
      await controller.setDraftMode(DraftModes.shared);
      expect(controller.scope.roomKey, 'shared:${scope.scopeKey}');
      await controller.flush();
      controller.dispose();
      await controller.awaitPersistence();

      final restored = newController(db, scope);
      await restored.load();
      expect(restored.scope.mode, DraftModes.shared);
      expect(restored.scope.roomKey, 'shared:${scope.scopeKey}');
      restored.dispose();
      await restored.awaitPersistence();
      await db.close();
    });

    test('未加载完成的 Controller dispose/flush 不覆盖已持久化草稿', () async {
      final db = await openMemoryDb();
      final scope = sessionScope();
      final writer = newController(db, scope);
      await writer.load();
      writer.applyDisplayEdit('既有草稿', baseOffset: 2);
      await writer.flush();
      writer.dispose();
      await writer.awaitPersistence();

      final unloaded = newController(db, scope);
      unloaded.dispose();
      await unloaded.awaitPersistence();

      final reopened = newController(db, scope);
      await reopened.load();
      expect(reopened.displayText, '既有草稿');
      reopened.dispose();
      await reopened.awaitPersistence();
      await db.close();
    });
  });

  group('模型持久化与附件状态恢复矩阵', () {
    test('模型与思考等级跨进程恢复、按 scope 隔离并在草稿绑定后迁移', () async {
      final db = await openMemoryDb();
      final scopeA = sessionScope(sessionId: 'sess-a');
      final scopeB = sessionScope(sessionId: 'sess-b');
      final cA = newController(db, scopeA);
      await cA.load();
      await cA.setModelThinking(modelId: 'kimi/K4', thinking: 'medium');
      await cA.flush();

      final cB = newController(db, scopeB);
      await cB.load();
      expect(cB.selectedModel, isNull);
      cB.dispose();
      await cB.awaitPersistence();

      final restoredA = newController(db, scopeA);
      await restoredA.load();
      expect(restoredA.selectedModel, 'kimi/K4');
      expect(restoredA.selectedThinking, 'medium');

      final draftScope = newDraftScope(draftUlid: 'draft-model-1');
      final cDraft = newController(db, draftScope);
      await cDraft.load();
      await cDraft.setModelThinking(modelId: 'kimi/K3.2', thinking: 'low');
      await cDraft.migrateToSession('sess-from-draft');

      final cBound = newController(
        db,
        sessionScope(sessionId: 'sess-from-draft'),
      );
      await cBound.load();
      expect(cBound.selectedModel, 'kimi/K3.2');
      expect(cBound.selectedThinking, 'low');

      cDraft.dispose();
      restoredA.dispose();
      cBound.dispose();
      await cBound.awaitPersistence();
      await db.close();
    });

    test('重启后 uploading 不永久卡住：按文件与上游 ID 归一化并写回数据库', () async {
      final db = await openMemoryDb();
      final scope = sessionScope(sessionId: 'sess-att-recover');
      final writer = newController(db, scope);
      await writer.load();

      Future<ComposerAttachment> addLocal(String name) async {
        final source = await writeTempFile(tempDir, name, kTinyPngBytes);
        final att = await writer.addAttachmentFromPath(source.path, name: name);
        return att!;
      }

      final a = await addLocal('a.png');
      final b = await addLocal('b.png');
      final c = await addLocal('c.png');
      final d = await addLocal('d.png');

      await writer.updateAttachmentUploadState(
        attId: a.attId,
        state: AttachmentUploadStates.uploading,
        progress: 0.4,
      );
      await writer.updateAttachmentUploadState(
        attId: b.attId,
        state: AttachmentUploadStates.uploading,
        progress: 0.2,
      );
      await writer.updateAttachmentUploadState(
        attId: c.attId,
        state: AttachmentUploadStates.missingLocal,
      );
      await writer.updateAttachmentUploadState(
        attId: d.attId,
        state: AttachmentUploadStates.readyUpstream,
      );

      final bFile = await fileStore.resolveFile(b.effectiveLocalRelPath);
      await bFile.delete();

      writer.dispose();
      await writer.awaitPersistence();

      final reader = newController(db, scope);
      await reader.load();

      final byId = <String, ComposerAttachment>{
        for (final item in reader.attachments) item.attId: item,
      };
      expect(
        byId[a.attId]!.uploadState,
        AttachmentUploadStates.localOnly,
        reason: '无活跃上传任务的残留 uploading 必须回到 local_only 以便重新调度',
      );
      expect(byId[a.attId]!.isUploading, isFalse);
      expect(byId[b.attId]!.uploadState, AttachmentUploadStates.missingLocal);
      expect(byId[c.attId]!.uploadState, AttachmentUploadStates.localOnly);
      expect(byId[d.attId]!.uploadState, AttachmentUploadStates.localOnly);

      final persisted = await DraftAttachmentRepository(db).listForScope(
        hostId: scope.hostId,
        ownerUserKey: scope.ownerUserKey,
        scopeKey: scope.scopeKey,
      );
      expect(persisted[a.attId]!.uploadState, AttachmentUploadStates.localOnly);
      expect(
        persisted[b.attId]!.uploadState,
        AttachmentUploadStates.missingLocal,
      );

      reader.dispose();
      await reader.awaitPersistence();
      await db.close();
    });
  });
}
