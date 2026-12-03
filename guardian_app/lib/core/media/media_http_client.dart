import 'dart:async';

import 'package:http/http.dart' as http;

/// Header, mit dem Appwrite einen Request per JWT authentifiziert.
const appwriteJwtHeader = 'X-Appwrite-JWT';

/// Hält ein kurzlebiges Appwrite-JWT für Medien-Requests vor.
///
/// Ein JWT (`Account.createJWT`) ist [jwtDuration] gültig; wir erneuern es nach
/// [refreshAfter], damit kein Request mit einem gerade ablaufenden Token
/// losgeht. Parallele Anfragen teilen sich einen laufenden Abruf.
/// [reset] (Login/Nutzerwechsel/Logout) verwirft das Token. Ein Abruf, der vor
/// dem Reset gestartet wurde, wird danach nicht mehr übernommen (sonst landet
/// das JWT des alten Nutzers im Cache).
class MediaAuth {
  MediaAuth({
    Future<String> Function()? createJwt,
    DateTime Function()? now,
    this.refreshAfter = const Duration(minutes: 25),
  })  : _createJwt = createJwt,
        _now = now ?? DateTime.now;

  /// Laufzeit, die beim Erzeugen angefordert wird (Sekunden, max. 3600).
  static const jwtDuration = 1800;

  final Duration refreshAfter;
  final DateTime Function() _now;
  Future<String> Function()? _createJwt;

  String? _jwt;
  DateTime? _fetchedAt;
  Future<String>? _inFlight;
  int _generation = 0;

  /// Setzt die Quelle für neue JWTs (z. B. `Account(client).createJWT`).
  set createJwt(Future<String> Function() f) => _createJwt = f;

  bool get isConfigured => _createJwt != null;

  /// Liefert ein gültiges JWT. [forceRefresh] holt in jedem Fall ein neues,
  /// z. B. nachdem der Server ein Token mit 401 abgelehnt hat.
  Future<String> token({bool forceRefresh = false}) {
    final create = _createJwt;
    if (create == null) {
      return Future.error(StateError('MediaAuth not configured'));
    }
    final jwt = _jwt;
    final fetchedAt = _fetchedAt;
    if (!forceRefresh &&
        jwt != null &&
        fetchedAt != null &&
        _now().difference(fetchedAt) < refreshAfter) {
      return Future.value(jwt);
    }
    final running = _inFlight;
    if (running != null) return running;

    final generation = _generation;
    final future = create().then((value) {
      if (generation == _generation) {
        _jwt = value;
        _fetchedAt = _now();
      }
      return value;
    }).whenComplete(() {
      if (generation == _generation) _inFlight = null;
    });
    _inFlight = future;
    return future;
  }

  /// Verwirft das gecachte JWT (Login, Nutzerwechsel, Logout).
  void reset() {
    _generation++;
    _jwt = null;
    _fetchedAt = null;
    _inFlight = null;
  }
}

/// HTTP-Client für Medien: authentifiziert Requests an den Appwrite-Server,
/// alle anderen URLs (Tenor, Giphy, Klipy …) laufen unverändert über
/// [plainInner]. Das JWT geht nie an Dritte.
///
/// „Appwrite-Server“ heißt: exakt derselbe Origin wie [appwriteOrigin] —
/// https, gleicher Host, gleicher Port, keine Zugangsdaten in der URL. Eine
/// Nachricht mit `http://<appwrite-host>/…` als Bild bekäme sonst das JWT im
/// Klartext (Release-Review 224, H-2). Authentifizierte Requests folgen keinen
/// Weiterleitungen, damit der Header nicht an ein anderes Ziel wandert.
///
/// - [sendJwtFirst] = true (nativ): jeder Appwrite-Request trägt
///   `X-Appwrite-JWT`; bei 401 (abgelaufen) einmal mit frischem JWT.
/// - [sendJwtFirst] = false (Web): [authedInner] sendet das Session-Cookie
///   (`withCredentials`); nur bei 401 folgt ein Versuch mit JWT.
///
/// Fehlende Leserechte beantwortet Appwrite mit 404, das wird nicht
/// wiederholt.
class MediaHttpClient extends http.BaseClient {
  MediaHttpClient({
    required this.auth,
    required this.appwriteOrigin,
    required http.Client authedInner,
    required http.Client plainInner,
    required this.sendJwtFirst,
  })  : _authed = authedInner,
        _plain = plainInner;

  final MediaAuth auth;
  final Uri appwriteOrigin;
  final bool sendJwtFirst;
  final http.Client _authed;
  final http.Client _plain;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    if (!isAppwriteUrl(request.url)) return _plain.send(request);

    final first = _copy(request);
    if (sendJwtFirst) {
      final jwt = await _tryToken();
      if (jwt != null) first.headers[appwriteJwtHeader] = jwt;
    }
    final res = await _authed.send(first);
    if (res.statusCode != 401 || !auth.isConfigured) return res;

    // Antwort verwerfen und genau einmal mit (frischem) JWT wiederholen.
    await res.stream.drain<void>();
    final jwt = await _tryToken(forceRefresh: sendJwtFirst);
    if (jwt == null) {
      return http.StreamedResponse(const Stream.empty(), 401,
          request: request, reasonPhrase: 'Unauthorized');
    }
    final retry = _copy(request)..headers[appwriteJwtHeader] = jwt;
    return _authed.send(retry);
  }

  /// Gehört [url] zum Appwrite-Server (gleicher https-Origin)?
  bool isAppwriteUrl(Uri url) =>
      url.scheme == 'https' &&
      appwriteOrigin.scheme == 'https' &&
      url.host.toLowerCase() == appwriteOrigin.host.toLowerCase() &&
      url.port == appwriteOrigin.port &&
      url.userInfo.isEmpty;

  /// JWT oder null (nicht eingeloggt/offline). Ohne JWT geht der Request
  /// trotzdem raus: solange der Bucket noch öffentlich ist, klappt er, und
  /// Dateien aus dem Cache brauchen ohnehin keinen Request.
  Future<String?> _tryToken({bool forceRefresh = false}) async {
    if (!auth.isConfigured) return null;
    try {
      return await auth.token(forceRefresh: forceRefresh);
    } catch (_) {
      return null;
    }
  }

  static http.BaseRequest _copy(http.BaseRequest request) {
    final copy = http.Request(request.method, request.url)
      ..headers.addAll(request.headers)
      ..followRedirects = false
      ..persistentConnection = request.persistentConnection;
    if (request is http.Request && request.bodyBytes.isNotEmpty) {
      copy.bodyBytes = request.bodyBytes;
    }
    return copy;
  }

  @override
  void close() {
    _authed.close();
    _plain.close();
  }
}
