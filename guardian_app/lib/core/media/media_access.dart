/// Authentifizierter Zugriff auf Dateien im Appwrite-Media-Bucket.
///
/// Seit der Media-Bucket-Härtung (docs/security/media-bucket-hardening.md)
/// sind Bilder, Sprachnachrichten und Dateien nicht mehr öffentlich, sondern
/// nur für `team(convId)` bzw. die Org-Teams lesbar. Jeder Medien-Request muss
/// sich daher ausweisen. Nativ geschieht das per `X-Appwrite-JWT`, im Web per
/// Session-Cookie mit JWT-Fallback (siehe [MediaHttpClient]).
///
/// **Alle** Medien (auch externe GIFs) laufen über [mediaCacheManager]. Er nutzt
/// denselben Cache-Key wie der frühere `DefaultCacheManager`, damit schon
/// geladene Bilder nach dem Update nicht neu geladen werden. Deshalb darf
/// nirgends sonst ein `CachedNetworkImage` ohne `cacheManager:` entstehen
/// (sonst zwei Instanzen auf derselben Cache-DB): immer [mediaImageProvider]
/// bzw. [MediaNetworkImage] verwenden.
library;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:cached_network_image_platform_interface/cached_network_image_platform_interface.dart'
    show ImageRenderMethodForWeb;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:http/http.dart' as http;

import '../appwrite_client.dart';
import 'media_http_client.dart';
import 'media_platform_web.dart'
    if (dart.library.io) 'media_platform_io.dart';

/// JWT-Quelle der Medien-Requests (einmal pro App, siehe [configureMediaAuth]).
final mediaAuth = MediaAuth();

final _mediaClient = MediaHttpClient(
  auth: mediaAuth,
  appwriteHost: Uri.parse(appwriteEndpoint).host,
  authedInner: createAuthedMediaClient(),
  plainInner: http.Client(),
  sendJwtFirst: mediaSendJwtFirst,
);

class _MediaCacheManager extends CacheManager with ImageCacheManager {
  _MediaCacheManager()
      : super(Config(
          // = DefaultCacheManager.key → bestehender Bild-Cache bleibt gültig.
          'libCachedImageData',
          fileService: HttpFileService(httpClient: _mediaClient),
        ));
}

/// Einziger Cache für Bilder, Audio und Dateien.
final BaseCacheManager mediaCacheManager = _MediaCacheManager();

/// Verbindet [mediaAuth] mit der aktuellen Session. Bei Login/Nutzerwechsel
/// aufrufen (verwirft zugleich das JWT des Vorgängers).
void configureMediaAuth(Future<String> Function() createJwt) {
  mediaAuth.reset();
  mediaAuth.createJwt = createJwt;
}

/// Logout: JWT verwerfen und den Medien-Cache leeren, damit der nächste
/// Nutzer auf diesem Gerät keine Bilder des Vorgängers aus dem Cache sieht.
Future<void> resetMediaAccess({bool clearCache = false}) async {
  mediaAuth.reset();
  if (clearCache) {
    try {
      await mediaCacheManager.emptyCache();
    } catch (e) {
      debugPrint('Media cache clear failed: $e');
    }
  }
}

/// Im Web lädt `HtmlImage` über ein `<img>` ohne unsere Auth; für den
/// Appwrite-Host deshalb `HttpGet` über [mediaCacheManager]. Externe GIF-Hosts
/// bleiben bei `<img>` (kein CORS mit Credentials nötig).
ImageRenderMethodForWeb _renderMethodFor(String url) =>
    isTrustedStorageHost(url)
        ? ImageRenderMethodForWeb.HttpGet
        : ImageRenderMethodForWeb.HtmlImage;

/// ImageProvider für eine Medien-URL (Avatare, Bilder).
ImageProvider mediaImageProvider(String url) => CachedNetworkImageProvider(
      url,
      cacheManager: mediaCacheManager,
      imageRenderMethodForWeb: _renderMethodFor(url),
    );

/// `CachedNetworkImage` mit Medien-Auth. Parameter wie dort.
class MediaNetworkImage extends StatelessWidget {
  const MediaNetworkImage({
    super.key,
    required this.imageUrl,
    this.width,
    this.height,
    this.fit,
    this.memCacheWidth,
    this.placeholder,
    this.errorWidget,
    this.imageBuilder,
  });

  final String imageUrl;
  final double? width;
  final double? height;
  final BoxFit? fit;
  final int? memCacheWidth;
  final PlaceholderWidgetBuilder? placeholder;
  final LoadingErrorWidgetBuilder? errorWidget;
  final ImageWidgetBuilder? imageBuilder;

  @override
  Widget build(BuildContext context) => CachedNetworkImage(
        imageUrl: imageUrl,
        cacheManager: mediaCacheManager,
        imageRenderMethodForWeb: _renderMethodFor(imageUrl),
        width: width,
        height: height,
        fit: fit,
        memCacheWidth: memCacheWidth,
        placeholder: placeholder,
        errorWidget: errorWidget,
        imageBuilder: imageBuilder,
      );
}

/// Lädt eine Medien-Datei (aus dem Cache oder authentifiziert vom Server).
/// Nativ liegt sie danach als Datei im Cache-Verzeichnis ([MediaFile.path]),
/// im Web nur im Speicher.
Future<MediaFile> loadMediaFile(String url) async {
  final file = await mediaCacheManager.getSingleFile(url);
  return MediaFile(path: kIsWeb ? null : file.path, readBytes: file.readAsBytes);
}

/// Bytes einer Medien-Datei (Speichern, Datei öffnen, Audio im Web).
Future<Uint8List> loadMediaBytes(String url) async =>
    (await loadMediaFile(url)).readBytes();

class MediaFile {
  const MediaFile({required this.path, required this.readBytes});

  /// Pfad im Dateisystem (nur nativ).
  final String? path;
  final Future<Uint8List> Function() readBytes;
}
