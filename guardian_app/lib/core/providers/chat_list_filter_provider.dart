import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Welche Chats die Chat-Übersicht einer Organisation zeigt.
enum ChatListFilter {
  /// Eigene Einzelchats.
  direct,

  /// Eigene Gruppenchats.
  group,

  /// Chats, die man als Guardian/Aufsicht mitliest (nur falls vorhanden).
  supervised,
}

/// Die tatsächlich gezeigte Auswahl. Ohne eigene Wahl ([chosen] == null) die
/// erste Art, die es gibt — sonst stünde man in einer Org mit nur
/// Gruppenchats zuerst vor einer leeren Liste. „Überwacht“ ohne überwachte
/// Chats hat kein Symbol und zählt deshalb wie keine Wahl.
ChatListFilter effectiveChatFilter(
  ChatListFilter? chosen, {
  required bool hasDirect,
  required bool hasGroup,
  required bool hasSupervised,
}) {
  if (chosen != null &&
      (chosen != ChatListFilter.supervised || hasSupervised)) {
    return chosen;
  }
  if (hasDirect) return ChatListFilter.direct;
  if (hasGroup) return ChatListFilter.group;
  if (hasSupervised) return ChatListFilter.supervised;
  return ChatListFilter.direct;
}

/// Gemerkte Auswahl je Organisation; `null` = noch nie gewählt.
/// Als Provider (nicht im Widget), weil in der geteilten Ansicht jede
/// Chat-Seite ihre eigene Org-Spalte baut.
class ChatListFilterNotifier extends AsyncNotifier<ChatListFilter?> {
  ChatListFilterNotifier(this.orgId);
  final String orgId;

  String get _key => 'chatListFilter_$orgId';

  @override
  Future<ChatListFilter?> build() async {
    final prefs = await SharedPreferences.getInstance();
    final value = prefs.getString(_key);
    return ChatListFilter.values.where((f) => f.name == value).firstOrNull;
  }

  Future<void> select(ChatListFilter filter) async {
    state = AsyncData(filter);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, filter.name);
  }
}

final chatListFilterProvider = AsyncNotifierProvider.family<
    ChatListFilterNotifier, ChatListFilter?, String>(ChatListFilterNotifier.new);
