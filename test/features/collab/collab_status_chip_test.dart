import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/features/collab/collab_feature.dart';
import 'package:kimi_client/features/composer/composer_feature.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('CollabStatusChip 渲染同步状态与正在输入提示', (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: CollabStatusChip(
              syncStatus: CollabSyncStatus.synced,
              editors: const <EditorPresence>[
                EditorPresence(
                  userId: 'u_bob',
                  name: '李四',
                  colorValue: 0xFF1783FF,
                  isTyping: true,
                  selectionStart: 1,
                  selectionEnd: 2,
                ),
                EditorPresence(
                  userId: 'u_carol',
                  name: '王五',
                  colorValue: 0xFF35A854,
                ),
              ],
              onTap: () => taps++,
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.byKey(const Key('collab-status-chip')), findsOneWidget);
    expect(find.text('已同步'), findsOneWidget);
    expect(find.text('李四 正在输入…'), findsOneWidget);
    await tester.tap(find.byKey(const Key('collab-status-chip')));
    expect(taps, 1);
  });

  testWidgets('CollabStatusChip 无 typing 时显示在线人数，并覆盖各状态文案', (tester) async {
    Future<void> pumpStatus(CollabSyncStatus status) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: CollabStatusChip(
              syncStatus: status,
              editors: const <EditorPresence>[
                EditorPresence(
                  userId: 'u_bob',
                  name: '李四',
                  colorValue: 0xFF1783FF,
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pump();
    }

    await pumpStatus(CollabSyncStatus.syncing);
    expect(find.text('同步中…'), findsOneWidget);
    expect(find.text('1 人在线'), findsOneWidget);

    await pumpStatus(CollabSyncStatus.offline);
    expect(find.text('离线待同步'), findsOneWidget);

    await pumpStatus(CollabSyncStatus.readOnly);
    expect(find.text('只读房间'), findsOneWidget);

    await pumpStatus(CollabSyncStatus.error);
    expect(find.text('同步异常'), findsOneWidget);

    await pumpStatus(CollabSyncStatus.idle);
    expect(find.text('协同未连接'), findsOneWidget);
  });
}
