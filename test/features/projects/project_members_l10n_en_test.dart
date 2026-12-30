import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/features/projects/projects_feature.dart';
import 'package:kimi_client/l10n/l10n.dart';
import 'package:material_ui/material_ui.dart';

import 'fakes.dart';

void main() {
  testWidgets('project members page renders English labels', (tester) async {
    final dataSource = FakeProjectsDataSource()
      ..members = const [
        ProjectMemberItem(
          workspaceId: 'ws1',
          userId: 'u1',
          username: 'alice',
          displayName: 'Alice',
          role: 'owner',
        ),
        ProjectMemberItem(
          workspaceId: 'ws1',
          userId: 'u2',
          username: 'bob',
          role: 'editor',
        ),
      ];
    await tester.pumpWidget(
      ProviderScope(
        overrides: [projectsDataSourceProvider.overrideWithValue(dataSource)],
        child: MaterialApp(
          locale: const Locale('en'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          home: const ProjectMembersPage(
            project: ProjectItem(
              workspaceId: 'ws1',
              projectId: 'ws1',
              name: 'Alpha Project',
              root: '/home/u/alpha',
              myRole: 'owner',
              claimed: true,
              isMember: true,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Alpha Project · Members'), findsOneWidget);
    expect(find.text('Members'), findsOneWidget);
    expect(find.text('Join requests'), findsOneWidget);
    expect(find.text('Add member'), findsOneWidget);
    expect(find.text('Owner'), findsWidgets);
    expect(find.text('Editor'), findsWidgets);
  });

  testWidgets('project editor renders English labels', (tester) async {
    final dataSource = FakeProjectsDataSource();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [projectsDataSourceProvider.overrideWithValue(dataSource)],
        child: MaterialApp(
          locale: const Locale('en'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          home: const ProjectEditorPage(),
        ),
      ),
    );
    expect(find.text('New project'), findsOneWidget);
    expect(find.text('Default folder'), findsOneWidget);
    expect(find.text('Choose folder'), findsOneWidget);
    expect(find.text('Add folder'), findsOneWidget);
    expect(find.text('Save'), findsOneWidget);
  });
}
