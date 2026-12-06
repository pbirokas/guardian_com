import 'dart:convert';

/// Status einer Schachpartie (`chess_games.status`).
enum ChessGameStatus { challenged, active, finished, declined, cancelled }

/// Fernschach-Partie zwischen zwei Teilnehmern eines 1:1-Chats.
///
/// Geschrieben wird nur von der Function `chess-action`; lesen dürfen nur die
/// beiden Spieler (Doc-ACL `read user(white)` + `read user(black)`).
class ChessGame {
  /// Muss zu CHALLENGE_TTL_DAYS in `appwrite/functions/chess-action` passen.
  static const challengeTtl = Duration(days: 7);

  final String id;
  final String orgId;
  final String convId;
  final String whiteUid;
  final String blackUid;
  final String whiteName;
  final String blackName;
  final String challengerUid;
  final ChessGameStatus status;
  final String fen;
  final List<String> moves;
  final int moveCount;
  final String? turnUid;
  final String? lastMove;
  final String? drawOfferedBy;

  /// checkmate | stalemate | insufficient | threefold | fiftyMoves | resign | agreement
  final String? endReason;
  final String? winnerUid;
  final DateTime createdAt;
  final DateTime lastMoveAt;
  final DateTime? endedAt;

  const ChessGame({
    required this.id,
    required this.orgId,
    required this.convId,
    required this.whiteUid,
    required this.blackUid,
    required this.whiteName,
    required this.blackName,
    required this.challengerUid,
    required this.status,
    required this.fen,
    required this.moves,
    required this.moveCount,
    required this.createdAt,
    required this.lastMoveAt,
    this.turnUid,
    this.lastMove,
    this.drawOfferedBy,
    this.endReason,
    this.winnerUid,
    this.endedAt,
  });

  factory ChessGame.fromAppwrite(Map<String, dynamic> data) {
    List<String> moves = const [];
    try {
      final raw = jsonDecode(data['movesJson'] as String? ?? '[]');
      if (raw is List) moves = raw.whereType<String>().toList();
    } catch (_) {}
    return ChessGame(
      id: data[r'$id'] as String,
      orgId: data['orgId'] as String? ?? '',
      convId: data['convId'] as String? ?? '',
      whiteUid: data['whiteUid'] as String? ?? '',
      blackUid: data['blackUid'] as String? ?? '',
      whiteName: data['whiteName'] as String? ?? '',
      blackName: data['blackName'] as String? ?? '',
      challengerUid: data['challengerUid'] as String? ?? '',
      status: ChessGameStatus.values
              .where((s) => s.name == data['status'])
              .firstOrNull ??
          ChessGameStatus.cancelled,
      fen: data['fen'] as String? ?? '',
      moves: moves,
      moveCount: data['moveCount'] as int? ?? moves.length,
      turnUid: data['turnUid'] as String?,
      lastMove: data['lastMove'] as String?,
      drawOfferedBy: data['drawOfferedBy'] as String?,
      endReason: data['endReason'] as String?,
      winnerUid: data['winnerUid'] as String?,
      createdAt: DateTime.parse(data['createdAt'] as String).toLocal(),
      lastMoveAt: DateTime.parse(
              (data['lastMoveAt'] ?? data['createdAt']) as String)
          .toLocal(),
      endedAt: data['endedAt'] != null
          ? DateTime.parse(data['endedAt'] as String).toLocal()
          : null,
    );
  }

  bool isWhite(String uid) => whiteUid == uid;
  String opponentOf(String uid) => whiteUid == uid ? blackUid : whiteUid;
  String nameOf(String uid) => whiteUid == uid ? whiteName : blackName;
  bool isMyTurn(String uid) =>
      status == ChessGameStatus.active && turnUid == uid;

  /// Unbeantwortete Herausforderung älter als [challengeTtl] (der Server
  /// lehnt das Annehmen dann ab).
  bool get isExpiredChallenge =>
      status == ChessGameStatus.challenged &&
      DateTime.now().difference(createdAt) > challengeTtl;

  bool get isDraw => status == ChessGameStatus.finished && winnerUid == null;
}
