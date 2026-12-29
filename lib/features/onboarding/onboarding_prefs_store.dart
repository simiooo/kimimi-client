import '../../core/db/daos.dart';

/// 引导完成状态的持久化抽象（跨进程重启生效）。
abstract class OnboardingPrefsStore {
  Future<bool> isCompleted();

  Future<void> setCompleted();
}

/// 生产实现：复用 `user_local_settings` 本地设置表。
class SettingsOnboardingPrefsStore implements OnboardingPrefsStore {
  const SettingsOnboardingPrefsStore(
    this.repo, {
    this.key = 'onboarding_completed_v1',
  });

  final SettingsRepository repo;
  final String key;

  static const String _owner = 'device';
  static const String _hostId = 'global';

  @override
  Future<bool> isCompleted() async {
    final value = await repo.getSetting(
      key: key,
      ownerUserKey: _owner,
      hostId: _hostId,
    );
    return value == '1';
  }

  @override
  Future<void> setCompleted() {
    return repo.upsertSetting(
      key: key,
      ownerUserKey: _owner,
      hostId: _hostId,
      value: '1',
      nowMs: DateTime.now().millisecondsSinceEpoch,
    );
  }
}

/// 纯内存实现：测试与未注入存储时的兜底。
class InMemoryOnboardingPrefsStore implements OnboardingPrefsStore {
  InMemoryOnboardingPrefsStore([this._completed = false]);

  bool _completed;

  @override
  Future<bool> isCompleted() async => _completed;

  @override
  Future<void> setCompleted() async {
    _completed = true;
  }
}
