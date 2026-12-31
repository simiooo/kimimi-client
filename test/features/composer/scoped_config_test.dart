import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/core/db/database.dart';
import 'package:kimi_client/features/composer/domain/composer_config_scope.dart';

void main() {
  test('四级继承优先级：对话 > 项目 > 电脑 > 全局，空字符串视为未设置', () {
    const s = ComposerConfigScope.session;
    const p = ComposerConfigScope.project;
    const h = ComposerConfigScope.host;
    const g = ComposerConfigScope.global;

    expect(
      resolveScopedValueFor(s, {s: 'a', p: 'b', h: 'c', g: 'd'}).value,
      'a',
    );
    expect(
      resolveScopedValueFor(s, {s: null, p: 'b', h: 'c', g: 'd'}).value,
      'b',
    );
    expect(
      resolveScopedValueFor(s, {s: '  ', p: null, h: 'c', g: 'd'}).value,
      'c',
    );
    expect(resolveScopedValueFor(s, {g: 'd'}), (value: 'd', source: g));
    expect(resolveScopedValueFor(s, {s: null, g: null}), (
      value: null,
      source: null,
    ));

    // 从项目级解析时不应读到对话级覆盖。
    expect(resolveScopedValueFor(p, {s: 'a', p: 'b', h: 'c'}).value, 'b');
    expect(resolveScopedValueFor(p, {s: 'a', h: 'c'}).source, h);
  });

  test('ScopedComposerConfigStore 按作用域独立读写与清除，互不串键', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final store = ScopedComposerConfigStore(db, ownerUserKey: 'u1');

    await store.saveField(
      field: 'model',
      scope: ComposerConfigScope.global,
      value: 'global-m',
      hostId: 'h1',
      workspaceId: 'w1',
    );
    await store.saveField(
      field: 'model',
      scope: ComposerConfigScope.host,
      value: 'host-m',
      hostId: 'h1',
      workspaceId: 'w1',
    );
    await store.saveField(
      field: 'model',
      scope: ComposerConfigScope.session,
      value: 'sess-m',
      hostId: 'h1',
      workspaceId: 'w1',
      sessionId: 's1',
    );
    await store.saveField(
      field: 'permission',
      scope: ComposerConfigScope.project,
      value: 'auto',
      hostId: 'h1',
      workspaceId: 'w1',
    );

    // 不同 host / workspace / session 作用域隔离。
    final otherHost = await store.loadField(
      field: 'model',
      hostId: 'h2',
      workspaceId: 'w1',
    );
    expect(otherHost[ComposerConfigScope.host], isNull);
    expect(otherHost[ComposerConfigScope.global], 'global-m');

    final s1 = await store.loadField(
      field: 'model',
      hostId: 'h1',
      workspaceId: 'w1',
      sessionId: 's1',
    );
    expect(s1[ComposerConfigScope.session], 'sess-m');
    expect(s1[ComposerConfigScope.host], 'host-m');
    expect(s1[ComposerConfigScope.global], 'global-m');

    final perm = await store.loadField(
      field: 'permission',
      hostId: 'h1',
      workspaceId: 'w1',
      sessionId: 's1',
    );
    expect(perm[ComposerConfigScope.project], 'auto');

    // 清除 session 覆盖后回退继承 project / host / global。
    await store.saveField(
      field: 'model',
      scope: ComposerConfigScope.session,
      value: null,
      hostId: 'h1',
      workspaceId: 'w1',
      sessionId: 's1',
    );
    final afterClear = await store.loadField(
      field: 'model',
      hostId: 'h1',
      workspaceId: 'w1',
      sessionId: 's1',
    );
    expect(afterClear[ComposerConfigScope.session], isNull);
    expect(afterClear[ComposerConfigScope.host], 'host-m');

    // 新建草稿（sessionId 为 null）不写对话级持久行，其它级仍正常读取。
    final draftLoad = await store.loadField(
      field: 'model',
      hostId: 'h1',
      workspaceId: 'w1',
    );
    expect(draftLoad[ComposerConfigScope.session], isNull);
    expect(draftLoad[ComposerConfigScope.host], 'host-m');
  });
}
