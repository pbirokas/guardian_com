import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:guardian_app/core/layout/split_view.dart';
import 'package:guardian_app/core/theme/app_theme.dart';

/// Mini-Router wie in der App: Liste unter `/org`, Chats als
/// [SplitAwarePage] unter `/chat/:id`. Die Chat-Seite zeigt breit links eine
/// Liste mit [ChatSplitScope], aus der [openChat] Chats öffnet.
GoRouter _router() => GoRouter(
  initialLocation: '/org',
  routes: [
    GoRoute(
      path: '/org',
      builder: (context, state) => Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => openChat(context, 'a'),
            child: const Text('öffne a'),
          ),
        ),
      ),
    ),
    GoRoute(
      path: '/chat/:id',
      pageBuilder: (context, state) {
        final id = state.pathParameters['id']!;
        final chat = Scaffold(body: Text('Chat $id'));
        return SplitAwarePage<void>(
          key: state.pageKey,
          child: Builder(
            builder: (context) => !isSplitView(context)
                ? chat
                : SplitView(
                    list: ChatSplitScope(
                      selectedChatId: id,
                      child: Scaffold(
                        body: Builder(
                          builder: (context) => Column(
                            children: [
                              for (final c in ['a', 'b'])
                                TextButton(
                                  onPressed: () => openChat(context, c),
                                  child: Text('Liste $c'),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    detail: chat,
                  ),
          ),
        );
      },
    ),
  ],
);

Future<GoRouter> _pump(WidgetTester tester, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final router = _router();
  addTearDown(router.dispose);
  await tester.pumpWidget(
    MaterialApp.router(theme: AppTheme.light(), routerConfig: router),
  );
  await tester.pumpAndSettle();
  return router;
}

void main() {
  testWidgets('Schmal: Chat ist eine eigene Seite ohne Liste', (tester) async {
    final router = await _pump(tester, const Size(400, 800));
    await tester.tap(find.text('öffne a'));
    await tester.pumpAndSettle();
    expect(find.text('Chat a'), findsOneWidget);
    expect(find.text('Liste a'), findsNothing);
    expect(router.state.uri.path, '/chat/a');
  });

  testWidgets('Breit: Chat-Wechsel ersetzt die Seite statt zu stapeln', (
    tester,
  ) async {
    final router = await _pump(tester, const Size(1200, 800));
    await tester.tap(find.text('öffne a'));
    await tester.pumpAndSettle();
    expect(find.text('Chat a'), findsOneWidget);
    expect(find.text('Liste b'), findsOneWidget);

    await tester.tap(find.text('Liste b'));
    await tester.pumpAndSettle();
    expect(find.text('Chat b'), findsOneWidget);
    expect(router.state.uri.path, '/chat/b');

    // Den offenen Chat erneut wählen: nichts passiert.
    await tester.tap(find.text('Liste b'));
    await tester.pumpAndSettle();
    expect(router.state.uri.path, '/chat/b');

    // Zurück führt zur Org-Seite, nicht zu Chat a.
    router.pop();
    await tester.pumpAndSettle();
    expect(router.state.uri.path, '/org');
    expect(find.text('öffne a'), findsOneWidget);
  });

  testWidgets('Breite Liste ist links schmal, Chat füllt den Rest', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: SplitView(
          list: Container(key: const Key('list')),
          detail: Container(key: const Key('detail')),
        ),
      ),
    );
    final list = tester.getSize(find.byKey(const Key('list')));
    final detail = tester.getSize(find.byKey(const Key('detail')));
    expect(list.width, inInclusiveRange(320, 420));
    expect(detail.width, greaterThan(list.width));
  });
}
