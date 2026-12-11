/// Gibt eine erzeugte Datei (CSV, ICS …) an den Nutzer weiter:
/// `saveTextFile` nativ per „Speichern unter“, `exportTextFile`/`openBytesFile`
/// nativ mit der Standard-App (ohne passende App „Speichern unter“); im Web
/// jeweils als Browser-Download.
library;

export 'export_file_web.dart' if (dart.library.io) 'export_file_io.dart';
