import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:guardian_app/l10n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../utils/pwa_env.dart';

const _kWebInstallHintDismissed = 'web_install_hint_dismissed';

/// Hinweis „Als App installieren“ in der Web-App, solange sie nicht
/// installiert ist und der Nutzer den Hinweis nicht geschlossen hat:
/// - iPhone/iPad: Safari hat keinen „Installieren“-Button, die App muss über
///   „Teilen → Zum Home-Bildschirm“ hinzugefügt werden (Voraussetzung für
///   Vollbild und später Web Push) — Anleitungstext.
/// - Chrome/Edge (Android, Windows): Button, der den Installations-Dialog des
///   Browsers öffnet; erscheint erst, wenn der Browser die App für
///   installierbar hält (`beforeinstallprompt`, abgefangen in index.html).
/// Nativ nie.
class WebInstallHint extends StatefulWidget {
  const WebInstallHint({super.key});

  @override
  State<WebInstallHint> createState() => _WebInstallHintState();
}

class _WebInstallHintState extends State<WebInstallHint> {
  bool _dismissed = true;
  bool _canPrompt = false;
  StreamSubscription<void>? _installSub;

  bool get _apple => isAppleMobileBrowser;

  bool get _visible => !_dismissed && (_apple || _canPrompt);

  @override
  void initState() {
    super.initState();
    if (!kIsWeb || isRunningAsInstalledPwa) return;
    if (!_apple) {
      _canPrompt = canPromptInstall;
      _installSub = installAvailabilityChanges.listen((_) {
        if (mounted) setState(() => _canPrompt = canPromptInstall);
      });
    }
    _load();
  }

  @override
  void dispose() {
    _installSub?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getBool(_kWebInstallHintDismissed) == true) return;
      if (mounted) setState(() => _dismissed = false);
    } catch (_) {
      // Privater Modus o. ä.: Hinweis trotzdem zeigen.
      if (mounted) setState(() => _dismissed = false);
    }
  }

  Future<void> _install() async {
    await promptInstall();
    if (mounted) setState(() => _canPrompt = canPromptInstall);
  }

  Future<void> _dismiss() async {
    setState(() => _dismissed = true);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_kWebInstallHintDismissed, true);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    if (!_visible) return const SizedBox.shrink();
    final l = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    return Card(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      color: scheme.primaryContainer,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.add_to_home_screen,
                    color: scheme.onPrimaryContainer),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    l.webInstallHintTitle,
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        color: scheme.onPrimaryContainer),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              _apple ? l.webInstallHintBody : l.webInstallPromptBody,
              style: TextStyle(color: scheme.onPrimaryContainer),
            ),
            Align(
              alignment: Alignment.centerRight,
              child: _apple
                  ? TextButton(
                      onPressed: _dismiss,
                      child: Text(l.webInstallHintDismiss),
                    )
                  : Padding(
                      padding: const EdgeInsets.only(bottom: 4, right: 4),
                      child: Wrap(
                        spacing: 8,
                        children: [
                          TextButton(
                            onPressed: _dismiss,
                            child: Text(l.webInstallPromptLater),
                          ),
                          FilledButton.icon(
                            onPressed: _install,
                            icon: const Icon(Icons.download),
                            label: Text(l.webInstallPromptInstall),
                          ),
                        ],
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
