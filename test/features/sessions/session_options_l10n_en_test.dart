import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/features/sessions/sessions_feature.dart';
import 'package:kimi_client/l10n/l10n.dart';
import 'package:material_ui/material_ui.dart';

import 'fakes.dart';

const _session = SessionListItem(
  id: 's1',
  workspaceId: 'ws1',
  title: 'Fix login',
  lastTurnId: 'turn-7',
);

SessionOptionsCallbacks _noopCallbacks() {
  return SessionOptionsCallbacks(
    onPin: () {},
    onRename: () {},
    onFork: () {},
    onSideChat: () {},
    onArchive: () {},
    onRestore: () {},
    onDelete: () {},
  );
}

void main() {
  testWidgets('session options sheet renders official English menu', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        home: Scaffold(
          body: SessionOptionsSheet(
            session: _session,
            callbacks: _noopCallbacks(),
          ),
        ),
      ),
    );
    expect(find.text('Options'), findsOneWidget);
    expect(find.text('Pin'), findsOneWidget);
    expect(find.text('Rename'), findsOneWidget);
    expect(find.text('Fork session'), findsOneWidget);
    expect(find.text('Side Chat'), findsOneWidget);
    expect(find.text('Archive'), findsOneWidget);
    expect(find.text('Delete'), findsOneWidget);
  });

  testWidgets('project sessions page renders English labels without filters', (
    tester,
  ) async {
    final dataSource = FakeSessionsListDataSource(
      items: [
        const SessionListItem(
          id: 's1',
          workspaceId: 'ws1',
          title: 'Fix login',
          lastTurnId: 'turn-1',
        ),
      ],
    );
    final port = FakeSessionCommandPort();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sessionsListDataSourceProvider.overrideWithValue(dataSource),
          sessionCommandPortProvider.overrideWithValue(port),
        ],
        child: MaterialApp(
          locale: const Locale('en'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          home: ProjectSessionsPage(
            workspaceId: 'ws1',
            projectName: 'Alpha',
            onOpenSession: (_) {},
            onCreateDraftSession: (_, _) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Alpha'), findsOneWidget);
    expect(find.text('Fix login'), findsOneWidget);
    expect(find.byKey(const Key('new-session-draft-button')), findsOneWidget);
    expect(find.byKey(const Key('session-filter-all')), findsNothing);
    expect(find.byKey(const Key('session-filter-running')), findsNothing);
    expect(find.byKey(const Key('session-filter-draft')), findsNothing);
    expect(find.text('All'), findsNothing);
    expect(find.text('Running'), findsNothing);
    expect(find.text('Draft'), findsNothing);
  });
}
