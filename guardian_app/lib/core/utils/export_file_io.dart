import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';

/// Schreibt [content] in eine Temp-Datei [fileName] und öffnet sie mit der
/// Standard-App (z. B. Kalender für .ics, Tabellenprogramm für .csv).
Future<void> exportTextFile(String fileName, String content) async {
  final dir = await getTemporaryDirectory();
  final file = File('${dir.path}/$fileName');
  await file.writeAsBytes(utf8.encode(content));
  await OpenFilex.open(file.path);
}

/// Öffnet heruntergeladene Bytes (z. B. Chat-Anhang) mit der Standard-App.
/// Der Name wird auf einen reinen Dateinamen reduziert (kein Pfad aus der
/// Nachricht).
Future<void> openBytesFile(String fileName, Uint8List bytes) async {
  final dir = await getTemporaryDirectory();
  final safeName = _safeFileName(fileName);
  final file = File('${dir.path}/$safeName');
  await file.writeAsBytes(bytes, flush: true);
  await OpenFilex.open(file.path);
}

String _safeFileName(String name) {
  final base = name
      .split(RegExp(r'[\\/]'))
      .last
      .replaceAll(RegExp(r'[<>:"|?*\x00-\x1F]'), '_')
      .trim();
  return base.isEmpty || base == '.' || base == '..' ? 'datei' : base;
}
