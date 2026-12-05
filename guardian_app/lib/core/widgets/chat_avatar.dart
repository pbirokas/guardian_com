import 'package:flutter/material.dart';

import 'group_avatar.dart';
import 'user_avatar.dart';

/// Was ein Chat als Avatar zeigt: Gruppenbild oder Person (Foto/Initialen).
/// Reine Daten, damit die Chat-Liste sie beim Öffnen als Route-`extra`
/// mitgeben kann — der Chat zeigt den Avatar dann sofort, bevor sein
/// Conversation-Doc geladen ist (und der Hero-Übergang hat ein Ziel).
@immutable
class ChatAvatarData {
  final bool isGroup;

  /// Gruppenbild bzw. Profilfoto.
  final String? imageUrl;

  /// Initialen (nur Person).
  final String initials;

  /// uid der Person für die Initialen-Farbe (siehe [UserAvatar.colorKey]).
  final String? colorKey;

  const ChatAvatarData.group(this.imageUrl)
    : isGroup = true,
      initials = '',
      colorKey = null;

  const ChatAvatarData.person({
    this.imageUrl,
    required this.initials,
    this.colorKey,
  }) : isGroup = false;

  Map<String, Object?> toJson() => {
    'group': isGroup,
    'image': imageUrl,
    'initials': initials,
    'color': colorKey,
  };

  static ChatAvatarData? fromJson(Object? json) {
    if (json is! Map) return null;
    final image = json['image'] is String ? json['image'] as String : null;
    if (json['group'] == true) return ChatAvatarData.group(image);
    return ChatAvatarData.person(
      imageUrl: image,
      initials: json['initials'] is String ? json['initials'] as String : '',
      colorKey: json['color'] is String ? json['color'] as String : null,
    );
  }
}

/// Hero-Tag für den Avatar eines Chats: verbindet die Kachel in der
/// Chat-Liste mit der Kopfzeile des Chats. Pro Seite darf jeder Tag nur
/// einmal vorkommen — deshalb nur dort setzen, wo ein Chat garantiert nur
/// einmal gelistet ist.
String chatHeroTag(String convId) => 'chat-avatar-$convId';

/// Avatar eines Chats, optional als Hero ([heroTag]).
class ChatAvatar extends StatelessWidget {
  final ChatAvatarData data;
  final double radius;
  final String? heroTag;

  const ChatAvatar({
    super.key,
    required this.data,
    this.radius = 20,
    this.heroTag,
  });

  @override
  Widget build(BuildContext context) {
    final Widget avatar = data.isGroup
        ? GroupAvatar(imageUrl: data.imageUrl, radius: radius)
        : UserAvatar(
            photoUrl: data.imageUrl,
            fallbackText: data.initials,
            colorKey: data.colorKey,
            radius: radius,
          );
    if (heroTag == null) return avatar;
    // FittedBox: im Flug gibt der Hero feste Maße vor (Liste 40 px → Kopfzeile
    // 36 px); CircleAvatar hätte sonst immer seine eigene Größe.
    return Hero(
      tag: heroTag!,
      child: FittedBox(child: avatar),
    );
  }
}

/// `extra` der Route `/chat/:id`. JSON-fähig, damit GoRouter es im Web in
/// der Browser-History ablegen kann (sonst geht es bei Zurück/Vor verloren).
/// [orgId] erspart der geteilten Ansicht das Warten auf das Conversation-Doc.
Map<String, Object?> chatRouteExtra({
  required String title,
  ChatAvatarData? avatar,
  String? orgId,
}) => {
  'title': title,
  if (avatar != null) 'avatar': avatar.toJson(),
  'org': ?orgId,
};

/// Liest das `extra` von `/chat/:id` — ältere Aufrufer geben nur den Titel
/// als String mit.
({String? title, ChatAvatarData? avatar, String? orgId}) parseChatRouteExtra(
  Object? extra,
) {
  if (extra is String) return (title: extra, avatar: null, orgId: null);
  if (extra is Map) {
    final title = extra['title'];
    final org = extra['org'];
    return (
      title: title is String ? title : null,
      avatar: ChatAvatarData.fromJson(extra['avatar']),
      orgId: org is String ? org : null,
    );
  }
  return (title: null, avatar: null, orgId: null);
}
