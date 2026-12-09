/// PWA-Umgebung im Browser: iPhone/iPad-Erkennung, installierte App,
/// Installations-Dialog (Android/Windows) und App-Badge. Nativ alles No-op.
library;

export 'pwa_env_stub.dart' if (dart.library.js_interop) 'pwa_env_web.dart';
