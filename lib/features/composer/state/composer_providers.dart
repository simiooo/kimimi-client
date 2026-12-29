import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/db/database.dart';
import 'composer_draft_registry.dart';

/// 装配层必须 override：全局唯一 [AppDatabase] 实例提供者。
///
/// 全局 DB 绝不随 Controller/Provider 释放而 close。
final composerDatabaseProvider = Provider<AppDatabase>((ref) {
  throw UnimplementedError(
    'override composerDatabaseProvider in root ProviderScope',
  );
});

/// 草稿控制器租约 Registry（由全局 DB 派生，Provider dispose 时清理租约）。
final composerDraftRegistryProvider = Provider<ComposerDraftRegistry>((ref) {
  final database = ref.watch(composerDatabaseProvider);
  final registry = ComposerDraftRegistry(database: database);
  ref.onDispose(registry.dispose);
  return registry;
});
