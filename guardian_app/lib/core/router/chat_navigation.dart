import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

final _chatPathPattern = RegExp(r'^/chat/([^/]+)$');

/// Liefert die Chat-ID, wenn [path] eine Chat-Route ist, sonst `null`.
String? chatIdFromPath(String path) =>
    _chatPathPattern.firstMatch(path)?.group(1);

/// Pfad der **obersten** Seite. `router.state` berücksichtigt per `push`
/// gestapelte Routen — `routerDelegate.currentConfiguration.uri` dagegen
/// bleibt beim Pfad der Basis-Route (z. B. `/org/…`), wenn der Chat per
/// `context.push` geöffnet wurde. Leer, solange der Router noch keine Route hat.
String currentTopPath(GoRouter router) {
  try {
    return router.state.uri.path;
  } catch (_) {
    return '';
  }
}

/// ID des Chats, der gerade die oberste Seite ist, sonst `null`.
String? openChatId(GoRouter router) => chatIdFromPath(currentTopPath(router));

/// Entscheidet, wie ein Chat aus einer Benachrichtigung geöffnet wird, ohne
/// Chat-Seiten zu stapeln (sonst braucht es mehrere „Zurück", um den Chat zu
/// verlassen).
enum ChatOpenAction {
  /// Der Chat ist bereits die oberste Seite → nichts tun.
  none,

  /// Ein anderer Chat liegt oben → ersetzen statt stapeln.
  replace,

  /// Kein Chat offen → normal auf den Stapel legen.
  push,
}

ChatOpenAction chatOpenActionFor(String currentPath, String convId) {
  final openChatId = chatIdFromPath(currentPath);
  if (openChatId == null) return ChatOpenAction.push;
  return openChatId == convId ? ChatOpenAction.none : ChatOpenAction.replace;
}

/// Öffnet [convId] aus einer Benachrichtigung. „Zurück" führt danach immer
/// auf die Seite unter dem Chat (Übersicht), egal wie viele Benachrichtigungen
/// zuvor geöffnet wurden.
void openChatFromNotification(GoRouter router, String convId, {String? title}) {
  // Leer, wenn der Router noch keine Route aufgebaut hat (sehr früher Kaltstart).
  final currentPath = currentTopPath(router);
  final location = '/chat/$convId';
  switch (chatOpenActionFor(currentPath, convId)) {
    case ChatOpenAction.none:
      return;
    case ChatOpenAction.replace:
      router.pushReplacement(location, extra: title);
    case ChatOpenAction.push:
      router.push(location, extra: title);
  }
}

final _chessPathPattern = RegExp(r'^/chess/([^/]+)$');

/// Liefert die Partie-ID, wenn [path] eine Schach-Route ist, sonst `null`.
String? chessIdFromPath(String path) =>
    _chessPathPattern.firstMatch(path)?.group(1);

/// Öffnet eine Schachpartie aus einer Benachrichtigung — wie
/// [openChatFromNotification] ohne Seiten zu stapeln.
void openChessFromNotification(GoRouter router, String gameId) {
  final currentPath = currentTopPath(router);
  final openId = chessIdFromPath(currentPath);
  final location = '/chess/$gameId';
  if (openId == gameId) return;
  if (openId != null) {
    router.pushReplacement(location);
  } else {
    router.push(location);
  }
}

// Seiten, die eine Benachrichtigung öffnen darf (`targetPath` in
// appwrite/functions/_shared/web-push.js). Das Ziel steht im Web in der
// Adresse („?open=…“) und kann damit von jedem Link kommen.
final _notificationTargetPattern = RegExp(
    r'^/(organizations|relationships|(org|chat|chess)/[A-Za-z0-9][A-Za-z0-9._-]*)$');

bool isNotificationTarget(String path) =>
    _notificationTargetPattern.hasMatch(path);

// Auf diesen Seiten leitet der Router selbst weiter (Start, Login) — ein jetzt
// geöffnetes Ziel ginge dabei verloren.
const _transitPaths = {
  '',
  '/splash',
  '/login',
  '/connection-error',
  '/update-required',
};

String? _waitingTarget;

/// Öffnet das Ziel einer Benachrichtigung aus dem Browser. Startet die App
/// gerade erst oder ist niemand angemeldet, wartet das Ziel, bis die
/// Übersicht steht. Unbekannte Pfade werden ignoriert.
void openPathFromNotification(GoRouter router, String path) {
  if (!isNotificationTarget(path)) return;
  final alreadyWaiting = _waitingTarget != null;
  _waitingTarget = path; // das zuletzt angetippte Ziel gewinnt
  if (alreadyWaiting || _openWaitingTarget(router)) return;

  late final VoidCallback listener;
  listener = () {
    // Erst nach dem Frame: der Navigator baut die neue Seite gerade noch.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_waitingTarget == null || _openWaitingTarget(router)) {
        router.routerDelegate.removeListener(listener);
      }
    });
  };
  router.routerDelegate.addListener(listener);
}

bool _openWaitingTarget(GoRouter router) {
  final current = currentTopPath(router);
  if (_transitPaths.contains(current)) return false;
  final path = _waitingTarget!;
  _waitingTarget = null;
  if (path == current) return true;
  final convId = chatIdFromPath(path);
  final gameId = chessIdFromPath(path);
  if (convId != null) {
    openChatFromNotification(router, convId);
  } else if (gameId != null) {
    openChessFromNotification(router, gameId);
  } else if (path == '/organizations') {
    router.go(path);
  } else {
    router.push(path);
  }
  return true;
}

/// Pfad der Seite direkt **unter** der obersten Seite, sonst leer.
/// Per `push` gestapelte Seiten liegen als [ImperativeRouteMatch] im Stapel.
String pathBelowTop(GoRouter router) {
  try {
    final matches = router.routerDelegate.currentConfiguration.matches;
    if (matches.length < 2) return '';
    final below = matches[matches.length - 2];
    return below is ImperativeRouteMatch
        ? below.matches.uri.path
        : below.matchedLocation;
  } catch (_) {
    return '';
  }
}

/// Liegt [location] direkt unter der obersten Seite, geht es zurück statt
/// eine weitere Seite zu stapeln (Chat ↔ Partie). Liefert `true`, wenn
/// zurückgegangen wurde.
bool popIfBelow(GoRouter router, String location) {
  if (pathBelowTop(router) != location || !router.canPop()) return false;
  router.pop();
  return true;
}
