/// Persönliche Schach-Darstellung (users.chessPrefsJson, gespeichert über
/// `self-service/setChessPrefs`; gilt auf allen Geräten).
///
/// [boardTheme]/[pieceSet] sind IDs aus `features/chess/chess_themes.dart`;
/// unbekannte IDs (z. B. von einer neueren App) fallen dort auf den Standard
/// zurück. Der Server prüft nur das Format (`[a-z0-9]{1,20}`).
class ChessPrefs {
  final String boardTheme;
  final String pieceSet;
  final bool showCoordinates;
  final bool showLegalMoves;

  const ChessPrefs({
    this.boardTheme = 'wood',
    this.pieceSet = 'classic',
    this.showCoordinates = true,
    this.showLegalMoves = true,
  });

  factory ChessPrefs.fromMap(Map<String, dynamic>? map) {
    if (map == null) return const ChessPrefs();
    return ChessPrefs(
      boardTheme: map['boardTheme'] as String? ?? 'wood',
      pieceSet: map['pieceSet'] as String? ?? 'classic',
      showCoordinates: map['showCoordinates'] as bool? ?? true,
      showLegalMoves: map['showLegalMoves'] as bool? ?? true,
    );
  }

  Map<String, dynamic> toMap() => {
        'boardTheme': boardTheme,
        'pieceSet': pieceSet,
        'showCoordinates': showCoordinates,
        'showLegalMoves': showLegalMoves,
      };

  ChessPrefs copyWith({
    String? boardTheme,
    String? pieceSet,
    bool? showCoordinates,
    bool? showLegalMoves,
  }) =>
      ChessPrefs(
        boardTheme: boardTheme ?? this.boardTheme,
        pieceSet: pieceSet ?? this.pieceSet,
        showCoordinates: showCoordinates ?? this.showCoordinates,
        showLegalMoves: showLegalMoves ?? this.showLegalMoves,
      );
}
