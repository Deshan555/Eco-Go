import 'package:dumpster/app/startup.dart';
import 'package:dumpster/data/app_settings.dart';
import 'package:dumpster/data/stores/stores.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

// "My places" are the citizen's collection addresses; the profile's address is the one in use.
void main() {
  late ProviderContainer c;

  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<void> start(WidgetTester tester) => tester.runAsync(() async => c = await bootstrap());

  testWidgets('the address in use leads My places even when it was never saved', (tester) async {
    await start(tester);
    final p = c.read(profileProvider);
    final places = c.read(placesProvider);
    expect(places, hasLength(1));
    expect(places.first.id, SavedAddress.currentId);
    expect(places.first.roadId, p.roadId);
    expect(isInUse(places.first, p), isTrue);
  });

  testWidgets('tapping a place makes it the address in use; it moves to the front', (tester) async {
    await start(tester);
    final p0 = c.read(profileProvider);
    const work = SavedAddress(
      id: 'w',
      label: 'Work',
      address: 'Aluthmawatha Rd, Aluthmawatha',
      houseNo: '18',
      wardCode: 'ALM',
      roadId: 'RD0020',
    );
    c.read(addressesProvider.notifier).put(work);
    expect(c.read(placesProvider).map((a) => a.id), [SavedAddress.currentId, 'w']);

    c.read(profileProvider.notifier).useAddress(work);
    final p = c.read(profileProvider);
    expect((p.houseNo, p.wardCode, p.roadId), ('18', 'ALM', 'RD0020'));
    // The old address was never saved: it is saved now, unnamed, so the citizen can switch back.
    final places = c.read(placesProvider);
    expect(places.first.id, 'w');
    expect(places, hasLength(2));
    expect(places.last.label, '');
    c.read(profileProvider.notifier).useAddress(places.last);
    expect(c.read(profileProvider).roadId, p0.roadId);
    expect(c.read(placesProvider), hasLength(2)); // nothing new saved this time
  });

  testWidgets('changing the address in Profile changes the place in use, not the others', (tester) async {
    await start(tester);
    final p = c.read(profileProvider);
    final home = SavedAddress(
      id: 'h',
      label: 'Home',
      address: '',
      houseNo: p.houseNo,
      wardCode: p.wardCode,
      roadId: p.roadId,
    );
    const work = SavedAddress(id: 'w', label: 'Work', address: '', houseNo: '7', wardCode: 'KTE', roadId: 'RD0007');
    c.read(addressesProvider.notifier)
      ..put(home)
      ..put(work);

    c.read(profileProvider.notifier).setAddress(wardCode: 'BLM', roadId: 'RD0043');
    c.read(profileProvider.notifier).setHouseNo('113');

    final saved = {for (final a in c.read(addressesProvider)) a.id: a};
    expect((saved['h']!.houseNo, saved['h']!.wardCode, saved['h']!.roadId), ('113', 'BLM', 'RD0043'));
    expect((saved['w']!.houseNo, saved['w']!.roadId), ('7', 'RD0007'));
    expect(c.read(placesProvider).first.id, 'h');
  });

  test('places saved before they had a road load, but cannot be used until edited', () {
    final old = SavedAddress.fromJson({'id': 'o', 'label': 'Parents', 'address': '12 Temple Rd'});
    expect(old.hasRoad, isFalse);
    expect(old.isAt(houseNo: '', wardCode: '', roadId: ''), isFalse);
    final back = SavedAddress.fromJson(
      const SavedAddress(id: 'x', label: 'L', address: 'A', houseNo: '1', wardCode: 'MTK', roadId: 'RD0074').toJson(),
    );
    expect((back.houseNo, back.wardCode, back.roadId), ('1', 'MTK', 'RD0074'));
  });
}
