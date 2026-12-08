import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:guardian_app/core/widgets/app_tab_bar.dart';

/// Nachbau der Tab-Leiste in `organization_detail_screen.dart`: die Tab-Anzahl
/// hängt von Rolle und Schach ab, ab 5 Tabs wird [AppTabBar] scrollbar.
class _Host extends StatefulWidget {
  const _Host({required this.keyed});
  final bool keyed;

  @override
  State<_Host> createState() => _HostState();
}

class _HostState extends State<_Host> {
  int tabCount = 4;

  void setTabCount(int n) => setState(() => tabCount = n);

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      home: DefaultTabController(
        key: widget.keyed ? ValueKey(tabCount) : null,
        length: tabCount,
        child: Scaffold(
          appBar: AppBar(
            bottom: AppTabBar(
              scrollable: tabCount > 4,
              tabs: [
                for (var i = 0; i < tabCount; i++)
                  Tab(height: AppTabBar.tabHeight, child: Text('T$i')),
              ],
            ),
          ),
          body: TabBarView(
            children: [for (var i = 0; i < tabCount; i++) Text('Inhalt $i')],
          ),
        ),
      ),
    );
  }
}

Future<void> _changeCountThenSwitchTab(WidgetTester tester, {required bool keyed}) async {
  await tester.pumpWidget(_Host(keyed: keyed));
  await tester.pumpAndSettle();

  // Rolle wird Moderator / Schach wird eingeschaltet: 4 → 5 Tabs.
  tester.state<_HostState>(find.byType(_Host)).setTabCount(5);
  await tester.pumpAndSettle();

  // Nächster Tab-Wechsel lässt die Controller-Animation ticken.
  await tester.tap(find.text('T2'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('Tab-Anzahl ändern und danach Tab wechseln stürzt nicht ab', (tester) async {
    await _changeCountThenSwitchTab(tester, keyed: true);
    expect(tester.takeException(), isNull);
    expect(find.text('Inhalt 2'), findsOneWidget);
  });
  // Mit `keyed: false` stürzt derselbe Ablauf in Flutter 3.41 mit dem
  // Crashlytics-Stack (`_TabBarState._handleTabControllerAnimationTick`) ab —
  // nicht als Test festgehalten, weil er einen Framework-Fehler prüfen würde.
}
