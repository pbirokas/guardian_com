import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:guardian_app/core/models/announcement.dart';
import 'package:guardian_app/core/models/app_user.dart';
import 'package:guardian_app/core/models/conversation.dart';
import 'package:guardian_app/core/models/org_member.dart';
import 'package:guardian_app/core/models/organization.dart';
import 'package:guardian_app/core/providers/chat_list_filter_provider.dart';
import 'package:guardian_app/core/theme/app_theme.dart';
import 'package:guardian_app/features/chess/screens/chess_invite_sheet.dart';
import 'package:guardian_app/features/organizations/providers/org_activity_provider.dart';
import 'package:guardian_app/features/organizations/widgets/chat_filter_bar.dart';
import 'package:guardian_app/l10n/app_localizations.dart';

Organization _org(String id, DateTime created, {bool archived = false}) =>
    Organization(
      id: id,
      name: id,
      adminUid: 'admin',
      tag: OrgTag.freunde,
      memberUids: const [],
      createdAt: created,
      isArchived: archived,
    );

Conversation _conv(List<String> uids,
        {ConversationStatus status = ConversationStatus.approved,
        DateTime? last}) =>
    Conversation(
      id: uids.join('-'),
      orgId: 'o',
      orgAdminUid: 'admin',
      participantUids: uids,
      requestedBy: uids.first,
      status: status,
      createdAt: DateTime(2026),
      lastMessageAt: last,
    );

OrgMember _member(String uid,
        {OrgRole role = OrgRole.member,
        MemberStatus status = MemberStatus.active,
        List<String> guardians = const []}) =>
    OrgMember(
      uid: uid,
      displayName: uid,
      email: '',
      role: role,
      joinedAt: DateTime(2026),
      status: status,
      guardianUids: guardians,
    );

void main() {
  group('Org-Liste nach neuestem Eintrag', () {
    test('neuester Eintrag aus Chats und Pinnwand, nur genehmigte Chats', () {
      final post = Announcement(
          id: 'a',
          title: '',
          content: '',
          authorUid: 'x',
          authorName: 'x',
          createdAt: DateTime(2026, 5));
      final chat = _conv(['me', 'x'], last: DateTime(2026, 3));
      final archived = _conv(['me', 'y'],
          status: ConversationStatus.archived, last: DateTime(2026, 9));
      expect(latestOrgEntry([], []), isNull);
      expect(latestOrgEntry([chat, archived], []), DateTime(2026, 3));
      expect(latestOrgEntry([chat], [post]), DateTime(2026, 5));
    });

    test('neueste zuerst, ohne Eintrag zählt das Anlegen, Archiv am Ende', () {
      final orgs = [
        _org('alt', DateTime(2025)),
        _org('archiv', DateTime(2026, 12), archived: true),
        _org('neu-angelegt', DateTime(2026, 6)),
        _org('aktiv', DateTime(2024)),
      ];
      final sorted = sortOrgsByActivity(
          orgs, (id) => id == 'aktiv' ? DateTime(2026, 7) : null);
      expect(sorted.map((o) => o.id),
          ['aktiv', 'neu-angelegt', 'alt', 'archiv']);
    });
  });

  group('Chat-Filter', () {
    test('ohne Wahl die erste vorhandene Art, eigene Wahl bleibt', () {
      ChatListFilter f(ChatListFilter? c, bool d, bool g, bool s) =>
          effectiveChatFilter(c, hasDirect: d, hasGroup: g, hasSupervised: s);
      expect(f(null, true, true, true), ChatListFilter.direct);
      expect(f(null, false, true, true), ChatListFilter.group);
      expect(f(null, false, false, true), ChatListFilter.supervised);
      expect(f(null, false, false, false), ChatListFilter.direct);
      expect(f(ChatListFilter.group, true, false, false), ChatListFilter.group);
      expect(f(ChatListFilter.supervised, false, true, false),
          ChatListFilter.group);
    });

    Future<void> pump(WidgetTester tester,
            {required bool supervised,
            ValueChanged<ChatListFilter>? onSelected}) =>
        tester.pumpWidget(MaterialApp(
          theme: AppTheme.light(),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('de'),
          home: Scaffold(
            body: ChatFilterBar(
              selected: ChatListFilter.direct,
              onSelected: onSelected ?? (_) {},
              unreadDirect: 0,
              unreadGroup: 3,
              unreadSupervised: 2,
              showSupervised: supervised,
            ),
          ),
        ));

    testWidgets('Zahl an Gruppen, Punkt ohne Zahl an überwachten Chats',
        (tester) async {
      await pump(tester, supervised: true);
      expect(find.text('3'), findsOneWidget);
      expect(find.text('0'), findsNothing);
      expect(find.text('2'), findsNothing);
      final badge = tester.widget<Badge>(find.ancestor(
          of: find.byIcon(Icons.visibility_outlined),
          matching: find.byType(Badge)));
      expect(badge.isLabelVisible, isTrue);
    });

    testWidgets('ohne überwachte Chats nur zwei Symbole, Antippen wählt',
        (tester) async {
      ChatListFilter? picked;
      await pump(tester, supervised: false, onSelected: (f) => picked = f);
      expect(find.byIcon(Icons.visibility_outlined), findsNothing);
      await tester.tap(find.byIcon(Icons.groups_outlined));
      expect(picked, ChatListFilter.group);
    });
  });

  test('Schach-Einladung: spielbereite Mitglieder zuerst, ich selbst nicht', () {
    final members = [
      _member('me'),
      _member('anna'),
      _member('ben'),
      _member('carl'),
      _member('kind', role: OrgRole.child, guardians: ['me']),
      _member('offen', status: MemberStatus.pending),
    ];
    final list = chessInviteCandidates(
      org: _org('o', DateTime(2026)),
      members: members,
      conversations: [
        _conv(['me', 'carl']),
        _conv(['ben', 'me'], status: ConversationStatus.pending),
      ],
      myUid: 'me',
    );
    expect(list.map((c) => (c.member.uid, c.state)), [
      ('carl', ChessInviteState.ready),
      ('kind', ChessInviteState.ready),
      ('ben', ChessInviteState.pending),
      ('anna', ChessInviteState.needsChat),
    ]);
  });
}
