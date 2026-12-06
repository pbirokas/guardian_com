import 'package:flutter/material.dart';
import 'package:guardian_app/l10n/app_localizations.dart';

/// Brettfarben. Feste Farben sind hier gewollt (wie Org-Kategorie-Farben):
/// ein Schachbrett soll in hellem und dunklem App-Design gleich aussehen.
class ChessBoardTheme {
  final String id;
  final Color light;
  final Color dark;
  const ChessBoardTheme(this.id, this.light, this.dark);

  String label(AppLocalizations l) => switch (id) {
        'green' => l.chessBoardGreen,
        'blue' => l.chessBoardBlue,
        'grey' => l.chessBoardGrey,
        'purple' => l.chessBoardPurple,
        'pink' => l.chessBoardPink,
        _ => l.chessBoardWood,
      };
}

const chessBoardThemes = [
  ChessBoardTheme('wood', Color(0xFFF0D9B5), Color(0xFFB58863)),
  ChessBoardTheme('green', Color(0xFFEEEED2), Color(0xFF769656)),
  ChessBoardTheme('blue', Color(0xFFDEE3E6), Color(0xFF8CA2AD)),
  ChessBoardTheme('grey', Color(0xFFE6E6E6), Color(0xFF9E9E9E)),
  ChessBoardTheme('purple', Color(0xFFEDE4F5), Color(0xFF9B7DB8)),
  ChessBoardTheme('pink', Color(0xFFFCE4EC), Color(0xFFE091B0)),
];

ChessBoardTheme boardThemeById(String id) =>
    chessBoardThemes.where((t) => t.id == id).firstOrNull ??
    chessBoardThemes.first;

/// Figurensätze. Bisher aus Unicode-Schachzeichen (keine Lizenzfrage, kein
/// Asset); gezeichnete SVG-Sätze kommen nach Lizenzprüfung dazu.
class ChessPieceSet {
  final String id;
  const ChessPieceSet(this.id);

  String label(AppLocalizations l) => switch (id) {
        'outline' => l.chessPiecesOutline,
        _ => l.chessPiecesClassic,
      };
}

const chessPieceSets = [ChessPieceSet('classic'), ChessPieceSet('outline')];

ChessPieceSet pieceSetById(String id) =>
    chessPieceSets.where((s) => s.id == id).firstOrNull ?? chessPieceSets.first;

/// U+FE0E erzwingt die Text- statt der Emoji-Darstellung (♟ ist auch ein Emoji).
const _textPresentation = '︎';

const _filled = {
  'k': '♚', 'q': '♛', 'r': '♜',
  'b': '♝', 'n': '♞', 'p': '♟',
};
const _hollow = {
  'k': '♔', 'q': '♕', 'r': '♖',
  'b': '♗', 'n': '♘', 'p': '♙',
};

/// Schriften mit Schachzeichen: Android/Web (Noto Sans Symbols 2, im Web
/// selbst gehostet unter web/fonts/), Windows (Segoe UI Symbol).
const chessGlyphFonts = ['Noto Sans Symbols 2', 'Segoe UI Symbol', 'DejaVu Sans'];

/// Eine Figur als Zeichen. [type]: k q r b n p, [white]: Farbe der Figur.
class ChessPieceGlyph extends StatelessWidget {
  const ChessPieceGlyph({
    super.key,
    required this.type,
    required this.white,
    required this.size,
    required this.pieceSet,
  });

  final String type;
  final bool white;
  final double size;
  final ChessPieceSet pieceSet;

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(
      fontSize: size,
      height: 1,
      fontFamilyFallback: chessGlyphFonts,
    );
    if (pieceSet.id == 'outline') {
      final glyph = (white ? _hollow[type] : _filled[type]) ?? '';
      return Text('$glyph$_textPresentation',
          textAlign: TextAlign.center,
          style: style.copyWith(color: const Color(0xFF111111)));
    }
    // classic: ausgefüllte Zeichen für beide Farben, weiß mit dunklem Rand.
    final glyph = '${_filled[type] ?? ''}$_textPresentation';
    return Stack(
      alignment: Alignment.center,
      children: [
        Text(glyph,
            textAlign: TextAlign.center,
            style: style.copyWith(
              foreground: Paint()
                ..style = PaintingStyle.stroke
                ..strokeWidth = size * 0.06
                ..color = white ? const Color(0xFF222222) : const Color(0xFFEEEEEE),
            )),
        Text(glyph,
            textAlign: TextAlign.center,
            style: style.copyWith(
                color: white ? const Color(0xFFFAFAFA) : const Color(0xFF1A1A1A))),
      ],
    );
  }
}
