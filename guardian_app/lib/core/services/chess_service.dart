import 'dart:async';
import 'dart:convert';

import 'package:appwrite/appwrite.dart';

import '../appwrite_client.dart' show RealtimeBroadcaster, FunctionsRawExecution;
import '../models/chess_game.dart';
import '../models/chess_prefs.dart';

/// Schach: Partien lesen (nur eigene — die Doc-ACL lässt nichts anderes zu)
/// und alle Aktionen über die Callable `chess-action`.
///
/// Aktionen laufen synchron: die App braucht die Antwort (Zug angenommen
/// oder abgelehnt). Züge sind beim Fernschach selten, und ungültige Züge fängt
/// das Brett schon lokal ab.
class ChessService {
  ChessService({
    required Client client,
    required RealtimeBroadcaster broadcaster,
    required String uid,
  })  : _db = Databases(client),
        _functions = Functions(client),
        _broadcaster = broadcaster,
        _uid = uid;

  final Databases _db;
  final Functions _functions;
  final RealtimeBroadcaster _broadcaster;
  final String _uid;

  static const _fnId = 'chess-action';
  static const _selfServiceId = 'self-service';
  static const _dbId = 'guardian';
  static const _colGames = 'chess_games';
  static const _colUsers = 'users';

  String get _channel => 'databases.$_dbId.collections.$_colGames.documents';

  // ── Lesen ──────────────────────────────────────────────────────────────────

  /// Eigene Partien einer Org (alle Status), neueste Aktivität zuerst.
  Stream<List<ChessGame>> watchMyGames(String orgId) {
    late StreamController<List<ChessGame>> ctrl;
    StreamSubscription? sub;

    Future<void> reload() async {
      if (ctrl.isClosed || _uid.isEmpty) return;
      try {
        final result = await _db.listDocuments(
          databaseId: _dbId,
          collectionId: _colGames,
          queries: [
            Query.equal('orgId', orgId),
            Query.or([
              Query.equal('whiteUid', _uid),
              Query.equal('blackUid', _uid),
            ]),
            Query.orderDesc('lastMoveAt'),
            Query.limit(200),
          ],
        );
        final games = result.documents
            .map((d) => ChessGame.fromAppwrite({r'$id': d.$id, ...d.data}))
            .toList();
        if (!ctrl.isClosed) ctrl.add(games);
      } catch (e) {
        if (!ctrl.isClosed) ctrl.addError(e);
      }
    }

    void dispose() {
      sub?.cancel();
      ctrl.close();
    }

    ctrl = StreamController(onCancel: dispose);
    sub = _broadcaster.stream(_channel).listen((msg) {
      // Leeres Resync-Event (reconnect) oder eine Partie dieser Org.
      if (msg.events.isEmpty || msg.payload['orgId'] == orgId) reload();
    }, onDone: dispose, onError: (_) {});
    reload();
    return ctrl.stream;
  }

  Stream<ChessGame> watchGame(String gameId) {
    late StreamController<ChessGame> ctrl;
    StreamSubscription? sub;

    Future<void> reload() async {
      if (ctrl.isClosed) return;
      try {
        final doc = await _db.getDocument(
          databaseId: _dbId,
          collectionId: _colGames,
          documentId: gameId,
        );
        if (!ctrl.isClosed) {
          ctrl.add(ChessGame.fromAppwrite({r'$id': doc.$id, ...doc.data}));
        }
      } catch (e) {
        if (!ctrl.isClosed) ctrl.addError(e);
      }
    }

    void dispose() {
      sub?.cancel();
      ctrl.close();
    }

    ctrl = StreamController(onCancel: dispose);
    sub = _broadcaster.stream('$_channel.$gameId').listen((msg) {
      if (msg.events.isEmpty || msg.payload[r'$id'] != gameId) {
        reload();
      } else if (!ctrl.isClosed) {
        ctrl.add(ChessGame.fromAppwrite(Map<String, dynamic>.from(msg.payload)));
      }
    }, onDone: dispose, onError: (_) {});
    reload();
    return ctrl.stream;
  }

  // ── Aktionen ───────────────────────────────────────────────────────────────

  Future<ChessGame> _call(Map<String, dynamic> payload) async {
    final result = await _functions.callJson(_fnId, payload);
    return ChessGame.fromAppwrite(
        Map<String, dynamic>.from(result['game'] as Map));
  }

  /// [color]: 'white' | 'black' | 'random'
  Future<ChessGame> challenge(String convId, {String color = 'random'}) =>
      _call({'action': 'challenge', 'convId': convId, 'color': color});

  Future<ChessGame> accept(String gameId) =>
      _call({'action': 'accept', 'gameId': gameId});

  Future<ChessGame> decline(String gameId) =>
      _call({'action': 'decline', 'gameId': gameId});

  Future<ChessGame> cancel(String gameId) =>
      _call({'action': 'cancel', 'gameId': gameId});

  Future<ChessGame> move(ChessGame game, String from, String to,
          {String? promotion}) =>
      _call({
        'action': 'move',
        'gameId': game.id,
        'from': from,
        'to': to,
        'promotion': ?promotion,
        'expectedMoveCount': game.moveCount,
      });

  Future<ChessGame> resign(String gameId) =>
      _call({'action': 'resign', 'gameId': gameId});

  Future<ChessGame> offerDraw(String gameId) =>
      _call({'action': 'offerDraw', 'gameId': gameId});

  Future<ChessGame> respondDraw(String gameId, {required bool accept}) =>
      _call({'action': 'respondDraw', 'gameId': gameId, 'accept': accept});

  // ── Design-Einstellungen (users.chessPrefsJson) ────────────────────────────

  Stream<ChessPrefs> watchPrefs() {
    late StreamController<ChessPrefs> ctrl;
    StreamSubscription? sub;

    void emit(Map<String, dynamic> data) {
      if (ctrl.isClosed) return;
      Map<String, dynamic>? map;
      try {
        final raw = data['chessPrefsJson'] as String?;
        if (raw != null && raw.isNotEmpty) {
          map = Map<String, dynamic>.from(jsonDecode(raw) as Map);
        }
      } catch (_) {}
      ctrl.add(ChessPrefs.fromMap(map));
    }

    Future<void> reload() async {
      if (ctrl.isClosed || _uid.isEmpty) return;
      try {
        final doc = await _db.getDocument(
            databaseId: _dbId, collectionId: _colUsers, documentId: _uid);
        emit(doc.data);
      } catch (_) {
        if (!ctrl.isClosed) ctrl.add(const ChessPrefs());
      }
    }

    void dispose() {
      sub?.cancel();
      ctrl.close();
    }

    ctrl = StreamController(onCancel: dispose);
    sub = _broadcaster
        .stream('databases.$_dbId.collections.$_colUsers.documents.$_uid')
        .listen((msg) {
      if (msg.events.isEmpty) {
        reload();
      } else {
        emit(Map<String, dynamic>.from(msg.payload));
      }
    }, onDone: dispose, onError: (_) {});
    reload();
    return ctrl.stream;
  }

  Future<void> savePrefs(ChessPrefs prefs) => _functions
      .callJson(_selfServiceId, {'action': 'setChessPrefs', 'prefs': prefs.toMap()});
}
