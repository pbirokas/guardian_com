/// Stand der Benachrichtigungen in **diesem** Browser.
enum WebPushState {
  /// Browser kann kein Web Push (oder die App läuft nativ).
  unsupported,

  /// iPhone/iPad: erst möglich, wenn die App auf dem Home-Bildschirm liegt.
  needsInstall,

  /// Möglich, aber nicht eingeschaltet.
  off,

  /// Eingeschaltet.
  on,

  /// In den Browser-Einstellungen blockiert — die App darf nicht mehr fragen.
  blocked,
}

/// Öffentlicher VAPID-Schlüssel (kein Geheimnis). Muss zu `VAPID_PUBLIC_KEY`
/// der Functions passen, sonst lehnt `self-service/addWebPush` mit
/// `vapid_key_mismatch` ab. Nie ändern: alle Abos würden ungültig.
const vapidPublicKey =
    'BPayDOM0CFiScvXkWVY0SBSpJpILro4z-Je43rJ46FVi_uhRkPgguAAW-o5Vf4JE5Oc35XFABE5tjQNJbZUtyyM';
