import 'package:appwrite/appwrite.dart' show Functions;
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../features/auth/providers/auth_provider.dart';
import '../appwrite_client.dart';
import '../utils/web_push.dart';

/// uid, die Benachrichtigungen in diesem Browser zuletzt eingeschaltet hat.
/// Bleibt beim Abmelden stehen: Meldet sich dasselbe Konto wieder an, geht es
/// ohne neue Frage weiter (wie auf Android); ein anderes wird erst gefragt.
const _kEnabledFor = 'web_push_enabled_for';

const _kHintDismissed = 'web_push_hint_dismissed';

/// Benachrichtigungen in diesem Browser (Web Push, docs/features/web-push.md).
/// Nativ immer [WebPushState.unsupported].
final webPushProvider = AsyncNotifierProvider<WebPushNotifier, WebPushState>(
  WebPushNotifier.new,
);

class WebPushNotifier extends AsyncNotifier<WebPushState> {
  Functions get _functions => Functions(ref.read(appwriteClientProvider));

  @override
  Future<WebPushState> build() async {
    if (!kIsWeb) return WebPushState.unsupported;
    final (:uid, :signedOut) = ref.watch(authStateProvider.select((s) => (
          uid: s.value?.uid,
          // Nicht beim Laden oder ohne Netz: dann ist die Sitzung nur unbekannt.
          signedOut: !s.isLoading && !s.hasError && s.value == null,
        )));
    try {
      if (uid != null) {
        await _sync(uid);
      } else if (signedOut) {
        // Sitzung abgelaufen oder auf allen Geräten abgemeldet: hier darf
        // nichts mehr für das alte Konto ankommen. Den Eintrag auf dem Server
        // löscht der nächste Versand (410).
        await unsubscribeWebPush();
      }
    } catch (e) {
      if (kDebugMode) debugPrint('Web Push sync failed: $e');
    }
    return readWebPushState();
  }

  /// Bei jedem Start und Login: dem Server das aktuelle Abo melden. Browser
  /// tauschen oder verlieren Abos gelegentlich, ohne dass die App es merkt.
  Future<void> _sync(String uid) async {
    final prefs = await SharedPreferences.getInstance();
    var sub = await currentWebPushSubscription();
    if (sub == null &&
        isWebPushPermissionGranted &&
        prefs.getString(_kEnabledFor) == uid) {
      sub = await subscribeWebPush();
    }
    if (sub == null) return;
    await _functions.callAsync('self-service', _addPayload(sub));
    await prefs.setString(_kEnabledFor, uid);
  }

  Map<String, dynamic> _addPayload(Map<String, dynamic> sub) => {
        'action': 'addWebPush',
        'subscription': sub,
        'vapidKey': vapidPublicKey,
      };

  /// Direkt aus einem Tippen heraus aufrufen (siehe [requestWebPushPermission]).
  /// Wirft, wenn der Server das Gerät nicht anmelden konnte.
  Future<WebPushState> enable() async {
    if (await requestWebPushPermission()) {
      final sub = await subscribeWebPush();
      try {
        await _functions.callJson('self-service', _addPayload(sub));
      } catch (_) {
        // Sonst zeigte der Schalter „ein“, obwohl nie etwas ankäme.
        await unsubscribeWebPush();
        await refresh();
        rethrow;
      }
      final prefs = await SharedPreferences.getInstance();
      final uid = ref.read(authStateProvider).value?.uid;
      if (uid != null) await prefs.setString(_kEnabledFor, uid);
      await prefs.remove(_kHintDismissed);
      ref.invalidate(webPushHintDismissedProvider);
    }
    return refresh();
  }

  Future<void> disable() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_kEnabledFor);
    final endpoint = await unsubscribeWebPush();
    await refresh();
    if (endpoint == null) return;
    try {
      await _functions.callJson(
          'self-service', {'action': 'removeWebPush', 'endpoint': endpoint});
    } catch (_) {
      // Im Browser ist es schon aus; der nächste Versand räumt den Server auf.
    }
  }

  /// Neu einlesen, z. B. nachdem der Nutzer die Browser-Einstellungen
  /// geändert hat.
  Future<WebPushState> refresh() async {
    final current = await readWebPushState();
    if (ref.mounted) state = AsyncData(current);
    return current;
  }
}

/// Hat der Nutzer die Hinweiskarte auf diesem Gerät geschlossen?
final webPushHintDismissedProvider = FutureProvider<bool>((ref) async {
  final prefs = await SharedPreferences.getInstance();
  return prefs.getBool(_kHintDismissed) ?? false;
});

Future<void> dismissWebPushHint(WidgetRef ref) async {
  final prefs = await SharedPreferences.getInstance();
  await prefs.setBool(_kHintDismissed, true);
  ref.invalidate(webPushHintDismissedProvider);
}
