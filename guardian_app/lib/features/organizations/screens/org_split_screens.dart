import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/layout/split_view.dart';
import '../../../core/widgets/chat_avatar.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/list_skeleton.dart';
import '../../../l10n/app_localizations.dart';
import '../../chat/providers/chat_provider.dart';
import '../../chat/screens/chat_screen.dart';
import 'organization_detail_screen.dart';

/// `/org/:orgId` — schmal nur die Organisation, breit links die
/// Organisation und rechts ein Hinweis, einen Chat zu wählen.
class OrgRouteScreen extends StatefulWidget {
  final String orgId;

  const OrgRouteScreen({super.key, required this.orgId});

  @override
  State<OrgRouteScreen> createState() => _OrgRouteScreenState();
}

class _OrgRouteScreenState extends State<OrgRouteScreen> {
  // GlobalKey: beim Drehen/Größerziehen über die Breakpoint-Grenze bleibt
  // der Zustand (Tab, Scroll-Position) der Organisation erhalten.
  final _orgKey = GlobalKey();

  @override
  Widget build(BuildContext context) {
    final org = OrganizationDetailScreen(key: _orgKey, orgId: widget.orgId);
    if (!isSplitView(context)) return org;
    return SplitView(
      list: PageStorage(bucket: orgPaneStorage(widget.orgId), child: org),
      detail: const _SelectChatHint(),
    );
  }
}

/// `/chat/:chatId` — schmal nur der Chat, breit links die Organisation des
/// Chats (mit hervorgehobenem Chat) und rechts der Chat.
class ChatRouteScreen extends ConsumerStatefulWidget {
  final String chatId;
  final String? title;
  final ChatAvatarData? avatar;

  /// Organisation aus der Chat-Liste; sonst aus dem Conversation-Doc.
  final String? orgId;

  const ChatRouteScreen({
    super.key,
    required this.chatId,
    this.title,
    this.avatar,
    this.orgId,
  });

  @override
  ConsumerState<ChatRouteScreen> createState() => _ChatRouteScreenState();
}

class _ChatRouteScreenState extends ConsumerState<ChatRouteScreen> {
  // Beim Wechsel schmal ↔ breit bleibt der Chat (Eingabe, Scroll-Position)
  // erhalten.
  final _chatKey = GlobalKey();
  final _orgKey = GlobalKey();

  @override
  Widget build(BuildContext context) {
    final split = isSplitView(context);
    final chat = ChatScreen(
      key: _chatKey,
      chatId: widget.chatId,
      partnerName: widget.title,
      initialAvatar: widget.avatar,
      embedded: split,
    );
    if (!split) return chat;

    final orgId =
        widget.orgId ??
        ref.watch(conversationProvider(widget.chatId)).value?.orgId;
    return SplitView(
      list: orgId == null
          ? const Scaffold(body: SafeArea(child: ListSkeleton()))
          : ChatSplitScope(
              selectedChatId: widget.chatId,
              child: PageStorage(
                bucket: orgPaneStorage(orgId),
                child: OrganizationDetailScreen(key: _orgKey, orgId: orgId),
              ),
            ),
      detail: chat,
    );
  }
}

class _SelectChatHint extends StatelessWidget {
  const _SelectChatHint();

  @override
  Widget build(BuildContext context) => Scaffold(
    body: EmptyState(
      icon: Icons.forum_outlined,
      message: AppLocalizations.of(context).selectChatHint,
    ),
  );
}
