import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/core/testing/strict_mode_harness.dart';

class _FakeResource with OnceDisposable {
  int disposeCalls = 0;
  bool released = false;

  @override
  void onDispose() {
    disposeCalls++;
    released = true;
  }
}

/// 并发调用命令函数两次并统计成功/异常次数，用于验证「重复触发只生效一次」。
Future<({int successes, int errors, List<Object> values})>
doubleInvokeConcurrently(Future<void> Function() command) async {
  final results = await Future.wait<Object?>(<Future<Object?>>[
    command().then<Object?>((_) => 'ok', onError: (Object e) => e),
    command().then<Object?>((_) => 'ok', onError: (Object e) => e),
  ]);
  var successes = 0;
  var errors = 0;
  final values = <Object>[];
  for (final result in results) {
    if (result == 'ok') {
      successes++;
    } else {
      errors++;
      values.add(result!);
    }
  }
  return (successes: successes, errors: errors, values: values);
}

void main() {
  group('OnceDisposable', () {
    test('重复 dispose 只执行一次 onDispose 清理', () {
      final resource = _FakeResource();
      expect(resource.isDisposed, isFalse);
      resource.dispose();
      resource.dispose();
      resource.dispose();
      expect(resource.disposeCalls, 1);
      expect(resource.released, isTrue);
      expect(resource.isDisposed, isTrue);
    });

    test('并发 dispose 竞争也只执行一次清理', () async {
      final resource = _FakeResource();
      final result = await doubleInvokeConcurrently(() async {
        resource.dispose();
      });
      expect(result.successes, 2);
      expect(result.errors, 0);
      expect(resource.disposeCalls, 1);
    });

    test('doubleInvokeConcurrently 统计异常次数', () async {
      var calls = 0;
      final result = await doubleInvokeConcurrently(() async {
        calls++;
        if (calls == 1) throw StateError('busy');
      });
      expect(result.successes, 1);
      expect(result.errors, 1);
      expect(result.values.single, isA<StateError>());
    });
  });
}
