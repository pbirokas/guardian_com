import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:guardian_app/core/theme/app_theme.dart';
import 'package:guardian_app/core/widgets/empty_state.dart';
import 'package:guardian_app/core/widgets/list_skeleton.dart';
import 'package:guardian_app/core/widgets/user_avatar.dart';
import 'package:guardian_app/l10n/app_localizations.dart';

Widget _app(Widget child, {bool reduceMotion = false}) => MaterialApp(
      theme: AppTheme.light(),
      locale: const Locale('de'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: MediaQuery(
        data: MediaQueryData(disableAnimations: reduceMotion),
        child: Scaffold(body: child),
      ),
    );

void main() {
  testWidgets('ListSkeleton rendert Zeilen und hat ein Lade-Label',
      (tester) async {
    await tester.pumpWidget(_app(const ListSkeleton()));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.bySemanticsLabel('Wird geladen …'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('ListSkeleton.bubbles ohne Animation (reduzierte Bewegung)',
      (tester) async {
    await tester.pumpWidget(
        _app(const ListSkeleton.bubbles(), reduceMotion: true));
    // Bei reduzierter Bewegung läuft kein Ticker — pumpAndSettle endet.
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('EmptyState zeigt Icon und Text', (tester) async {
    await tester.pumpWidget(_app(
        const EmptyState(icon: Icons.inbox_outlined, message: 'Nichts da')));
    expect(find.byIcon(Icons.inbox_outlined), findsOneWidget);
    expect(find.text('Nichts da'), findsOneWidget);
  });

  testWidgets('UserAvatar: gleiche uid -> gleiche Farbe, andere uid -> andere',
      (tester) async {
    Color bg(String key) {
      final avatar = tester.widget<CircleAvatar>(find.descendant(
          of: find.byKey(ValueKey(key)), matching: find.byType(CircleAvatar)));
      return avatar.backgroundColor!;
    }

    await tester.pumpWidget(_app(const Column(children: [
      UserAvatar(
          key: ValueKey('a1'), photoUrl: null, fallbackText: 'A', colorKey: 'uid-a'),
      UserAvatar(
          key: ValueKey('a2'), photoUrl: null, fallbackText: 'X', colorKey: 'uid-a'),
      UserAvatar(
          key: ValueKey('b'), photoUrl: null, fallbackText: 'B', colorKey: 'uid-b'),
    ])));
    expect(bg('a1'), bg('a2'));
    expect(bg('a1'), isNot(bg('b')));
  });
}
