{{flutter_js}}
{{flutter_build_config}}

// Keine Ressourcen von Google-Servern laden (keine Nutzer-IPs an Dritte):
// - CanvasKit kommt per `flutter build web --no-web-resources-cdn` aus dem
//   eigenen Build (canvaskit/).
// - Roboto (Standardschrift) und die Noto-Ersatzschriften (Emoji, Symbole,
//   andere Schriftsysteme) liegen unter fonts/ — gleiche Pfade wie auf
//   fonts.gstatic.com/s/, befüllt von tool/fetch_web_fonts.mjs (deploy-web.js
//   ruft das automatisch auf). Fehlt eine Datei (z. B. CJK, bewusst nicht
//   gehostet), zeigt Flutter Ersatzkästchen statt Google zu fragen.
_flutter.loader.load({
  config: {
    fontFallbackBaseUrl: 'fonts/',
  },
});
