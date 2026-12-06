import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/appwrite_client.dart';
import '../../../core/models/chess_game.dart';
import '../../../core/models/chess_prefs.dart';
import '../../../core/services/chess_service.dart';
import '../../auth/providers/auth_provider.dart';

final chessServiceProvider = Provider<ChessService>((ref) {
  final user = ref.watch(authStateProvider).value;
  return ChessService(
    client: ref.watch(appwriteClientProvider),
    broadcaster: ref.watch(appwriteRealtimeBroadcasterProvider),
    uid: user?.uid ?? '',
  );
});

/// Eigene Partien einer Org (alle Status), neueste Aktivität zuerst.
final myChessGamesProvider =
    StreamProvider.family<List<ChessGame>, String>((ref, orgId) {
  return ref.watch(chessServiceProvider).watchMyGames(orgId);
});

final chessGameProvider =
    StreamProvider.family<ChessGame, String>((ref, gameId) {
  return ref.watch(chessServiceProvider).watchGame(gameId);
});

final chessPrefsProvider = StreamProvider<ChessPrefs>((ref) {
  return ref.watch(chessServiceProvider).watchPrefs();
});

/// Anzahl Partien einer Org, in denen ich am Zug bin oder eine
/// Herausforderung beantworten soll (Badge am Schach-Tab).
final chessAttentionCountProvider =
    Provider.family<int, String>((ref, orgId) {
  final uid = ref.watch(authStateProvider).value?.uid;
  final games = ref.watch(myChessGamesProvider(orgId)).value ?? const [];
  if (uid == null) return 0;
  return games
      .where((g) =>
          g.isMyTurn(uid) ||
          g.drawOfferedBy != null && g.drawOfferedBy != uid &&
              g.status == ChessGameStatus.active ||
          g.status == ChessGameStatus.challenged &&
              g.challengerUid != uid &&
              !g.isExpiredChallenge)
      .length;
});
