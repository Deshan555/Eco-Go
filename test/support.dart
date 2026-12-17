import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';

/// Serves asset files straight from the project folder, so tests cover the real generated data.
class FileAssetBundle extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) async => ByteData.sublistView(await File(key).readAsBytes());

  @override
  Future<String> loadString(String key, {bool cache = true}) => File(key).readAsString();
}

Map<String, dynamic> readJson(String path) => jsonDecode(File(path).readAsStringSync()) as Map<String, dynamic>;
