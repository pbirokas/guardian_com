import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';

/// Zeigt den „Speichern unter“-Dialog für [content] (Android: Dokumente-App,
/// Windows: Dateidialog). `true`, wenn gespeichert, `false` bei Abbruch.
Future<bool> saveTextFile(String fileName, String content,
    {String mimeType = 'text/plain'}) async {
  final uri = await FilePicker.saveFile(
    fileName: _safeFileName(fileName),
    bytes: Uint8List.fromList(utf8.encode(content)),
    mimeType: mimeType,
  );
  return uri != null;
}

/// Öffnet [content] als Datei [fileName] mit der Standard-App (z. B. Kalender
/// für .ics). Gibt es keine passende App, wird „Speichern unter“ angeboten.
/// `true`, wenn geöffnet oder gespeichert.
Future<bool> exportTextFile(String fileName, String content) =>
    openBytesFile(fileName, Uint8List.fromList(utf8.encode(content)));

/// Öffnet heruntergeladene Bytes (z. B. Chat-Anhang) mit der Standard-App.
/// Der Name wird auf einen reinen Dateinamen reduziert (kein Pfad aus der
/// Nachricht). Ohne passende App (OpenFilex meldet dann nur einen Fehlercode,
/// die Datei läge unsichtbar im Temp-Ordner) wird „Speichern unter“ angeboten.
/// Andere Fehler (fehlende Berechtigung, Datei weg) werfen eine Exception,
/// statt einen unpassenden Speichern-Dialog zu zeigen (Release-Review 338).
/// `true`, wenn geöffnet oder gespeichert.
Future<bool> openBytesFile(String fileName, Uint8List bytes) async {
  final dir = await getTemporaryDirectory();
  final safeName = _safeFileName(fileName);
  final file = File('${dir.path}/$safeName');
  await file.writeAsBytes(bytes, flush: true);
  final result = await OpenFilex.open(file.path);
  switch (result.type) {
    case ResultType.done:
      return true;
    case ResultType.noAppToOpen:
      final uri = await FilePicker.saveFile(fileName: safeName, bytes: bytes);
      return uri != null;
    case ResultType.fileNotFound:
    case ResultType.permissionDenied:
    case ResultType.error:
      throw Exception(result.message);
  }
}

String _safeFileName(String name) {
  final base = name
      .split(RegExp(r'[\\/]'))
      .last
      .replaceAll(RegExp(r'[<>:"|?*\x00-\x1F]'), '_')
      .trim();
  return base.isEmpty || base == '.' || base == '..' ? 'datei' : base;
}
