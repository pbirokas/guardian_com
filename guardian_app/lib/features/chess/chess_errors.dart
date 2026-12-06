import 'package:flutter/material.dart';
import 'package:guardian_app/l10n/app_localizations.dart';

import '../../core/appwrite_client.dart' show FunctionCallException;

/// Fehlercodes von `chess-action` → verständlicher Text.
String chessErrorText(AppLocalizations l, Object e) {
  final code = e is FunctionCallException ? e.message : e.toString();
  return switch (code) {
    'chess_disabled' => l.chessErrorDisabled,
    'not_playable' => l.chessErrorNotPlayable,
    'not_your_turn' => l.chessErrorNotYourTurn,
    'stale' => l.chessErrorStale,
    'illegal_move' => l.chessErrorIllegalMove,
    'challenge_expired' => l.chessErrorChallengeExpired,
    'too_many_games' => l.chessErrorTooManyGames,
    'conversation_not_approved' => l.chessErrorNotPlayable,
    'not_active' || 'not_challenged' => l.chessErrorGameClosed,
    'draw_already_offered' => l.chessErrorDrawAlreadyOffered,
    'no_draw_offer' => l.chessErrorNoDrawOffer,
    'opponent_not_active' => l.chessErrorOpponentNotActive,
    'Not an active member of this organization' => l.chessErrorNotMember,
    'too_many_moves' => l.chessErrorTooManyMoves,
    'too_many_challenges' => l.chessErrorTooManyChallenges,
    'Forbidden' ||
    'Game not found' ||
    'Conversation not found' ||
    'Organization not found' =>
      l.chessGameUnavailable,
    _ => l.errorMessage(code),
  };
}

void showChessError(BuildContext context, Object e) {
  final l = AppLocalizations.of(context);
  ScaffoldMessenger.maybeOf(context)
      ?.showSnackBar(SnackBar(content: Text(chessErrorText(l, e))));
}

/// Grund für das Partieende (`endReason`) als Text.
String chessEndReasonText(AppLocalizations l, String? reason) =>
    switch (reason) {
      'checkmate' => l.chessReasonCheckmate,
      'stalemate' => l.chessReasonStalemate,
      'insufficient' => l.chessReasonInsufficient,
      'threefold' => l.chessReasonThreefold,
      'fiftyMoves' => l.chessReasonFiftyMoves,
      'resign' => l.chessReasonResign,
      'agreement' => l.chessReasonAgreement,
      _ => '',
    };
