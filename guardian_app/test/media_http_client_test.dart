import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:guardian_app/core/media/media_http_client.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

const _host = 'appwrite.example.test';
final _mediaUrl =
    Uri.parse('https://$_host/v1/storage/buckets/b/files/f/view?project=p');
final _gifUrl = Uri.parse('https://media.tenor.com/x.gif');

/// Zeichnet alle Requests auf; Antwort per [respond].
class _Recorder {
  _Recorder(this.respond);
  final http.Response Function(http.Request req, int n) respond;
  final requests = <http.Request>[];
  late final client = MockClient((req) async {
    requests.add(req);
    return respond(req, requests.length);
  });
}

void main() {
  group('MediaAuth', () {
    test('cached das JWT und dedupliziert parallele Abrufe', () async {
      var calls = 0;
      final c = Completer<String>();
      final auth = MediaAuth(createJwt: () {
        calls++;
        return c.future;
      });
      final a = auth.token();
      final b = auth.token();
      c.complete('jwt1');
      expect(await a, 'jwt1');
      expect(await b, 'jwt1');
      expect(await auth.token(), 'jwt1');
      expect(calls, 1);
    });

    test('erneuert nach refreshAfter und bei forceRefresh', () async {
      var now = DateTime(2026, 12, 2, 10);
      var n = 0;
      final auth = MediaAuth(
        createJwt: () async => 'jwt${++n}',
        now: () => now,
      );
      expect(await auth.token(), 'jwt1');
      now = now.add(const Duration(minutes: 24));
      expect(await auth.token(), 'jwt1');
      now = now.add(const Duration(minutes: 2));
      expect(await auth.token(), 'jwt2');
      expect(await auth.token(forceRefresh: true), 'jwt3');
    });

    test('reset verwirft auch einen laufenden Abruf (Nutzerwechsel)', () async {
      final first = Completer<String>();
      var n = 0;
      final auth = MediaAuth(createJwt: () {
        n++;
        return n == 1 ? first.future : Future.value('jwtB');
      });
      final pending = auth.token();
      auth.reset();
      first.complete('jwtA');
      expect(await pending, 'jwtA'); // Aufrufer bekommt seins …
      expect(await auth.token(), 'jwtB'); // … gecacht wird es nicht.
    });

    test('ohne Konfiguration Fehler', () async {
      expect(MediaAuth().token(), throwsStateError);
    });
  });

  group('MediaHttpClient (nativ: JWT zuerst)', () {
    MediaHttpClient build(_Recorder authed, _Recorder plain, MediaAuth auth) =>
        MediaHttpClient(
          auth: auth,
          appwriteOrigin: Uri.parse('https://$_host/v1'),
          authedInner: authed.client,
          plainInner: plain.client,
          sendJwtFirst: true,
        );

    test('Appwrite-Request trägt X-Appwrite-JWT', () async {
      final authed = _Recorder((_, _) => http.Response('img', 200));
      final plain = _Recorder((_, _) => http.Response('x', 200));
      final c = build(authed, plain, MediaAuth(createJwt: () async => 'j1'));
      final res = await c.get(_mediaUrl);
      expect(res.statusCode, 200);
      expect(authed.requests.single.headers[appwriteJwtHeader], 'j1');
      expect(plain.requests, isEmpty);
    });

    test('fremder Host bekommt nie ein JWT', () async {
      final authed = _Recorder((_, _) => http.Response('img', 200));
      final plain = _Recorder((_, _) => http.Response('gif', 200));
      final c = build(authed, plain, MediaAuth(createJwt: () async => 'j1'));
      await c.get(_gifUrl);
      expect(authed.requests, isEmpty);
      expect(plain.requests.single.headers.containsKey(appwriteJwtHeader),
          isFalse);
    });

    test('http, fremder Port oder userinfo auf dem Appwrite-Host: kein JWT',
        () async {
      final authed = _Recorder((_, _) => http.Response('img', 200));
      final plain = _Recorder((_, _) => http.Response('x', 200));
      final c = build(authed, plain, MediaAuth(createJwt: () async => 'j1'));
      for (final u in [
        'http://$_host/v1/storage/buckets/b/files/f/view',
        'https://$_host:8443/v1/storage/buckets/b/files/f/view',
        'https://user@$_host/v1/storage/buckets/b/files/f/view',
      ]) {
        await c.get(Uri.parse(u));
      }
      expect(authed.requests, isEmpty);
      expect(plain.requests.every((r) => !r.headers.containsKey(appwriteJwtHeader)),
          isTrue);
    });

    test('authentifizierte Requests folgen keinen Weiterleitungen', () async {
      final authed = _Recorder((_, _) => http.Response('img', 200));
      final plain = _Recorder((_, _) => http.Response('x', 200));
      final c = build(authed, plain, MediaAuth(createJwt: () async => 'j1'));
      await c.get(_mediaUrl);
      expect(authed.requests.single.followRedirects, isFalse);
    });

    test('401 → genau ein Retry mit frischem JWT', () async {
      var n = 0;
      final authed = _Recorder(
          (_, i) => i == 1 ? http.Response('', 401) : http.Response('img', 200));
      final plain = _Recorder((_, _) => http.Response('x', 200));
      final c = build(
          authed, plain, MediaAuth(createJwt: () async => 'j${++n}'));
      final res = await c.get(_mediaUrl);
      expect(res.statusCode, 200);
      expect(authed.requests.map((r) => r.headers[appwriteJwtHeader]),
          ['j1', 'j2']);
    });

    test('404 (keine Leserechte) wird nicht wiederholt', () async {
      final authed = _Recorder((_, _) => http.Response('', 404));
      final plain = _Recorder((_, _) => http.Response('x', 200));
      final c = build(authed, plain, MediaAuth(createJwt: () async => 'j'));
      final res = await c.get(_mediaUrl);
      expect(res.statusCode, 404);
      expect(authed.requests, hasLength(1));
    });

    test('JWT nicht abrufbar → Request trotzdem ohne Header', () async {
      final authed = _Recorder((_, _) => http.Response('img', 200));
      final plain = _Recorder((_, _) => http.Response('x', 200));
      final c = build(authed, plain,
          MediaAuth(createJwt: () async => throw Exception('offline')));
      final res = await c.get(_mediaUrl);
      expect(res.statusCode, 200);
      expect(authed.requests.single.headers.containsKey(appwriteJwtHeader),
          isFalse);
    });
  });

  group('MediaHttpClient (Web: Cookie zuerst)', () {
    test('erst ohne JWT, bei 401 mit JWT', () async {
      final authed = _Recorder(
          (_, i) => i == 1 ? http.Response('', 401) : http.Response('img', 200));
      final plain = _Recorder((_, _) => http.Response('x', 200));
      final c = MediaHttpClient(
        auth: MediaAuth(createJwt: () async => 'jw'),
        appwriteOrigin: Uri.parse('https://$_host/v1'),
        authedInner: authed.client,
        plainInner: plain.client,
        sendJwtFirst: false,
      );
      final res = await c.get(_mediaUrl);
      expect(res.statusCode, 200);
      expect(authed.requests.map((r) => r.headers[appwriteJwtHeader]),
          [null, 'jw']);
    });
  });
}
