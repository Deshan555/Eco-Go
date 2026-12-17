import 'dart:convert';

import 'package:dumpster/app/startup.dart';
import 'package:dumpster/config/categories.dart';
import 'package:dumpster/data/live_trip.dart';
import 'package:dumpster/data/providers.dart';
import 'package:dumpster/data/stores/stores.dart';
import 'package:dumpster/features/home/providers.dart';
import 'package:dumpster/features/home/status.dart';
import 'package:dumpster/i18n/strings.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

// The live trip card on the lock screen: the same steps and words as Home's status card.
void main() {
  late ProviderContainer c;

  Future<void> start(WidgetTester tester) => tester.runAsync(() async {
    c = await bootstrap();
    await c.read(tripSetupProvider.future);
  });

  testWidgets('the card is a reminder that is on by default, also for reminders saved before it', (tester) async {
    // Saved before the card existed: no "live" entry.
    SharedPreferences.setMockInitialValues({
      'reminders.v1': jsonEncode({
        'v': 1,
        'data': {
          'on': {'near': false},
          'option': <String, String>{},
        },
      }),
    });
    await start(tester);
    final r = c.read(remindersProvider);
    expect(r.isOn('near'), isFalse); // what was saved wins
    expect(r.isOn('live'), isTrue); // the new reminder starts at its default
  });

  testWidgets("the card is Track's trip card: where the truck is, the steps, when it arrives", (tester) async {
    SharedPreferences.setMockInitialValues({});
    await start(tester);
    final setup = c.read(tripSetupProvider).value!;
    final now = DateTime(2026, 12, 16, 9);
    final t = Strings.instance;
    final roads = setup.plan.roads;
    expect(setup.userIndex, greaterThanOrEqualTo(2), reason: 'the sample address needs two roads before it');

    LiveTripCard? card(CollectionStatus s) =>
        liveTripCard(s, setup, address: '42 Church Rd', ward: 'Mattakkuliya', now: now, t: t);
    CollectionStatus at(int roadsAway, {bool stale = false}) => CollectionStatus(
      state: CollectionState.approaching,
      window: (start: now, end: now.add(const Duration(hours: 3))),
      category: CategoryId.org,
      etaMin: 9,
      etaAt: DateTime(2026, 12, 16, 13, 5),
      currentRoadId: roads[setup.userIndex - roadsAway].route.id,
      lastFixAt: now,
      stale: stale,
    );

    final far = card(at(2))!;
    expect(far.fromLabel, 'Truck now');
    expect(far.fromRoad, isNot(contains('(area)')));
    expect(far.fromSub, 'Mattakkuliya');
    expect(far.toLabel, 'Your address');
    expect(far.toSub, '42 Church Rd');
    expect(far.steps, ['On route', 'Near you', 'Here', 'Completed']);
    expect(far.reached, 1); // on route
    expect(far.whenLabel, 'Estimated arrival');
    expect(far.when, '1:05 PM');
    expect(far.truckLine, startsWith('Organic waste truck'));
    expect(far.title, '~9 min · Organic');
    expect(far.detail, contains('2 roads away'));
    expect(far.ongoing, isTrue);

    expect(card(at(1))!.reached, 2); // near you: one road away
    expect(card(at(0))!.reached, 3); // here: on the citizen's road

    // No live position: no steps, the planned window, the truck in grey.
    final stale = card(at(2, stale: true))!;
    expect(stale.reached, 0);
    expect(stale.stale, isTrue);
    expect(stale.whenLabel, 'Planned');

    // After the truck has been: when it came, for half an hour, and the card can be swiped away.
    CollectionStatus passed(Duration ago) => CollectionStatus(
      state: CollectionState.completed,
      window: (start: now, end: now.add(const Duration(hours: 3))),
      category: CategoryId.org,
      passedAt: now.subtract(ago),
    );
    final done = card(passed(const Duration(minutes: 5)))!;
    expect(done.reached, 4);
    expect(done.whenLabel, 'Collected at');
    expect(done.ongoing, isFalse);
    expect(card(passed(const Duration(hours: 1))), isNull);

    // Nothing before the truck is out.
    expect(
      card(
        CollectionStatus(
          state: CollectionState.scheduled,
          window: (start: now, end: now.add(const Duration(hours: 3))),
          category: CategoryId.org,
        ),
      ),
      isNull,
    );
  });
}
