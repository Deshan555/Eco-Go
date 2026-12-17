import 'dart:ui' show PlatformDispatcher;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../config/map_styles.dart';
import '../../data/providers.dart';
import '../../data/stores/stores.dart';
import 'route_map.dart';

/// Downloads the 3D map around today's trip ahead of time, so Track draws it from the phone the
/// moment it opens. Watched by Home and by Track; the download itself runs once per area.
final mapPrefetchProvider = Provider<void>((ref) {
  final cache = ref.watch(mapCacheSettingsProvider);
  final plan = ref.watch(tripSetupProvider).value?.plan;
  final look = map3d(ref.watch(settingsProvider.select((s) => s.mapStyle)));
  // No folder for the saved map (tests): nothing is downloaded.
  if (cache.directory == null || plan == null) return;
  Map3dCache.limit(cache.maxBytes);
  Map3dCache.keep(
    styleUrl: look.styleUrl,
    around: plan.path,
    pixelRatio: PlatformDispatcher.instance.views.firstOrNull?.devicePixelRatio ?? 2,
  );
});
