import 'dart:async';
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';
import 'package:emoji_picker_flutter/emoji_picker_flutter.dart';
import '../../../core/utils/report_errors.dart';
import '../../../core/media/media_access.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import '../../auth/providers/auth_provider.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show ScrollDirection;
import 'package:flutter/services.dart' show BrowserContextMenu, Clipboard, ClipboardData, HapticFeedback, KeyboardInsertedContent;
import 'package:guardian_app/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/utils/export_file.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:file_picker/file_picker.dart';
import 'package:record/record.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/models/conversation.dart';
import '../../../core/models/message.dart';
import '../../../core/widgets/help_sheet.dart';
import '../../../core/providers/chat_font_size_provider.dart';
import '../../../core/models/app_user.dart';
import '../../../core/models/org_member.dart';
import '../../../core/models/scheduled_message.dart';
import '../../../core/dialogs/edit_group_dialog.dart';
import '../../../core/providers/share_provider.dart';
import '../../../core/appwrite_client.dart';
import '../../../core/router/app_router.dart';
import '../../../core/router/chat_navigation.dart';
import '../../../core/widgets/user_avatar.dart';
import '../../../core/utils/initials.dart';
import '../../../core/utils/launch_url.dart';
import '../widgets/message_menu.dart';
import '../widgets/reaction_details_sheet.dart';
import '../../../features/organizations/providers/organizations_provider.dart';
import '../../../core/services/chat_service.dart';
import '../providers/chat_provider.dart';
import '../../chess/chess_errors.dart' show chessEndReasonText;
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/list_skeleton.dart';
import '../../../core/widgets/chat_avatar.dart';
import '../../../core/widgets/motion.dart';

class ChatScreen extends ConsumerStatefulWidget {
  final String chatId;
  final String? partnerName;

  /// Avatar aus der Chat-Liste (Route-`extra`): sofort sichtbar und Ziel des
  /// Hero-Übergangs, bis das Conversation-Doc geladen ist.
  final ChatAvatarData? initialAvatar;

  /// Rechts neben der Organisation (geteilte Ansicht): kein Zurück-Pfeil
  /// (die linke Spalte navigiert) und kein Hero-Flug.
  final bool embedded;

  const ChatScreen({
    super.key,
    required this.chatId,
    this.partnerName,
    this.initialAvatar,
    this.embedded = false,
  });

  @override
  ConsumerState<ChatScreen> createState() => _ChatScreenState();
}

/// Im Web öffnet ein Rechtsklick auf eine Nachricht unser Menü — ohne das
/// hier zusätzlich das Kontextmenü des Browsers darüber. Gezählt, weil
/// (gestapelt oder beim Chat-Wechsel) kurz zwei Chat-Seiten leben.
abstract final class _BrowserMenuGuard {
  static int _count = 0;

  static void acquire() {
    if (!kIsWeb || _count++ > 0) return;
    BrowserContextMenu.disableContextMenu();
  }

  static void release() {
    if (!kIsWeb || _count == 0 || --_count > 0) return;
    BrowserContextMenu.enableContextMenu();
  }
}

class _ChatScreenState extends ConsumerState<ChatScreen> {
  final _controller = TextEditingController();
  final _scrollController = ScrollController();
  int _limit = 30;
  bool _loadingMore = false;
  bool _pickingImage = false;
  int _knownMessageCount = 0;
  bool _atBottom = true;
  bool _mayHaveMore = true; // false sobald Appwrite weniger als _limit zurückgibt
  // Scroll-Position vor dem Batch-Laden gespeichert (in _onScroll)
  double? _batchSavedPixels;
  double? _batchSavedMax;
  Message? _replyingTo;

  // ── Geplante Nachrichten ───────────────────────────────────────────────────
  Timer? _scheduleTimer;
  late ChatService _chatService;

  // ── Debounce-Timer ────────────────────────────────────────────────────────
  Timer? _markReadTimer;
  Timer? _refreshTimer;

  // Schutz gegen mark-as-read-Stürme: nicht parallel aufrufen, und nach
  // wiederholtem Fehlschlag mit wachsendem Backoff pausieren (statt bei jedem
  // Realtime-Event neu nachzufeuern).
  bool _markReadInFlight = false;
  int _markReadFailures = 0;
  DateTime? _markReadRetryAfter;

  // Router merken, um zu erkennen, ob dieser Chat die oberste Seite ist —
  // eine verdeckte Chat-Seite darf nichts als gelesen markieren.
  late final GoRouter _router;

  // ── Tipp-Indikator ────────────────────────────────────────────────────────
  Timer? _typingTimer;
  bool _isTyping = false;

  // ── Suche ──────────────────────────────────────────────────────────────────
  bool _isSearching = false;
  String _searchQuery = '';
  final _searchController = TextEditingController();

  // ── Emoji picker ───────────────────────────────────────────────────────────
  bool _showEmojiPicker = false;
  final _inputFocusNode = FocusNode();

  // ── Voice recording ────────────────────────────────────────────────────────
  final _recorder = AudioRecorder();
  bool _isRecording = false;
  Duration _recordingDuration = Duration.zero;
  Timer? _recordingTimer;

  @override
  void initState() {
    super.initState();
    _chatService = ref.read(chatServiceProvider);
    _router = ref.read(routerProvider);
    _BrowserMenuGuard.acquire();
    _router.routerDelegate.addListener(_onRouteChanged);
    _markRead();
    _scrollController.addListener(_onScroll);
    _controller.addListener(_onTextChanged);
    _inputFocusNode.addListener(() {
      if (_inputFocusNode.hasFocus && _showEmojiPicker) {
        setState(() => _showEmojiPicker = false);
      }
    });
    // Jede Minute prüfen ob eine geplante Nachricht fällig ist
    _scheduleTimer = Timer.periodic(
      const Duration(minutes: 1),
      (_) => _checkScheduledMessages(),
    );
  }

  void _toggleEmojiPicker() {
    if (_showEmojiPicker) {
      FocusScope.of(context).requestFocus(_inputFocusNode);
      setState(() => _showEmojiPicker = false);
    } else {
      FocusScope.of(context).unfocus();
      setState(() => _showEmojiPicker = true);
    }
  }

  Future<void> _onKeyboardContentInserted(KeyboardInsertedContent content) async {
    const supportedTypes = {
      'image/gif', 'image/jpeg', 'image/jpg', 'image/png', 'image/webp'
    };
    if (!supportedTypes.contains(content.mimeType.toLowerCase())) return;
    try {
      Uint8List? bytes = content.data;
      if (bytes == null && content.uri.isNotEmpty) {
        bytes = await ref.read(shareServiceProvider).readUri(content.uri);
      }
      if (bytes == null || !mounted) return;
      await ref.read(chatServiceProvider).sendImage(
            widget.chatId,
            bytes,
            mimeType: content.mimeType,
          );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString()), backgroundColor: context.colors.error),
        );
      }
    }
  }

  void _onTextChanged() {
    if (!_isParticipant) return;
    if (_controller.text.trim().isNotEmpty) {
      if (!_isTyping) {
        _isTyping = true;
        _chatService.setTyping(widget.chatId, true).catchError((_) {});
      }
      _typingTimer?.cancel();
      _typingTimer = Timer(const Duration(seconds: 4), () {
        _isTyping = false;
        _chatService.setTyping(widget.chatId, false).catchError((_) {});
      });
    } else if (_isTyping) {
      _typingTimer?.cancel();
      _isTyping = false;
      _chatService.setTyping(widget.chatId, false).catchError((_) {});
    }
  }

  Future<void> _setReaction(Message msg, String? emoji) async {
    try {
      await ref.read(chatServiceProvider).setReaction(widget.chatId, msg.id, emoji);
    } catch (_) {}
  }

  void _onScroll() {
    final pos = _scrollController.position;
    // Mit reverse:true ist pixels=0 unten (neueste Nachrichten).
    _atBottom = pos.pixels <= 150;

    // Nur laden wenn der User aktiv nach oben scrollt (hohe Pixel-Werte) —
    // nicht beim Rückprall (ScrollDirection.reverse) nach einem Overscroll.
    if (pos.pixels >= pos.maxScrollExtent - 80 &&
        pos.maxScrollExtent > 0 &&
        pos.userScrollDirection != ScrollDirection.reverse &&
        !_loadingMore &&
        _knownMessageCount > 0 &&
        _mayHaveMore) {
      _batchSavedPixels = pos.pixels;
      _batchSavedMax    = pos.maxScrollExtent;
      setState(() {
        _loadingMore = true;
        _limit += 30;
      });
      Future.delayed(const Duration(milliseconds: 500), () {
        if (mounted) {
          setState(() => _loadingMore = false);
          _batchSavedPixels = null;
          _batchSavedMax    = null;
        }
      });
    }
  }

  bool get _isParticipant {
    final uid = ref.read(authStateProvider).value?.uid;
    if (uid == null) return false;
    final conv = ref.read(conversationProvider(widget.chatId)).value;
    return conv != null && conv.participantUids.contains(uid);
  }

  /// Ist dieser Chat gerade die oberste Seite? Liegt ein anderer Chat oder ein
  /// anderer Screen darüber, ist der Nutzer nicht hier — dann nicht als gelesen
  /// markieren. (Dialoge/Bottom-Sheets ändern die Location nicht und zählen
  /// daher nicht als „verdeckt".)
  ///
  /// Nicht `routerDelegate.currentConfiguration.uri` verwenden: das bleibt bei
  /// per `context.push` geöffneten Chats auf `/org/…` stehen → der Chat galt nie
  /// als oberste Seite und mark-as-read lief nie (App 2.0.0, Fix 2026-11-25).
  bool get _isTopChat {
    final path = currentTopPath(_router);
    if (path.isEmpty) return true; // Router noch nicht bereit.
    return chatIdFromPath(path) == widget.chatId;
  }

  // Wird dieser Chat wieder die oberste Seite (z. B. Zurück aus dem Profil),
  // das zwischenzeitlich Verpasste als gelesen markieren.
  void _onRouteChanged() {
    if (!mounted || !_isTopChat) return;
    final uid = ref.read(authStateProvider).value?.uid;
    final conv = ref.read(conversationProvider(widget.chatId)).value;
    final receipts = ref.read(myReadReceiptsProvider).value ?? {};
    if (uid != null && conv != null && conv.hasUnreadWith(uid, receipts)) {
      _markRead();
    }
  }

  void _markRead() {
    _markReadTimer?.cancel();
    _markReadTimer = Timer(const Duration(milliseconds: 500), _doMarkRead);
  }

  Future<void> _doMarkRead() async {
    // In-Flight-Guard: keinen zweiten Aufruf starten während einer läuft.
    if (!mounted || _markReadInFlight || !_isTopChat) return;
    // Backoff: nach wiederholtem Fehlschlag pausieren, statt bei jedem
    // Realtime-Event neu nachzufeuern (verhindert mark-as-read-Stürme).
    if (_markReadRetryAfter != null &&
        DateTime.now().isBefore(_markReadRetryAfter!)) {
      return;
    }

    final conv = ref.read(conversationProvider(widget.chatId)).value;
    if (conv == null) return;
    // Falls lastMessageAt von einem Gerät mit vorgestellter Uhr stammt,
    // setzen wir readAt auf max(now, lastMessageAt) damit hasUnread() false wird.
    final now = DateTime.now().toUtc();
    final readAt = conv.lastMessageAt != null && conv.lastMessageAt!.isAfter(now)
        ? conv.lastMessageAt!
        : now;

    _markReadInFlight = true;
    try {
      await _chatService.markAsRead(widget.chatId, readAt: readAt);
      _markReadFailures = 0;
      _markReadRetryAfter = null;
    } catch (_) {
      // 5s → 10s → 20s → 40s → max 60s
      _markReadFailures++;
      final shift = (_markReadFailures - 1).clamp(0, 4); // Exponent deckeln
      final backoffSec = (5 << shift).clamp(5, 60).toInt();
      _markReadRetryAfter = DateTime.now().add(Duration(seconds: backoffSec));
    } finally {
      _markReadInFlight = false;
    }
  }

  Future<void> _showEditGroupDialog(Conversation conv) =>
      showEditGroupDialog(context: context, ref: ref, conv: conv);

  Future<void> _showRenameDialog(Conversation conv) async {
    final l = AppLocalizations.of(context);
    final controller = TextEditingController(
      text: conv.personalNames[ref.read(authStateProvider).value?.uid ?? ''] ?? '',
    );
    try {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(l.personalChatName),
          content: TextField(
            controller: controller,
            autofocus: true,
            maxLength: 40,
            decoration: InputDecoration(hintText: l.personalNameHint),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(l.cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(l.save),
            ),
          ],
        ),
      );
      if (confirmed != true) return;
      await ref.read(chatServiceProvider).setPersonalName(conv.id, controller.text);
    } finally {
      controller.dispose();
    }
  }

  @override
  void dispose() {
    _BrowserMenuGuard.release();
    _controller.removeListener(_onTextChanged);
    _typingTimer?.cancel();
    if (_isTyping) {
      _chatService.setTyping(widget.chatId, false).catchError((_) {});
    }
    _controller.dispose();
    _scrollController.dispose();
    _searchController.dispose();
    _inputFocusNode.dispose();
    _scheduleTimer?.cancel();
    _recordingTimer?.cancel();
    _markReadTimer?.cancel();
    _router.routerDelegate.removeListener(_onRouteChanged);
    _refreshTimer?.cancel();
    _recorder.dispose();
    super.dispose();
  }

  Future<void> _checkScheduledMessages() async {
    if (!mounted) return;
    final now = DateTime.now();
    try {
      final snapshot = await _chatService.watchScheduledMessages(widget.chatId).first;
      if (!mounted) return;
      for (final sm in snapshot) {
        if (sm.scheduledFor.isBefore(now) || sm.scheduledFor.isAtSameMomentAs(now)) {
          await _chatService.sendScheduledMessage(sm);
        }
      }
    } catch (_) {}
  }

  Future<void> _showScheduleDialog() async {
    final l = AppLocalizations.of(context);
    final text = _controller.text.trim();

    // Datum wählen
    final date = await showDatePicker(
      context: context,
      initialDate: DateTime.now().add(const Duration(hours: 1)),
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (date == null || !mounted) return;

    // Uhrzeit wählen
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(
          DateTime.now().add(const Duration(hours: 1))),
    );
    if (time == null || !mounted) return;

    final scheduledFor = DateTime(
        date.year, date.month, date.day, time.hour, time.minute);

    if (scheduledFor.isBefore(DateTime.now())) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l.scheduleFor)),
      );
      return;
    }

    // Text aus Eingabefeld oder eigenen eingeben
    final textToSchedule = text.isNotEmpty ? text : await _askScheduleText();
    if (textToSchedule == null || textToSchedule.isEmpty || !mounted) return;

    try {
      await ref.read(chatServiceProvider)
          .scheduleMessage(widget.chatId, textToSchedule, scheduledFor);
      if (text.isNotEmpty) _controller.clear();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(l.scheduledAt(_formatScheduledTime(scheduledFor))),
        ));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l.errorMessage(e.toString()))),
        );
      }
    }
  }

  Future<String?> _askScheduleText() async {
    final ctrl = TextEditingController();
    final l = AppLocalizations.of(context);
    return showDialog<String>(
      context: context,
      builder: (ctx) {
        final ld = AppLocalizations.of(ctx);
        return AlertDialog(
          title: Text(ld.scheduleMessage),
          content: TextField(
            controller: ctrl,
            autofocus: true,
            maxLines: null,
            maxLength: 2000,
            decoration: InputDecoration(
              hintText: l.messageHint,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(ld.cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
              child: Text(ld.create),
            ),
          ],
        );
      },
    );
  }

  String _formatScheduledTime(DateTime dt) {
    final d = '${dt.day.toString().padLeft(2, '0')}.${dt.month.toString().padLeft(2, '0')}.${dt.year}';
    final t = '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
    return '$d $t';
  }

  // ── Voice recording methods ────────────────────────────────────────────────

  Future<void> _startRecording() async {
    final l = AppLocalizations.of(context);
    final hasPermission = await _recorder.hasPermission();
    if (!hasPermission) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l.microphoneDenied)),
        );
      }
      return;
    }
    final String path;
    if (kIsWeb) {
      // Auf Web gibt der Recorder eine Blob-URL zurück — kein Pfad nötig
      path = '';
    } else {
      final dir = await getTemporaryDirectory();
      path = '${dir.path}/voice_${DateTime.now().millisecondsSinceEpoch}.m4a';
    }

    await _recorder.start(
      RecordConfig(
        encoder: kIsWeb ? AudioEncoder.opus : AudioEncoder.aacLc,
        bitRate: 64000,
      ),
      path: path,
    );

    setState(() {
      _isRecording = true;
      _recordingDuration = Duration.zero;
    });

    _recordingTimer =
        Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) {
        setState(() => _recordingDuration += const Duration(seconds: 1));
      }
    });
  }

  Future<void> _stopAndSend() async {
    _recordingTimer?.cancel();
    final messenger = ScaffoldMessenger.of(context); // capture before await
    final l = AppLocalizations.of(context);
    final path = await _recorder.stop();
    final durationMs = _recordingDuration.inMilliseconds;
    setState(() {
      _isRecording = false;
      _recordingDuration = Duration.zero;
    });
    if (path == null || durationMs < 500) return; // zu kurz → verwerfen
    try {
      // XFile works for both file paths (mobile) and blob URLs (web)
      final bytes = await XFile(path).readAsBytes();
      final contentType = kIsWeb ? 'audio/webm' : 'audio/m4a';
      await ref
          .read(chatServiceProvider)
          .sendVoiceMessage(widget.chatId, bytes, durationMs,
              contentType: contentType);
      _markRead();
      _scrollToBottom();
      _refreshMessages();
    } catch (e) {
      if (mounted) {
        messenger.showSnackBar(SnackBar(content: Text(l.errorMessage(e.toString()))));
      }
    }
  }

  Future<void> _showCreatePollDialog() async {
    final questionCtrl = TextEditingController();
    final optionCtrls = [
      TextEditingController(text: ''),
      TextEditingController(text: ''),
    ];
    var multipleChoice = false;
    var isAnonymous = false;
    DateTime? expiresAt;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) {
          final ld = AppLocalizations.of(ctx);
          return AlertDialog(
            title: Text(ld.createPollTitle),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    controller: questionCtrl,
                    autofocus: true,
                    maxLength: 200,
                    decoration: InputDecoration(
                      labelText: ld.pollQuestion,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(ld.pollOptions,
                      style: TextStyle(fontSize: 12, color: context.colors.onSurfaceVariant)),
                  const SizedBox(height: 6),
                  ...optionCtrls.asMap().entries.map((e) => Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: e.value,
                                maxLength: 100,
                                decoration: InputDecoration(
                                  labelText: 'Option ${e.key + 1}',
                                  counterText: '',
                                ),
                              ),
                            ),
                            if (optionCtrls.length > 2)
                              IconButton(
                                icon: Icon(Icons.remove_circle_outline,
                                    color: context.colors.error),
                                onPressed: () => setState(() =>
                                    optionCtrls.removeAt(e.key)),
                              ),
                          ],
                        ),
                      )),
                  if (optionCtrls.length < 8)
                    TextButton.icon(
                      onPressed: () => setState(() =>
                          optionCtrls.add(TextEditingController())),
                      icon: const Icon(Icons.add, size: 16),
                      label: Text(ld.addOption),
                    ),
                  SwitchListTile(
                    value: multipleChoice,
                    onChanged: (v) => setState(() => multipleChoice = v),
                    title: Text(ld.multipleChoice,
                        style: const TextStyle(fontSize: 14)),
                    contentPadding: EdgeInsets.zero,
                  ),
                  SwitchListTile(
                    value: isAnonymous,
                    onChanged: (v) => setState(() => isAnonymous = v),
                    title: Row(
                      children: [
                        Text(ld.anonymousPoll,
                            style: const TextStyle(fontSize: 14)),
                        const SizedBox(width: 6),
                        Icon(Icons.lock_outline, size: 14,
                            color: context.colors.onSurfaceVariant),
                      ],
                    ),
                    contentPadding: EdgeInsets.zero,
                  ),
                  const Divider(height: 16),
                  Row(
                    children: [
                      Icon(Icons.schedule_outlined,
                          size: 16, color: context.colors.onSurfaceVariant),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          expiresAt == null
                              ? ld.noExpiry
                              : '${expiresAt!.day.toString().padLeft(2, '0')}.'
                                '${expiresAt!.month.toString().padLeft(2, '0')}.'
                                '${expiresAt!.year}  '
                                '${expiresAt!.hour.toString().padLeft(2, '0')}:'
                                '${expiresAt!.minute.toString().padLeft(2, '0')}',
                          style: TextStyle(
                              fontSize: 12, color: context.colors.onSurfaceVariant),
                        ),
                      ),
                      TextButton(
                        style: TextButton.styleFrom(
                            padding: EdgeInsets.zero,
                            minimumSize: const Size(0, 0),
                            tapTargetSize:
                                MaterialTapTargetSize.shrinkWrap),
                        onPressed: () async {
                          final date = await showDatePicker(
                            context: ctx,
                            initialDate: expiresAt ??
                                DateTime.now().add(
                                    const Duration(days: 1)),
                            firstDate: DateTime.now(),
                            lastDate: DateTime.now()
                                .add(const Duration(days: 365)),
                          );
                          if (date == null) return;
                          final time = await showTimePicker(
                            // ignore: use_build_context_synchronously
                            context: ctx,
                            initialTime: TimeOfDay(
                                hour: expiresAt?.hour ?? 23,
                                minute: expiresAt?.minute ?? 59),
                          );
                          if (time == null) return;
                          setState(() {
                            expiresAt = DateTime(date.year, date.month,
                                date.day, time.hour, time.minute);
                          });
                        },
                        child: Text(ld.addExpiry,
                            style: const TextStyle(fontSize: 12)),
                      ),
                      if (expiresAt != null)
                        IconButton(
                          icon: Icon(Icons.close,
                              size: 16, color: context.colors.onSurfaceVariant),
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(),
                          onPressed: () =>
                              setState(() => expiresAt = null),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: Text(ld.cancel),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: Text(ld.create),
              ),
            ],
          );
        },
      ),
    );

    if (confirmed != true || !mounted) return;
    final question = questionCtrl.text.trim();
    final options = optionCtrls
        .map((c) => c.text.trim())
        .where((t) => t.isNotEmpty)
        .toList();
    if (question.isEmpty || options.length < 2) return;

    final l = AppLocalizations.of(context);
    final orgId = ref.read(conversationProvider(widget.chatId)).value?.orgId ?? '';
    try {
      await ref.read(chatServiceProvider).createPoll(
            widget.chatId,
            question: question,
            optionTexts: options,
            multipleChoice: multipleChoice,
            isAnonymous: isAnonymous,
            expiresAt: expiresAt,
            orgId: orgId,
          );
      _markRead();
      _scrollToBottom();
      _refreshMessages();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(l.errorMessage(e.toString()))));
      }
    }
  }

  Future<void> _cancelRecording() async {
    _recordingTimer?.cancel();
    await _recorder.stop();
    setState(() {
      _isRecording = false;
      _recordingDuration = Duration.zero;
    });
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollController.hasClients) return;
      // Mit reverse:true ist 0.0 immer die unterste Position – kein
      // Layout-Shift durch nachladende Bilder möglich.
      _scrollController.jumpTo(0);
    });
  }

  // Fallback: falls das Realtime-Event die neue Nachricht nicht liefert,
  // nach 800 ms manuell nachladen (Delay schützt die aktive Subscription).
  void _refreshMessages() {
    _refreshTimer?.cancel();
    _refreshTimer = Timer(const Duration(milliseconds: 800), () {
      if (mounted) {
        ref.invalidate(messagesProvider((convId: widget.chatId, limit: _limit)));
      }
    });
  }

  Future<void> _send() async {
    final text = _controller.text.trim();
    if (text.isEmpty) return;
    _controller.clear();
    _typingTimer?.cancel();
    if (_isTyping) {
      _isTyping = false;
      ref.read(chatServiceProvider).setTyping(widget.chatId, false).catchError((_) {});
    }
    final reply = _replyingTo;
    setState(() => _replyingTo = null);
    final l = AppLocalizations.of(context);
    try {
      await ref.read(chatServiceProvider).sendMessage(
            widget.chatId,
            text,
            replyToId: reply?.id,
            replyToSenderName: reply?.senderName,
            replyToText: reply != null
                ? (reply.imageUrl != null
                    ? '🖼'
                    : reply.audioUrl != null
                        ? '🎤'
                        : reply.fileUrl != null
                            ? reply.fileName ?? '📎'
                            : reply.text)
                : null,
          );
      _markRead();
      _scrollToBottom();
      _refreshMessages();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l.sendError(e.toString()))),
        );
      }
    }
  }

  Future<void> _sendImage() async {
    if (_pickingImage) return;
    setState(() => _pickingImage = true);
    final l = AppLocalizations.of(context);
    try {
      final picker = ImagePicker();
      final picked = await picker.pickMultiImage(
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 80,
        limit: ChatService.maxImagesPerMessage,
      );
      if (picked.isEmpty || !mounted) return;
      // Mehrere Bilder gehen als eine Nachricht raus (eine Benachrichtigung).
      final images = [for (final image in picked) await image.readAsBytes()];
      await ref.read(chatServiceProvider).sendImages(widget.chatId, images);
      if (!mounted) return;
      _markRead();
      _scrollToBottom();
      _refreshMessages();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l.sendError(e.toString()))),
        );
      }
    } finally {
      if (mounted) setState(() => _pickingImage = false);
    }
  }

  Future<void> _sendFile() async {
    if (_pickingImage) return;
    setState(() => _pickingImage = true);
    final l = AppLocalizations.of(context);
    try {
      final result = await FilePicker.pickFiles(
        allowMultiple: false,
        withData: true,
      );
      if (result == null || result.files.isEmpty || !mounted) return;
      final picked = result.files.first;
      final bytes = picked.bytes;
      if (bytes == null) return;
      await ref
          .read(chatServiceProvider)
          .sendFile(widget.chatId, bytes, picked.name, bytes.length);
      _markRead();
      _scrollToBottom();
      _refreshMessages();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l.sendError(e.toString()))),
        );
      }
    } finally {
      if (mounted) setState(() => _pickingImage = false);
    }
  }

  Future<void> _showAddMemberDialog(BuildContext context, Conversation conv,
      List<OrgMember> allMembers) async {
    final l = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    // Nur Mitglieder anzeigen die noch nicht im Chat sind
    final available = allMembers
        .where((m) => !conv.participantUids.contains(m.uid))
        .toList();

    if (available.isEmpty) {
      messenger.showSnackBar(
        SnackBar(content: Text(l.allMembersInChat)),
      );
      return;
    }

    final selected = <String>{};
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) {
          final ld = AppLocalizations.of(ctx);
          return AlertDialog(
            title: Text(ld.addMemberTitle),
            content: SizedBox(
              width: double.maxFinite,
              child: ListView(
                shrinkWrap: true,
                children: available
                    .map((m) => CheckboxListTile(
                          value: selected.contains(m.uid),
                          onChanged: (v) => setState(() =>
                              v == true
                                  ? selected.add(m.uid)
                                  : selected.remove(m.uid)),
                          title: Text(m.displayName),
                          subtitle: m.email.isEmpty ? null : Text(m.email,
                              style: const TextStyle(fontSize: 12)),
                          secondary: UserAvatar(
                            radius: 16,
                            photoUrl: m.photoUrl,
                            fallbackText: initialsFor(m.displayName),
                            colorKey: m.uid,
                          ),
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                        ))
                    .toList(),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: Text(ld.cancel),
              ),
              FilledButton(
                onPressed: selected.isEmpty
                    ? null
                    : () => Navigator.pop(ctx, true),
                child: Text(ld.add),
              ),
            ],
          );
        },
      ),
    );

    if (confirmed == true && selected.isNotEmpty && mounted) {
      try {
        await ref.read(chatServiceProvider).addMembersToConversation(
              conv.id,
              conv.orgId,
              selected.toList(),
            );
        if (mounted) {
          messenger.showSnackBar(SnackBar(
              content: Text('${selected.length} Mitglied(er) hinzugefügt.')));
        }
      } catch (e) {
        if (mounted) {
          messenger.showSnackBar(SnackBar(content: Text(l.errorMessage(e.toString()))));
        }
      }
    }
  }

  Future<void> _showMembersDialog(
    Conversation conv,
    List<OrgMember> allMembers, {
    required bool canManage,
  }) async {
    final participants = allMembers
        .where((m) => conv.participantUids.contains(m.uid))
        .toList();

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final ld = AppLocalizations.of(ctx);
          return AlertDialog(
            title: Text('${ld.membersTooltip} (${participants.length})'),
            content: SizedBox(
              width: double.maxFinite,
              child: participants.isEmpty
                  ? const Text('Keine Mitglieder gefunden.')
                  : ListView.separated(
                      shrinkWrap: true,
                      itemCount: participants.length,
                      separatorBuilder: (_, _) => const Divider(height: 1),
                      itemBuilder: (_, i) {
                        final m = participants[i];
                        final isSelf =
                            m.uid == ref.read(authStateProvider).value?.uid;
                        return ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: UserAvatar(
                            radius: 18,
                            photoUrl: m.photoUrl,
                            fallbackText: initialsFor(m.displayName),
                            colorKey: m.uid,
                            textStyle: const TextStyle(fontSize: 14),
                          ),
                          title: Text(m.displayName),
                          subtitle: m.email.isEmpty ? null : Text(m.email,
                              style: const TextStyle(fontSize: 12)),
                          trailing: canManage && !isSelf
                              ? IconButton(
                                  icon: Icon(Icons.remove_circle_outline,
                                      color: context.colors.error),
                                  tooltip: ld.remove,
                                  onPressed: () async {
                                    final confirmed =
                                        await showDialog<bool>(
                                      context: ctx,
                                      builder: (c) {
                                        final lc = AppLocalizations.of(c);
                                        return AlertDialog(
                                          title: Text(lc.removeMembersTitle),
                                          content: Text(lc.removeMemberFromChat(m.displayName)),
                                          actions: [
                                            TextButton(
                                              onPressed: () =>
                                                  Navigator.pop(c, false),
                                              child: Text(lc.cancel),
                                            ),
                                            FilledButton(
                                              style: FilledButton.styleFrom(
                                                  backgroundColor: context.colors.error),
                                              onPressed: () =>
                                                  Navigator.pop(c, true),
                                              child: Text(lc.remove),
                                            ),
                                          ],
                                        );
                                      },
                                    );
                                    if (confirmed == true && mounted) {
                                      final messenger =
                                          ScaffoldMessenger.of(context);
                                      try {
                                        await ref
                                            .read(chatServiceProvider)
                                            .removeMemberFromConversation(
                                                conv.id, m.uid,
                                                memberName: m.displayName);
                                        setDialogState(() =>
                                            participants.remove(m));
                                      } catch (e) {
                                        if (mounted) {
                                          messenger.showSnackBar(SnackBar(
                                              content: Text(ld.errorMessage(e.toString()))));
                                        }
                                      }
                                    }
                                  },
                                )
                              : null,
                        );
                      },
                    ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(ld.close),
              ),
            ],
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final messagesAsync = ref.watch(
        messagesProvider((convId: widget.chatId, limit: _limit)));
    final conv = ref.watch(conversationProvider(widget.chatId)).value;
    final isArchived = conv?.status == ConversationStatus.archived;
    // Nicht genehmigte Chat-Anfrage: Teilnehmer sind serverseitig nicht im
    // Conv-Team (Release-Review 182, H4) — Schreiben ginge ohnehin schief.
    final isPending = conv?.status == ConversationStatus.pending;
    final isReadOnly = isArchived || isPending;
    final authUser = ref.read(authStateProvider).value;
    if (authUser == null) return const SizedBox.shrink();
    final currentUid = authUser.uid;

    final myReceipts = ref.watch(myReadReceiptsProvider).value ?? {};
    final otherReceipts =
        ref.watch(conversationReadReceiptsProvider(widget.chatId)).value ??
            const <String, DateTime>{};
    ref.listen(conversationProvider(widget.chatId), (_, next) {
      final c = next.value;
      if (c == null) return;
      if (c.hasUnreadWith(currentUid, myReceipts)) _markRead();
    });

    final members = conv == null
        ? null
        : ref.watch(orgMembersProvider(conv.orgId)).value;


    String title;
    ChatAvatarData? avatar = widget.initialAvatar;
    if (conv == null) {
      title = widget.partnerName ?? 'Chat';
    } else if (conv.isGroup) {
      title = conv.name ?? 'Gruppe';
      avatar = ChatAvatarData.group(conv.imageUrl);
    } else {
      final otherUid = conv.participantUids.firstWhere(
          (uid) => uid != currentUid,
          orElse: () => '');
      final other = members?.where((m) => m.uid == otherUid).firstOrNull;
      final personalName = conv.personalNames[currentUid];
      title = (personalName != null && personalName.isNotEmpty)
          ? personalName
          : (other?.displayName ?? widget.partnerName ?? 'Chat');
      // Bis die Mitglieder geladen sind, bleibt der Avatar aus der Liste.
      if (other != null) {
        avatar = ChatAvatarData.person(
          imageUrl: other.photoUrl,
          initials: initialsFor(title),
          colorKey: other.uid,
        );
      }
    }

    final currentMember = members?.where((m) => m.uid == currentUid).firstOrNull;
    final isModeratorOrAdmin = conv != null &&
        conv.isGroup &&
        (conv.orgAdminUid == currentUid ||
         currentMember?.role == OrgRole.admin ||
         currentMember?.role == OrgRole.moderator);

    final scheduledMessages =
        ref.watch(scheduledMessagesProvider(widget.chatId)).value ?? [];

    return Scaffold(
      appBar: _isSearching
          ? AppBar(
              leading: IconButton(
                icon: const Icon(Icons.arrow_back),
                onPressed: () => setState(() {
                  _isSearching = false;
                  _searchQuery = '';
                  _searchController.clear();
                }),
              ),
              title: TextField(
                controller: _searchController,
                autofocus: true,
                decoration: InputDecoration(
                  hintText: l.searchHint,
                  border: InputBorder.none,
                  filled: false,
                ),
                onChanged: (v) => setState(() => _searchQuery = v.trim()),
              ),
              actions: [
                if (_searchQuery.isNotEmpty)
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => setState(() {
                      _searchQuery = '';
                      _searchController.clear();
                    }),
                  ),
              ],
            )
          : AppBar(
              automaticallyImplyLeading: !widget.embedded,
              titleSpacing: widget.embedded ? null : 0,
              title: Row(
                children: [
                  if (avatar != null) ...[
                    ChatAvatar(
                      data: avatar,
                      radius: 18,
                      heroTag:
                          widget.embedded ? null : chatHeroTag(widget.chatId),
                    ),
                    const SizedBox(width: 12),
                  ],
                  Expanded(
                    child: Text(title, overflow: TextOverflow.ellipsis),
                  ),
                ],
              ),
              actions: [
                IconButton(
                  icon: const Icon(Icons.help_outline),
                  tooltip: '?',
                  onPressed: () {
                    showModalBottomSheet(
                      context: context,
                      isScrollControlled: true,
                      builder: (_) => HelpSheet(
                        screenTitle: l.helpChatTitle,
                        topics: [
                          HelpTopic(
                            icon: Icons.edit_outlined,
                            title: l.helpChatWriteTitle,
                            body: l.helpChatWriteBody,
                          ),
                          HelpTopic(
                            icon: Icons.attach_file_outlined,
                            title: l.helpChatMediaTitle,
                            body: l.helpChatMediaBody,
                          ),
                          HelpTopic(
                            icon: Icons.reply_outlined,
                            title: l.helpChatReactTitle,
                            body: l.helpChatReactBody,
                          ),
                          HelpTopic(
                            icon: Icons.schedule_outlined,
                            title: l.helpChatScheduleTitle,
                            body: l.helpChatScheduleBody,
                          ),
                          HelpTopic(
                            icon: Icons.manage_accounts_outlined,
                            title: l.helpChatModerateTitle,
                            body: l.helpChatModerateBody,
                          ),
                          HelpTopic(
                            icon: Icons.flag_outlined,
                            title: l.helpChatReportTitle,
                            body: l.helpChatReportBody,
                          ),
                        ],
                      ),
                    );
                  },
                ),
                PopupMenuButton<String>(
                  onSelected: (value) {
                    switch (value) {
                      case 'search':
                        setState(() => _isSearching = true);
                      case 'edit_group':
                        if (conv != null) { _showEditGroupDialog(conv); }
                      case 'rename_personal':
                        if (conv != null) { _showRenameDialog(conv); }
                      case 'members':
                        if (conv != null) {
                          _showMembersDialog(conv, members ?? [],
                              canManage: isModeratorOrAdmin);
                        }
                      case 'add_member':
                        if (conv != null) {
                          _showAddMemberDialog(context, conv, members ?? []);
                        }
                    }
                  },
                  itemBuilder: (_) => [
                    PopupMenuItem(
                      value: 'search',
                      child: ListTile(
                        leading: const Icon(Icons.search),
                        title: Text(l.searchMessages),
                        contentPadding: EdgeInsets.zero,
                      ),
                    ),
                    if (conv != null && conv.isGroup && isModeratorOrAdmin && !isArchived)
                      PopupMenuItem(
                        value: 'edit_group',
                        child: ListTile(
                          leading: const Icon(Icons.edit_outlined),
                          title: Text(l.editGroup),
                          contentPadding: EdgeInsets.zero,
                        ),
                      ),
                    if (conv != null && !conv.isGroup && _isParticipant)
                      PopupMenuItem(
                        value: 'rename_personal',
                        child: ListTile(
                          leading: const Icon(Icons.edit_outlined),
                          title: Text(l.personalChatName),
                          contentPadding: EdgeInsets.zero,
                        ),
                      ),
                    if (conv != null && conv.isGroup)
                      PopupMenuItem(
                        value: 'members',
                        child: ListTile(
                          leading: const Icon(Icons.group_outlined),
                          title: Text(l.membersTooltip),
                          contentPadding: EdgeInsets.zero,
                        ),
                      ),
                    if (isModeratorOrAdmin && !isArchived && conv.isGroup)
                      PopupMenuItem(
                        value: 'add_member',
                        child: ListTile(
                          leading: const Icon(Icons.person_add_outlined),
                          title: Text(l.addMemberTitle),
                          contentPadding: EdgeInsets.zero,
                        ),
                      ),
                  ],
                ),
              ],
            ),
      body: Column(
        children: [
          Reveal(
            child: !isReadOnly
                ? null
                : Container(
                    width: double.infinity,
                    color: context.colors.surfaceContainerHighest,
                    padding:
                        const EdgeInsets.symmetric(vertical: 6, horizontal: 12),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                            isPending
                                ? Icons.hourglass_top
                                : Icons.archive_outlined,
                            size: 14,
                            color: context.colors.onSurfaceVariant),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                              isPending
                                  ? l.pendingReadOnly
                                  : l.archivedReadOnly,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                  fontSize: 12,
                                  color: context.colors.onSurfaceVariant)),
                        ),
                      ],
                    ),
                  ),
          ),
          Reveal(
            child: conv == null || conv.pinnedMessageId == null
                ? null
                : _PinnedMessageBanner(
                    text: conv.pinnedMessageText ?? '',
                    canManage: isModeratorOrAdmin,
                    onUnpin: () => runReportingErrors(
                        context,
                        () => ref
                            .read(chatServiceProvider)
                            .unpinMessage(widget.chatId)),
                  ),
          ),
          if (scheduledMessages.isNotEmpty)
            _ScheduledMessagesBanner(
              messages: scheduledMessages,
              convId: widget.chatId,
            ),
          Expanded(
            child: FadeSwitcher(child: messagesAsync.when(
              loading: () => const ListSkeleton.bubbles(),
              error: (e, _) => Center(child: Text(l.errorMessage(e.toString()))),
              data: (messages) {
                final isFirstLoad = _knownMessageCount == 0;
                final isNewMessage =
                    messages.length == _knownMessageCount + 1;
                if (isFirstLoad || (isNewMessage && _atBottom)) {
                  _scrollToBottom();
                } else if (_batchSavedPixels != null &&
                    messages.length > _knownMessageCount) {
                  final savedPixels = _batchSavedPixels!;
                  final savedMax    = _batchSavedMax!;
                  _batchSavedPixels = null;
                  _batchSavedMax    = null;
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (!mounted || !_scrollController.hasClients) return;
                    final delta =
                        _scrollController.position.maxScrollExtent - savedMax;
                    if (delta > 0) _scrollController.jumpTo(savedPixels + delta);
                  });
                }
                _knownMessageCount = messages.length;

                // Suche: Nachrichten filtern
                final query = _searchQuery.toLowerCase();
                final filtered = query.isEmpty
                    ? messages
                    : messages
                        .where((m) => m.text.toLowerCase().contains(query))
                        .toList();

                if (filtered.isEmpty) {
                  return EmptyState(
                    icon: query.isNotEmpty
                        ? Icons.search_off
                        : Icons.chat_bubble_outline,
                    message:
                        query.isNotEmpty ? l.searchNoResults : l.noMessages,
                  );
                }
                final mayHaveMore =
                    query.isEmpty && messages.length >= _limit;
                _mayHaveMore = mayHaveMore;
                return Column(
                  children: [
                    if (query.isNotEmpty)
                      Container(
                        width: double.infinity,
                        color: Theme.of(context)
                            .colorScheme
                            .surfaceContainerHighest,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 6),
                        child: Text(
                          filtered.isEmpty
                              ? l.searchNoResults
                              : l.searchResults(filtered.length),
                          style: TextStyle(
                            fontSize: 12,
                            color:
                                Theme.of(context).colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    Expanded(
                      child: Scrollbar(
                  controller: _scrollController,
                  thumbVisibility: true,
                  child: ListView.builder(
                  controller: _scrollController,
                  physics: const ClampingScrollPhysics(),
                  reverse: true,
                  padding: const EdgeInsets.all(16),
                  itemCount: filtered.length + (mayHaveMore ? 1 : 0),
                  itemBuilder: (ctx, i) {
                    // Mit reverse:true ist i=0 die unterste (neueste) Nachricht.
                    // Der „Ältere laden"-Button erscheint am Ende der Liste (oben).
                    if (mayHaveMore && i == filtered.length) {
                      return Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Center(
                          child: _loadingMore
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                      strokeWidth: 2),
                                )
                              : TextButton.icon(
                                  onPressed: () {
                                    if (_scrollController.hasClients) {
                                      _batchSavedPixels = _scrollController.position.pixels;
                                      _batchSavedMax    = _scrollController.position.maxScrollExtent;
                                    }
                                    setState(() => _limit += 30);
                                  },
                                  icon: const Icon(Icons.expand_less,
                                      size: 16),
                                  label: Text(l.olderMessages,
                                      style: const TextStyle(fontSize: 12)),
                                ),
                        ),
                      );
                    }
                    // orderDesc: filtered[0] = neueste, filtered[N] = älteste.
                    // Mit reverse:true ist i=0 die unterste (neueste) Nachricht.
                    final msg = filtered[i];
                    final isMe = msg.senderUid == currentUid;
                    // „older" ist die Nachricht, die im reversed ListView darüber
                    // erscheint (also die chronologisch ältere).
                    final older = (i + 1 < filtered.length)
                        ? filtered[i + 1]
                        : null;
                    final showDate = older == null ||
                        !_sameDay(older.sentAt, msg.sentAt);
                    final showSender = !isMe &&
                        (older == null || older.senderUid != msg.senderUid);
                    // Folge-Nachrichten derselben Person am selben Tag rücken
                    // zusammen (kleinere Abstände/Ecken an der Verbindung).
                    final newer = i > 0 ? filtered[i - 1] : null;
                    bool sameRun(Message? a) =>
                        a != null &&
                        a.type != 'system' &&
                        msg.type != 'system' &&
                        a.senderUid == msg.senderUid &&
                        _sameDay(a.sentAt, msg.sentAt);
                    return Column(
                      children: [
                        if (showDate) _DateDivider(date: msg.sentAt),
                        _MessageBubble(
                          message: msg,
                          isMe: isMe,
                          convId: widget.chatId,
                          currentUid: currentUid,
                          showSenderName:
                              showSender && msg.senderName.isNotEmpty,
                          groupedWithOlder: !showDate && sameRun(older),
                          groupedWithNewer: sameRun(newer),
                          isModerating: isModeratorOrAdmin && !isMe,
                          isAdminOrMod: isModeratorOrAdmin,
                          readStatus: isMe && conv != null
                              ? _readStatus(
                                  conv, msg, otherReceipts, currentUid)
                              : null,
                          onReport: isMe || conv == null || msg.pollId != null || msg.isDeleted
                              ? null
                              : () => _confirmReport(conv, msg),
                          onEdit: msg.pollId == null &&
                                  msg.imageUrl == null &&
                                  msg.audioUrl == null &&
                                  msg.fileUrl == null &&
                                  !msg.isDeleted &&
                                  (isMe || isModeratorOrAdmin)
                              ? () => _editMessage(
                                    msg,
                                    archive: isModeratorOrAdmin && !isMe,
                                  )
                              : null,
                          onImageTap: msg.imageUrl != null && !msg.isDeleted
                              ? (index) => _openImageFullscreen(
                                  context, msg.allImageUrls, index)
                              : null,
                          onReply: isReadOnly || msg.isDeleted
                              ? null
                              : () => setState(() {
                                    _replyingTo = msg;
                                    _controller.selection =
                                        TextSelection.fromPosition(
                                      TextPosition(
                                          offset: _controller.text.length),
                                    );
                                  }),
                          onReact: isReadOnly || msg.isDeleted
                              ? null
                              : (emoji) => _setReaction(msg, emoji),
                          onPin: isModeratorOrAdmin && !isReadOnly && !msg.isDeleted
                              ? () {
                                  final isPinned =
                                      conv.pinnedMessageId == msg.id;
                                  final chat = ref.read(chatServiceProvider);
                                  runReportingErrors(
                                      context,
                                      () => isPinned
                                          ? chat.unpinMessage(widget.chatId)
                                          : chat.pinMessage(
                                              widget.chatId, msg.id, msg.text));
                                }
                              : null,
                          isPinned: conv?.pinnedMessageId == msg.id,
                          members: members,
                        ),
                      ],
                    );
                  },
                  ),
                ),
              ),
            ],
          );
              },
            )),
          ),
          Reveal(child: isReadOnly ? null : Column(
            mainAxisSize: MainAxisSize.min,
            children: [
            if (conv != null)
              _TypingIndicator(
                conv: conv,
                currentUid: currentUid,
                members: members,
              ),
            _InputBar(
              controller: _controller,
              focusNode: _inputFocusNode,
              onSend: _send,
              onSendImage: _pickingImage ? null : _sendImage,
              onSendFile: _pickingImage ? null : _sendFile,
              isRecording: _isRecording,
              recordingDuration: _recordingDuration,
              onStartRecording: _startRecording,
              onStopAndSend: _stopAndSend,
              onCancelRecording: _cancelRecording,
              onCreatePoll: (conv?.isGroup ?? false) ? _showCreatePollDialog : null,
              onSchedule: _showScheduleDialog,
              replyMessage: _replyingTo,
              onCancelReply: () => setState(() => _replyingTo = null),
              onToggleEmoji: _toggleEmojiPicker,
              showEmojiIcon: _showEmojiPicker,
              onContentInserted: _onKeyboardContentInserted,
            ),
            if (_showEmojiPicker && !isReadOnly)
              SizedBox(
                height: 256,
                child: EmojiPicker(
                  textEditingController: _controller,
                  config: const Config(
                    height: 256,
                    checkPlatformCompatibility: true,
                  ),
                ),
              ),
          ])),
        ],
      ),
    );
  }

  bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  /// null  = fremde Nachricht (kein Indikator)
  /// 0     = gesendet (noch kein anderer hat gelesen)
  /// 1     = mindestens einer hat gelesen
  /// 2     = alle haben gelesen
  ///
  /// Gezählt werden nur die anderen **Teilnehmer** ([otherReceipts] aus
  /// `conversationReadReceiptsProvider`); Guardians und Aufsicht nie.
  int _readStatus(Conversation conv, Message msg,
      Map<String, DateTime> otherReceipts, String currentUid) {
    final others =
        conv.participantUids.where((uid) => uid != currentUid).toList();
    if (others.isEmpty) return 2;
    final readCount = others.where((uid) {
      final readAt = otherReceipts[uid];
      return readAt != null && !readAt.isBefore(msg.sentAt);
    }).length;
    if (readCount == 0) return 0;
    if (readCount < others.length) return 1;
    return 2;
  }

  void _openImageFullscreen(
      BuildContext context, List<String> imageUrls, int initialIndex) {
    showDialog<void>(
      context: context,
      builder: (_) => _FullscreenImageDialog(
          imageUrls: imageUrls, initialIndex: initialIndex),
    );
  }


  Future<void> _editMessage(Message msg, {bool archive = false}) async {
    final ctrl = TextEditingController(text: msg.text);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        final ld = AppLocalizations.of(ctx);
        return AlertDialog(
          title: Text(archive ? ld.moderate : 'Nachricht bearbeiten'),
          content: TextField(
            controller: ctrl,
            autofocus: true,
            maxLines: null,
            maxLength: 2000,
            decoration: const InputDecoration(),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(ld.cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(ld.save),
            ),
          ],
        );
      },
    );
    if (confirmed != true || !mounted) return;
    final newText = ctrl.text.trim();
    if (newText.isEmpty || newText == msg.text) return;
    final l = AppLocalizations.of(context);
    try {
      final chat = ref.read(chatServiceProvider);
      if (archive) {
        // Moderation einer FREMDEN Nachricht → serverseitig (Admin/Mod-Rechte),
        // da die Nachrichten-ACL nur dem Autor Schreibrechte gibt.
        final currentUser = ref.read(authStateProvider).value;
        await chat.moderateMessage(
          widget.chatId,
          msg.id,
          newText,
          archivedByName: currentUser?.displayName ?? '',
        );
      } else {
        // Eigene Nachricht bearbeiten (Autor darf direkt).
        await chat.editMessage(widget.chatId, msg.id, newText);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(l.errorMessage(e.toString()))));
      }
    }
  }

  Future<void> _confirmReport(Conversation conv, Message msg) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        final ld = AppLocalizations.of(ctx);
        return AlertDialog(
          title: Text(ld.reportMessage),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Diese Nachricht dem Admin/Moderator melden?'),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Theme.of(ctx).colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  msg.text,
                  style: TextStyle(
                    fontSize: 12,
                    color: Theme.of(ctx).colorScheme.onSurface,
                  ),
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(ld.cancel),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: context.colors.error, foregroundColor: context.colors.onError),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Melden'),
            ),
          ],
        );
      },
    );
    if (confirmed == true && mounted) {
      final l = AppLocalizations.of(context);
      try {
        await ref.read(chatServiceProvider).reportMessage(
              convId: widget.chatId,
              orgId: conv.orgId,
              orgAdminUid: conv.orgAdminUid,
              message: msg,
            );
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Nachricht wurde gemeldet.')),
        );
      } catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(l.errorMessage(e.toString()))));
      }
    }
  }
}

bool _isAllowedGifHost(String url) {
  try {
    if (isTrustedStorageHost(url)) return true;
    final host = Uri.parse(url).host;
    return host.endsWith('.tenor.com') || host == 'tenor.com' ||
        host.endsWith('.giphy.com') || host == 'giphy.com' ||
        host.endsWith('.klipy.com') || host == 'klipy.com';
  } catch (_) {
    return false;
  }
}

Widget _buildGifImage(String url, {Widget Function(BuildContext)? errorChild}) {
  if (!_isAllowedGifHost(url)) {
    return const SizedBox(width: 220, height: 160, child: Icon(Icons.broken_image));
  }
  return MediaNetworkImage(
    imageUrl: url,
    width: 220,
    fit: BoxFit.fitWidth,
    imageBuilder: (_, imageProvider) =>
        Image(image: imageProvider, width: 220, fit: BoxFit.fitWidth),
    placeholder: (_, _) => const SizedBox(
      width: 220,
      height: 160,
      child: Center(child: CircularProgressIndicator()),
    ),
    errorWidget: (ctx, _, _) =>
        errorChild != null ? errorChild(ctx) : const SizedBox(
          width: 220,
          height: 160,
          child: Icon(Icons.broken_image),
        ),
  );
}

/// Raster für Nachrichten mit mehreren Bildern: zwei Spalten, höchstens vier
/// Kacheln; weitere Bilder werden als „+N" auf der letzten Kachel angezeigt.
class _ImageGrid extends StatelessWidget {
  final List<String> imageUrls;
  final void Function(int index)? onTap;

  const _ImageGrid({required this.imageUrls, this.onTap});

  static const double _width = 220;
  static const double _gap = 4;
  static const int _maxTiles = 4;

  @override
  Widget build(BuildContext context) {
    final tileCount =
        imageUrls.length > _maxTiles ? _maxTiles : imageUrls.length;
    final hidden = imageUrls.length - tileCount;
    const half = (_width - _gap) / 2;
    final pixelRatio = MediaQuery.devicePixelRatioOf(context);

    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: SizedBox(
        width: _width,
        child: Wrap(
          spacing: _gap,
          runSpacing: _gap,
          children: [
            for (var i = 0; i < tileCount; i++)
              _tile(
                i,
                // Bei drei Bildern füllt das erste die ganze Breite.
                width: tileCount == 3 && i == 0 ? _width : half,
                height: half,
                pixelRatio: pixelRatio,
                overlay: i == tileCount - 1 && hidden > 0 ? '+$hidden' : null,
              ),
          ],
        ),
      ),
    );
  }

  Widget _tile(int index,
      {required double width,
      required double height,
      required double pixelRatio,
      String? overlay}) {
    return GestureDetector(
      onTap: onTap == null ? null : () => onTap!(index),
      child: SizedBox(
        width: width,
        height: height,
        child: Stack(
          fit: StackFit.expand,
          children: [
            MediaNetworkImage(
              imageUrl: imageUrls[index],
              fit: BoxFit.cover,
              // Kachelgröße statt Originalauflösung dekodieren (Speicher).
              memCacheWidth: (width * pixelRatio).round(),
              placeholder: (_, _) =>
                  const Center(child: CircularProgressIndicator()),
              errorWidget: (_, _, _) => const Icon(Icons.broken_image),
            ),
            if (overlay != null)
              ColoredBox(
                color: Colors.black54,
                child: Center(
                  child: Text(
                    overlay,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _MessageBubble extends ConsumerWidget {
  final Message message;
  final bool isMe;
  final bool showSenderName;
  /// Gehört zur selben Folge wie die ältere (darüber) bzw. neuere (darunter)
  /// Nachricht — steuert Abstand und Ecken.
  final bool groupedWithOlder;
  final bool groupedWithNewer;
  final bool isModerating;
  final bool isAdminOrMod;
  final VoidCallback? onReport;
  final VoidCallback? onEdit;
  /// Index des angetippten Bildes innerhalb von `message.allImageUrls`.
  final void Function(int index)? onImageTap;
  final VoidCallback? onReply;
  final void Function(String? emoji)? onReact;
  final VoidCallback? onPin;
  final bool isPinned;
  final String convId;
  final String currentUid;
  // null = fremde Nachricht, 0 = gesendet, 1 = teilweise gelesen, 2 = alle gelesen
  final int? readStatus;
  final List<OrgMember>? members;

  const _MessageBubble({
    required this.message,
    required this.isMe,
    required this.convId,
    required this.currentUid,
    this.showSenderName = false,
    this.groupedWithOlder = false,
    this.groupedWithNewer = false,
    this.isModerating = false,
    this.isAdminOrMod = false,
    this.onReport,
    this.onEdit,
    this.onImageTap,
    this.onReply,
    this.onReact,
    this.onPin,
    this.isPinned = false,
    this.readStatus,
    this.members,
  });

  static bool _isGifUrl(String text) {
    final t = text.trim();
    if (!t.startsWith('http')) return false;
    final lower = t.toLowerCase();
    return lower.endsWith('.gif') ||
        lower.contains('giphy.com') ||
        lower.contains('tenor.com') ||
        lower.contains('klipy.com');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final colorScheme = Theme.of(context).colorScheme;
    final chatFontSize = ref.watch(chatFontSizeProvider);

    // System-Nachrichten (Mitglied hinzugefügt/entfernt) separat rendern
    if (message.type == 'system') {
      final target = message.systemTargetName ?? '';
      final actor = message.systemActorName ?? '';
      final text = switch (message.systemEvent) {
        'memberAdded' => l.systemMemberAdded(target),
        'memberRemoved' => l.systemMemberRemoved(target),
        'chessChallenge' => l.systemChessChallenge(actor),
        'chessResult' when actor.isNotEmpty =>
          l.systemChessWon(actor, chessEndReasonText(l, message.systemDetail)),
        'chessResult' =>
          l.systemChessDraw(chessEndReasonText(l, message.systemDetail)),
        _ => target,
      };
      final gameId = message.chessGameId;
      // Nur die Spieler können die Partie öffnen (Doc-ACL); Eltern/Aufsicht
      // sehen den Hinweis ohne Link.
      final canOpenGame = gameId != null &&
          (ref.watch(conversationProvider(convId)).value
                  ?.participantUids
                  .contains(currentUid) ??
              false);
      return Center(
        child: GestureDetector(
          onTap: canOpenGame
              ? () {
                  // Kam der Nutzer aus dieser Partie, zurück statt stapeln.
                  final router = GoRouter.of(context);
                  if (!popIfBelow(router, '/chess/$gameId')) {
                    router.push('/chess/$gameId');
                  }
                }
              : null,
          child: Container(
          margin: const EdgeInsets.symmetric(vertical: 6),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          decoration: BoxDecoration(
            color: colorScheme.surfaceContainerHighest.withAlpha(200),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            text,
            style: TextStyle(
              fontSize: 12,
              color: canOpenGame
                  ? colorScheme.primary
                  : colorScheme.onSurfaceVariant,
              fontStyle: FontStyle.italic,
              decoration: canOpenGame ? TextDecoration.underline : null,
            ),
          ),
        ),
        ),
      );
    }

    final hasText = message.text.isNotEmpty &&
        message.pollId == null &&
        message.audioUrl == null &&
        message.imageUrl == null;

    final myReaction = message.reactions[currentUid];

    void openMenu() {
      HapticFeedback.selectionClick();
      _openMenu(context, ref, l, hasText: hasText, myReaction: myReaction);
    }

    return GestureDetector(
      onLongPress: openMenu,
      onSecondaryTap: openMenu,
      child: Align(
        alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
        child: Column(
          crossAxisAlignment:
              isMe ? CrossAxisAlignment.end : CrossAxisAlignment.start,
          children: [
        Container(
        margin: EdgeInsets.only(
          top: groupedWithOlder ? 1 : 6,
          bottom: 1,
          left: isMe ? 64 : 0,
          right: isMe ? 0 : 64,
        ),
        padding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: isMe
              ? colorScheme.primary
              : colorScheme.secondaryContainer,
          borderRadius: _bubbleRadius(),
          border: message.isDeleted && isAdminOrMod
              ? Border.all(color: context.colors.error.withAlpha(180), width: 1.5)
              : null,
        ),
        child: message.isDeleted && !isAdminOrMod
            ? _DeletedLabel(
                icon: Icons.do_not_disturb_outlined,
                text: l.messageDeleted,
                color: isMe
                    ? colorScheme.onPrimary.withAlpha(140)
                    : colorScheme.onSecondaryContainer.withAlpha(140),
                iconSize: 14,
                fontSize: chatFontSize,
                italic: true,
              )
            : Column(
          crossAxisAlignment:
              isMe ? CrossAxisAlignment.end : CrossAxisAlignment.start,
          children: [
            if (message.isDeleted && isAdminOrMod)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: _DeletedLabel(
                  icon: Icons.delete_outline,
                  text: l.deletedBadge,
                  color: context.colors.error.withAlpha(200),
                  iconSize: 11,
                  fontSize: 11,
                  bold: true,
                ),
              ),
            if (showSenderName)
              Padding(
                padding: const EdgeInsets.only(bottom: 2),
                child: Text(
                  _localizedSenderName(message.senderName, l),
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: isMe
                        ? colorScheme.onPrimary.withAlpha(200)
                        : colorScheme.onSecondaryContainer,
                  ),
                ),
              ),
            if (message.replyToId != null)
              _ReplyQuote(
                senderName: _localizedSenderName(message.replyToSenderName ?? '', l),
                text: message.replyToText ?? '',
                isMe: isMe,
              ),
            if (message.pollId != null)
              _PollBubble(
                convId: convId,
                pollId: message.pollId!,
                isMe: isMe,
                members: members,
              )
            else if (message.audioUrl != null)
              _VoicePlayer(
                audioUrl: message.audioUrl!,
                durationMs: message.audioDurationMs,
                isMe: isMe,
              )
            else if (message.imageUrls.length > 1)
              _ImageGrid(imageUrls: message.imageUrls, onTap: onImageTap)
            else if (message.imageUrl != null)
              GestureDetector(
                onTap: onImageTap == null ? null : () => onImageTap!(0),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: message.isGif
                      ? _buildGifImage(message.imageUrl!)
                      : MediaNetworkImage(
                          imageUrl: message.imageUrl!,
                          width: 220,
                          height: 160,
                          fit: BoxFit.cover,
                          placeholder: (_, _) => const SizedBox(
                            width: 220,
                            height: 160,
                            child: Center(child: CircularProgressIndicator()),
                          ),
                          errorWidget: (_, _, _) => const SizedBox(
                            width: 220,
                            height: 160,
                            child: Icon(Icons.broken_image),
                          ),
                        ),
                ),
              )
            else if (message.fileUrl != null)
              _FileBubble(message: message, isMe: isMe)
            else if (_isGifUrl(message.text))
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: _buildGifImage(
                  message.text.trim(),
                  errorChild: (_) => _LinkText(
                    text: message.text,
                    style: TextStyle(
                      fontSize: chatFontSize,
                      color: isMe
                          ? colorScheme.onPrimary
                          : colorScheme.onSecondaryContainer,
                    ),
                    linkColor: isMe ? colorScheme.onPrimary : colorScheme.primary,
                  ),
                ),
              )
            else
              _LinkText(
                text: message.text,
                style: TextStyle(
                  fontSize: chatFontSize,
                  color: message.isArchived
                      ? (isMe
                          ? colorScheme.onPrimary.withAlpha(160)
                          : colorScheme.onSecondaryContainer.withAlpha(160))
                      : (isMe
                          ? colorScheme.onPrimary
                          : colorScheme.onSecondaryContainer),
                  fontStyle: message.isArchived
                      ? FontStyle.italic
                      : FontStyle.normal,
                ),
                linkColor: isMe
                    ? colorScheme.onPrimary
                    : colorScheme.primary,
              ),
            if (message.isArchived)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.shield_outlined,
                      size: 11,
                      color: isMe
                          ? colorScheme.onPrimary.withAlpha(160)
                          : colorScheme.onSecondaryContainer.withAlpha(160),
                    ),
                    const SizedBox(width: 3),
                    Text(
                      message.archivedByName != null
                          ? l.moderatedBy(message.archivedByName!)
                          : l.moderatedByModerator,
                      style: TextStyle(
                        fontSize: 11,
                        fontStyle: FontStyle.italic,
                        color: isMe
                            ? colorScheme.onPrimary.withAlpha(160)
                            : colorScheme.onSecondaryContainer.withAlpha(160),
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 2),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (message.editedAt != null && !message.isArchived)
                  Text(
                    l.editedPrefix,
                    style: TextStyle(
                      fontSize: 11,
                      fontStyle: FontStyle.italic,
                      color: isMe
                          ? colorScheme.onPrimary.withAlpha(160)
                          : colorScheme.onSecondaryContainer.withAlpha(160),
                    ),
                  ),
                Text(
                  _formatTime(message.sentAt),
                  style: TextStyle(
                    fontSize: 11,
                    color: isMe
                        ? colorScheme.onPrimary.withAlpha(180)
                        : colorScheme.onSecondaryContainer.withAlpha(180),
                  ),
                ),
                if (readStatus != null) ...[
                  const SizedBox(width: 3),
                  _ReadTicks(
                    status: readStatus!,
                    color: colorScheme.onPrimary,
                  ),
                ],
              ],
            ),
          ],
        ),
        ),
        if (message.reactions.isNotEmpty)
          _ReactionChips(
            reactions: message.reactions,
            currentUid: currentUid,
            isMe: isMe,
            members: members,
          ),
          ],
        ),
      ),
    );
  }

  String _formatTime(DateTime dt) =>
      '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';

  /// Rund (18) außen, klein (6) an der Seite, an der die Blase an eine
  /// Nachricht derselben Folge anschließt.
  BorderRadius _bubbleRadius() {
    const big = Radius.circular(18);
    const small = Radius.circular(6);
    final sideTop = groupedWithOlder ? small : big;
    final sideBottom = groupedWithNewer ? small : big;
    return BorderRadius.only(
      topLeft: isMe ? big : sideTop,
      bottomLeft: isMe ? big : sideBottom,
      topRight: isMe ? sideTop : big,
      bottomRight: isMe ? sideBottom : big,
    );
  }

  void _openMenu(
    BuildContext context,
    WidgetRef ref,
    AppLocalizations l, {
    required bool hasText,
    required String? myReaction,
  }) {
    showMessageMenu(
      context: context,
      alignRight: isMe,
      myReaction: myReaction,
      onReact: onReact,
      actions: [
        if (onReply != null)
          MessageMenuAction(
              icon: Icons.reply_outlined, label: l.reply, onTap: onReply!),
        if (onPin != null)
          MessageMenuAction(
            icon: isPinned ? Icons.push_pin : Icons.push_pin_outlined,
            label: isPinned ? l.unpinMessage : l.pinMessage,
            onTap: onPin!,
          ),
        if (hasText && !message.isDeleted)
          MessageMenuAction(
            icon: Icons.copy_outlined,
            label: l.copyText,
            onTap: () {
              Clipboard.setData(ClipboardData(text: message.text));
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Text kopiert'),
                  duration: Duration(seconds: 2),
                ),
              );
            },
          ),
        if (onEdit != null)
          MessageMenuAction(
            icon: isModerating ? Icons.shield_outlined : Icons.edit_outlined,
            label: isModerating ? l.moderate : l.edit,
            onTap: onEdit!,
          ),
        if (isMe && !message.isDeleted)
          MessageMenuAction(
            icon: Icons.delete_outline,
            label: l.deleteMessage,
            destructive: true,
            onTap: () => _confirmDelete(context, ref, l),
          ),
        if (isMe && message.isDeleted)
          MessageMenuAction(
            icon: Icons.restore_outlined,
            label: l.undoDeleteMessage,
            onTap: () => _undoDelete(context, ref),
          ),
        if (onReport != null)
          MessageMenuAction(
            icon: Icons.flag_outlined,
            label: l.reportMessage,
            destructive: true,
            onTap: onReport!,
          ),
      ],
    );
  }

  Future<void> _confirmDelete(
      BuildContext context, WidgetRef ref, AppLocalizations l) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l.confirmDeleteMessage),
        content: Text(l.confirmDeleteMessageBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l.deleteMessage,
                style: TextStyle(color: context.colors.error)),
          ),
        ],
      ),
    );
    if (confirmed == true && context.mounted) {
      try {
        await ref.read(chatServiceProvider).softDeleteMessage(convId, message.id);
      } catch (_) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Fehler beim Löschen der Nachricht.')),
          );
        }
      }
    }
  }

  Future<void> _undoDelete(BuildContext context, WidgetRef ref) async {
    try {
      await ref.read(chatServiceProvider).undoDeleteMessage(convId, message.id);
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('Fehler beim Wiederherstellen der Nachricht.')),
        );
      }
    }
  }
}

// ── Geplante Nachrichten Banner ───────────────────────────────────────────────

class _ScheduledMessagesBanner extends ConsumerWidget {
  final List<ScheduledMessage> messages;
  final String convId;

  const _ScheduledMessagesBanner(
      {required this.messages, required this.convId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final colorScheme = Theme.of(context).colorScheme;

    return ExpansionTile(
      leading: Icon(Icons.schedule_outlined,
          size: 18, color: colorScheme.primary),
      title: Text(
        l.scheduledMessages(messages.length),
        style: TextStyle(fontSize: 12, color: colorScheme.primary),
      ),
      tilePadding: const EdgeInsets.symmetric(horizontal: 16),
      childrenPadding: EdgeInsets.zero,
      children: messages.map((sm) {
        final time =
            '${sm.scheduledFor.day.toString().padLeft(2, '0')}.${sm.scheduledFor.month.toString().padLeft(2, '0')}.${sm.scheduledFor.year} '
            '${sm.scheduledFor.hour.toString().padLeft(2, '0')}:${sm.scheduledFor.minute.toString().padLeft(2, '0')}';
        return ListTile(
          dense: true,
          contentPadding: const EdgeInsets.symmetric(horizontal: 16),
          leading: const Icon(Icons.access_time, size: 16),
          title: Text(sm.text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12)),
          subtitle: Text(l.scheduledAt(time),
              style: const TextStyle(fontSize: 11)),
          trailing: IconButton(
            icon: const Icon(Icons.close, size: 16),
            tooltip: l.cancelScheduled,
            onPressed: () => ref
                .read(chatServiceProvider)
                .deleteScheduledMessage(convId, sm.id),
          ),
        );
      }).toList(),
    );
  }
}

// ── Reply-Zitat in der Bubble ─────────────────────────────────────────────────

class _ReplyQuote extends StatelessWidget {
  final String senderName;
  final String text;
  final bool isMe;

  const _ReplyQuote({
    required this.senderName,
    required this.text,
    required this.isMe,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final bgColor = isMe
        ? colorScheme.onPrimary.withAlpha(40)
        : colorScheme.onSecondaryContainer.withAlpha(25);
    final borderColor = isMe
        ? colorScheme.onPrimary.withAlpha(120)
        : colorScheme.onSecondaryContainer.withAlpha(120);
    final nameColor = isMe
        ? colorScheme.onPrimary
        : colorScheme.onSecondaryContainer;
    final textColor = isMe
        ? colorScheme.onPrimary.withAlpha(200)
        : colorScheme.onSecondaryContainer.withAlpha(180);

    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.fromLTRB(8, 4, 8, 4),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(6),
        border: Border(
          left: BorderSide(color: borderColor, width: 3),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            senderName,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.bold,
              color: nameColor,
            ),
          ),
          Text(
            text,
            style: TextStyle(fontSize: 12, color: textColor),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

// ── Lesebestätigung ───────────────────────────────────────────────────────────

class _ReadTicks extends StatelessWidget {
  final int status; // 0 = gesendet, 1 = teilweise gelesen, 2 = alle gelesen
  final Color color;

  const _ReadTicks({required this.status, required this.color});

  @override
  Widget build(BuildContext context) {
    if (status == 0) {
      // Einzelner Haken — gesendet
      return Icon(Icons.done, size: 12, color: color.withAlpha(160));
    }
    // Doppelter Haken — status 1: grau (teilweise), status 2: blau (alle)
    final tickColor = status == 2 ? Colors.lightBlueAccent : color.withAlpha(160);
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Icon(Icons.done, size: 12, color: tickColor),
        Positioned(
          left: 5,
          child: Icon(Icons.done, size: 12, color: tickColor),
        ),
        const SizedBox(width: 17, height: 12),
      ],
    );
  }
}

class _DateDivider extends StatelessWidget {
  final DateTime date;

  const _DateDivider({required this.date});

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    // Kalendertage in UTC vergleichen: robust gegen Monatswechsel,
    // Jahreswechsel und Sommerzeit (23-h-Tage).
    final now = DateTime.now();
    final days = DateTime.utc(now.year, now.month, now.day)
        .difference(DateTime.utc(date.year, date.month, date.day))
        .inDays;
    final label = switch (days) {
      0 => l.today,
      1 => l.yesterday,
      _ => '${date.day}.${date.month}.${date.year}',
    };

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          decoration: BoxDecoration(
            color: context.colors.surfaceContainerHigh,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            label,
            style: Theme.of(context)
                .textTheme
                .labelMedium
                ?.copyWith(color: context.colors.onSurfaceVariant),
          ),
        ),
      ),
    );
  }
}

// ── Angepinnte Nachricht ──────────────────────────────────────────────────────

class _PinnedMessageBanner extends StatelessWidget {
  final String text;
  final bool canManage;
  final VoidCallback onUnpin;

  const _PinnedMessageBanner({
    required this.text,
    required this.canManage,
    required this.onUnpin,
  });

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      color: colorScheme.primaryContainer.withAlpha(180),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: Row(
        children: [
          Icon(Icons.push_pin, size: 14, color: colorScheme.primary),
          const SizedBox(width: 6),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l.pinnedMessage,
                  style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: colorScheme.primary),
                ),
                Text(
                  text,
                  style: TextStyle(
                      fontSize: 12,
                      color: colorScheme.onPrimaryContainer),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          if (canManage)
            IconButton(
              icon: const Icon(Icons.close, size: 16),
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(),
              tooltip: l.unpinMessage,
              onPressed: onUnpin,
            ),
        ],
      ),
    );
  }
}

// ── Tipp-Indikator ────────────────────────────────────────────────────────────

class _TypingIndicator extends StatelessWidget {
  final Conversation conv;
  final String currentUid;
  final List<OrgMember>? members;

  const _TypingIndicator({
    required this.conv,
    required this.currentUid,
    required this.members,
  });

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final now = DateTime.now();
    final active = conv.typingUsers.entries
        .where((e) =>
            e.key != currentUid &&
            now.difference(e.value).inSeconds < 10)
        .map((e) {
          final m = members?.where((m) => m.uid == e.key).firstOrNull;
          return m?.displayName ?? '…';
        })
        .toList();

    if (active.isEmpty) return const SizedBox.shrink();

    final label = active.length == 1
        ? l.typingOne(active.first)
        : l.typingMultiple(active.join(', '));

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Row(
        children: [
          _DotsAnimation(),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 12,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
                fontStyle: FontStyle.italic,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DotsAnimation extends StatefulWidget {
  @override
  State<_DotsAnimation> createState() => _DotsAnimationState();
}

class _DotsAnimationState extends State<_DotsAnimation>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.onSurfaceVariant;
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (_, _) {
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: List.generate(3, (i) {
            final phase = (_ctrl.value * 3 - i).clamp(0.0, 1.0);
            final opacity = (phase < 0.5 ? phase : 1.0 - phase) * 2;
            return Container(
              width: 5,
              height: 5,
              margin: const EdgeInsets.symmetric(horizontal: 1),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: color.withAlpha((opacity * 200).toInt()),
              ),
            );
          }),
        );
      },
    );
  }
}

// ── Nachrichten-Reaktionen ────────────────────────────────────────────────────

class _ReactionChips extends StatelessWidget {
  final Map<String, String> reactions;
  final String currentUid;
  final bool isMe;

  /// Für die Namens-/Avatar-Auflösung im Detail-Sheet.
  final List<OrgMember>? members;

  const _ReactionChips({
    required this.reactions,
    required this.currentUid,
    required this.isMe,
    this.members,
  });

  /// Tippen auf eine Reaktion zeigt, WER reagiert hat. Das Setzen/Entfernen
  /// einer eigenen Reaktion läuft bewusst weiterhin nur über das Long-Press-Menü.
  void _showDetails(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => ReactionDetailsSheet(
        reactions: reactions,
        members: members ?? const [],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Group by emoji
    final counts = <String, int>{};
    for (final emoji in reactions.values) {
      counts[emoji] = (counts[emoji] ?? 0) + 1;
    }
    final myEmoji = reactions[currentUid];

    return Padding(
      padding: const EdgeInsets.only(top: 2, bottom: 4),
      child: Wrap(
        alignment: isMe ? WrapAlignment.end : WrapAlignment.start,
        spacing: 4,
        children: counts.entries.map((e) {
          final isMyReaction = myEmoji == e.key;
          return GestureDetector(
            onTap: () => _showDetails(context),
            child: Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: isMyReaction
                    ? Theme.of(context).colorScheme.primaryContainer
                    : Theme.of(context).colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(12),
                border: isMyReaction
                    ? Border.all(
                        color: Theme.of(context).colorScheme.primary,
                        width: 1,
                      )
                    : null,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(e.key, style: const TextStyle(fontSize: 12)),
                  if (e.value > 1) ...[
                    const SizedBox(width: 3),
                    Text(
                      '${e.value}',
                      style: TextStyle(
                        fontSize: 11,
                        color: isMyReaction
                            ? Theme.of(context).colorScheme.onPrimaryContainer
                            : Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}

class _InputBar extends StatefulWidget {
  final TextEditingController controller;
  final FocusNode focusNode;
  final VoidCallback onSend;
  final VoidCallback? onSendImage;
  final VoidCallback? onSendFile;
  final bool isRecording;
  final Duration recordingDuration;
  final VoidCallback onStartRecording;
  final VoidCallback onStopAndSend;
  final VoidCallback onCancelRecording;
  final VoidCallback? onCreatePoll;
  final VoidCallback? onSchedule;
  final Message? replyMessage;
  final VoidCallback? onCancelReply;
  final VoidCallback onToggleEmoji;
  final bool showEmojiIcon;
  final ValueChanged<KeyboardInsertedContent>? onContentInserted;

  const _InputBar({
    required this.controller,
    required this.focusNode,
    required this.onSend,
    this.onSendImage,
    this.onSendFile,
    required this.isRecording,
    required this.recordingDuration,
    required this.onStartRecording,
    required this.onStopAndSend,
    required this.onCancelRecording,
    this.onCreatePoll,
    this.onSchedule,
    this.replyMessage,
    this.onCancelReply,
    required this.onToggleEmoji,
    required this.showEmojiIcon,
    this.onContentInserted,
  });

  @override
  State<_InputBar> createState() => _InputBarState();
}

class _InputBarState extends State<_InputBar> {
  final _inputScrollController = ScrollController();

  String _formatDuration(Duration d) {
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  void dispose() {
    _inputScrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final colorScheme = Theme.of(context).colorScheme;
    return SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (widget.replyMessage != null)
            Container(
              padding: const EdgeInsets.fromLTRB(16, 6, 8, 6),
              decoration: BoxDecoration(
                color: colorScheme.surfaceContainerHighest,
                border: Border(
                  top: BorderSide(color: colorScheme.outlineVariant),
                  left: BorderSide(color: colorScheme.primary, width: 3),
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l.replyingTo(widget.replyMessage!.senderName),
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: colorScheme.primary,
                          ),
                        ),
                        Text(
                          widget.replyMessage!.imageUrl != null
                              ? '🖼'
                              : widget.replyMessage!.audioUrl != null
                                  ? '🎤'
                                  : widget.replyMessage!.fileUrl != null
                                      ? widget.replyMessage!.fileName ?? '📎'
                                      : widget.replyMessage!.text,
                          style: TextStyle(
                            fontSize: 12,
                            color: colorScheme.onSurfaceVariant,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, size: 18),
                    onPressed: widget.onCancelReply,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                  ),
                ],
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
            child: widget.isRecording
                ? _buildRecordingBar(context)
                : _buildNormalBar(context),
          ),
        ],
      ),
    );
  }

  Widget _buildRecordingBar(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Row(
      children: [
        IconButton(
          icon: Icon(Icons.delete_outline, color: context.colors.error),
          tooltip: l.cancel,
          onPressed: widget.onCancelRecording,
        ),
        Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
              color: context.colors.error.withAlpha(20),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: context.colors.error.withAlpha(80)),
            ),
            child: Row(
              children: [
                Icon(Icons.circle, color: context.colors.error, size: 10),
                const SizedBox(width: 8),
                Text(
                  _formatDuration(widget.recordingDuration),
                  style: const TextStyle(
                      fontFeatures: [FontFeature.tabularFigures()]),
                ),
                const SizedBox(width: 8),
                Text(l.recordingIndicator,
                    style: TextStyle(color: context.colors.onSurfaceVariant, fontSize: 12)),
              ],
            ),
          ),
        ),
        const SizedBox(width: 8),
        FilledButton(
          onPressed: widget.onStopAndSend,
          style: FilledButton.styleFrom(
            shape: const CircleBorder(),
            padding: const EdgeInsets.all(14),
          ),
          child: const Icon(Icons.send),
        ),
      ],
    );
  }

  void _showAttachMenu(BuildContext context) {
    final l = AppLocalizations.of(context);
    showModalBottomSheet(
      context: context,
      builder: (_) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.image_outlined),
              title: Text(l.sendImage),
              onTap: widget.onSendImage == null
                  ? null
                  : () {
                      Navigator.pop(context);
                      widget.onSendImage!();
                    },
            ),
            ListTile(
              leading: const Icon(Icons.attach_file),
              title: Text(l.sendFile),
              onTap: widget.onSendFile == null
                  ? null
                  : () {
                      Navigator.pop(context);
                      widget.onSendFile!();
                    },
            ),
            // Web: Sprachaufnahme erst in Stufe 2 (Safari nimmt AAC/MP4 statt
            // Opus/WebM auf — Format/Abspielbarkeit muss erst geklärt werden).
            if (!kIsWeb)
              ListTile(
                leading: const Icon(Icons.mic_outlined),
                title: Text(l.voiceRecording),
                onTap: () {
                  Navigator.pop(context);
                  widget.onStartRecording();
                },
              ),
            if (widget.onCreatePoll != null)
              ListTile(
                leading: const Icon(Icons.poll_outlined),
                title: Text(l.createPoll),
                onTap: () {
                  Navigator.pop(context);
                  widget.onCreatePoll!();
                },
              ),
            ListTile(
              leading: const Icon(Icons.schedule_outlined),
              title: Text(l.scheduleMessage),
              onTap: () {
                Navigator.pop(context);
                widget.onSchedule?.call();
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNormalBar(BuildContext context) {
    final l = AppLocalizations.of(context);
    final scheme = context.colors;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        // Pille: Emoji | Text | Anhang
        Expanded(
          child: Container(
            decoration: BoxDecoration(
              color: scheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(24),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                IconButton(
                  icon: Icon(widget.showEmojiIcon
                      ? Icons.keyboard
                      : Icons.emoji_emotions_outlined),
                  color: scheme.onSurfaceVariant,
                  onPressed: widget.onToggleEmoji,
                ),
                Expanded(
                  child: Scrollbar(
                    controller: _inputScrollController,
                    thumbVisibility: true,
                    child: TextField(
                      controller: widget.controller,
                      focusNode: widget.focusNode,
                      scrollController: _inputScrollController,
                      textCapitalization: TextCapitalization.sentences,
                      minLines: 1,
                      maxLines: 12,
                      contentInsertionConfiguration:
                          widget.onContentInserted != null
                              ? ContentInsertionConfiguration(
                                  allowedMimeTypes: const [
                                    'image/gif',
                                    'image/png',
                                    'image/jpeg',
                                    'image/webp',
                                  ],
                                  onContentInserted: widget.onContentInserted!,
                                )
                              : null,
                      decoration: InputDecoration(
                        hintText: l.messageHint,
                        border: InputBorder.none,
                        filled: false,
                        isDense: true,
                        contentPadding:
                            const EdgeInsets.symmetric(vertical: 14),
                      ),
                      onSubmitted: (_) => widget.onSend(),
                    ),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.add_circle_outline),
                  tooltip: l.attachmentTooltip,
                  color: scheme.onSurfaceVariant,
                  onPressed: () => _showAttachMenu(context),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 8),
        // Leeres Feld: Mikrofon (Sprachnachricht), sonst Senden. Im Web gibt
        // es noch keine Sprachaufnahme (siehe _showAttachMenu) — dort immer
        // Senden.
        ValueListenableBuilder<TextEditingValue>(
          valueListenable: widget.controller,
          builder: (context, value, _) {
            final showMic = !kIsWeb && value.text.trim().isEmpty;
            return FilledButton(
              onPressed: showMic ? widget.onStartRecording : widget.onSend,
              style: FilledButton.styleFrom(
                shape: const CircleBorder(),
                padding: const EdgeInsets.all(12),
                minimumSize: const Size(48, 48),
              ),
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 180),
                transitionBuilder: (child, animation) =>
                    ScaleTransition(scale: animation, child: child),
                child: Icon(
                  showMic ? Icons.mic : Icons.send,
                  key: ValueKey(showMic),
                  semanticLabel: showMic ? l.voiceRecording : null,
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}

// ── Datei-Bubble ──────────────────────────────────────────────────────────────

class _FileBubble extends StatefulWidget {
  final Message message;
  final bool isMe;

  const _FileBubble({required this.message, required this.isMe});

  @override
  State<_FileBubble> createState() => _FileBubbleState();
}

class _FileBubbleState extends State<_FileBubble> {
  bool _opening = false;

  Message get message => widget.message;
  bool get isMe => widget.isMe;

  /// Anhänge liegen im (nicht öffentlichen) Media-Bucket: ein externer
  /// Browser hätte keine Session. Deshalb authentifiziert laden und nativ mit
  /// der Standard-App öffnen bzw. im Web als Download anbieten.
  Future<void> _open() async {
    final url = message.fileUrl!;
    if (!isTrustedStorageHost(url)) {
      await openExternalUrl(url);
      return;
    }
    if (_opening) return;
    setState(() => _opening = true);
    try {
      final bytes = await loadMediaBytes(url);
      await openBytesFile(message.fileName ?? 'datei', bytes);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(
                AppLocalizations.of(context).errorMessage(e.toString()))));
      }
    } finally {
      if (mounted) setState(() => _opening = false);
    }
  }

  String _formatSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final nameColor = isMe
        ? colorScheme.onPrimary
        : colorScheme.onSecondaryContainer;
    final subColor = isMe
        ? colorScheme.onPrimary.withAlpha(180)
        : colorScheme.onSecondaryContainer.withAlpha(180);

    return GestureDetector(
      onTap: _open,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _opening
              ? SizedBox(
                  width: 32,
                  height: 32,
                  child: Padding(
                    padding: const EdgeInsets.all(6),
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: nameColor),
                  ))
              : Icon(Icons.insert_drive_file_outlined,
                  color: nameColor, size: 32),
          const SizedBox(width: 8),
          Flexible(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  message.fileName ?? 'Datei',
                  style: TextStyle(
                    color: nameColor,
                    fontWeight: FontWeight.w500,
                    decoration: TextDecoration.underline,
                    decorationColor: nameColor,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                if (message.fileSizeBytes != null)
                  Text(
                    _formatSize(message.fileSizeBytes!),
                    style: TextStyle(fontSize: 11, color: subColor),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ── Link-fähiger Text ─────────────────────────────────────────────────────────

class _LinkText extends StatelessWidget {
  final String text;
  final TextStyle? style;
  final Color? linkColor;

  const _LinkText({required this.text, this.style, this.linkColor});

  static final _pattern = RegExp(
    r'(https?://[^\s]+|www\.[^\s]+|[a-zA-Z0-9._%+\-]+@[a-zA-Z0-9.\-]+\.[a-zA-Z]{2,})',
    caseSensitive: false,
  );

  Future<void> _launch(String raw) async {
    String urlStr = raw;
    if (!urlStr.startsWith('http') && urlStr.contains('@')) {
      urlStr = 'mailto:$urlStr';
    } else if (urlStr.startsWith('www.')) {
      urlStr = 'https://$urlStr';
    }
    final uri = Uri.tryParse(urlStr);
    if (uri != null && await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  @override
  Widget build(BuildContext context) {
    final spans = <InlineSpan>[];
    int last = 0;
    for (final match in _pattern.allMatches(text)) {
      if (match.start > last) {
        spans.add(TextSpan(text: text.substring(last, match.start), style: style));
      }
      final raw = match.group(0)!;
      spans.add(TextSpan(
        text: raw,
        style: (style ?? const TextStyle()).copyWith(
          color: linkColor ?? context.colors.primary,
          decoration: TextDecoration.underline,
          decorationColor: linkColor ?? context.colors.primary,
        ),
        recognizer: TapGestureRecognizer()..onTap = () => _launch(raw),
      ));
      last = match.end;
    }
    if (last < text.length) {
      spans.add(TextSpan(text: text.substring(last), style: style));
    }
    return RichText(text: TextSpan(children: spans));
  }
}

// ── Poll bubble ───────────────────────────────────────────────────────────────

class _PollBubble extends ConsumerStatefulWidget {
  final String convId;
  final String pollId;
  final bool isMe;
  final List<OrgMember>? members;

  const _PollBubble({
    required this.convId,
    required this.pollId,
    required this.isMe,
    this.members,
  });

  @override
  ConsumerState<_PollBubble> createState() => _PollBubbleState();
}

class _PollBubbleState extends ConsumerState<_PollBubble> {
  bool _voting = false;

  Future<void> _vote(String optionId) async {
    if (_voting) return;
    setState(() => _voting = true);
    try {
      await ref
          .read(chatServiceProvider)
          .castVote(widget.convId, widget.pollId, optionId);
    } finally {
      if (mounted) setState(() => _voting = false);
    }
  }

  Future<void> _close() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        final ld = AppLocalizations.of(ctx);
        return AlertDialog(
          title: Text(ld.endPollTitle),
          content: Text(ld.endPollContent),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: Text(ld.cancel)),
            FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: Text(ld.endPoll)),
          ],
        );
      },
    );
    if (confirmed == true) {
      await ref
          .read(chatServiceProvider)
          .closePoll(widget.convId, widget.pollId);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final pollAsync = ref.watch(
        pollProvider((convId: widget.convId, pollId: widget.pollId)));
    final currentUid = ref.read(authStateProvider).value?.uid ?? '';
    final scheme = Theme.of(context).colorScheme;
    final onColor = widget.isMe ? scheme.onPrimary : null;
    final labelColor = onColor ?? scheme.onSurface;
    final barColor = widget.isMe ? scheme.onPrimary.withAlpha(180) : scheme.primary;
    final barBg = widget.isMe
        ? scheme.onPrimary.withAlpha(40)
        : scheme.surfaceContainerHighest;

    return pollAsync.when(
      loading: () => const SizedBox(
          width: 200,
          child: Center(child: CircularProgressIndicator(strokeWidth: 2))),
      error: (e, _) =>
          Text('Fehler', style: TextStyle(fontSize: 12, color: onColor)),
      data: (poll) {
        if (poll == null) return const SizedBox.shrink();
        final isExpired = poll.expiresAt != null &&
            DateTime.now().isAfter(poll.expiresAt!);
        final effectivelyClosed = poll.isClosed || isExpired;
        final hasVoted = poll.hasVoted(currentUid);
        final showResults = hasVoted || effectivelyClosed;
        final canClose = !effectivelyClosed && poll.createdBy == currentUid;
        final dimColor = (onColor ?? context.colors.onSurfaceVariant).withAlpha(180);

        void showAllVoters() {
          showDialog<void>(
            context: context,
            builder: (ctx) {
              final ld = AppLocalizations.of(ctx);
              return AlertDialog(
                title: Text(ld.pollVotersTitle),
                content: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: poll.options.map((opt) {
                      final voterUids = poll.votesFor(opt.id);
                      final names = voterUids.map((uid) {
                        final m = widget.members
                            ?.where((m) => m.uid == uid)
                            .firstOrNull;
                        return m?.displayName ?? uid;
                      }).toList()..sort();
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(children: [
                              Expanded(
                                child: Text(opt.text,
                                    style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 12)),
                              ),
                              Text('${voterUids.length}',
                                  style: TextStyle(
                                      fontSize: 12,
                                      color: context.colors.onSurfaceVariant)),
                            ]),
                            const SizedBox(height: 4),
                            if (names.isEmpty)
                              Padding(
                                padding: const EdgeInsets.only(left: 8),
                                child: Text('—',
                                    style: TextStyle(color: context.colors.onSurfaceVariant)),
                              )
                            else
                              ...names.map((n) => Padding(
                                    padding: const EdgeInsets.fromLTRB(8, 1, 0, 1),
                                    child: Text(n,
                                        style: const TextStyle(fontSize: 12)),
                                  )),
                          ],
                        ),
                      );
                    }).toList(),
                  ),
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: Text(ld.close),
                  ),
                ],
              );
            },
          );
        }

        return SizedBox(
          width: 260,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                Icon(Icons.poll_outlined, size: 14, color: dimColor),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    effectivelyClosed
                        ? (isExpired && !poll.isClosed
                            ? l.pollExpired
                            : l.pollClosed)
                        : l.poll,
                    style: TextStyle(fontSize: 11, color: dimColor),
                  ),
                ),
                if (poll.isAnonymous) ...[
                  Icon(Icons.lock_outline, size: 13, color: dimColor),
                  const SizedBox(width: 4),
                ],
                if (canClose)
                  GestureDetector(
                    onTap: _close,
                    child: Icon(Icons.stop_circle_outlined,
                        size: 16, color: onColor ?? context.colors.error),
                  ),
              ]),
              if (poll.expiresAt != null && !effectivelyClosed) ...[
                const SizedBox(height: 2),
                Text(
                  l.pollExpiresOn(
                    '${poll.expiresAt!.day.toString().padLeft(2, '0')}.'
                    '${poll.expiresAt!.month.toString().padLeft(2, '0')}.'
                    '${poll.expiresAt!.year}  '
                    '${poll.expiresAt!.hour.toString().padLeft(2, '0')}:'
                    '${poll.expiresAt!.minute.toString().padLeft(2, '0')}',
                  ),
                  style: TextStyle(fontSize: 11, color: dimColor),
                ),
              ],
              const SizedBox(height: 6),
              Text(poll.question,
                  style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                      color: labelColor)),
              const SizedBox(height: 8),
              if (!poll.isAnonymous && poll.totalVoters > 0) ...[
                Center(
                  child: GestureDetector(
                    onTap: showAllVoters,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.people_outline, size: 13, color: barColor),
                        const SizedBox(width: 4),
                        Text(
                          l.pollDetailsButton,
                          style: TextStyle(
                            fontSize: 11,
                            color: barColor,
                            decoration: TextDecoration.underline,
                            decorationColor: barColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 6),
              ],
              ...poll.options.map((opt) {
                final voterUids = poll.votesFor(opt.id);
                final count = voterUids.length;
                final total = poll.totalVoters;
                final pct = total > 0 ? count / total : 0.0;
                final myVote = poll.hasVotedFor(currentUid, opt.id);

                return GestureDetector(
                  onTap: (!effectivelyClosed && !_voting) ? () => _vote(opt.id) : null,
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(children: [
                          Icon(
                            myVote
                                ? Icons.check_circle
                                : Icons.radio_button_unchecked,
                            size: 14,
                            color: myVote ? barColor : (onColor ?? context.colors.onSurfaceVariant),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                              child: Text(opt.text,
                                  style: TextStyle(
                                      fontSize: 12, color: labelColor))),
                          if (showResults)
                            Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 6),
                              child: Text(
                                '$count',
                                style: TextStyle(fontSize: 12, color: dimColor),
                              ),
                            ),
                        ]),
                        if (showResults) ...[
                          const SizedBox(height: 3),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(4),
                            child: LinearProgressIndicator(
                              value: pct,
                              minHeight: 4,
                              backgroundColor: barBg,
                              valueColor:
                                  AlwaysStoppedAnimation<Color>(barColor),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                );
              }),
              Text(
                poll.totalVoters == 1 ? l.oneVote : l.votes(poll.totalVoters),
                style: TextStyle(fontSize: 11, color: dimColor),
              ),
            ],
          ),
        );
      },
    );
  }
}

// ── Voice message player ──────────────────────────────────────────────────────

class _VoicePlayer extends StatefulWidget {
  final String audioUrl;
  final int? durationMs;
  final bool isMe;

  const _VoicePlayer({
    required this.audioUrl,
    this.durationMs,
    required this.isMe,
  });

  @override
  State<_VoicePlayer> createState() => _VoicePlayerState();
}

class _VoicePlayerState extends State<_VoicePlayer> {
  final _player = AudioPlayer();
  PlayerState _state = PlayerState.stopped;
  Duration _position = Duration.zero;
  Duration _total = Duration.zero;

  @override
  void initState() {
    super.initState();
    if (widget.durationMs != null) {
      _total = Duration(milliseconds: widget.durationMs!);
    }
    _player.onPlayerStateChanged.listen((s) {
      if (mounted) setState(() => _state = s);
    });
    _player.onPositionChanged.listen((p) {
      if (mounted) setState(() => _position = p);
    });
    _player.onDurationChanged.listen((d) {
      if (mounted) setState(() => _total = d);
    });
    _player.onPlayerComplete.listen((_) {
      if (mounted) setState(() => _position = Duration.zero);
    });
  }

  @override
  void dispose() {
    _player.dispose();
    super.dispose();
  }

  Source? _source;
  bool _loading = false;

  /// Medien-Bucket-Dateien brauchen Auth, die `UrlSource` nicht mitsenden
  /// kann → über den Medien-Cache laden: nativ als Datei, im Web als Bytes
  /// (audioplayers_web macht daraus eine Data-URI).
  Future<Source> _loadSource() async {
    final url = widget.audioUrl;
    if (!isTrustedStorageHost(url)) return UrlSource(url);
    final file = await loadMediaFile(url);
    final path = file.path;
    if (path != null) return DeviceFileSource(path);
    // Die View-URL hat keine Endung → Format an der Signatur erkennen
    // (Web nimmt WebM auf, Android/Windows M4A).
    final bytes = await file.readBytes();
    final isWebm = bytes.length > 4 &&
        bytes[0] == 0x1A && bytes[1] == 0x45 &&
        bytes[2] == 0xDF && bytes[3] == 0xA3;
    return BytesSource(bytes, mimeType: isWebm ? 'audio/webm' : 'audio/mp4');
  }

  Future<void> _togglePlay() async {
    if (_loading) return;
    if (_state == PlayerState.playing) {
      await _player.pause();
      return;
    }
    if (_state == PlayerState.paused) {
      await _player.resume();
      return;
    }
    try {
      if (_source == null) {
        setState(() => _loading = true);
        _source = await _loadSource();
      }
      await _player.play(_source!);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(
                AppLocalizations.of(context).errorMessage(e.toString()))));
      }
    } finally {
      if (mounted && _loading) setState(() => _loading = false);
    }
  }

  String _fmt(Duration d) {
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final isPlaying = _state == PlayerState.playing;
    final progress = _total.inMilliseconds > 0
        ? (_position.inMilliseconds / _total.inMilliseconds).clamp(0.0, 1.0)
        : 0.0;
    final onColor =
        widget.isMe ? Theme.of(context).colorScheme.onPrimary : null;

    return SizedBox(
      width: 220,
      child: Row(
        children: [
          IconButton(
            icon: _loading
                ? SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: onColor))
                : Icon(isPlaying ? Icons.pause : Icons.play_arrow,
                    color: onColor),
            onPressed: _togglePlay,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                LinearProgressIndicator(
                  value: progress,
                  backgroundColor: (onColor ?? context.colors.onSurfaceVariant).withAlpha(60),
                  color: onColor ?? Theme.of(context).colorScheme.primary,
                  minHeight: 3,
                  borderRadius: BorderRadius.circular(2),
                ),
                const SizedBox(height: 2),
                Text(
                  '${_fmt(_position)} / ${_fmt(_total)}',
                  style: TextStyle(fontSize: 11, color: onColor ?? context.colors.onSurfaceVariant),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ── Fullscreen-Bildbetrachter mit Speichern-Option ────────────────────────────

class _FullscreenImageDialog extends StatefulWidget {
  final List<String> imageUrls;
  final int initialIndex;
  const _FullscreenImageDialog({
    required this.imageUrls,
    this.initialIndex = 0,
  });

  @override
  State<_FullscreenImageDialog> createState() => _FullscreenImageDialogState();
}

class _FullscreenImageDialogState extends State<_FullscreenImageDialog> {
  bool _saving = false;
  late int _index = widget.initialIndex;
  late final PageController _pageController =
      PageController(initialPage: widget.initialIndex);

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() => _saving = true);
    final l = AppLocalizations.of(context);
    try {
      final uri = Uri.parse(widget.imageUrls[_index]);
      var fileName = uri.pathSegments.last.split('?').first;
      if (!RegExp(r'\.(jpe?g|png|webp|gif)$', caseSensitive: false)
          .hasMatch(fileName)) {
        fileName = 'image_${DateTime.now().millisecondsSinceEpoch}.jpg';
      }

      // Über den Medien-Cache: authentifiziert und meist ohne erneuten Download.
      final bytes = await loadMediaBytes(widget.imageUrls[_index]);

      final savedPath = await FilePicker.saveFile(
        fileName: fileName,
        bytes: bytes,
      );

      if (savedPath != null && mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(l.imageSaved)));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(l.errorMessage(e.toString()))));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Dialog.fullscreen(
      backgroundColor: Colors.black,
      child: Stack(
        children: [
          PageView.builder(
            controller: _pageController,
            itemCount: widget.imageUrls.length,
            onPageChanged: (i) => setState(() => _index = i),
            itemBuilder: (_, i) => Center(
              child: InteractiveViewer(
                minScale: 0.5,
                maxScale: 5.0,
                child: MediaNetworkImage(
                  imageUrl: widget.imageUrls[i],
                  fit: BoxFit.contain,
                  placeholder: (_, _) => const Center(
                      child: CircularProgressIndicator(color: Colors.white)),
                  errorWidget: (_, _, _) => const Icon(
                      Icons.broken_image, color: Colors.white, size: 64),
                ),
              ),
            ),
          ),
          if (widget.imageUrls.length > 1)
            Positioned(
              top: 28,
              left: 20,
              child: Text(
                '${_index + 1} / ${widget.imageUrls.length}',
                style: const TextStyle(color: Colors.white, fontSize: 16),
              ),
            ),
          Positioned(
            top: 16,
            right: 16,
            child: Row(
              children: [
                Tooltip(
                  message: l.saveImage,
                  child: _saving
                      ? const Padding(
                          padding: EdgeInsets.all(12),
                          child: SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                                color: Colors.white, strokeWidth: 2),
                          ),
                        )
                      : IconButton(
                          icon: const Icon(Icons.download,
                              color: Colors.white),
                          onPressed: _save,
                        ),
                ),
                IconButton(
                  icon: const Icon(Icons.close, color: Colors.white),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DeletedLabel extends StatelessWidget {
  final IconData icon;
  final String text;
  final Color color;
  final double iconSize;
  final double fontSize;
  final bool italic;
  final bool bold;

  const _DeletedLabel({
    required this.icon,
    required this.text,
    required this.color,
    this.iconSize = 14,
    this.fontSize = 12,
    this.italic = false,
    this.bold = false,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: iconSize, color: color),
        SizedBox(width: iconSize > 12 ? 6 : 3),
        Text(
          text,
          style: TextStyle(
            fontSize: fontSize,
            color: color,
            fontStyle: italic ? FontStyle.italic : FontStyle.normal,
            fontWeight: bold ? FontWeight.bold : FontWeight.normal,
          ),
        ),
      ],
    );
  }
}

/// Konten, die `delete-account` gelöscht hat, stehen als [kDeletedUserName]
/// in den Nachrichten — in der App-Sprache anzeigen.
String _localizedSenderName(String name, AppLocalizations l) =>
    name == kDeletedUserName ? l.deletedUser : name;
