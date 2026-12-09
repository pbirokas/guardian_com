import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:web/web.dart' as web;

/// iPhone, iPod oder iPad. iPadOS meldet sich als „Macintosh“ — dort hilft
/// nur die Touch-Erkennung.
bool get isAppleMobileBrowser {
  final nav = web.window.navigator;
  final ua = nav.userAgent;
  if (RegExp('iPhone|iPad|iPod').hasMatch(ua)) return true;
  return ua.contains('Macintosh') && nav.maxTouchPoints > 1;
}

/// Läuft die Seite als installierte App (vom Home-Bildschirm gestartet)?
/// Safari kennt dafür das nicht standardisierte `navigator.standalone`.
bool get isRunningAsInstalledPwa {
  if (web.window.matchMedia('(display-mode: standalone)').matches) return true;
  final standalone =
      (web.window.navigator as JSObject).getProperty<JSAny?>('standalone'.toJS);
  return standalone.dartify() == true;
}

// `beforeinstallprompt` (Chrome/Edge auf Android und Windows) feuert oft,
// bevor Flutter läuft. index.html fängt das Ereignis deshalb ab, merkt es sich
// in `window.__gcInstallPrompt` und meldet Änderungen per `gc-installable`.
const _kPromptProp = '__gcInstallPrompt';

JSObject? get _installPrompt =>
    (web.window as JSObject).getProperty<JSObject?>(_kPromptProp.toJS);

/// Kann der Browser gerade einen eigenen Installations-Dialog zeigen?
bool get canPromptInstall => _installPrompt != null;

StreamController<void>? _installChanges;

/// Meldet, wenn [canPromptInstall] sich geändert haben kann (Dialog verfügbar
/// geworden oder App installiert).
Stream<void> get installAvailabilityChanges {
  var c = _installChanges;
  if (c == null) {
    c = _installChanges = StreamController<void>.broadcast();
    final ctrl = c;
    void notify(web.Event _) => ctrl.add(null);
    web.window.addEventListener('gc-installable', notify.toJS);
    web.window.addEventListener('appinstalled', notify.toJS);
  }
  return c.stream;
}

/// Zeigt den Installations-Dialog des Browsers. `true`, wenn der Nutzer
/// zugestimmt hat. Ein Ereignis lässt sich nur einmal verwenden.
Future<bool> promptInstall() async {
  final prompt = _installPrompt;
  if (prompt == null) return false;
  (web.window as JSObject).setProperty(_kPromptProp.toJS, null);
  try {
    prompt.callMethod<JSAny?>('prompt'.toJS);
    final choice =
        await prompt.getProperty<JSPromise<JSObject>>('userChoice'.toJS).toDart;
    final outcome = choice.getProperty<JSString?>('outcome'.toJS)?.toDart;
    return outcome == 'accepted';
  } catch (_) {
    return false;
  } finally {
    _installChanges?.add(null);
  }
}

/// Badging API: Zahl am App-Symbol (installierte PWA unter Windows/macOS,
/// iOS ab 16.4 nur mit erteilter Benachrichtigungs-Erlaubnis). Android-Chrome
/// kennt sie nicht.
bool get supportsAppBadge =>
    (web.window.navigator as JSObject).has('setAppBadge');

void setAppBadge(int count) {
  if (!supportsAppBadge) return;
  final nav = web.window.navigator as JSObject;
  final JSPromise<JSAny?>? result = count > 0
      ? nav.callMethod<JSPromise<JSAny?>?>('setAppBadge'.toJS, count.toJS)
      : nav.callMethod<JSPromise<JSAny?>?>('clearAppBadge'.toJS);
  // Ablehnung (z. B. iOS ohne Benachrichtigungs-Erlaubnis) still ignorieren.
  result?.toDart.catchError((Object _) => null);
}
