import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:guardian_app/core/theme/app_theme.dart';
import 'package:guardian_app/core/widgets/chat_avatar.dart';
import 'package:guardian_app/core/widgets/motion.dart';

Widget _app(Widget child, {bool reduceMotion = false}) => MaterialApp(
  theme: AppTheme.light(),
  home: MediaQuery(
    data: MediaQueryData(disableAnimations: reduceMotion),
    child: Scaffold(body: child),
  ),
);

void main() {
  group('Chat-Route-extra', () {
    test('Person übersteht JSON (Browser-History im Web)', () {
      final extra = chatRouteExtra(
        title: 'Anna',
        avatar: const ChatAvatarData.person(
          imageUrl: 'https://x/y',
          initials: 'A',
          colorKey: 'uid-a',
        ),
      );
      // Nur JSON-Grundtypen, sonst verwirft GoRouter das extra im Web.
      final parsed = parseChatRouteExtra(jsonDecode(jsonEncode(extra)));
      expect(parsed.title, 'Anna');
      expect(parsed.avatar!.isGroup, isFalse);
      expect(parsed.avatar!.imageUrl, 'https://x/y');
      expect(parsed.avatar!.initials, 'A');
      expect(parsed.avatar!.colorKey, 'uid-a');
    });

    test('Gruppe und alte String-Aufrufer', () {
      final g = parseChatRouteExtra(
        chatRouteExtra(
          title: 'Klasse',
          avatar: const ChatAvatarData.group(null),
        ),
      );
      expect(g.avatar!.isGroup, isTrue);
      expect(parseChatRouteExtra('Bob'), (
        title: 'Bob',
        avatar: null,
        orgId: null,
      ));
      expect(parseChatRouteExtra(null), (
        title: null,
        avatar: null,
        orgId: null,
      ));
    });
  });

  testWidgets('Avatar fliegt von der Liste in die Kopfzeile', (tester) async {
    const data = ChatAvatarData.person(initials: 'A', colorKey: 'uid-a');
    final nav = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        navigatorKey: nav,
        home: const Scaffold(
          body: ChatAvatar(data: data, heroTag: 'chat-avatar-c1'),
        ),
      ),
    );
    nav.currentState!.push(
      MaterialPageRoute<void>(
        builder: (_) => Scaffold(
          appBar: AppBar(
            title: const ChatAvatar(
              data: data,
              radius: 18,
              heroTag: 'chat-avatar-c1',
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    // Während des Flugs liegt der Avatar im Overlay — ohne Fehler.
    expect(tester.takeException(), isNull);
    await tester.pumpAndSettle();
    expect(find.text('A'), findsOneWidget);
  });

  testWidgets('PopIn blendet aus und wieder ein', (tester) async {
    Widget build(bool visible) =>
        _app(Center(child: PopIn(child: visible ? const Text('3') : null)));

    await tester.pumpWidget(build(true));
    expect(find.text('3'), findsOneWidget);

    await tester.pumpWidget(build(false));
    await tester.pump(const Duration(milliseconds: 50));
    // Während des Ausblendens noch da (schrumpft) …
    expect(find.text('3'), findsOneWidget);
    await tester.pumpAndSettle();
    // … danach weg.
    expect(find.text('3'), findsNothing);
  });

  testWidgets('Reveal: bei reduzierter Bewegung sofort', (tester) async {
    Widget build(bool visible) => _app(
      Column(children: [Reveal(child: visible ? const Text('Banner') : null)]),
      reduceMotion: true,
    );

    await tester.pumpWidget(build(false));
    expect(find.text('Banner'), findsNothing);
    await tester.pumpWidget(build(true));
    await tester.pump();
    expect(find.text('Banner'), findsOneWidget);
    await tester.pumpWidget(build(false));
    await tester.pump();
    await tester.pump();
    expect(find.text('Banner'), findsNothing);
  });

  testWidgets('FadeSwitcher hält nur eine Liste im Baum', (tester) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);
    Widget build(bool loading) => _app(
      FadeSwitcher(
        child: loading
            ? const Center(child: Text('lädt'))
            : ListView(
                controller: controller,
                children: const [Text('Eintrag')],
              ),
      ),
    );

    await tester.pumpWidget(build(true));
    await tester.pumpWidget(build(false));
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('lädt'), findsNothing);
    expect(find.text('Eintrag'), findsOneWidget);
    // Ein ScrollController mit zwei Listen würde hier werfen.
    expect(controller.position.pixels, 0);
    await tester.pumpAndSettle();
  });
}
