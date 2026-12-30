import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/models/announcement.dart';
import '../../../core/models/conversation.dart';
import '../../../core/models/organization.dart';
import '../../chat/providers/chat_provider.dart';
import 'organizations_provider.dart';

/// Zeitpunkt des neuesten Eintrags: letzte Nachricht in einem genehmigten
/// Chat oder neuester Pinnwand-Beitrag. `null`, wenn es noch nichts gibt.
DateTime? latestOrgEntry(
    Iterable<Conversation> convs, Iterable<Announcement> announcements) {
  DateTime? latest;
  void consider(DateTime? t) {
    if (t != null && (latest == null || t.isAfter(latest!))) latest = t;
  }

  for (final c in convs) {
    if (c.status == ConversationStatus.approved) consider(c.lastMessageAt);
  }
  for (final a in announcements) {
    consider(a.createdAt);
  }
  return latest;
}

/// Org mit dem neuesten Eintrag zuerst; ohne Eintrag zählt das
/// Erstellungsdatum. Archivierte stehen immer am Ende.
List<Organization> sortOrgsByActivity(
    List<Organization> orgs, DateTime? Function(String orgId) latestEntry) {
  final at = {
    for (final o in orgs)
      o.id: (o.isArchived ? null : latestEntry(o.id)) ?? o.createdAt,
  };
  return [...orgs]..sort((a, b) {
      if (a.isArchived != b.isArchived) return a.isArchived ? 1 : -1;
      final byTime = at[b.id]!.compareTo(at[a.id]!);
      return byTime != 0 ? byTime : a.name.compareTo(b.name);
    });
}

/// Neuester Eintrag einer Org aus allen für mich sichtbaren Chats (dieselben
/// Streams wie der Ungelesen-Zähler) und der Pinnwand. `settled` ist false,
/// solange noch etwas zum ersten Mal lädt; Fehler gelten als geladen.
final orgLatestEntryProvider =
    Provider.family<({bool settled, DateTime? at}), String>((ref, orgId) {
  final own = ref.watch(orgConversationsProvider(orgId));
  final visible = ref.watch(adminConversationsProvider(orgId));
  final announcements = ref.watch(announcementsProvider(orgId));
  bool done(AsyncValue<Object?> v) => v.hasValue || v.hasError;
  return (
    settled: done(own) && done(visible) && done(announcements),
    at: latestOrgEntry(
      [...?own.value, ...?visible.value],
      announcements.value ?? const [],
    ),
  );
});
