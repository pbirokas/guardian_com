import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:guardian_app/l10n/app_localizations.dart';

import '../../../core/models/app_user.dart';
import '../../../core/models/conversation.dart';
import '../../../core/models/org_member.dart';
import '../../../core/models/organization.dart';
import '../../../core/utils/initials.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/list_skeleton.dart';
import '../../../core/widgets/user_avatar.dart';
import '../../chat/providers/chat_provider.dart';
import '../../organizations/providers/organizations_provider.dart';
import 'chess_challenge_sheet.dart';

/// Was vor der Partie mit einem Mitglied noch fehlt.
enum ChessInviteState {
  /// Freigegebener 1:1-Chat (oder ich darf ihn sofort anlegen).
  ready,

  /// Der 1:1-Chat wartet auf Freigabe.
  pending,

  /// Erst muss ein Chat angefragt werden.
  needsChat,
}

/// Darf [me] mit [other] ohne Anfrage einen Chat starten? Wie „Chat starten“
/// im Mitglieder-Tab: Aufsicht und Guardians des Gegenübers (der Server prüft
/// die Rolle).
bool canStartChatDirectly(Organization org, OrgMember? me, OrgMember other) =>
    me != null &&
    (org.adminUid == me.uid ||
        me.role == OrgRole.moderator ||
        other.guardianUids.contains(me.uid));

/// Einladbare Mitglieder: aktiv, ohne mich selbst — zuerst, mit wem es sofort
/// losgehen kann, dann alphabetisch.
List<({OrgMember member, ChessInviteState state})> chessInviteCandidates({
  required Organization org,
  required List<OrgMember> members,
  required List<Conversation> conversations,
  required String myUid,
}) {
  final me = members.where((m) => m.uid == myUid).firstOrNull;
  ChessInviteState stateOf(OrgMember m) {
    if (approvedDirectChat(conversations, myUid, m.uid) != null) {
      return ChessInviteState.ready;
    }
    if (pendingDirectChat(conversations, myUid, m.uid) != null) {
      return ChessInviteState.pending;
    }
    return canStartChatDirectly(org, me, m)
        ? ChessInviteState.ready
        : ChessInviteState.needsChat;
  }

  return [
    for (final m in members)
      if (m.uid != myUid && m.status == MemberStatus.active)
        (member: m, state: stateOf(m)),
  ]..sort((a, b) {
      final byState = a.state.index.compareTo(b.state.index);
      if (byState != 0) return byState;
      return a.member.displayName
          .toLowerCase()
          .compareTo(b.member.displayName.toLowerCase());
    });
}

/// „Zum Spiel einladen“ im Schach-Tab: Mitglied auswählen, danach derselbe
/// Ablauf wie „Schach herausfordern“ im Mitglieder-Tab ([challengeMember]).
Future<void> inviteToChess(
  BuildContext context,
  WidgetRef ref, {
  required Organization org,
  required String myUid,
}) async {
  final opponent = await showModalBottomSheet<OrgMember>(
    context: context,
    isScrollControlled: true,
    builder: (_) => _InviteSheet(org: org, myUid: myUid),
  );
  if (opponent == null || !context.mounted) return;
  final me = ref
      .read(orgMembersProvider(org.id))
      .value
      ?.where((m) => m.uid == myUid)
      .firstOrNull;
  await challengeMember(
    context,
    ref,
    orgId: org.id,
    myUid: myUid,
    opponentUid: opponent.uid,
    opponentName: opponent.displayName,
    canStartChatDirectly: canStartChatDirectly(org, me, opponent),
  );
}

class _InviteSheet extends ConsumerWidget {
  const _InviteSheet({required this.org, required this.myUid});
  final Organization org;
  final String myUid;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final members = ref.watch(orgMembersProvider(org.id));
    final convs = ref.watch(orgConversationsProvider(org.id));

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.6,
      minChildSize: 0.3,
      maxChildSize: 0.9,
      builder: (context, controller) {
        final Widget list;
        final error = members.error ?? convs.error;
        // Erst mit Mitgliedern UND Chats auswählbar: sonst böte die App bei
        // vorhandenem Chat fälschlich eine Chat-Anfrage an.
        if (members.hasValue && convs.hasValue) {
          final candidates = chessInviteCandidates(
            org: org,
            members: members.requireValue,
            conversations: convs.requireValue,
            myUid: myUid,
          );
          list = candidates.isEmpty
              ? EmptyState(
                  icon: Icons.people_outline, message: l.chessInviteEmpty)
              : ListView.builder(
                  controller: controller,
                  padding: EdgeInsets.only(
                      bottom: 16 + MediaQuery.paddingOf(context).bottom),
                  itemCount: candidates.length,
                  itemBuilder: (context, i) => _tile(context, l, candidates[i]),
                );
        } else if (error != null) {
          list = EmptyState(
              icon: Icons.error_outline, message: l.errorMessage('$error'));
        } else {
          list = const ListSkeleton();
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
              child: Text(l.chessInviteTitle,
                  style: Theme.of(context).textTheme.titleMedium),
            ),
            Expanded(child: list),
          ],
        );
      },
    );
  }

  Widget _tile(BuildContext context, AppLocalizations l,
      ({OrgMember member, ChessInviteState state}) c) {
    final hint = switch (c.state) {
      ChessInviteState.ready => null,
      ChessInviteState.pending => l.chessChatPendingTitle,
      ChessInviteState.needsChat => l.chessInviteNeedsChat,
    };
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 24),
      leading: UserAvatar(
        photoUrl: c.member.photoUrl,
        fallbackText: initialsFor(c.member.displayName),
        colorKey: c.member.uid,
      ),
      title: Text(c.member.displayName),
      subtitle: hint == null ? null : Text(hint),
      onTap: () => Navigator.pop(context, c.member),
    );
  }
}
