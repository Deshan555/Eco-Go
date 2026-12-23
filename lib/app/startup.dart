import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:shared_preferences/shared_preferences.dart';

import '../config/app_config.dart';
import '../data/live_trip.dart';
import '../data/local_reminder_scheduler.dart';
import '../data/map_cache.dart';
import '../data/models.dart';
import '../data/providers.dart';
import '../data/routes_repository.dart';
import '../data/stores/stores.dart';
import '../i18n/strings.dart';

/// Everything the first frame needs, loaded in parallel behind the native splash:
/// config, the route index and saved preferences, then the texts in the chosen language. [overrides] are for the screenshot run,
/// which sets the clock.
Future<ProviderContainer> bootstrap({List<Override> overrides = const []}) async {
  final routes = AssetRoutesRepository();
  final (config, prefs, _, mapCache) = await (
    AppConfig.load(),
    SharedPreferences.getInstance(),
    routes.wards(), // warms index.json
    MapCacheSettings.resolve(maxMb: tileCacheMb, freshDays: tileCacheDays),
  ).wait;

  final container = ProviderContainer(
    overrides: [
      configProvider.overrideWithValue(config),
      prefsProvider.overrideWithValue(prefs),
      mapCacheSettingsProvider.overrideWithValue(mapCache),
      routesRepositoryProvider.overrideWithValue(routes),
      if (!kIsWeb) reminderSchedulerProvider.overrideWithValue(LocalReminderScheduler()),
      if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android)
        liveTripNotifierProvider.overrideWithValue(AndroidLiveTripNotifier()),
      ...overrides,
    ],
  );

  // The language chosen in Profile (English on a first run), loaded once.
  await Strings.load(container.read(profileProvider).locale);

  // First run only: one resolved report, as in the prototype.
  if (container.read(jsonStoreProvider).read(ReportsStore.key) != null) return container;
  final seed = config.demo['seedReport'] as Map<String, dynamic>;
  final road = await routes.route(seed['roadId'] as String);
  container
      .read(reportsProvider.notifier)
      .seed(
        Report(
          ref: seed['ref'] as String,
          topicId: seed['topicId'] as String,
          place: road?.name ?? '',
          createdAt: container.read(clockProvider)().subtract(Duration(days: seed['daysAgo'] as int)),
          status: seed['status'] as int,
        ),
      );
  return container;
}
