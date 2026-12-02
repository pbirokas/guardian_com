import 'package:flutter/material.dart';
import 'package:guardian_app/l10n/app_localizations.dart';

/// Ladefehler einer Liste in „Meine Verknüpfungen“ / „Meine Familie“.
/// Statt die Liste still leer zu lassen (sah aus wie „keine Verknüpfungen“)
/// wird der Fehler angezeigt und lässt sich neu laden.
class LoadErrorTile extends StatelessWidget {
  final VoidCallback onRetry;
  const LoadErrorTile({super.key, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    return ListTile(
      leading: Icon(Icons.error_outline, color: scheme.error),
      title: Text(l.relationsLoadError),
      trailing: TextButton(
        onPressed: onRetry,
        child: Text(l.relationsRetry),
      ),
    );
  }
}
