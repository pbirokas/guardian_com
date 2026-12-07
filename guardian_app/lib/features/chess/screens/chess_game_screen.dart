import 'package:chess/chess.dart' as ch;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:guardian_app/l10n/app_localizations.dart';

import '../../../core/layout/split_view.dart';
import '../../../core/models/chess_game.dart';
import '../../../core/models/chess_prefs.dart';
import '../../../core/router/chat_navigation.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/chat_avatar.dart';
import '../../../core/widgets/empty_state.dart';
import '../../auth/providers/auth_provider.dart';
import '../chess_errors.dart';
import '../providers/chess_provider.dart';
import '../widgets/chess_board.dart';
import '../widgets/chess_chat_panel.dart';

/// Eine Partie: Brett, Status, Zugliste und darunter (breit: daneben) der
/// Chat der beiden Spieler. Route `/chess/:gameId`.
class ChessGameScreen extends ConsumerStatefulWidget {
  const ChessGameScreen({super.key, required this.gameId});
  final String gameId;

  @override
  ConsumerState<ChessGameScreen> createState() => _ChessGameScreenState();
}

/// Zug, der schon angezeigt wird, während der Server ihn noch prüft.
typedef _Optimistic = ({String fen, String lastMove, int baseMoveCount});

class _ChessGameScreenState extends ConsumerState<ChessGameScreen> {
  _Optimistic? _optimistic;
  bool _busy = false;

  Future<void> _onMove(ChessGame game, String from, String to, String? promo) async {
    final local = ch.Chess.fromFEN(game.fen);
    final ok = local.move({'from': from, 'to': to, 'promotion': ?promo});
    if (!ok) return;
    setState(() {
      _busy = true;
      _optimistic = (
        fen: local.fen,
        lastMove: '$from$to${promo ?? ''}',
        baseMoveCount: game.moveCount,
      );
    });
    try {
      await ref.read(chessServiceProvider).move(game, from, to, promotion: promo);
    } catch (e) {
      if (mounted) {
        setState(() => _optimistic = null);
        showChessError(context, e);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _confirmResign(ChessGame game) async {
    final l = AppLocalizations.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l.chessResignConfirmTitle),
        content: Text(l.chessResignConfirmBody),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(l.cancel)),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(l.chessResign)),
        ],
      ),
    );
    if (ok == true && mounted) {
      await _run(() => ref.read(chessServiceProvider).resign(game.id));
    }
  }

  Future<void> _run(Future<Object?> Function() fn) async {
    setState(() => _busy = true);
    try {
      await fn();
    } catch (e) {
      if (mounted) showChessError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _openChat(ChessGame game, String uid) {
    // Kam der Nutzer aus genau diesem Chat, zurück statt Seiten zu stapeln.
    if (popIfBelow(GoRouter.of(context), '/chat/${game.convId}')) return;
    final opp = game.opponentOf(uid);
    openChat(context, game.convId,
        extra: chatRouteExtra(
          title: game.nameOf(opp),
          orgId: game.orgId,
        ));
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final uid = ref.watch(authStateProvider).value?.uid ?? '';
    final gameAsync = ref.watch(chessGameProvider(widget.gameId));
    final prefs = ref.watch(chessPrefsProvider).value;

    return gameAsync.when(
      loading: () => Scaffold(
        appBar: AppBar(title: Text(l.chessTitle)),
        body: const Center(child: CircularProgressIndicator()),
      ),
      error: (e, _) => Scaffold(
        appBar: AppBar(title: Text(l.chessTitle)),
        body: EmptyState(icon: Icons.extension_off_outlined, message: l.chessGameUnavailable),
      ),
      data: (game) {
        // Optimistischen Zug verwerfen, sobald der Server-Stand weiter ist.
        final opt = _optimistic;
        final showOptimistic = opt != null && game.moveCount == opt.baseMoveCount;
        final fen = showOptimistic ? opt.fen : game.fen;
        final lastMove = showOptimistic ? opt.lastMove : game.lastMove;
        final opp = game.opponentOf(uid);
        final iAmWhite = game.isWhite(uid);
        final myTurn = game.isMyTurn(uid) && !showOptimistic;
        final canAct = game.status == ChessGameStatus.active;
        // Chat nicht (mehr) genehmigt, Schach aus, Gegner entfernt → nur
        // Aufgeben/Ablehnen/Zurückziehen (wie der Server).
        final frozen = (canAct || game.status == ChessGameStatus.challenged) &&
            ref.watch(chessFrozenProvider(chessFrozenKey(game, uid)));

        final board = ChessBoard(
          fen: fen,
          whiteAtBottom: iAmWhite,
          interactive: myTurn && !_busy && !frozen,
          prefs: prefs ?? const ChessPrefs(),
          lastMove: lastMove,
          onMove: (from, to, promo) => _onMove(game, from, to, promo),
        );

        final info = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _StatusBanner(
              game: game,
              uid: uid,
              busy: _busy || showOptimistic,
              frozen: frozen,
              onAcceptDraw: () => _run(() => ref
                  .read(chessServiceProvider)
                  .respondDraw(game.id, accept: true)),
              onDeclineDraw: () => _run(() => ref
                  .read(chessServiceProvider)
                  .respondDraw(game.id, accept: false)),
              onAcceptChallenge: () =>
                  _run(() => ref.read(chessServiceProvider).accept(game.id)),
              onDeclineChallenge: () =>
                  _run(() => ref.read(chessServiceProvider).decline(game.id)),
              onCancelChallenge: () =>
                  _run(() => ref.read(chessServiceProvider).cancel(game.id)),
            ),
            _MoveList(moves: game.moves),
          ],
        );

        return Scaffold(
          appBar: AppBar(
            title: Text(l.chessVs(game.nameOf(opp))),
            actions: [
              IconButton(
                tooltip: l.chessOpenChat,
                icon: const Icon(Icons.chat_bubble_outline),
                onPressed: () => _openChat(game, uid),
              ),
              if (canAct)
                PopupMenuButton<String>(
                  onSelected: (v) {
                    if (v == 'draw') {
                      _run(() => ref.read(chessServiceProvider).offerDraw(game.id));
                    } else if (v == 'resign') {
                      _confirmResign(game);
                    }
                  },
                  itemBuilder: (_) => [
                    PopupMenuItem(
                      value: 'draw',
                      enabled: game.drawOfferedBy == null && !frozen && !_busy,
                      child: ListTile(
                        leading: const Icon(Icons.handshake_outlined),
                        title: Text(l.chessOfferDraw),
                        contentPadding: EdgeInsets.zero,
                        dense: true,
                      ),
                    ),
                    PopupMenuItem(
                      value: 'resign',
                      child: ListTile(
                        leading: Icon(Icons.flag_outlined, color: context.colors.error),
                        title: Text(l.chessResign,
                            style: TextStyle(color: context.colors.error)),
                        contentPadding: EdgeInsets.zero,
                        dense: true,
                      ),
                    ),
                  ],
                ),
            ],
          ),
          body: SafeArea(
            child: LayoutBuilder(builder: (context, constraints) {
              final wide = constraints.maxWidth >= kSplitViewBreakpoint;
              final playerTop = _PlayerRow(
                name: game.nameOf(opp),
                white: !iAmWhite,
                toMove: game.status == ChessGameStatus.active &&
                    game.turnUid == opp && !showOptimistic,
                l: l,
              );
              final playerBottom = _PlayerRow(
                name: l.chessYou,
                white: iAmWhite,
                toMove: myTurn,
                l: l,
              );
              final boardColumn = Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  playerTop,
                  board,
                  playerBottom,
                ],
              );
              if (wide) {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      flex: 3,
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.all(16),
                        child: Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 560),
                            child: Column(children: [boardColumn, info]),
                          ),
                        ),
                      ),
                    ),
                    const VerticalDivider(width: 1),
                    Expanded(
                      flex: 2,
                      child: ChessChatPanel(
                        convId: game.convId,
                        expandedByDefault: true,
                        collapsible: false,
                        onOpenFullChat: () => _openChat(game, uid),
                      ),
                    ),
                  ],
                );
              }
              return Column(
                children: [
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 560),
                          child: Column(children: [boardColumn, info]),
                        ),
                      ),
                    ),
                  ),
                  ChessChatPanel(
                    convId: game.convId,
                    onOpenFullChat: () => _openChat(game, uid),
                  ),
                ],
              );
            }),
          ),
        );
      },
    );
  }
}

class _PlayerRow extends StatelessWidget {
  const _PlayerRow({
    required this.name,
    required this.white,
    required this.toMove,
    required this.l,
  });
  final String name;
  final bool white;
  final bool toMove;
  final AppLocalizations l;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Icon(white ? Icons.circle_outlined : Icons.circle, size: 16),
          const SizedBox(width: 8),
          Expanded(
            child: Text(name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
          ),
          if (toMove)
            Chip(
              label: Text(l.chessToMove),
              visualDensity: VisualDensity.compact,
              backgroundColor: context.colors.primaryContainer,
              labelStyle: TextStyle(color: context.colors.onPrimaryContainer, fontSize: 12),
            ),
        ],
      ),
    );
  }
}

class _StatusBanner extends StatelessWidget {
  const _StatusBanner({
    required this.game,
    required this.uid,
    required this.busy,
    required this.frozen,
    required this.onAcceptDraw,
    required this.onDeclineDraw,
    required this.onAcceptChallenge,
    required this.onDeclineChallenge,
    required this.onCancelChallenge,
  });

  final ChessGame game;
  final String uid;
  final bool busy;
  final bool frozen;
  final VoidCallback onAcceptDraw;
  final VoidCallback onDeclineDraw;
  final VoidCallback onAcceptChallenge;
  final VoidCallback onDeclineChallenge;
  final VoidCallback onCancelChallenge;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final opp = game.opponentOf(uid);
    final oppName = game.nameOf(opp);

    Widget card(String text, {List<Widget> actions = const [], Color? color}) {
      return Card(
        margin: const EdgeInsets.symmetric(vertical: 8),
        color: color,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(text, style: const TextStyle(fontSize: 14)),
              if (actions.isNotEmpty)
                OverflowBar(
                  alignment: MainAxisAlignment.end,
                  spacing: 8,
                  children: actions,
                ),
            ],
          ),
        ),
      );
    }

    switch (game.status) {
      case ChessGameStatus.challenged:
        if (game.isExpiredChallenge) return card(l.chessErrorChallengeExpired);
        if (game.challengerUid == uid) {
          return card(
            frozen ? l.chessFrozenLong : l.chessChallengeWaitingFor(oppName),
            actions: [
              TextButton(
                  onPressed: busy ? null : onCancelChallenge,
                  child: Text(l.chessCancelChallenge)),
            ],
          );
        }
        if (frozen) {
          return card(l.chessFrozenLong, actions: [
            TextButton(onPressed: busy ? null : onDeclineChallenge, child: Text(l.chessDecline)),
          ]);
        }
        return card(
          l.chessChallengeIncoming(game.isWhite(uid) ? l.chessColorWhite : l.chessColorBlack),
          actions: [
            TextButton(onPressed: busy ? null : onDeclineChallenge, child: Text(l.chessDecline)),
            FilledButton(onPressed: busy ? null : onAcceptChallenge, child: Text(l.chessAccept)),
          ],
        );
      case ChessGameStatus.declined:
        return card(l.chessStatusDeclined);
      case ChessGameStatus.cancelled:
        return card(l.chessStatusCancelled);
      case ChessGameStatus.finished:
        final reason = chessEndReasonText(l, game.endReason);
        final text = game.isDraw
            ? '${l.chessResultDraw} · $reason'
            : game.winnerUid == uid
                ? '🏆 ${l.chessResultWon} · $reason'
                : '${l.chessResultLost} · $reason';
        return card(text, color: context.colors.secondaryContainer);
      case ChessGameStatus.active:
        if (frozen) return card(l.chessFrozenLong);
        if (game.drawOfferedBy != null && game.drawOfferedBy != uid) {
          return card(
            l.chessDrawOfferedBy(oppName),
            actions: [
              TextButton(onPressed: busy ? null : onDeclineDraw, child: Text(l.chessDecline)),
              FilledButton(onPressed: busy ? null : onAcceptDraw, child: Text(l.chessAccept)),
            ],
          );
        }
        if (game.drawOfferedBy == uid) return card(l.chessDrawOfferSent);
        return const SizedBox(height: 8);
    }
  }
}

class _MoveList extends StatelessWidget {
  const _MoveList({required this.moves});
  final List<String> moves;

  @override
  Widget build(BuildContext context) {
    if (moves.isEmpty) return const SizedBox.shrink();
    final pairs = <String>[];
    for (var i = 0; i < moves.length; i += 2) {
      final black = i + 1 < moves.length ? ' ${moves[i + 1]}' : '';
      pairs.add('${i ~/ 2 + 1}. ${moves[i]}$black');
    }
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Wrap(
        spacing: 12,
        runSpacing: 4,
        children: [
          for (final p in pairs)
            Text(p,
                style: TextStyle(
                    fontSize: 12,
                    color: context.colors.onSurfaceVariant,
                    fontFeatures: const [FontFeature.tabularFigures()])),
        ],
      ),
    );
  }
}
