import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

/// Where map tiles are kept on the phone and how long they stay in use.
/// Tiles are saved the first time they are shown, then read from the phone.
class MapCacheSettings {
  const MapCacheSettings({this.directory, required this.maxBytes, required this.freshFor});

  /// Folder that holds the cache. Null = the map package's default (the OS cache folder).
  final String? directory;
  final int maxBytes;

  /// A saved tile is shown without asking the server for this long. Null = follow the server's headers.
  final Duration? freshFor;

  /// The folder the map package writes into.
  String? get tilesPath => directory == null ? null : '$directory/fm_cache';

  /// The file the 3D map keeps its data in: the map engine puts it beside [directory].
  String? get map3dPath => directory == null ? null : '${File(directory!).parent.path}/maplibre_native.db';

  /// App storage that the OS does not clear on its own, so the map still opens after a long break.
  static Future<MapCacheSettings> resolve({required int maxMb, required int freshDays}) async {
    String? dir;
    if (!kIsWeb) {
      try {
        dir = '${(await getApplicationSupportDirectory()).absolute.path}/map';
        // Earlier versions kept tiles in the OS cache folder; that copy is no longer read.
        final old = Directory('${(await getApplicationCacheDirectory()).absolute.path}/fm_cache');
        if (old.existsSync()) unawaited(old.delete(recursive: true).catchError((Object _) => old));
      } on Object {
        dir = null; // no platform storage (tests): fall back to the default folder
      }
    }
    return MapCacheSettings(
      directory: dir,
      maxBytes: maxMb * 1000 * 1000,
      freshFor: freshDays > 0 ? Duration(days: freshDays) : null,
    );
  }
}

/// Query parameters that carry a key or a session, not the tile itself.
const _volatileParams = {'access_token', 'key', 'api_key', 'apikey', 'token', 'sku', 'signature', 'sig'};

/// The part of a tile URL that identifies the picture. Keys and tokens are removed, so a
/// rotated key keeps the saved tiles usable and the key is never part of what is stored.
String stableTileUrl(String url) {
  final uri = Uri.tryParse(url);
  if (uri == null || !uri.hasQuery) return url;
  final kept = {
    for (final e in uri.queryParametersAll.entries)
      if (!_volatileParams.contains(e.key.toLowerCase())) e.key: e.value,
  };
  final bare = Uri(
    scheme: uri.scheme,
    userInfo: uri.userInfo,
    host: uri.host,
    port: uri.hasPort ? uri.port : null,
    path: uri.path,
  );
  return (kept.isEmpty ? bare : bare.replace(queryParameters: kept)).toString();
}

/// Size in bytes of the file at [path]; 0 when it does not exist.
Future<int> fileBytes(String? path) async {
  if (path == null || kIsWeb) return 0;
  final file = File(path);
  return file.existsSync() ? file.length() : 0;
}

/// Total size in bytes of the files under [path]; 0 when it does not exist.
Future<int> folderBytes(String? path) async {
  if (path == null || kIsWeb) return 0;
  final dir = Directory(path);
  if (!dir.existsSync()) return 0;
  var total = 0;
  try {
    await for (final e in dir.list(recursive: true, followLinks: false)) {
      if (e is File) total += await e.length();
    }
  } on FileSystemException {
    // A file removed while counting: report what was counted.
  }
  return total;
}
