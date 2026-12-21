import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../widgets/motion.dart';

/// Geteilte Ansicht auf breiten Bildschirmen (iPad quer, Web/PC): links die
/// Organisation mit ihrer Chat-Liste, rechts der Chat.
///
/// Aufbau: Ein Chat bleibt eine eigene Seite unter `/chat/:id` — daran hängen
/// Gelesen-Markieren (`_isTopChat`), Benachrichtigungen
/// (`openChatFromNotification`) und Teilen. Ist das Fenster breit genug,
/// zeigt diese Seite links zusätzlich die Organisation ([ChatSplitScope]);
/// `/org/:id` zeigt rechts einen Hinweis. Ein Chat-Wechsel in der linken
/// Liste ersetzt die Chat-Seite ([openChat]), statt Seiten zu stapeln.
const double kSplitViewBreakpoint = 840;

/// Ist das Fenster breit genug für Liste + Chat nebeneinander?
bool isSplitView(BuildContext context) =>
    MediaQuery.sizeOf(context).width >= kSplitViewBreakpoint;

/// Liste links (feste Breite), Trennlinie, Inhalt rechts.
class SplitView extends StatelessWidget {
  final Widget list;
  final Widget detail;

  const SplitView({super.key, required this.list, required this.detail});

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final listWidth = (width * 0.36).clamp(320.0, 420.0);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Eigener Messenger für den Chat rechts: sonst zeigen beide
        // Scaffolds derselben Seite jede SnackBar (doppelt). Die linke
        // Spalte nutzt den App-Messenger — ihre Aktionen wechseln oft die
        // Seite (anderer Chat, Chat gelöscht, Org verlassen), und ein
        // Messenger dieser Seite nähme die SnackBar mit (Release-Review 338).
        SizedBox(width: listWidth, child: list),
        const VerticalDivider(width: 1, thickness: 1),
        Expanded(child: ScaffoldMessenger(child: detail)),
      ],
    );
  }
}

/// Markiert die linke Organisations-Spalte neben einem geöffneten Chat.
/// Chat-Kacheln heben [selectedChatId] hervor; [openChat] ersetzt dann die
/// Chat-Seite, statt eine weitere zu stapeln.
class ChatSplitScope extends InheritedWidget {
  final String selectedChatId;

  const ChatSplitScope({
    super.key,
    required this.selectedChatId,
    required super.child,
  });

  static ChatSplitScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ChatSplitScope>();

  @override
  bool updateShouldNotify(ChatSplitScope oldWidget) =>
      oldWidget.selectedChatId != selectedChatId;
}

/// Öffnet einen Chat aus einer Liste. Neben einem offenen Chat (geteilte
/// Ansicht) wird die Chat-Seite ersetzt — „Zurück“ führt dann nicht durch
/// alle zuvor angeklickten Chats.
void openChat(BuildContext context, String convId, {Object? extra}) {
  final scope = ChatSplitScope.maybeOf(context);
  if (scope != null) {
    if (scope.selectedChatId == convId) return;
    context.pushReplacement('/chat/$convId', extra: extra);
  } else {
    context.push('/chat/$convId', extra: extra);
  }
}

/// Liegt diese (linke) Spalte gerade verdeckt unter einer Chat-Seite, die
/// selbst eine Organisations-Spalte zeigt? Dann muss sie nicht periodisch
/// nachladen — die sichtbare Spalte tut das.
bool isCoveredSplitPane(BuildContext context) =>
    isSplitView(context) && !(ModalRoute.of(context)?.isCurrent ?? true);

/// Gemeinsamer Speicher für Scroll-Positionen der Organisations-Spalte: jede
/// Chat-Seite baut ihre eigene Spalte, die Liste soll beim Chat-Wechsel aber
/// nicht nach oben springen.
final Map<String, PageStorageBucket> _orgPaneBuckets = {};

PageStorageBucket orgPaneStorage(String orgId) =>
    _orgPaneBuckets.putIfAbsent(orgId, PageStorageBucket.new);

/// Seite für `/chat/:id`: schmal der übliche Übergang der Plattform, in der
/// geteilten Ansicht ein kurzes Überblenden — links steht dieselbe
/// Organisation, nur der Chat rechts wechselt sichtbar.
class SplitAwarePage<T> extends Page<T> {
  final Widget child;

  const SplitAwarePage({
    required this.child,
    super.key,
    super.name,
    super.arguments,
    super.restorationId,
  });

  @override
  Route<T> createRoute(BuildContext context) => _SplitAwareRoute<T>(this);
}

class _SplitAwareRoute<T> extends PageRoute<T>
    with MaterialRouteTransitionMixin<T> {
  _SplitAwareRoute(SplitAwarePage<T> page) : super(settings: page);

  SplitAwarePage<T> get _page => settings as SplitAwarePage<T>;

  bool get _split => navigator != null && isSplitView(navigator!.context);

  @override
  Widget buildContent(BuildContext context) => _page.child;

  @override
  bool get maintainState => true;

  @override
  bool get fullscreenDialog => false;

  @override
  String get debugLabel => '${super.debugLabel}(${_page.name})';

  @override
  Duration get transitionDuration =>
      _split ? Motion.short : super.transitionDuration;

  @override
  Duration get reverseTransitionDuration =>
      _split ? Motion.short : super.reverseTransitionDuration;

  // Die Seite darunter soll in der geteilten Ansicht nicht wegrutschen.
  @override
  DelegatedTransitionBuilder? get delegatedTransition =>
      _split ? null : super.delegatedTransition;

  @override
  bool canTransitionFrom(TransitionRoute<dynamic> previousRoute) =>
      !_split && super.canTransitionFrom(previousRoute);

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (!isSplitView(context)) {
      return super.buildTransitions(
        context,
        animation,
        secondaryAnimation,
        child,
      );
    }
    return FadeTransition(
      opacity: CurvedAnimation(parent: animation, curve: Curves.easeOut),
      child: child,
    );
  }
}
