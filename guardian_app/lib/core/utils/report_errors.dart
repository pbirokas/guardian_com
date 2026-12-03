import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';

/// Führt [action] aus und zeigt einen Fehler als SnackBar an, statt ihn still
/// zu verschlucken (Release-Review 224: Genehmigen, Ablehnen, Archivieren,
/// Löschen und Anpinnen scheiterten bisher ohne Hinweis).
///
/// Messenger und Texte werden **vor** dem `await` gelesen, damit ein
/// zwischenzeitlich geschlossener Dialog/Screen keinen Fehler auslöst.
/// Liefert `true` bei Erfolg.
Future<bool> runReportingErrors(
  BuildContext context,
  Future<void> Function() action,
) async {
  final messenger = ScaffoldMessenger.maybeOf(context);
  final l = AppLocalizations.of(context);
  try {
    await action();
    return true;
  } catch (e) {
    messenger?.showSnackBar(
      SnackBar(content: Text(l.errorMessage(e.toString()))),
    );
    return false;
  }
}
