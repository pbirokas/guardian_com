import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:guardian_app/l10n/app_localizations.dart';

import '../../../core/models/conversation.dart';
import '../../chat/providers/chat_provider.dart';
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

/// Direktchat zwischen mir und [otherUid], der gerade auf Freigabe wartet.
Conversation? pendingDirectChat(
    List<Conversation> conversations, String myUid, String otherUid) {
  return conversations
      .where((c) =>
          !c.isGroup &&
          c.status == ConversationStatus.pending &&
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
  final color = await _pickColor(context, opponentName);
  if (color == null || !context.mounted) return false;
  return _sendChallenge(context, ref, color, () async => convId);
}

/// Herausfordern aus der Mitgliederliste — auch ohne bestehenden Chat.
///
/// Schach geht nur zwischen Partnern eines freigegebenen 1:1-Chats (der
/// Server prüft das). Fehlt der Chat, wird er angelegt: Aufsicht und
/// Guardians des Gegenübers bekommen ihn sofort freigegeben (wie „Chat
/// starten“), alle anderen schicken eine Chat-Anfrage und können nach der
/// Freigabe herausfordern. Ein Chat, der auf Freigabe wartet, wird erklärt
/// statt die Option still auszublenden.
Future<void> challengeMember(
  BuildContext context,
  WidgetRef ref, {
  required String orgId,
  required String myUid,
  required String opponentUid,
  required String opponentName,
  required bool canStartChatDirectly,
}) async {
  final l = AppLocalizations.of(context);
  final convs = ref.read(orgConversationsProvider(orgId)).value ??
      const <Conversation>[];
  final approved = approvedDirectChat(convs, myUid, opponentUid);
  if (approved != null) {
    await showChessChallengeSheet(context, ref,
        convId: approved.id, opponentName: opponentName);
    return;
  }
  if (pendingDirectChat(convs, myUid, opponentUid) != null) {
    await _info(context, l.chessChatPendingTitle,
        l.chessChatPendingBody(opponentName));
    return;
  }

  if (canStartChatDirectly) {
    // Farbe zuerst wählen: bricht man ab, entsteht kein leerer Chat.
    final color = await _pickColor(context, opponentName);
    if (color == null || !context.mounted) return;
    await _sendChallenge(context, ref, color, () async {
      final conv = await ref
          .read(chatServiceProvider)
          .createApprovedConversation(orgId, opponentUid);
      // createDirect liefert einen vorhandenen (z. B. archivierten) Chat
      // unverändert zurück.
      if (conv.status != ConversationStatus.approved) {
        throw _ChatNotApproved(opponentName);
      }
      ref.invalidate(orgConversationsProvider(orgId));
      return conv.id;
    });
    return;
  }

  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) {
      final ld = AppLocalizations.of(ctx);
      return AlertDialog(
        title: Text(ld.chessNeedsChatTitle),
        content: Text(ld.chessNeedsChatBody(opponentName)),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(ld.cancel)),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(ld.chessNeedsChatButton)),
        ],
      );
    },
  );
  if (ok != true || !context.mounted) return;
  final messenger = ScaffoldMessenger.of(context);
  try {
    await ref.read(chatServiceProvider).requestConversation(orgId, opponentUid);
    ref.invalidate(orgConversationsProvider(orgId));
    ref.invalidate(pendingRequestsProvider(orgId));
    messenger.showSnackBar(
        SnackBar(content: Text(l.chessChatRequested(opponentName))));
  } catch (e) {
    messenger.showSnackBar(SnackBar(content: Text(l.errorMessage('$e'))));
  }
}

class _ChatNotApproved implements Exception {
  const _ChatNotApproved(this.name);
  final String name;
}

Future<void> _info(BuildContext context, String title, String body) =>
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          FilledButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(AppLocalizations.of(ctx).close)),
        ],
      ),
    );

Future<bool> _sendChallenge(BuildContext context, WidgetRef ref, String color,
    Future<String> Function() convId) async {
  final l = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  // Fehler beim Anlegen des Chats kommen von `conversation-action`, nicht von
  // `chess-action` — nicht als „Partie nicht verfügbar“ anzeigen
  // (Release-Review 338).
  final String id;
  try {
    id = await convId();
  } on _ChatNotApproved catch (e) {
    messenger.showSnackBar(
        SnackBar(content: Text(l.chessChatNotApproved(e.name))));
    return false;
  } catch (e) {
    messenger.showSnackBar(SnackBar(content: Text(l.errorMessage('$e'))));
    return false;
  }
  try {
    await ref.read(chessServiceProvider).challenge(id, color: color);
    messenger.showSnackBar(SnackBar(content: Text(l.chessChallengeSent)));
    return true;
  } catch (e) {
    messenger.showSnackBar(SnackBar(content: Text(chessErrorText(l, e))));
    return false;
  }
}

Future<String?> _pickColor(BuildContext context, String opponentName) {
  return showModalBottomSheet<String>(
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
}

