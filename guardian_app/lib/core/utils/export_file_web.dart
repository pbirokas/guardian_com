import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';

/// Web: löst einen Browser-Download von [fileName] aus.
Future<bool> saveTextFile(String fileName, String content,
    {String mimeType = 'text/plain'}) async {
  await FilePicker.saveFile(
    fileName: fileName,
    bytes: Uint8List.fromList(utf8.encode(content)),
    mimeType: mimeType,
  );
  return true;
}

/// Web: löst einen Browser-Download von [fileName] aus.
Future<bool> exportTextFile(String fileName, String content) =>
    saveTextFile(fileName, content);

/// Web: heruntergeladene Bytes (z. B. Chat-Anhang) als Browser-Download.
Future<bool> openBytesFile(String fileName, Uint8List bytes) async {
  await FilePicker.saveFile(fileName: fileName, bytes: bytes);
  return true;
}
