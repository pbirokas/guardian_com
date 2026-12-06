import 'package:appwrite/appwrite.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../../l10n/app_localizations.dart';

import '../appwrite_client.dart' show FunctionsRawExecution;
import '../router/chat_navigation.dart';

/// Muss top-level sein (außerhalb jeder Klasse) für Background-Handler.
/// Wird nur auf mobilen Plattformen registriert.
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  // FCM zeigt Background/Terminated-Notifications automatisch an
}

/// FCM-basierter Notification-Service für Android und iOS.
/// Auf Windows/Linux wird stattdessen [DesktopNotificationService] verwendet.
class NotificationService {
  static GoRouter? _router;
  static RemoteMessage? _pendingMessage;

  // Appwrite-Ressourcen als statische Felder, da die Klasse als Singleton via
  // static-State genutzt wird (mehrere NotificationService()-Instanzen teilen
  // denselben initialisierten Zustand).
  static Databases? _awDb;
  static String? _awUid;

  static void setRouter(GoRouter router) {
    _router = router;
    if (_pendingMessage != null) {
      final msg = _pendingMessage!;
      _pendingMessage = null;
      Future.microtask(() => _handleTap(msg));
    }
  }

  static void _handleTap(RemoteMessage message) {
    final router = _router;
    if (router == null) return;
    final type = message.data['type'] as String?;
    final convId = message.data['convId'] as String?;
    final orgId = message.data['orgId'] as String?;
    final gameId = message.data['gameId'] as String?;

    if (type == 'new_announcement' && orgId != null) {
      router.push('/org/$orgId');
    } else if (type == 'chess' && gameId != null) {
      openChessFromNotification(router, gameId);
    } else if (convId != null) {
      openChatFromNotification(router, convId,
          title: message.data['chatTitle'] as String?);
    }
  }

  static void _handleForeground(RemoteMessage message) {
    final router = _router;
    if (router == null || message.data['type'] != 'chess') return;
    final gameId = message.data['gameId'] as String?;
    if (gameId == null) return;
    if (chessIdFromPath(currentTopPath(router)) == gameId) return;
    final ctx = router.routerDelegate.navigatorKey.currentContext;
    if (ctx == null) return;
    final messenger = ScaffoldMessenger.maybeOf(ctx);
    if (messenger == null) return;
    final l = AppLocalizations.of(ctx);
    final title = message.notification?.title ?? '';
    final body = message.notification?.body ?? '';
    messenger.showSnackBar(SnackBar(
      content: Text(title.isEmpty ? body : '$title: $body'),
      action: SnackBarAction(
        label: l.chessOpenGame,
        onPressed: () => openChessFromNotification(router, gameId),
      ),
    ));
  }

  static const _channel = MethodChannel('com.guardianapp.guardian_app/battery');

  /// Entfernt alle offenen App-Benachrichtigungen aus der Statusleiste.
  /// Wird aufgerufen wenn die App in den Vordergrund kommt.
  static Future<void> clearAll() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return;
    }
    try {
      await _channel.invokeMethod('clearAllNotifications');
    } catch (_) {}
  }

  static bool _initialized = false;

  // Lazy: im Web wird Firebase (noch) nicht initialisiert — ein eager Zugriff
  // auf FirebaseMessaging.instance würde dort schon beim Konstruieren werfen.
  late final FirebaseMessaging _fcm = FirebaseMessaging.instance;

  /// Push über FCM: Android (und Desktop über eigene Wege, s. u.). Im Web
  /// (noch) nicht — Web Push kommt in Stufe 2 (Service Worker + VAPID-Key).
  static bool get _pushUnsupported =>
      kIsWeb ||
      defaultTargetPlatform == TargetPlatform.windows ||
      defaultTargetPlatform == TargetPlatform.linux;

  Future<void> initialize([Databases? db, String? uid]) async {
    if (db != null) _awDb = db;
    if (uid != null) _awUid = uid;

    // FCM wird auf Windows/Linux (und im Web noch) nicht unterstützt
    if (_pushUnsupported) return;

    if (_initialized) {
      await refreshToken();
      return;
    }
    _initialized = true;

    await _fcm.requestPermission(alert: true, badge: true, sound: true);

    final token = await _fcm.getToken();
    if (token != null) await _saveToken(token);
    _fcm.onTokenRefresh.listen(_saveToken);

    // Foreground: Android zeigt FCM-Notifications dann nicht an. Für Schach
    // ein kurzer Hinweis in der App, außer die Partie ist gerade offen.
    FirebaseMessaging.onMessage.listen(_handleForeground);

    // App war im Hintergrund, Notification getippt → navigieren
    FirebaseMessaging.onMessageOpenedApp.listen(_handleTap);

    // App war geschlossen, Notification getippt → navigieren
    final initial = await _fcm.getInitialMessage();
    if (initial != null) {
      if (_router != null) {
        _handleTap(initial);
      } else {
        // Router noch nicht bereit → zwischenspeichern, wird in setRouter() abgefeuert
        _pendingMessage = initial;
      }
    }
  }

  /// Beim Abmelden: FCM-Token aus dem eigenen users-Doc entfernen und auf dem
  /// Gerät ungültig machen. Sonst landen Pushes des abgemeldeten Kontos
  /// (z. B. Guardian-Alarme der Eltern) weiter auf diesem Gerät, auch wenn
  /// danach jemand anderes (z. B. das Kind) angemeldet ist. Muss VOR dem
  /// Löschen der Session laufen (self-service braucht den Aufrufer).
  Future<void> unregisterDevice(Functions functions) async {
    _awUid = null; // ab jetzt keine Token-Refreshs mehr für das alte Konto
    if (_pushUnsupported) return;
    try {
      await functions
          .callJson('self-service', {'action': 'setFcmToken', 'token': null})
          .timeout(const Duration(seconds: 5));
    } catch (e) {
      if (kDebugMode) debugPrint('FCM token clear failed: $e');
    }
    try {
      // Neuer Token beim nächsten Login → kein Gerät teilt sich einen Token
      // mit einem früheren Konto.
      await _fcm.deleteToken().timeout(const Duration(seconds: 5));
    } catch (e) {
      if (kDebugMode) debugPrint('FCM deleteToken failed: $e');
    }
  }

  Future<void> refreshToken() async {
    if (_pushUnsupported) return;
    final token = await _fcm.getToken();
    if (token != null) await _saveToken(token);
  }

  Future<void> _saveToken(String token) async {
    final db = _awDb;
    final uid = _awUid;
    if (uid == null || db == null) return;
    try {
      // users-Doc ist nicht mehr client-schreibbar → `self-service`.
      // Asynchron: wird bei jedem Start/Token-Refresh aufgerufen, das
      // Ergebnis braucht niemand.
      await Functions(db.client)
          .callAsync('self-service', {'action': 'setFcmToken', 'token': token});
    } on AppwriteException catch (e) {
      if (kDebugMode) debugPrint('FCM token save failed: ${e.message}');
    }
  }
}
