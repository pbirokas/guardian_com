import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:guardian_app/l10n/app_localizations.dart';

import '../../../core/models/conversation.dart';
import '../../../core/models/message.dart';
import '../../../core/theme/app_theme.dart';
import '../../auth/providers/auth_provider.dart';
import '../../chat/providers/chat_provider.dart';
import '../chess_errors.dart';

/// Schlanker Chat unter dem Brett — derselbe Chat wie im Chats-Tab (gleiche
/// Nachrichten, gleiche Aufsicht). Nur Text; Bilder, Sprachnachrichten usw.
/// zeigt er als Platzhalter und verweist auf den vollständigen Chat.
///
/// Bewusst kein Umbau von `ChatScreen` (≈ 3700 Zeilen): Lesestatus, Antworten,
/// Reaktionen und Moderation bleiben dort.
class ChessChatPanel extends ConsumerStatefulWidget {
  const ChessChatPanel({
    super.key,
    required this.convId,
    required this.onOpenFullChat,
    this.expandedByDefault = false,
    this.collapsible = true,
  });

  final String convId;
  final VoidCallback onOpenFullChat;
  final bool expandedByDefault;

  /// false: immer offen und volle Höhe (breite Ansicht neben dem Brett).
  final bool collapsible;

  @override
  ConsumerState<ChessChatPanel> createState() => _ChessChatPanelState();
}

class _ChessChatPanelState extends ConsumerState<ChessChatPanel> {
  late bool _expanded = widget.expandedByDefault || !widget.collapsible;
  final _controller = TextEditingController();
  bool _sending = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final text = _controller.text.trim();
    if (text.isEmpty || _sending) return;
    final l = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.maybeOf(context);
    setState(() => _sending = true);
    try {
      await ref.read(chatServiceProvider).sendMessage(widget.convId, text);
      if (mounted) _controller.clear();
    } catch (e) {
      messenger?.showSnackBar(SnackBar(content: Text(l.errorMessage(e.toString()))));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final scheme = context.colors;
    // Nicht (mehr) genehmigter Chat: nur lesen — der Server ließe die
    // Nachricht ohnehin nicht zu, das Eingabefeld würde nur scheitern.
    final conv = ref.watch(conversationProvider(widget.convId)).value;
    final readOnly = conv != null && conv.status != ConversationStatus.approved;

    final header = InkWell(
      onTap: widget.collapsible ? () => setState(() => _expanded = !_expanded) : null,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
        child: Row(
          children: [
            const Icon(Icons.chat_bubble_outline, size: 18),
            const SizedBox(width: 8),
            Expanded(
              child: Text(l.chessChatTitle,
                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
            ),
            TextButton(
              onPressed: widget.onOpenFullChat,
              child: Text(l.chessOpenChat),
            ),
            if (widget.collapsible)
              Icon(_expanded ? Icons.expand_more : Icons.expand_less),
          ],
        ),
      ),
    );

    final body = Column(
      children: [
        Expanded(child: _MessageList(convId: widget.convId)),
        if (readOnly)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: Text(l.chessChatReadOnly,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant)),
          )
        else
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 8, 8),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _controller,
                  minLines: 1,
                  maxLines: 3,
                  maxLength: 4096,
                  textInputAction: TextInputAction.send,
                  onSubmitted: (_) => _send(),
                  decoration: InputDecoration(
                    hintText: l.chessChatHint,
                    counterText: '',
                    isDense: true,
                  ),
                ),
              ),
              IconButton(
                tooltip: l.chessSend,
                icon: const Icon(Icons.send),
                onPressed: _sending ? null : _send,
              ),
            ],
          ),
        ),
      ],
    );

    // Höhe ohne Tastatur rechnen, sonst läuft das Panel im Querformat mit
    // offener Tastatur über (die Brett-Spalte darüber schrumpft bis 0).
    final avail = MediaQuery.sizeOf(context).height -
        MediaQuery.viewInsetsOf(context).bottom;
    final bodyHeight = math.min(
        320.0, math.max(avail * 0.35, math.min(180.0, avail * 0.45)));

    if (!widget.collapsible) {
      return Column(children: [header, const Divider(height: 1), Expanded(child: body)]);
    }
    return Material(
      color: scheme.surfaceContainerLow,
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Divider(height: 1),
            header,
            AnimatedSize(
              duration: const Duration(milliseconds: 200),
              child: _expanded
                  ? SizedBox(
                      height: bodyHeight,
                      child: body,
                    )
                  : const SizedBox(width: double.infinity),
            ),
          ],
        ),
      ),
    );
  }
}

class _MessageList extends ConsumerWidget {
  const _MessageList({required this.convId});
  final String convId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final uid = ref.watch(authStateProvider).value?.uid ?? '';
    final messages =
        ref.watch(messagesProvider((convId: convId, limit: 30))).value;
    if (messages == null) {
      return const Center(child: CircularProgressIndicator());
    }
    final visible = messages.where((m) => !m.isArchived).toList();
    if (visible.isEmpty) {
      return Center(
        child: Text(l.chessChatEmpty,
            style: TextStyle(fontSize: 12, color: context.colors.onSurfaceVariant)),
      );
    }
    // messages sind neueste zuerst → reverse-Liste beginnt unten.
    return ListView.builder(
      reverse: true,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      itemCount: visible.length,
      itemBuilder: (context, i) => _Bubble(message: visible[i], isMe: visible[i].senderUid == uid),
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.message, required this.isMe});
  final Message message;
  final bool isMe;

  String _text(AppLocalizations l) {
    final m = message;
    if (m.type == 'system') {
      final actor = m.systemActorName ?? '';
      return switch (m.systemEvent) {
        'chessChallenge' => l.systemChessChallenge(actor),
        'chessResult' when actor.isNotEmpty =>
          l.systemChessWon(actor, chessEndReasonText(l, m.systemDetail)),
        'chessResult' => l.systemChessDraw(chessEndReasonText(l, m.systemDetail)),
        'memberAdded' => l.systemMemberAdded(m.systemTargetName ?? ''),
        'memberRemoved' => l.systemMemberRemoved(m.systemTargetName ?? ''),
        _ => m.systemTargetName ?? '',
      };
    }
    if (m.isDeleted) return l.chessChatDeleted;
    if (m.allImageUrls.isNotEmpty) return '📷 ${l.chessChatMedia}';
    if (m.audioUrl != null) return '🎤 ${l.chessChatMedia}';
    if (m.fileUrl != null) return '📎 ${m.fileName ?? l.chessChatMedia}';
    if (m.pollId != null) return '📊 ${l.chessChatMedia}';
    return m.text;
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final scheme = context.colors;
    if (message.type == 'system') {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Center(
          child: Text(_text(l),
              textAlign: TextAlign.center,
              style: TextStyle(
                  fontSize: 12,
                  fontStyle: FontStyle.italic,
                  color: scheme.onSurfaceVariant)),
        ),
      );
    }
    return Align(
      alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 2),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        constraints: const BoxConstraints(maxWidth: 320),
        decoration: BoxDecoration(
          color: isMe ? scheme.primaryContainer : scheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Text(_text(l),
            style: TextStyle(
                fontSize: 14,
                color: isMe ? scheme.onPrimaryContainer : scheme.onSurface)),
      ),
    );
  }
}
