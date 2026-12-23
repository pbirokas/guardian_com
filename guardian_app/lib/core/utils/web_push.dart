/// Web Push im Browser: Erlaubnis, Abo und Ziel angetippter
/// Benachrichtigungen. Nativ alles No-op (dort FCM). Gegenstücke im Browser:
/// `web/sw.js` und das Skript in `web/index.html`.
library;

export 'web_push_state.dart';
export 'web_push_stub.dart' if (dart.library.js_interop) 'web_push_web.dart';
