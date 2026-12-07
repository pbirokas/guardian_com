import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:guardian_app/l10n/app_localizations.dart';

import '../../../core/models/conversation.dart';
import '../chess_errors.dart';
import '../providers/chess_provider.dart';

/// Genehmigter 1:1-Chat zwischen mir und [otherUid] — Voraussetzung für eine
/// Herausforderung (der Server prüft das ebenso).
Conversation? approvedDirectChat(
    List<Conversation> conversations, String myUid, String otherUid) {
  return conversations
      .where((c) =>
          !c.isGroup &&
          c.status == ConversationStatus.approved &&
          c.participantUids.contains(myUid) &&
          c.participantUids.contains(otherUid))
      .firstOrNull;
}

/// Farbwahl und Herausforderung senden. Rückgabe: true, wenn gesendet.
Future<bool> showChessChallengeSheet(
  BuildContext context,
  WidgetRef ref, {
  required String convId,
  required String opponentName,
}) async {
  final color = await showModalBottomSheet<String>(
    context: context,
    showDragHandle: true,
    builder: (ctx) {
      final l = AppLocalizations.of(ctx);
      return SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
              child: Text(l.chessChallengeTitle(opponentName),
                  style: Theme.of(ctx).textTheme.titleMedium),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
              child: Text(l.chessChooseColor,
                  style: Theme.of(ctx).textTheme.bodyMedium),
            ),
            ListTile(
              leading: const Icon(Icons.shuffle),
              title: Text(l.chessColorRandom),
              onTap: () => Navigator.pop(ctx, 'random'),
            ),
            ListTile(
              leading: const Icon(Icons.circle_outlined),
              title: Text(l.chessColorWhite),
              onTap: () => Navigator.pop(ctx, 'white'),
            ),
            ListTile(
              leading: const Icon(Icons.circle),
              title: Text(l.chessColorBlack),
              onTap: () => Navigator.pop(ctx, 'black'),
            ),
            const SizedBox(height: 8),
          ],
        ),
      );
    },
  );
  if (color == null || !context.mounted) return false;
  final l = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  try {
    await ref.read(chessServiceProvider).challenge(convId, color: color);
    messenger.showSnackBar(SnackBar(content: Text(l.chessChallengeSent)));
    return true;
  } catch (e) {
    if (context.mounted) showChessError(context, e);
    return false;
  }
}

