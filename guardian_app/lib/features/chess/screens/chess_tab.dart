import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:guardian_app/l10n/app_localizations.dart';

import '../../../core/models/chess_game.dart';
import '../../../core/models/organization.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/initials.dart';
import '../../../core/widgets/app_tab_bar.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/list_skeleton.dart';
import '../../../core/widgets/motion.dart';
import '../../../core/widgets/user_avatar.dart';
import '../../auth/providers/auth_provider.dart';
import '../../organizations/providers/organizations_provider.dart';
import '../chess_errors.dart';
import '../providers/chess_provider.dart';

/// Tab-Beschriftung mit Zähler (am Zug / offene Herausforderung).
class ChessTabLabel extends ConsumerWidget {
  const ChessTabLabel({super.key, required this.orgId});
  final String orgId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final count = ref.watch(chessAttentionCountProvider(orgId));
    return TabIconLabel(
      icon: Badge(
        isLabelVisible: count > 0,
        label: PopIn(child: Text('$count')),
        child: const Icon(Icons.extension_outlined),
      ),
      text: l.chessTitle,
    );
  }
}

/// Schach-Tab der Org: Herausforderungen, laufende und beendete Partien.
class ChessTab extends ConsumerWidget {
  const ChessTab({super.key, required this.org});
  final Organization org;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final uid = ref.watch(authStateProvider).value?.uid ?? '';
    final gamesAsync = ref.watch(myChessGamesProvider(org.id));

    return FadeSwitcher(
      child: gamesAsync.when(
        loading: () => const ListSkeleton(key: ValueKey('loading')),
        error: (e, _) => EmptyState(
            key: const ValueKey('error'),
            icon: Icons.error_outline,
            message: chessErrorText(l, e)),
        data: (games) {
          final incoming = games
              .where((g) =>
                  g.status == ChessGameStatus.challenged &&
                  g.challengerUid != uid &&
                  !g.isExpiredChallenge)
              .toList();
          final outgoing = games
              .where((g) =>
                  g.status == ChessGameStatus.challenged &&
                  g.challengerUid == uid &&
                  !g.isExpiredChallenge)
              .toList();
          final active = games
              .where((g) => g.status == ChessGameStatus.active)
              .toList()
            ..sort((a, b) {
              // Partien, in denen ich am Zug bin, zuerst.
              final am = a.isMyTurn(uid) ? 0 : 1;
              final bm = b.isMyTurn(uid) ? 0 : 1;
              if (am != bm) return am - bm;
              return b.lastMoveAt.compareTo(a.lastMoveAt);
            });
          final finished = games
              .where((g) => g.status == ChessGameStatus.finished)
              .toList();

          if (incoming.isEmpty && outgoing.isEmpty && active.isEmpty &&
              finished.isEmpty) {
            return EmptyState(
              key: const ValueKey('empty'),
              icon: Icons.extension_outlined,
              message: l.chessEmpty,
            );
          }

          return ListView(
            key: PageStorageKey('chess_${org.id}'),
            padding: const EdgeInsets.only(bottom: 24),
            children: [
              if (incoming.isNotEmpty) ...[
                _Header(l.chessSectionChallenges),
                for (final g in incoming)
                  _ChallengeTile(game: g, uid: uid, orgId: org.id),
              ],
              if (outgoing.isNotEmpty) ...[
                _Header(l.chessSectionSent),
                for (final g in outgoing)
                  _ChallengeTile(game: g, uid: uid, orgId: org.id),
              ],
              if (active.isNotEmpty) ...[
                _Header(l.chessSectionActive),
                for (final g in active)
                  _GameTile(game: g, uid: uid, orgId: org.id),
              ],
              if (finished.isNotEmpty) ...[
                _Header(l.chessSectionFinished),
                for (final g in finished)
                  _GameTile(game: g, uid: uid, orgId: org.id),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header(this.title);
  final String title;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
        child: Text(title,
            style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: context.colors.primary)),
      );
}

class _OpponentAvatar extends ConsumerWidget {
  const _OpponentAvatar(
      {required this.orgId, required this.uid, required this.name});
  final String orgId;
  final String uid;
  final String name;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final member = ref
        .watch(orgMembersProvider(orgId))
        .value
        ?.where((m) => m.uid == uid)
        .firstOrNull;
    return UserAvatar(
      photoUrl: member?.photoUrl,
      fallbackText: initialsFor(member?.displayName ?? name),
      colorKey: uid,
    );
  }
}

String _resultText(AppLocalizations l, ChessGame g, String uid) {
  final reason = chessEndReasonText(l, g.endReason);
  if (g.isDraw) return '${l.chessResultDraw} · $reason';
  return g.winnerUid == uid
      ? '${l.chessResultWon} · $reason'
      : '${l.chessResultLost} · $reason';
}

class _GameTile extends StatelessWidget {
  const _GameTile({required this.game, required this.uid, required this.orgId});
  final ChessGame game;
  final String uid;
  final String orgId;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final opp = game.opponentOf(uid);
    final oppName = game.nameOf(opp);
    final myTurn = game.isMyTurn(uid);
    final drawOffered = game.status == ChessGameStatus.active &&
        game.drawOfferedBy != null &&
        game.drawOfferedBy != uid;
    final subtitle = switch (game.status) {
      ChessGameStatus.finished => _resultText(l, game, uid),
      _ when drawOffered => l.chessDrawOfferedToYou,
      _ when myTurn => l.chessYourTurn,
      _ => l.chessTheirTurn(oppName),
    };
    return ListTile(
      leading: _OpponentAvatar(orgId: orgId, uid: opp, name: oppName),
      title: Text(oppName),
      subtitle: Text(
        '$subtitle · ${l.chessMoveCount(game.moveCount)}',
        style: TextStyle(
          fontWeight: myTurn || drawOffered ? FontWeight.w600 : null,
          color: myTurn || drawOffered ? context.colors.primary : null,
        ),
      ),
      trailing: Icon(game.isWhite(uid) ? Icons.circle_outlined : Icons.circle,
          size: 16, semanticLabel: game.isWhite(uid) ? l.chessColorWhite : l.chessColorBlack),
      onTap: () => context.push('/chess/${game.id}'),
    );
  }
}

class _ChallengeTile extends ConsumerWidget {
  const _ChallengeTile(
      {required this.game, required this.uid, required this.orgId});
  final ChessGame game;
  final String uid;
  final String orgId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final opp = game.opponentOf(uid);
    final oppName = game.nameOf(opp);
    final incoming = game.challengerUid != uid;
    final service = ref.read(chessServiceProvider);

    Future<void> run(Future<Object?> Function() fn, {bool open = false}) async {
      try {
        await fn();
        if (open && context.mounted) context.push('/chess/${game.id}');
      } catch (e) {
        if (context.mounted) showChessError(context, e);
      }
    }

    return ListTile(
      leading: _OpponentAvatar(orgId: orgId, uid: opp, name: oppName),
      title: Text(oppName),
      subtitle: Text(incoming
          ? l.chessChallengeIncoming(
              game.isWhite(uid) ? l.chessColorWhite : l.chessColorBlack)
          : l.chessChallengeWaiting),
      trailing: incoming
          ? Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  tooltip: l.chessDecline,
                  icon: const Icon(Icons.close),
                  onPressed: () => run(() => service.decline(game.id)),
                ),
                IconButton.filled(
                  tooltip: l.chessAccept,
                  // Farbe explizit: ListTile färbt Icons im trailing sonst
                  // mit seiner iconColor (schlecht lesbar auf primary).
                  icon: Icon(Icons.check, color: context.colors.onPrimary),
                  onPressed: () =>
                      run(() => service.accept(game.id), open: true),
                ),
              ],
            )
          : TextButton(
              onPressed: () => run(() => service.cancel(game.id)),
              child: Text(l.chessCancelChallenge),
            ),
    );
  }
}
