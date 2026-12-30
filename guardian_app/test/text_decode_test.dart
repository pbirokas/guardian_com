import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:guardian_app/core/utils/text_decode.dart';

void main() {
  test('UTF-8 mit Umlauten bleibt erhalten', () {
    expect(decodeTextFile(utf8.encode('Schläge\nMüller')), 'Schläge\nMüller');
  });

  test('BOM wird entfernt', () {
    expect(decodeTextFile([0xEF, 0xBB, 0xBF, ...utf8.encode('ä')]), 'ä');
  });

  test('Latin-1 (Excel-CSV) als Rückfall', () {
    expect(decodeTextFile(latin1.encode('Müller;Größe')), 'Müller;Größe');
  });
}
