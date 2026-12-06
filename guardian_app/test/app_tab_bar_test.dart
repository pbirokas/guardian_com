import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:guardian_app/core/widgets/app_tab_bar.dart';

Widget _bar(double width) => MaterialApp(
      home: Center(
        child: SizedBox(
          width: width,
          child: DefaultTabController(
            length: 5,
            child: Scaffold(
              appBar: AppBar(
                bottom: AppTabBar(
                  scrollable: true,
                  tabs: [
                    for (final t in ['Mitglieder', 'Chats', 'Pinnwand', 'Schach', 'Meldungen'])
                      Tab(
                        height: AppTabBar.tabHeight,
                        child: TabIconLabel(icon: const Icon(Icons.star), text: t),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );

Finder _thumb() => find.byWidgetPredicate(
    (w) => w is MouseRegion && w.cursor == SystemMouseCursors.grab);

void main() {
  testWidgets('Scrollleiste erscheint, wenn die Tabs nicht passen', (tester) async {
    await tester.pumpWidget(_bar(320));
    await tester.pumpAndSettle();
    expect(_thumb(), findsOneWidget);

    // Ziehen an der Leiste scrollt die Tabs.
    final before = tester.getTopLeft(find.text('Meldungen')).dx;
    await tester.drag(_thumb(), const Offset(200, 0));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.text('Meldungen')).dx, lessThan(before));
  });

  testWidgets('Keine Scrollleiste, wenn alle Tabs passen', (tester) async {
    await tester.pumpWidget(_bar(1000));
    await tester.pumpAndSettle();
    expect(_thumb(), findsNothing);
  });
}
