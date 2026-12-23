import 'package:url_launcher/url_launcher.dart';

/// Öffentliche Datenschutzerklärung (GitHub Pages, Quelle: privacy_policy.html).
const privacyPolicyUrl =
    'https://pbirokas.github.io/guardian_com/privacy_policy.html';

/// Kurzanleitungen für Eltern (PDF, deutsch) — liegen in `web/anleitungen/` und
/// werden mit der Web-App ausgeliefert; Quellen in `docs/anleitungen/`.
/// Nur im Web verwenden: `Uri.base` ist dort die Adresse der App.
String get parentGuideAndroidUrl =>
    Uri.base.resolve('/anleitungen/eltern-android.pdf').toString();
String get parentGuideAppleUrl =>
    Uri.base.resolve('/anleitungen/eltern-iphone-ipad.pdf').toString();

/// Öffnet [url] extern (Browser bzw. zuständige App). Ungültige URLs werden
/// ignoriert. Gemeinsame Konvention für „im externen Browser öffnen"
/// (`Uri.tryParse` + `LaunchMode.externalApplication`).
Future<void> openExternalUrl(String url) async {
  final uri = Uri.tryParse(url);
  if (uri == null) return;
  await launchUrl(uri, mode: LaunchMode.externalApplication);
}
