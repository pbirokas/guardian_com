import '../media/media_access.dart';
import 'package:flutter/material.dart';

/// Avatar für einen Nutzer mit robustem Fehler-Fallback.
///
/// Zeigt das Profilbild aus [photoUrl] (oder ein lokal gewähltes
/// [overrideImage]), fällt aber bei fehlendem ODER nicht ladbarem Bild
/// (HTTP 402/404, Netzwerkfehler, gelöschte Datei) automatisch auf
/// [fallbackText] (Initialen) zurück — ohne die App zum Absturz zu bringen.
///
/// Technik: Das Bild läuft als [CircleAvatar.foregroundImage], die Initialen
/// liegen als [CircleAvatar.child] dahinter. Lädt das Bild, überdeckt es die
/// Initialen; schlägt der Load fehl, fängt [CircleAvatar.onForegroundImageError]
/// den Fehler ab und die Initialen bleiben sichtbar. Ein roher `NetworkImage`
/// als `backgroundImage` ohne Error-Handler führte hier zuvor zu Fatal-Crashes
/// (z.B. HTTP 402 von Firebase Storage nach Ablauf des Gratis-Kontingents).
class UserAvatar extends StatelessWidget {
  const UserAvatar({
    super.key,
    required this.photoUrl,
    required this.fallbackText,
    this.radius,
    this.backgroundColor,
    this.foregroundColor,
    this.textStyle,
    this.overrideImage,
    this.colorKey,
  });

  /// URL des Profilbilds. `null`/leer → es werden direkt die Initialen gezeigt.
  final String? photoUrl;

  /// Anzuzeigender Text (Initialen), wenn kein Bild verfügbar ist oder der
  /// Bild-Load fehlschlägt.
  final String fallbackText;

  final double? radius;
  final Color? backgroundColor;
  final Color? foregroundColor;
  final TextStyle? textStyle;

  /// Optionales lokales Bild (z.B. frisch ausgewähltes Foto), das Vorrang vor
  /// [photoUrl] hat. Üblicherweise ein `MemoryImage`.
  final ImageProvider? overrideImage;

  /// Schlüssel für die Farbe der Initialen, üblicherweise die uid: dieselbe
  /// Person hat überall dieselbe Farbe. Ohne Schlüssel (oder mit expliziter
  /// [backgroundColor]) gilt der Theme-Standard.
  final String? colorKey;

  /// Grundtöne für Initialen-Avatare; daraus werden passend zu Hell/Dunkel
  /// ruhige Container-Farben abgeleitet (wie die Theme-Farben).
  static const _seeds = [
    Color(0xFF1565C0), // Blau
    Color(0xFF2E7D32), // Grün
    Color(0xFF6A1B9A), // Lila
    Color(0xFFC62828), // Rot
    Color(0xFFEF6C00), // Orange
    Color(0xFF00838F), // Türkis
    Color(0xFFAD1457), // Pink
    Color(0xFF5D4037), // Braun
  ];
  static final _cache = <(int, Brightness), (Color, Color)>{};

  static (Color, Color) _colorsFor(String key, Brightness brightness) {
    // Einfacher, plattformstabiler Hash (Dart-`hashCode` von Strings ist
    // zwischen Web und nativ nicht gleich; Werte bleiben < 2^31, auch im Web
    // exakt).
    var h = 0;
    for (final c in key.codeUnits) {
      h = (h * 31 + c) & 0x7fffffff;
    }
    final i = h % _seeds.length;
    return _cache.putIfAbsent((i, brightness), () {
      final s = ColorScheme.fromSeed(
        seedColor: _seeds[i],
        brightness: brightness,
        dynamicSchemeVariant: DynamicSchemeVariant.tonalSpot,
      );
      return (s.primaryContainer, s.onPrimaryContainer);
    });
  }

  @override
  Widget build(BuildContext context) {
    final hasUrl = photoUrl != null && photoUrl!.isNotEmpty;
    final ImageProvider? image = overrideImage ??
        (hasUrl ? mediaImageProvider(photoUrl!) : null);
    final keyed = colorKey != null && colorKey!.isNotEmpty
        ? _colorsFor(colorKey!, Theme.of(context).brightness)
        : null;
    return CircleAvatar(
      radius: radius,
      backgroundColor: backgroundColor ?? keyed?.$1,
      foregroundColor: foregroundColor ?? keyed?.$2,
      foregroundImage: image,
      // Fängt Bild-Ladefehler ab, damit ein fehlgeschlagenes Bild nicht die
      // App crasht — die Initialen (child) bleiben dann sichtbar.
      onForegroundImageError: image != null ? (_, _) {} : null,
      child: Text(fallbackText, style: textStyle),
    );
  }
}
