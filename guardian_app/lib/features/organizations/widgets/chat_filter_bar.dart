import 'package:flutter/material.dart';
import 'package:guardian_app/l10n/app_localizations.dart';

import '../../../core/providers/chat_list_filter_provider.dart';
import '../../../core/theme/app_theme.dart';

/// Symbol-Leiste über der Chat-Liste: Einzelchats, Gruppenchats und – nur
/// falls vorhanden – überwachte Chats. Symbole mit ungelesenen Chats tragen
/// ein Badge.
class ChatFilterBar extends StatelessWidget {
  const ChatFilterBar({
    super.key,
    required this.selected,
    required this.onSelected,
    required this.unreadDirect,
    required this.unreadGroup,
    required this.unreadSupervised,
    required this.showSupervised,
  });

  final ChatListFilter selected;
  final ValueChanged<ChatListFilter> onSelected;
  final int unreadDirect;
  final int unreadGroup;
  final int unreadSupervised;
  final bool showSupervised;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: SegmentedButton<ChatListFilter>(
        showSelectedIcon: false,
        expandedInsets: EdgeInsets.zero,
        segments: [
          ButtonSegment(
            value: ChatListFilter.direct,
            tooltip: l.sectionDirectChats,
            icon: _icon(context, Icons.person_outline, unreadDirect),
          ),
          ButtonSegment(
            value: ChatListFilter.group,
            tooltip: l.sectionGroups,
            icon: _icon(context, Icons.groups_outlined, unreadGroup),
          ),
          if (showSupervised)
            ButtonSegment(
              value: ChatListFilter.supervised,
              tooltip: l.sectionMonitoredChats,
              // Nur ein Punkt statt einer Zahl: überwachte Chats öffnet man
              // oft nie, die Zahl würde nur immer weiter wachsen.
              icon: _icon(context, Icons.visibility_outlined, unreadSupervised,
                  dotOnly: true),
            ),
        ],
        selected: {selected},
        onSelectionChanged: (s) => onSelected(s.first),
      ),
    );
  }

  Widget _icon(BuildContext context, IconData icon, int unread,
          {bool dotOnly = false}) =>
      Badge(
        isLabelVisible: unread > 0,
        smallSize: 10,
        // Weiter außen als üblich, damit das Symbol erkennbar bleibt.
        offset: dotOnly ? const Offset(4, -2) : const Offset(12, -4),
        backgroundColor: context.colors.primary,
        textColor: context.colors.onPrimary,
        label: dotOnly ? null : Text('$unread'),
        child: Icon(icon, size: 24),
      );
}
