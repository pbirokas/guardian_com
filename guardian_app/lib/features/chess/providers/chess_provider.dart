import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/appwrite_client.dart';
import '../../../core/models/chess_game.dart';
import '../../../core/models/chess_prefs.dart';
import '../../../core/models/conversation.dart';
import '../../../core/models/org_member.dart';
import '../../../core/services/chess_service.dart';
import '../../auth/providers/auth_provider.dart';
import '../../chat/providers/chat_provider.dart';
import '../../organizations/providers/organizations_provider.dart';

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

/// Partie eingefroren — der Server lehnt Züge ab (`requirePlayable`): Chat
/// nicht (mehr) genehmigt, Schach in der Org ausgeschaltet oder der Gegner
/// kein aktives Mitglied mehr. Solange etwas lädt: nicht eingefroren.
final chessFrozenProvider = Provider.family<bool,
    ({String orgId, String convId, String opponentUid})>((ref, key) {
  final conv = ref.watch(conversationProvider(key.convId)).value;
  if (conv != null && conv.status != ConversationStatus.approved) return true;
  final org = ref.watch(organizationProvider(key.orgId)).value;
  if (org != null && !org.chessEnabled) return true;
  final members = ref.watch(orgMembersProvider(key.orgId)).value;
  if (members != null) {
    final opp = members.where((m) => m.uid == key.opponentUid).firstOrNull;
    if (opp == null || opp.status != MemberStatus.active) return true;
  }
  return false;
});

/// Schlüssel für [chessFrozenProvider] aus Sicht von [uid].
({String orgId, String convId, String opponentUid}) chessFrozenKey(
        ChessGame g, String uid) =>
    (orgId: g.orgId, convId: g.convId, opponentUid: g.opponentOf(uid));

/// Anzahl Partien einer Org, in denen ich am Zug bin oder eine
/// Herausforderung beantworten soll (Badge am Schach-Tab). Eingefrorene
/// Partien zählen nicht — dort kann man nichts tun.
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
      .where((g) => !ref.watch(chessFrozenProvider(chessFrozenKey(g, uid))))
      .length;
});
