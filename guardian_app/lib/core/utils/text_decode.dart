import 'dart:convert';

/// Inhalt einer importierten Textdatei (Keyword-Liste, CSV) lesen.
///
/// Unsere Exporte schreiben UTF-8; Excel speichert CSV unter Windows oft als
/// Windows-1252/Latin-1. Deshalb erst streng als UTF-8 lesen und nur bei
/// ungültigen Bytes auf Latin-1 ausweichen — `String.fromCharCodes` hat UTF-8
/// als Latin-1 gelesen und aus „Schläge“ „SchlÃ¤ge“ gemacht, wodurch der
/// Keyword-Alarm nie anschlug (Release-Review 338). Ein BOM am Anfang wird
/// entfernt.
String decodeTextFile(List<int> bytes) {
  String text;
  try {
    text = utf8.decode(bytes);
  } on FormatException {
    text = latin1.decode(bytes, allowInvalid: true);
  }
  return text.startsWith('\uFEFF') ? text.substring(1) : text;
}
