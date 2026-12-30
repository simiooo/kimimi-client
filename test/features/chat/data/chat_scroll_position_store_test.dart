import 'dart:async';
import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/core/db/database.dart';
import 'package:kimi_client/features/chat/data/chat_scroll_position_store.dart';

class _DelayedSettingsRepository extends SettingsRepository {
  _DelayedSettingsRepository(super.db, this.delaysByValue);

  final Map<String, Duration> delaysByValue;
  final List<String> upsertOrder = <String>[];

  @override
  Future<void> upsertSetting({
    required String key,
    required String ownerUserKey,
    String hostId = '',
    required String value,
    required int nowMs,
  }) async {
    final delay = delaysByValue[value];
    if (delay != null) await Future<void>.delayed(delay);
    upsertOrder.add(value);
    return super.upsertSetting(
      key: key,
      ownerUserKey: ownerUserKey,
      hostId: hostId,
      value: value,
      nowMs: nowMs,
    );
  }
}

void main() {
  group('ChatScrollPosition 序列化', () {
    test('JSON roundtrip 保留负数 offset、空 anchorKey 与 pixels', () {
      final original = ChatScrollPosition(
        followBottom: false,
        anchorKey: '',
        offsetWithinItem: -37.5,
        pixels: 1234.25,
        updatedAtMs: 1767000000000,
      );
      final encoded = jsonEncode(original.toJson());
      final decoded = ChatScrollPosition.fromJson(jsonDecode(encoded));
      expect(decoded, isNotNull);
      expect(decoded!.version, ChatScrollPosition.currentVersion);
      expect(decoded.followBottom, isFalse);
      expect(decoded.anchorKey, '');
      expect(decoded.offsetWithinItem, -37.5);
      expect(decoded.pixels, 1234.25);
      expect(decoded.updatedAtMs, 1767000000000);

      final withNullAnchor = original.copyWith(anchorKey: null);
      final decodedNull = ChatScrollPosition.fromJson(
        jsonEncode(withNullAnchor.toJson()),
      );
      expect(decodedNull, isNotNull);
      expect(decodedNull!.anchorKey, isNull);
    });

    test('坏 JSON、错误版本、非有限数值与错误类型容错返回 null', () {
      expect(ChatScrollPosition.fromJson('not-json'), isNull);
      expect(ChatScrollPosition.fromJson(123), isNull);
      expect(ChatScrollPosition.fromJson(<Object?>[]), isNull);
      expect(ChatScrollPosition.fromJson(null), isNull);

      final valid = <String, Object?>{
        'version': 1,
        'followBottom': true,
        'anchorKey': 'entry:k',
        'offsetWithinItem': 10.0,
        'pixels': 20.0,
        'updatedAtMs': 100,
      };
      expect(ChatScrollPosition.fromJson(valid), isNotNull);
      expect(
        ChatScrollPosition.fromJson(<String, Object?>{...valid, 'version': 2}),
        isNull,
      );
      expect(
        ChatScrollPosition.fromJson(<String, Object?>{
          ...valid,
          'followBottom': 'yes',
        }),
        isNull,
      );
      expect(
        ChatScrollPosition.fromJson(<String, Object?>{
          ...valid,
          'pixels': double.nan,
        }),
        isNull,
      );
      expect(
        ChatScrollPosition.fromJson(<String, Object?>{
          ...valid,
          'offsetWithinItem': double.infinity,
        }),
        isNull,
      );
      expect(
        ChatScrollPosition.fromJson(<String, Object?>{
          ...valid,
          'anchorKey': 42,
        }),
        isNull,
      );
      expect(
        ChatScrollPosition.fromJson(<String, Object?>{
          ...valid,
          'updatedAtMs': double.nan,
        }),
        isNull,
      );
    });
  });

  group('SettingsChatScrollPositionStore', () {
    late AppDatabase db;
    late SettingsRepository repository;

    setUp(() {
      db = AppDatabase(NativeDatabase.memory());
      repository = SettingsRepository(db);
    });

    tearDown(() async {
      await db.close();
    });

    ChatScrollPosition pos({
      bool followBottom = false,
      String? anchorKey = 'entry:a',
      double offset = 12,
      double pixels = 900,
      int updatedAtMs = 1700000000000,
    }) {
      return ChatScrollPosition(
        followBottom: followBottom,
        anchorKey: anchorKey,
        offsetWithinItem: offset,
        pixels: pixels,
        updatedAtMs: updatedAtMs,
      );
    }

    test('write 后 read 命中，新实例冷启动仍能从 DB 读出', () async {
      final store = SettingsChatScrollPositionStore(
        repository: repository,
        ownerUserKey: 'u1',
        hostId: 'h1',
      );
      final value = pos(offset: -8, pixels: 777);
      await store.write('s1', value);
      final hit = await store.read('s1');
      expect(hit, isNotNull);
      expect(hit!.anchorKey, 'entry:a');
      expect(hit.offsetWithinItem, -8);
      expect(hit.pixels, 777);
      expect(hit.followBottom, isFalse);

      final cold = SettingsChatScrollPositionStore(
        repository: SettingsRepository(db),
        ownerUserKey: 'u1',
        hostId: 'h1',
      );
      final restored = await cold.read('s1');
      expect(restored, isNotNull);
      expect(restored!.pixels, 777);
      expect(restored.anchorKey, 'entry:a');
      expect(restored.offsetWithinItem, -8);

      // 不同 hostId 与 scope 互不串扰。
      final otherHost = SettingsChatScrollPositionStore(
        repository: repository,
        ownerUserKey: 'u1',
        hostId: 'h2',
      );
      expect(await otherHost.read('s1'), isNull);

      final another = pos(pixels: 111, anchorKey: 'entry:b');
      await store.write('s2', another);
      expect((await store.read('s2'))!.pixels, 111);
      expect((await store.read('s1'))!.pixels, 777);
    });

    test('不同 ownerUserKey 互不串扰', () async {
      final alice = SettingsChatScrollPositionStore(
        repository: repository,
        ownerUserKey: 'u_alice',
        hostId: 'h1',
      );
      final bob = SettingsChatScrollPositionStore(
        repository: repository,
        ownerUserKey: 'u_bob',
        hostId: 'h1',
      );
      await alice.write('s1', pos(pixels: 300, anchorKey: 'entry:alice'));
      await bob.write('s1', pos(pixels: 600, anchorKey: 'entry:bob'));

      expect((await alice.read('s1'))!.anchorKey, 'entry:alice');
      expect((await bob.read('s1'))!.anchorKey, 'entry:bob');

      final coldAlice = SettingsChatScrollPositionStore(
        repository: SettingsRepository(db),
        ownerUserKey: 'u_alice',
        hostId: 'h1',
      );
      expect((await coldAlice.read('s1'))!.pixels, 300);
    });

    test('同 scope 快速连续 write 最终落盘为后一次值', () async {
      final first = pos(pixels: 100, anchorKey: 'entry:first');
      final second = pos(pixels: 200, anchorKey: 'entry:second');
      final delayedRepo = _DelayedSettingsRepository(db, <String, Duration>{
        jsonEncode(first.toJson()): const Duration(milliseconds: 80),
        jsonEncode(second.toJson()): Duration.zero,
      });
      final store = SettingsChatScrollPositionStore(
        repository: delayedRepo,
        ownerUserKey: 'u1',
        hostId: 'h1',
      );
      unawaited(store.write('s1', first));
      final secondFuture = store.write('s1', second);
      // 内存立即可读到最新值。
      expect((await store.read('s1'))!.pixels, 200);
      await secondFuture;
      // 等待可能仍在队列末尾的写入全部完成。
      await Future<void>.delayed(const Duration(milliseconds: 150));

      final cold = SettingsChatScrollPositionStore(
        repository: SettingsRepository(db),
        ownerUserKey: 'u1',
        hostId: 'h1',
      );
      final persisted = await cold.read('s1');
      expect(persisted, isNotNull);
      expect(persisted!.pixels, 200);
      expect(persisted.anchorKey, 'entry:second');
      // 旧写不应在慢延迟后覆盖新写。
      expect(
        delayedRepo.upsertOrder,
        isNot(contains(jsonEncode(first.toJson()))),
      );
    });

    test('migrate 将草稿 scope 迁到正式会话且不覆盖已有目标记录', () async {
      final store = SettingsChatScrollPositionStore(
        repository: repository,
        ownerUserKey: 'u1',
        hostId: 'h1',
      );
      final draftValue = pos(
        followBottom: true,
        anchorKey: 'entry:draft',
        pixels: 444,
      );
      await store.write('draft:new', draftValue);
      await store.migrate('draft:new', 'session:real');
      expect((await store.read('session:real'))!.pixels, 444);
      expect((await store.read('session:real'))!.followBottom, isTrue);

      final cold = SettingsChatScrollPositionStore(
        repository: SettingsRepository(db),
        ownerUserKey: 'u1',
        hostId: 'h1',
      );
      final persisted = await cold.read('session:real');
      expect(persisted, isNotNull);
      expect(persisted!.anchorKey, 'entry:draft');
      expect(persisted.pixels, 444);

      // 目标已有记录时不覆盖。
      final existing = pos(pixels: 999, anchorKey: 'entry:existing');
      await store.write('session:existing', existing);
      final anotherDraft = pos(pixels: 123, anchorKey: 'entry:other-draft');
      await store.write('draft:new2', anotherDraft);
      await store.migrate('draft:new2', 'session:existing');
      expect((await store.read('session:existing'))!.pixels, 999);
      expect(
        (await store.read('session:existing'))!.anchorKey,
        'entry:existing',
      );

      final cold2 = SettingsChatScrollPositionStore(
        repository: SettingsRepository(db),
        ownerUserKey: 'u1',
        hostId: 'h1',
      );
      expect((await cold2.read('session:existing'))!.pixels, 999);
    });

    test('remove 删除持久记录，冷启动读不到', () async {
      final store = SettingsChatScrollPositionStore(
        repository: repository,
        ownerUserKey: 'u1',
        hostId: 'h1',
      );
      await store.write('s1', pos(pixels: 500));
      await store.remove('s1');
      expect(await store.read('s1'), isNull);

      final cold = SettingsChatScrollPositionStore(
        repository: SettingsRepository(db),
        ownerUserKey: 'u1',
        hostId: 'h1',
      );
      expect(await cold.read('s1'), isNull);
    });
  });
}
