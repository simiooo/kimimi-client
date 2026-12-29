import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

import 'tables.dart';

export 'daos.dart';
export 'tables.dart';

part 'database.g.dart';

/// 客户端本地持久化数据库（drift / SQLite）。
///
/// 表按 PLAN §22.7 严格分为两类：
/// - A 类用户资产表（永不自动清除）：[HostProfiles]、[ComposerStates]、
///   [ComposerLocalUpdates]、[DraftAttachmentFiles]、[LocalOutbox]、
///   [UserLocalSettings]、[LocalReadCursors]；
/// - B 类可重建缓存表（随时可清）：[CachedProjects]、[CachedSessions]、
///   [CachedTurns]。
@DriftDatabase(
  tables: [
    HostProfiles,
    ComposerStates,
    ComposerLocalUpdates,
    DraftAttachmentFiles,
    LocalOutbox,
    UserLocalSettings,
    LocalReadCursors,
    CachedProjects,
    CachedSessions,
    CachedTurns,
  ],
)
class AppDatabase extends _$AppDatabase {
  /// 测试可注入 `NativeDatabase.memory()` 等自定义 [QueryExecutor]。
  AppDatabase(super.e);

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) async {
      await m.createAll();
    },
    onUpgrade: (m, from, to) async {
      // schemaVersion 只增不减（PLAN §22.7）。
      //
      // 当前为 v1，无历史迁移。未来版本升级时：
      // 1. 上层在打开数据库前先把当前 `.sqlite` 文件复制为
      //    `backup_before_v<from>.sqlite`（保留最近 2 份备份）；
      // 2. 在本回调中显式执行对应表结构迁移，不得重建空库抹掉用户草稿；
      // 3. 迁移失败时捕获异常并从备份恢复（或进入只读恢复模式导出未同步草稿）。
      throw StateError(
        'AppDatabase: unsupported schema upgrade from v$from to v$to',
      );
    },
    beforeOpen: (details) async {
      // SQLite 连接级 PRAGMA：外键约束 + WAL 日志模式。
      await customStatement('PRAGMA foreign_keys = ON');
      try {
        await customStatement('PRAGMA journal_mode = WAL');
      } catch (_) {
        // 内存库或只读场景不支持切换 WAL，忽略即可。
      }
    },
  );

  /// 打开应用默认持久库（应用文档目录下的 `<name>.sqlite`）。
  ///
  /// 使用 drift_flutter 的 [driftDatabase]，移动端/桌面端自动走原生 SQLite，
  /// 并在 [migration] 的 `beforeOpen` 中开启 WAL 与 foreign_keys。
  static Future<AppDatabase> openDefault({String name = 'kimi_client'}) async {
    return AppDatabase(driftDatabase(name: name));
  }
}
