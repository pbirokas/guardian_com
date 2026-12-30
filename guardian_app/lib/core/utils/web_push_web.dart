import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

import 'pwa_env_web.dart';
import 'web_push_state.dart';

JSObject get _window => web.window as JSObject;

bool get _supported =>
    (web.window.navigator as JSObject).has('serviceWorker') &&
    _window.has('PushManager') &&
    _window.has('Notification');

/// `ready` wartet ewig, wenn der Service Worker nicht registriert werden
/// konnte (z. B. privates Fenster) → mit Zeitgrenze.
Future<web.ServiceWorkerRegistration> _registration() =>
    web.window.navigator.serviceWorker.ready.toDart
        .timeout(const Duration(seconds: 10));

Future<web.PushSubscription?> _subscription() async =>
    (await _registration()).pushManager.getSubscription().toDart;

Uint8List get _keyBytes =>
    base64Url.decode(base64Url.normalize(vapidPublicKey));

/// Gehört das Abo zu unserem Schlüssel? Mit einem anderen käme nie etwas an.
bool _usesOurKey(web.PushSubscription sub) {
  final key = sub.options.applicationServerKey?.toDart.asUint8List();
  // Nicht jeder Browser gibt den Schlüssel heraus → dann gelten lassen.
  if (key == null) return true;
  return base64Url.encode(key) == base64Url.encode(_keyBytes);
}

Future<WebPushState> readWebPushState() async {
  if (!_supported) {
    return isAppleMobileBrowser && !isRunningAsInstalledPwa
        ? WebPushState.needsInstall
        : WebPushState.unsupported;
  }
  if (web.Notification.permission == 'denied') return WebPushState.blocked;
  if (web.Notification.permission != 'granted') return WebPushState.off;
  try {
    final sub = await _subscription();
    return sub != null && _usesOurKey(sub) ? WebPushState.on : WebPushState.off;
  } catch (_) {
    return WebPushState.unsupported;
  }
}

bool get isWebPushPermissionGranted =>
    _supported && web.Notification.permission == 'granted';

/// Fragt nach der Erlaubnis. Muss direkt aus einem Tippen heraus aufgerufen
/// werden (vorher kein `await`), sonst fragen Safari und Firefox nicht.
Future<bool> requestWebPushPermission() async {
  if (!_supported) return false;
  final result = await web.Notification.requestPermission().toDart;
  return result.toDart == 'granted';
}

Map<String, dynamic> _toMap(web.PushSubscription sub) =>
    Map<String, dynamic>.from(sub.toJSON().dartify()! as Map);

/// Abo dieses Browsers in der Form, die `self-service/addWebPush` erwartet.
Future<Map<String, dynamic>?> currentWebPushSubscription() async {
  if (!isWebPushPermissionGranted) return null;
  final sub = await _subscription();
  return sub == null || !_usesOurKey(sub) ? null : _toMap(sub);
}

Future<Map<String, dynamic>> subscribeWebPush() async {
  final manager = (await _registration()).pushManager;
  final old = await manager.getSubscription().toDart;
  if (old != null) {
    if (_usesOurKey(old)) return _toMap(old);
    await old.unsubscribe().toDart;
  }
  final pending = manager
      .subscribe(web.PushSubscriptionOptionsInit(
        userVisibleOnly: true,
        applicationServerKey: _keyBytes.toJS,
      ))
      .toDart;
  // Der Browser meldet sich hier bei seinem Push-Dienst an und versucht es
  // endlos, wenn das Netz ihn sperrt (z. B. in Schulen).
  final sub = await pending.timeout(const Duration(seconds: 45), onTimeout: () {
    // Klappt es später doch noch: verwerfen, der Server kennt das Abo nicht.
    pending.then((late) => late.unsubscribe().toDart).ignore();
    throw TimeoutException('Push-Dienst nicht erreichbar');
  });
  return _toMap(sub);
}

/// Beendet das Abo im Browser. Liefert dessen Endpunkt, damit der Server den
/// Eintrag löschen kann, oder `null`, wenn es keines gab.
Future<String?> unsubscribeWebPush() async {
  if (!_supported) return null;
  final sub = await _subscription();
  if (sub == null) return null;
  final endpoint = sub.endpoint;
  await sub.unsubscribe().toDart;
  return endpoint;
}

Future<void> closeWebNotifications() async {
  if (!isWebPushPermissionGranted) return;
  final shown = await (await _registration()).getNotifications().toDart;
  for (final n in shown.toDart) {
    n.close();
  }
}

// Gemerkt vom Skript in index.html (läuft, bevor Flutter bereit ist).
const _kOpenPath = '__gcOpenPath';
const _kCurrentPath = '__gcCurrentPath';

/// Ziel der zuletzt angetippten Benachrichtigung — nur einmal abrufbar.
String? takeWebOpenPath() {
  final path = _window.getProperty<JSAny?>(_kOpenPath.toJS).dartify();
  _window.setProperty(_kOpenPath.toJS, null);
  return path is String ? path : null;
}

StreamController<void>? _openRequests;

/// Meldet, dass [takeWebOpenPath] ein neues Ziel hat (App war schon offen).
Stream<void> get webOpenRequests {
  var c = _openRequests;
  if (c == null) {
    c = _openRequests = StreamController<void>.broadcast();
    final ctrl = c;
    web.window.addEventListener(
        'gc-open', ((web.Event _) => ctrl.add(null)).toJS);
  }
  return c.stream;
}

/// Pfad der obersten Seite für den Service Worker: Was gerade offen ist,
/// braucht keine Benachrichtigung.
void setWebCurrentPath(String path) =>
    _window.setProperty(_kCurrentPath.toJS, path.toJS);
