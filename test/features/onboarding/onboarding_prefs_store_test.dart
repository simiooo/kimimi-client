import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/core/db/database.dart';
import 'package:kimi_client/features/onboarding/onboarding_feature.dart';

void main() {
  late AppDatabase db;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
  });

  tearDown(() async {
    await db.close();
  });

  test(
    'SettingsOnboardingPrefsStore persists across store instances',
    () async {
      final first = SettingsOnboardingPrefsStore(SettingsRepository(db));
      expect(await first.isCompleted(), isFalse);

      await first.setCompleted();

      // 用同一数据库重建全新的仓库与存储实例，验证不是只存内存。
      final second = SettingsOnboardingPrefsStore(SettingsRepository(db));
      expect(await second.isCompleted(), isTrue);

      final repo = SettingsRepository(db);
      final raw = await repo.getSetting(
        key: 'onboarding_completed_v1',
        ownerUserKey: 'device',
        hostId: 'global',
      );
      expect(raw, '1');
    },
  );

  test('SettingsOnboardingPrefsStore respects custom key', () async {
    final custom = SettingsOnboardingPrefsStore(
      SettingsRepository(db),
      key: 'custom_onboarding_key',
    );
    expect(await custom.isCompleted(), isFalse);
    await custom.setCompleted();
    expect(await custom.isCompleted(), isTrue);

    final defaultStore = SettingsOnboardingPrefsStore(SettingsRepository(db));
    expect(await defaultStore.isCompleted(), isFalse);
    final raw = await SettingsRepository(db).getSetting(
      key: 'custom_onboarding_key',
      ownerUserKey: 'device',
      hostId: 'global',
    );
    expect(raw, '1');
  });

  test('InMemoryOnboardingPrefsStore toggles completed state', () async {
    final store = InMemoryOnboardingPrefsStore();
    expect(await store.isCompleted(), isFalse);
    await store.setCompleted();
    expect(await store.isCompleted(), isTrue);
    expect(await InMemoryOnboardingPrefsStore(true).isCompleted(), isTrue);
  });
}
