import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:guardian_app/core/models/chess_game.dart';
import 'package:guardian_app/core/models/chess_prefs.dart';
import 'package:guardian_app/core/router/chat_navigation.dart';
import 'package:guardian_app/features/chess/chess_themes.dart';
import 'package:guardian_app/features/chess/widgets/chess_board.dart';
import 'package:guardian_app/l10n/app_localizations.dart';

Finder _sq(String square) => find.byKey(ValueKey('chess-square-$square'));

const _start = 'rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1';

Widget _wrap(Widget child) => MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: const Locale('de'),
      home: Scaffold(body: SizedBox(width: 400, child: child)),
    );

void main() {
  group('ChessBoard', () {
    testWidgets('zeigt 32 Figuren in der Grundstellung', (tester) async {
      await tester.pumpWidget(_wrap(ChessBoard(
        fen: _start,
        whiteAtBottom: true,
        interactive: false,
        prefs: const ChessPrefs(),
        onMove: (_, _, _) {},
      )));
      expect(find.byType(ChessPieceGlyph), findsNWidgets(32));
    });

    testWidgets('Tippen auf Figur und Zielfeld meldet den Zug', (tester) async {
      String? played;
      await tester.pumpWidget(_wrap(ChessBoard(
        fen: _start,
        whiteAtBottom: true,
        interactive: true,
        prefs: const ChessPrefs(),
        onMove: (f, t, p) => played = '$f$t${p ?? ''}',
      )));
      await tester.tap(_sq('e2'));
      await tester.pump();
      // Illegales Ziel: nichts passiert
      await tester.tap(_sq('e5'));
      await tester.pump();
      expect(played, isNull);
      await tester.tap(_sq('e2'));
      await tester.pump();
      await tester.tap(_sq('e4'));
      await tester.pump();
      expect(played, 'e2e4');
    });

    testWidgets('fremde Figuren und nicht-interaktives Brett ziehen nicht',
        (tester) async {
      String? played;
      await tester.pumpWidget(_wrap(ChessBoard(
        fen: _start,
        whiteAtBottom: false,
        interactive: true,
        prefs: const ChessPrefs(),
        onMove: (f, t, p) => played = '$f$t',
      )));
      // Weiß am Zug — schwarzer Bauer lässt sich nicht wählen
      await tester.tap(_sq('e7'));
      await tester.pump();
      await tester.tap(_sq('e5'));
      await tester.pump();
      expect(played, isNull);
    });

    testWidgets('Umwandlung fragt nach der Figur', (tester) async {
      String? played;
      await tester.pumpWidget(_wrap(ChessBoard(
        fen: '8/4P3/8/8/8/8/k7/4K3 w - - 0 1',
        whiteAtBottom: true,
        interactive: true,
        prefs: const ChessPrefs(),
        onMove: (f, t, p) => played = '$f$t${p ?? ''}',
      )));
      await tester.tap(_sq('e7'));
      await tester.pump();
      await tester.tap(_sq('e8'));
      await tester.pumpAndSettle();
      expect(find.text('Umwandeln in …'), findsOneWidget);
      // Springer wählen (4. Option)
      await tester.tap(find.byType(InkWell).at(3));
      await tester.pumpAndSettle();
      expect(played, 'e7e8n');
    });
  });

  group('ChessGame', () {
    Map<String, dynamic> doc(Map<String, dynamic> extra) => {
          r'$id': 'g1',
          'orgId': 'o',
          'convId': 'c',
          'whiteUid': 'W',
          'blackUid': 'B',
          'whiteName': 'Wanda',
          'blackName': 'Bert',
          'challengerUid': 'W',
          'status': 'active',
          'fen': _start,
          'movesJson': '["e4","e5"]',
          'moveCount': 2,
          'turnUid': 'W',
          'createdAt': DateTime.now().toUtc().toIso8601String(),
          'lastMoveAt': DateTime.now().toUtc().toIso8601String(),
          ...extra,
        };

    test('liest Felder und Hilfsgetter', () {
      final g = ChessGame.fromAppwrite(doc({}));
      expect(g.moves, ['e4', 'e5']);
      expect(g.isMyTurn('W'), isTrue);
      expect(g.isMyTurn('B'), isFalse);
      expect(g.opponentOf('B'), 'W');
      expect(g.nameOf('B'), 'Bert');
    });

    test('abgelaufene Herausforderung', () {
      final old = DateTime.now().subtract(const Duration(days: 8));
      final g = ChessGame.fromAppwrite(doc({
        'status': 'challenged',
        'createdAt': old.toUtc().toIso8601String(),
      }));
      expect(g.isExpiredChallenge, isTrue);
    });

    test('unbekannter Status und kaputte Zugliste', () {
      final g = ChessGame.fromAppwrite(doc({'status': '???', 'movesJson': '{'}));
      expect(g.status, ChessGameStatus.cancelled);
      expect(g.moves, isEmpty);
    });
  });

  test('chessIdFromPath', () {
    expect(chessIdFromPath('/chess/abc'), 'abc');
    expect(chessIdFromPath('/chat/abc'), isNull);
    expect(chessIdFromPath('/chess/abc/x'), isNull);
  });

  test('ChessPrefs: unbekannte Themes fallen auf Standard zurück', () {
    expect(boardThemeById('gibtsnicht').id, 'wood');
    expect(pieceSetById('gibtsnicht').id, 'classic');
    final p = ChessPrefs.fromMap({'boardTheme': 'green', 'showLegalMoves': false});
    expect(p.boardTheme, 'green');
    expect(p.showLegalMoves, isFalse);
    expect(p.showCoordinates, isTrue);
  });
}
