import 'package:dumpster/app/router.dart' show rootKey;
import 'package:dumpster/app/startup.dart';
import 'package:dumpster/data/providers.dart';
import 'package:dumpster/data/routes_repository.dart';
import 'package:dumpster/data/stores/stores.dart';
import 'package:dumpster/features/auth/splash_screen.dart';
import 'package:dumpster/features/routes/providers.dart';
import 'package:dumpster/main.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support.dart';

/// Lets asset-backed futures finish in real time, then plays the transition out.
Future<void> settle(WidgetTester tester) async {
  await tester.pump();
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 80)));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 600));
}

void main() {
  test('each ward lists its routes and its roads not surveyed yet; a search narrows them', () async {
    final repo = AssetRoutesRepository(bundle: FileAssetBundle());
    expect(await repo.routesInWard('ALM'), hasLength(10));
    final unsurveyed = await repo.unsurveyedInWard('ALM');
    expect(unsurveyed, hasLength(4));
    expect(unsurveyed.every((r) => !r.surveyed), isTrue);

    final container = ProviderContainer(overrides: [routesRepositoryProvider.overrideWithValue(repo)]);
    addTearDown(container.dispose);
    final all = await container.read(wardDirectoryProvider.future);
    expect(all, hasLength(8));
    // By ward name: the whole ward. By road name: only the matching roads, in every ward that has one.
    final byWard = filterDirectory(all, 'mattak');
    expect(byWard.single.routes, hasLength(38));
    final byRoad = filterDirectory(all, 'church');
    expect(byRoad, isNotEmpty);
    expect(byRoad.expand((w) => w.routes).every((r) => r.name.toLowerCase().contains('church')), isTrue);
    expect(filterDirectory(all, 'zzz'), isEmpty);
    expect(filterDirectory(all, ''), same(all));
  });

  testWidgets('Wards & routes: the user\'s ward is open, a road opens on its own page and can be chosen', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    late ProviderContainer container;
    await tester.runAsync(() async {
      container = await bootstrap();
      await container.read(wardDirectoryProvider.future);
    });
    container.read(sessionProvider.notifier)
      ..signIn()
      ..finishTour(); // seen already: no tour over the pages
    await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const App()));
    await settle(tester);
    await tester.pump(SplashScreen.hold);
    await settle(tester);

    GoRouter.of(rootKey.currentContext!).push('/profile/routes');
    await settle(tester);
    expect(find.text('Wards & routes'), findsOneWidget);
    expect(find.text('8 wards · 101 routes'), findsOneWidget);
    // The user's ward comes first and is open, with their road marked.
    expect(find.text('Mattakkuliya'), findsOneWidget);
    expect(find.text('Your ward'), findsOneWidget);
    expect(find.text('Your road'), findsOneWidget);

    // A search keeps only what matches.
    await tester.enterText(find.byType(EditableText), 'Ferguson');
    await settle(tester);
    // Ferguson Rd runs through two wards, so it is listed under both; the user's ward comes first.
    expect(find.text('Ferguson Rd'), findsNWidgets(2));
    expect(find.text('Church Rd'), findsNothing);

    await tester.tap(find.text('Ferguson Rd').first);
    await settle(tester);
    expect(find.text('Collection shift'), findsOneWidget);
    expect(find.text('Make this my collection road'), findsOneWidget);

    await tester.ensureVisible(find.text('Make this my collection road'));
    await tester.tap(find.text('Make this my collection road'));
    await settle(tester);
    final profile = container.read(profileProvider);
    final road = await tester.runAsync(() => container.read(routesRepositoryProvider).route(profile.roadId));
    expect(road!.name, 'Ferguson Rd');
    expect(profile.wardCode, 'MTK');
  });
}
