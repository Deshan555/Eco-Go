import 'package:dumpster/app/startup.dart';
import 'package:dumpster/data/location.dart';
import 'package:dumpster/data/providers.dart';
import 'package:dumpster/data/stores/stores.dart';
import 'package:dumpster/features/nearby/nearby_card.dart';
import 'package:dumpster/features/nearby/providers.dart';
import 'package:dumpster/ui/toast.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:shared_preferences/shared_preferences.dart';

class FakeLocation implements LocationService {
  FakeLocation(this.result, {this.granted = false});
  LocationResult result;
  bool granted;
  int asked = 0;

  @override
  Future<bool> allowed() async => granted;

  @override
  Future<LocationResult> current({required bool ask}) async {
    if (ask) asked++;
    return result;
  }
}

Future<void> settle(WidgetTester tester) async {
  await tester.pump();
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 120)));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 700));
}

Future<ProviderContainer> start(WidgetTester tester, FakeLocation location) async {
  SharedPreferences.setMockInitialValues({});
  late ProviderContainer base;
  await tester.runAsync(() async => base = await bootstrap());
  final container = ProviderContainer(
    overrides: [
      prefsProvider.overrideWithValue(base.read(prefsProvider)),
      configProvider.overrideWithValue(base.read(configProvider)),
      locationServiceProvider.overrideWithValue(location),
    ],
  );
  addTearDown(container.dispose);
  addTearDown(base.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: const Directionality(
        textDirection: TextDirection.ltr,
        child: MediaQuery(
          data: MediaQueryData(size: Size(390, 844)),
          child: ToastHost(
            child: Align(alignment: Alignment.topCenter, child: NearbyCard()),
          ),
        ),
      ),
    ),
  );
  await settle(tester);
  return container;
}

void main() {
  // Asset futures cached by one test belong to that test's fake-async zone and never complete in the next.
  setUp(rootBundle.clear);

  // On St. Benedict Rd (RD0004), Kotahena East.
  const kotahena = LatLng(6.94871, 79.865013);

  testWidgets('asks first, then shows the nearest ward and route and can make it the address', (tester) async {
    final location = FakeLocation(const LocationResult(LocationStatus.ok, kotahena));
    final container = await start(tester, location);

    expect(find.text('Nearest to you'), findsOneWidget);
    expect(find.text('Use my location'), findsOneWidget);
    expect(location.asked, 0); // nothing is read before the citizen asks

    await tester.tap(find.text('Use my location'));
    await settle(tester);
    expect(location.asked, 1);
    final nearest = container.read(nearbyProvider).nearest!;
    expect(container.read(nearbyProvider).phase, NearbyPhase.found);
    expect(nearest.ward.code, 'KTE');
    expect(find.text(nearest.route.name), findsOneWidget);
    expect(find.text('${nearest.ward.name} ward'), findsOneWidget);
    expect(find.textContaining('Next collection:'), findsOneWidget);

    await tester.tap(find.text('Use as collection address'));
    await settle(tester);
    expect(container.read(profileProvider).roadId, nearest.route.id);
    expect(container.read(profileProvider).wardCode, 'KTE');
    expect(find.text('Your address'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3)); // let the toast leave
  });

  testWidgets('looks on its own when the permission is already granted', (tester) async {
    final location = FakeLocation(const LocationResult(LocationStatus.ok, kotahena), granted: true);
    final container = await start(tester, location);
    expect(location.asked, 0);
    expect(container.read(nearbyProvider).phase, NearbyPhase.found);
    expect(find.text('Use my location'), findsNothing);
  });

  testWidgets('far from every route: says so and does not offer the address', (tester) async {
    final location = FakeLocation(const LocationResult(LocationStatus.ok, LatLng(7.2906, 80.6337)));
    final container = await start(tester, location);
    await tester.tap(find.text('Use my location'));
    await settle(tester);
    expect(container.read(nearbyProvider).phase, NearbyPhase.outside);
    expect(container.read(nearbyProvider).routes, hasLength(1));
    expect(find.textContaining('outside the area'), findsOneWidget);
    final before = container.read(profileProvider).roadId;
    await tester.tap(find.text('Use as collection address'), warnIfMissed: false);
    await settle(tester);
    expect(container.read(profileProvider).roadId, before);
  });

  testWidgets('permission refused or location off: explains and offers to try again', (tester) async {
    final location = FakeLocation(const LocationResult(LocationStatus.denied));
    await start(tester, location);
    await tester.tap(find.text('Use my location'));
    await settle(tester);
    expect(find.textContaining("can't read your location"), findsOneWidget);
    location.result = const LocationResult(LocationStatus.off);
    await tester.tap(find.text('Try again'));
    await settle(tester);
    expect(find.textContaining('turned off'), findsOneWidget);
  });
}
