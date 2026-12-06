import 'package:chess/chess.dart' as ch;
import 'package:flutter/material.dart';
import 'package:guardian_app/l10n/app_localizations.dart';

import '../../../core/models/chess_prefs.dart';
import '../chess_themes.dart';

/// Schachbrett: zeigt eine Stellung (FEN) und lässt — wenn [interactive] —
/// Züge per Antippen (Figur, dann Zielfeld) machen. Erlaubte Züge kommen aus
/// dem `chess`-Paket; der Server prüft jeden Zug noch einmal.
class ChessBoard extends StatefulWidget {
  const ChessBoard({
    super.key,
    required this.fen,
    required this.whiteAtBottom,
    required this.interactive,
    required this.prefs,
    required this.onMove,
    this.lastMove,
  });

  final String fen;
  final bool whiteAtBottom;

  /// Nur der Spieler am Zug darf ziehen, und nur seine eigenen Figuren.
  final bool interactive;
  final ChessPrefs prefs;

  /// z. B. "e2e4" oder "e7e8q" — wird hervorgehoben.
  final String? lastMove;
  final void Function(String from, String to, String? promotion) onMove;

  @override
  State<ChessBoard> createState() => _ChessBoardState();
}

class _ChessBoardState extends State<ChessBoard> {
  late ch.Chess _chess;
  String? _selected;
  Map<String, bool> _targets = const {}; // Zielfeld → ist Umwandlung

  static const _files = 'abcdefgh';

  @override
  void initState() {
    super.initState();
    _chess = _load(widget.fen);
  }

  @override
  void didUpdateWidget(ChessBoard old) {
    super.didUpdateWidget(old);
    if (old.fen != widget.fen) {
      _chess = _load(widget.fen);
      _clearSelection();
    } else if (!widget.interactive && old.interactive) {
      _clearSelection();
    }
  }

  ch.Chess _load(String fen) {
    try {
      return ch.Chess.fromFEN(fen);
    } catch (_) {
      return ch.Chess();
    }
  }

  void _clearSelection() {
    _selected = null;
    _targets = const {};
  }

  bool get _whiteToMove => _chess.turn == ch.Color.WHITE;

  void _onTap(String square) {
    if (!widget.interactive) return;
    if (_selected != null && _targets.containsKey(square)) {
      final from = _selected!;
      final isPromotion = _targets[square]!;
      setState(_clearSelection);
      if (isPromotion) {
        _askPromotion(from, square);
      } else {
        widget.onMove(from, square, null);
      }
      return;
    }
    final piece = _chess.get(square);
    final own = piece != null && (piece.color == ch.Color.WHITE) == _whiteToMove;
    setState(() {
      if (!own || square == _selected) {
        _clearSelection();
        return;
      }
      _selected = square;
      final moves = _chess.moves({'square': square, 'verbose': true});
      _targets = {
        for (final m in moves.cast<Map>())
          m['to'] as String: (m['flags'] as String).contains('p'),
      };
    });
  }

  Future<void> _askPromotion(String from, String to) async {
    final l = AppLocalizations.of(context);
    final set = pieceSetById(widget.prefs.pieceSet);
    final white = _whiteToMove;
    final choice = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(l.chessPromotionTitle,
                  style: Theme.of(ctx).textTheme.titleMedium),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  for (final t in ['q', 'r', 'b', 'n'])
                    InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => Navigator.pop(ctx, t),
                      child: Container(
                        width: 64,
                        height: 64,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: boardThemeById(widget.prefs.boardTheme).light,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: ChessPieceGlyph(
                            type: t, white: white, size: 44, pieceSet: set),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    if (choice != null) widget.onMove(from, to, choice);
  }

  String _squareAt(int row, int col) {
    final file = widget.whiteAtBottom ? col : 7 - col;
    final rank = widget.whiteAtBottom ? 8 - row : row + 1;
    return '${_files[file]}$rank';
  }

  String? _checkedKingSquare() {
    if (!_chess.in_check) return null;
    for (var r = 1; r <= 8; r++) {
      for (var f = 0; f < 8; f++) {
        final sq = '${_files[f]}$r';
        final p = _chess.get(sq);
        if (p != null &&
            p.type == ch.PieceType.KING &&
            (p.color == ch.Color.WHITE) == _whiteToMove) {
          return sq;
        }
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final theme = boardThemeById(widget.prefs.boardTheme);
    final set = pieceSetById(widget.prefs.pieceSet);
    final last = widget.lastMove;
    final lastFrom = last != null && last.length >= 4 ? last.substring(0, 2) : null;
    final lastTo = last != null && last.length >= 4 ? last.substring(2, 4) : null;
    final checkSq = _checkedKingSquare();

    return AspectRatio(
      aspectRatio: 1,
      child: LayoutBuilder(builder: (context, constraints) {
        final cell = constraints.maxWidth / 8;
        return ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: Column(
            children: [
              for (var row = 0; row < 8; row++)
                Row(
                  children: [
                    for (var col = 0; col < 8; col++)
                      _buildSquare(
                        square: _squareAt(row, col),
                        row: row,
                        col: col,
                        cell: cell,
                        theme: theme,
                        set: set,
                        highlighted: _squareAt(row, col) == lastFrom ||
                            _squareAt(row, col) == lastTo,
                        inCheck: _squareAt(row, col) == checkSq,
                      ),
                  ],
                ),
            ],
          ),
        );
      }),
    );
  }

  Widget _buildSquare({
    required String square,
    required int row,
    required int col,
    required double cell,
    required ChessBoardTheme theme,
    required ChessPieceSet set,
    required bool highlighted,
    required bool inCheck,
  }) {
    final isLight = (row + col) % 2 == 0;
    final base = isLight ? theme.light : theme.dark;
    final onBase = isLight ? theme.dark : theme.light;
    final piece = _chess.get(square);
    final isTarget = _targets.containsKey(square);
    final selected = square == _selected;

    Color color = base;
    if (highlighted) color = Color.alphaBlend(const Color(0x66F6E05E), color);
    if (selected) color = Color.alphaBlend(const Color(0x8049A24A), color);

    return GestureDetector(
      key: ValueKey('chess-square-$square'),
      behavior: HitTestBehavior.opaque,
      onTap: () => _onTap(square),
      child: Semantics(
        label: square,
        button: widget.interactive,
        child: Container(
          width: cell,
          height: cell,
          color: color,
          child: Stack(
            alignment: Alignment.center,
            children: [
              if (inCheck)
                Container(
                  decoration: const BoxDecoration(
                    gradient: RadialGradient(
                        colors: [Color(0xCCE53935), Color(0x00E53935)]),
                  ),
                ),
              if (widget.prefs.showCoordinates && col == 0)
                Positioned(
                  left: 2,
                  top: 1,
                  child: Text(square[1],
                      style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: onBase)),
                ),
              if (widget.prefs.showCoordinates && row == 7)
                Positioned(
                  right: 3,
                  bottom: 1,
                  child: Text(square[0],
                      style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: onBase)),
                ),
              if (piece != null)
                ChessPieceGlyph(
                  type: piece.type.name,
                  white: piece.color == ch.Color.WHITE,
                  size: cell * 0.78,
                  pieceSet: set,
                ),
              if (isTarget && widget.prefs.showLegalMoves)
                piece == null
                    ? Container(
                        width: cell * 0.28,
                        height: cell * 0.28,
                        decoration: const BoxDecoration(
                          color: Color(0x55000000),
                          shape: BoxShape.circle,
                        ),
                      )
                    : Container(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                              color: const Color(0x55000000),
                              width: cell * 0.08),
                        ),
                      ),
            ],
          ),
        ),
      ),
    );
  }
}
