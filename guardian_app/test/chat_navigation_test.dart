import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:guardian_app/core/models/message.dart';
import 'package:guardian_app/core/router/chat_navigation.dart';

void main() {
  group('chatOpenActionFor', () {
    test('kein Chat offen → push', () {
      expect(chatOpenActionFor('/organizations', 'a'), ChatOpenAction.push);
      expect(chatOpenActionFor('/org/123', 'a'), ChatOpenAction.push);
      expect(chatOpenActionFor('', 'a'), ChatOpenAction.push);
    });

    test('derselbe Chat ist bereits offen → nichts stapeln', () {
      expect(chatOpenActionFor('/chat/a', 'a'), ChatOpenAction.none);
    });

    test('anderer Chat offen → ersetzen statt stapeln', () {
      expect(chatOpenActionFor('/chat/b', 'a'), ChatOpenAction.replace);
    });
  });

  group('openPathFromNotification (Web Push)', () {
    test('nur Seiten, die eine Benachrichtigung öffnen darf', () {
      for (final ok in ['/chat/a1', '/org/x-1', '/chess/g_1', '/relationships', '/organizations']) {
        expect(isNotificationTarget(ok), isTrue, reason: ok);
      }
      for (final bad in [
        '', '/', '/login', '/profile', '/chat/', '/chat/a/b', '/chat/../login',
        '//evil.example', 'https://evil.example/chat/a', '/chat/a?x=1', '/chat/a#b', '/chat/a\n',
      ]) {
        expect(isNotificationTarget(bad), isFalse, reason: bad);
      }
    });

    Future<GoRouter> start(WidgetTester tester, String initial) async {
      Widget page(GoRouterState s) => Text(s.uri.path);
      final router = GoRouter(initialLocation: initial, routes: [
        for (final p in ['/splash', '/login', '/organizations', '/relationships',
            '/org/:id', '/chat/:id', '/chess/:id'])
          GoRoute(path: p, builder: (_, s) => page(s)),
      ]);
      addTearDown(router.dispose);
      await tester.pumpWidget(MaterialApp.router(routerConfig: router));
      return router;
    }

    testWidgets('Kaltstart: wartet Splash und Login ab, das letzte Ziel gewinnt',
        (tester) async {
      final router = await start(tester, '/splash');
      openPathFromNotification(router, '/chat/a');
      openPathFromNotification(router, '/chat/b');
      router.go('/login');
      await tester.pumpAndSettle();
      expect(currentTopPath(router), '/login');
      router.go('/organizations');
      await tester.pumpAndSettle();
      expect(currentTopPath(router), '/chat/b');
      expect(pathBelowTop(router), '/organizations');

      // Nur einmal: zurück bleibt zurück.
      router.pop();
      await tester.pumpAndSettle();
      expect(currentTopPath(router), '/organizations');
    });

    testWidgets('offene App: öffnet sofort, stapelt nicht, ignoriert Fremdes',
        (tester) async {
      final router = await start(tester, '/organizations');
      openPathFromNotification(router, '/chat/a');
      await tester.pumpAndSettle();
      openPathFromNotification(router, '/chat/b');
      await tester.pumpAndSettle();
      expect(currentTopPath(router), '/chat/b');
      expect(pathBelowTop(router), '/organizations');
      openPathFromNotification(router, '/login');
      openPathFromNotification(router, '/chat/b');
      await tester.pumpAndSettle();
      expect(currentTopPath(router), '/chat/b');
      openPathFromNotification(router, '/organizations');
      await tester.pumpAndSettle();
      expect(currentTopPath(router), '/organizations');
    });
  });

  group('openChatId (oberste Seite)', () {
    testWidgets('per push geöffneter Chat gilt als oberste Seite', (tester) async {
      Widget page(GoRouterState s) => Text(s.uri.path);
      final router = GoRouter(
        initialLocation: '/org/1',
        routes: [
          GoRoute(path: '/org/:orgId', builder: (_, s) => page(s)),
          GoRoute(path: '/chat/:chatId', builder: (_, s) => page(s)),
          GoRoute(path: '/profile', builder: (_, s) => page(s)),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(MaterialApp.router(routerConfig: router));
      expect(openChatId(router), isNull);

      router.push('/chat/a');
      await tester.pumpAndSettle();
      expect(openChatId(router), 'a');
      // Die Falle, die mark-as-read in App 2.0.0 lahmgelegt hat:
      expect(router.routerDelegate.currentConfiguration.uri.path, '/org/1');

      router.push('/profile');
      await tester.pumpAndSettle();
      expect(openChatId(router), isNull);

      router.pop();
      await tester.pumpAndSettle();
      expect(openChatId(router), 'a');

      router.pop();
      await tester.pumpAndSettle();
      expect(openChatId(router), isNull);
    });
  });

  group('Message.allImageUrls', () {
    Map<String, dynamic> base() => {
          r'$id': 'm1',
          'senderUid': 'u1',
          'sentAt': '2026-11-13T10:00:00.000Z',
        };

    test('Einzelbild (altes Format)', () {
      final msg = Message.fromAppwrite({...base(), 'imageUrl': 'x'});
      expect(msg.imageUrls, isEmpty);
      expect(msg.allImageUrls, ['x']);
    });

    test('Mehrfach-Bild-Nachricht', () {
      final msg = Message.fromAppwrite({
        ...base(),
        'imageUrl': 'x',
        'imageUrls': ['x', 'y', 'z'],
      });
      expect(msg.allImageUrls, ['x', 'y', 'z']);
      expect(msg.toAppwrite()['imageUrls'], ['x', 'y', 'z']);
    });

    test('ohne Bild', () {
      final msg = Message.fromAppwrite(base());
      expect(msg.allImageUrls, isEmpty);
      expect(msg.toAppwrite().containsKey('imageUrls'), isFalse);
    });
  });
}
