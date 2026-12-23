import 'package:flutter/foundation.dart' show debugPrint, kDebugMode;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:guardian_app/l10n/app_localizations.dart';

import '../providers/web_push_provider.dart';
import '../utils/report_errors.dart';
import '../utils/web_push.dart';

/// Schaltet Benachrichtigungen ein und sagt dem Nutzer, wenn es nicht geht.
/// Direkt aus einem Tippen heraus aufrufen (kein `await` davor).
Future<void> _enableWebPush(BuildContext context, WidgetRef ref) async {
  final messenger = ScaffoldMessenger.of(context);
  final l = AppLocalizations.of(context);
  String? problem;
  try {
    final state = await ref.read(webPushProvider.notifier).enable();
    // Abgelehnt: zurück geht es nur über die Browser-Einstellungen.
    if (state == WebPushState.blocked) problem = l.webPushBlocked;
  } catch (e) {
    if (kDebugMode) debugPrint('Web Push enable failed: $e');
    problem = l.webPushFailed;
  }
  if (problem != null) {
    messenger.showSnackBar(SnackBar(content: Text(problem)));
  }
}

/// Schalter „Benachrichtigungen auf diesem Gerät“ (nur Web-App).
class WebPushTile extends ConsumerStatefulWidget {
  const WebPushTile({super.key});

  @override
  ConsumerState<WebPushTile> createState() => _WebPushTileState();
}

class _WebPushTileState extends ConsumerState<WebPushTile> {
  late final AppLifecycleListener _lifecycle;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    // Zurück aus den Browser-Einstellungen: Erlaubnis kann sich geändert haben.
    _lifecycle = AppLifecycleListener(
      onResume: () {
        if (!_busy) ref.read(webPushProvider.notifier).refresh();
      },
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  Future<void> _toggle(bool on) async {
    setState(() => _busy = true);
    if (on) {
      await _enableWebPush(context, ref);
    } else {
      await runReportingErrors(
          context, ref.read(webPushProvider.notifier).disable);
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final state = ref.watch(webPushProvider).value;
    final help = switch (state) {
      WebPushState.blocked => l.webPushBlocked,
      WebPushState.needsInstall => l.webPushNeedsInstall,
      WebPushState.unsupported => l.webPushUnsupported,
      _ => null,
    };
    if (help != null) {
      // Kein ausgegrauter Schalter: die Anleitung muss gut lesbar sein.
      return ListTile(
        leading: const Icon(Icons.notifications_off_outlined),
        title: Text(l.webPushTitle),
        subtitle: Text(help),
      );
    }
    final on = state == WebPushState.on;
    return SwitchListTile(
      secondary: Icon(on
          ? Icons.notifications_active_outlined
          : Icons.notifications_off_outlined),
      title: Text(l.webPushTitle),
      subtitle: state == null ? null : Text(on ? l.webPushOn : l.webPushOff),
      value: on,
      onChanged: state == null || _busy ? null : _toggle,
    );
  }
}

/// Schließbare Karte „Benachrichtigungen einschalten“, solange sie in diesem
/// Browser möglich, aber aus sind. Sonst [otherwise].
class WebPushHint extends ConsumerStatefulWidget {
  const WebPushHint({super.key, required this.otherwise});

  final Widget otherwise;

  @override
  ConsumerState<WebPushHint> createState() => _WebPushHintState();
}

class _WebPushHintState extends ConsumerState<WebPushHint> {
  bool _busy = false;

  Future<void> _enable() async {
    setState(() => _busy = true);
    await _enableWebPush(context, ref);
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final show = ref.watch(webPushProvider).value == WebPushState.off &&
        ref.watch(webPushHintDismissedProvider).value == false;
    if (!show) return widget.otherwise;

    final l = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    return Card(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      color: scheme.primaryContainer,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 12, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.notifications_active_outlined,
                    color: scheme.onPrimaryContainer),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    l.webPushHintTitle,
                    style: Theme.of(context)
                        .textTheme
                        .titleSmall
                        ?.copyWith(color: scheme.onPrimaryContainer),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(l.webPushHintBody,
                style: TextStyle(color: scheme.onPrimaryContainer)),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: Wrap(
                spacing: 8,
                children: [
                  TextButton(
                    onPressed: _busy ? null : () => dismissWebPushHint(ref),
                    child: Text(l.webPushHintLater),
                  ),
                  FilledButton(
                    onPressed: _busy ? null : _enable,
                    // Die Anmeldung beim Push-Dienst kann etliche Sekunden dauern.
                    child: _busy
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Text(l.webPushHintEnable),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
