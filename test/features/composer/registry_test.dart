import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/core/db/database.dart';
import 'package:kimi_client/features/composer/composer_feature.dart';
import 'package:material_ui/material_ui.dart';

import 'test_support.dart';

class _ScopeSwitcher extends StatefulWidget {
  const _ScopeSwitcher({
    super.key,
    required this.registry,
    required this.initialScope,
    required this.onSubmit,
  });

  final ComposerDraftRegistry registry;
  final DraftScope initialScope;
  final PromptSubmitHandler onSubmit;

  @override
  State<_ScopeSwitcher> createState() => _ScopeSwitcherState();
}

class _ScopeSwitcherState extends State<_ScopeSwitcher> {
  late DraftScope _scope;

  @override
  void initState() {
    super.initState();
    _scope = widget.initialScope;
  }

  void switchTo(DraftScope scope) {
    setState(() => _scope = scope);
  }

  @override
  Widget build(BuildContext context) {
    return ComposerWidget(
      scope: _scope,
      registry: widget.registry,
      onSubmit: widget.onSubmit,
    );
  }
}

void main() {
  configureTestDrift();

  group('ComposerDraftRegistry 引用计数与宽限期', () {
    test('同 scope 复用实例，引用归零后宽限期再销毁', () async {
      final db = await openMemoryDb();
      final registry = ComposerDraftRegistry(
        database: db,
        graceDuration: const Duration(milliseconds: 30),
        autoLoad: false,
      );
      final scope = sessionScope();
      final c1 = registry.acquire(scope);
      final c2 = registry.acquire(scope);
      expect(identical(c1, c2), isTrue);
      expect(registry.totalControllersCreated, 1);
      expect(registry.liveLeaseCount, 1);
      expect(registry.activeLeaseCount, 1);

      registry.release(scope);
      await Future<void>.delayed(const Duration(milliseconds: 60));
      expect(c1.isDisposed, isFalse);

      registry.release(scope);
      expect(registry.hasPendingGraceTimers, isTrue);
      await Future<void>.delayed(const Duration(milliseconds: 60));
      expect(c1.isDisposed, isTrue);
      expect(registry.totalControllersDisposed, 1);
      expect(registry.liveLeaseCount, 0);
      expect(registry.hasPendingGraceTimers, isFalse);
      registry.dispose();
      await db.close();
    });

    test('宽限期内重新 acquire 复用同一实例不重新加载', () async {
      final db = await openMemoryDb();
      final registry = ComposerDraftRegistry(
        database: db,
        graceDuration: const Duration(milliseconds: 80),
        autoLoad: false,
      );
      final scope = sessionScope();
      final first = registry.acquire(scope);
      registry.release(scope);
      expect(registry.hasPendingGraceTimers, isTrue);
      await Future<void>.delayed(const Duration(milliseconds: 10));
      final second = registry.acquire(scope);
      expect(identical(first, second), isTrue);
      expect(registry.totalControllersCreated, 1);
      expect(registry.hasPendingGraceTimers, isFalse);
      registry.release(scope);
      await Future<void>.delayed(const Duration(milliseconds: 120));
      expect(first.isDisposed, isTrue);
      expect(registry.totalControllersDisposed, 1);
      registry.dispose();
      await db.close();
    });

    test('StrictMode 100 次 acquire/release 无重复创建、无 Timer 泄漏', () async {
      final db = await openMemoryDb();
      final registry = ComposerDraftRegistry(
        database: db,
        graceDuration: const Duration(milliseconds: 40),
        autoLoad: false,
      );
      final scope = sessionScope();
      final first = registry.acquire(scope);
      for (var i = 0; i < 100; i++) {
        registry.release(scope);
        final current = registry.acquire(scope);
        expect(identical(current, first), isTrue);
      }
      expect(registry.totalControllersCreated, 1);
      expect(registry.liveLeaseCount, 1);
      expect(registry.activeLeaseCount, 1);
      expect(registry.hasPendingGraceTimers, isFalse);
      registry.release(scope);
      expect(registry.hasPendingGraceTimers, isTrue);
      await Future<void>.delayed(const Duration(milliseconds: 80));
      expect(first.isDisposed, isTrue);
      expect(registry.totalControllersDisposed, 1);
      expect(registry.liveLeaseCount, 0);
      expect(registry.hasPendingGraceTimers, isFalse);
      registry.dispose();
      registry.dispose();
      await db.close();
    });

    test('登出切换 ownerUserKey 隔离草稿，不清 A 类草稿库行', () async {
      final db = await openMemoryDb();
      final repo = DraftRepository(db);
      final registry = ComposerDraftRegistry(
        database: db,
        graceDuration: const Duration(milliseconds: 20),
      );
      final scopeA = sessionScope(owner: 'u_alice');
      final scopeB = sessionScope(owner: 'u_bob');

      final cA = registry.acquire(scopeA);
      await cA.load();
      cA.applyDisplayEdit('alice 草稿', baseOffset: 2);
      await cA.flush();
      registry.release(scopeA);
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(cA.isDisposed, isTrue);

      // 切换用户：B 看不到 A 的草稿。
      final cB = registry.acquire(scopeB);
      await cB.load();
      expect(cB.displayText, isEmpty);
      cB.applyDisplayEdit('bob 草稿', baseOffset: 1);
      await cB.flush();
      final rowA = await repo.getDraftState(
        hostId: kHostId,
        ownerUserKey: 'u_alice',
        scopeKey: scopeA.scopeKey,
      );
      expect(rowA, isNotNull);
      expect(rowA!.plainTextPreview, 'alice 草稿');
      registry.release(scopeB);
      await Future<void>.delayed(const Duration(milliseconds: 50));

      // 切回 A：原草稿原样恢复。
      final cA2 = registry.acquire(scopeA);
      await cA2.load();
      expect(cA2.displayText, 'alice 草稿');
      expect(registry.totalControllersCreated, 3);
      registry.release(scopeA);
      await Future<void>.delayed(const Duration(milliseconds: 50));
      registry.dispose();
      await db.close();
    });

    test('dispose 立即销毁活跃 Controller 并取消宽限 Timer（幂等）', () async {
      final db = await openMemoryDb();
      final registry = ComposerDraftRegistry(
        database: db,
        graceDuration: const Duration(milliseconds: 500),
        autoLoad: false,
      );
      final scope = sessionScope();
      final controller = registry.acquire(scope);
      registry.release(scope);
      expect(registry.hasPendingGraceTimers, isTrue);
      registry.dispose();
      expect(controller.isDisposed, isTrue);
      expect(registry.liveLeaseCount, 0);
      expect(registry.hasPendingGraceTimers, isFalse);
      registry.dispose();
      await db.close();
    });
  });

  group('ComposerWidget StrictMode 高频切换 scope', () {
    testWidgets('切换 50 次不同 scope 草稿互不串，旧 Controller 宽限期后全部释放', (tester) async {
      final db = await openMemoryDb();
      final scopes = <DraftScope>[
        for (var i = 0; i < 50; i++) sessionScope(sessionId: 'sess-$i'),
      ];
      // 预置每个会话各自草稿。
      for (var i = 0; i < scopes.length; i++) {
        final seeder = ComposerDraftController(
          scope: scopes[i],
          database: db,
          throttle: const Duration(milliseconds: 1),
          selectionDebounce: const Duration(milliseconds: 1),
        );
        await seeder.load();
        seeder.applyDisplayEdit('草稿-$i', baseOffset: 2);
        await seeder.flush();
        seeder.dispose();
        await seeder.awaitPersistence();
      }

      final registry = ComposerDraftRegistry(
        database: db,
        graceDuration: const Duration(milliseconds: 30),
      );
      final key = GlobalKey<_ScopeSwitcherState>();
      final handler = FakeSubmitHandler();
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: Scaffold(
              body: _ScopeSwitcher(
                key: key,
                registry: registry,
                initialScope: scopes.first,
                onSubmit: handler.call,
              ),
            ),
          ),
        ),
      );
      await pumpFrames(
        tester,
        frames: 5,
        step: const Duration(milliseconds: 20),
      );
      expect(_textOf(tester), '草稿-0');

      for (var i = 1; i < scopes.length; i++) {
        key.currentState!.switchTo(scopes[i]);
        await pumpFrames(
          tester,
          frames: 3,
          step: const Duration(milliseconds: 20),
        );
        expect(_textOf(tester), '草稿-$i', reason: 'scope $i 文本不应串草稿');
      }
      // 等待最后一个宽限 Timer 之前的旧 Controller 全部释放。
      await pumpFrames(
        tester,
        frames: 6,
        step: const Duration(milliseconds: 20),
      );
      expect(registry.liveLeaseCount, 1);
      expect(registry.activeLeaseCount, 1);
      expect(registry.totalControllersCreated, 50);
      expect(registry.totalControllersDisposed, 49);

      // 卸载 Widget 后最终租约释放并销毁。
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(home: Scaffold(body: SizedBox.shrink())),
        ),
      );
      await pumpFrames(
        tester,
        frames: 6,
        step: const Duration(milliseconds: 20),
      );
      expect(registry.liveLeaseCount, 0);
      expect(registry.totalControllersDisposed, 50);
      registry.dispose();
      await db.close();
    });
  });
}

String _textOf(WidgetTester tester) {
  final field = tester.widget<TextField>(
    find.byKey(const Key('composer-text-field')),
  );
  return field.controller?.text ?? '';
}
