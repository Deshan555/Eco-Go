import 'package:dumpster/app/startup.dart';
import 'package:dumpster/data/app_settings.dart';
import 'package:dumpster/data/stores/stores.dart';
import 'package:dumpster/features/profile/address_search_screen.dart';
import 'package:dumpster/ui/toast.dart';
import 'package:flutter/material.dart' show MaterialApp;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Choosing the collection address: My places and "Use my current location" first, no road list
// until something is typed; typing searches the places, then the roads.
Future<void> settle(WidgetTester tester) async {
  await tester.pump();
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 600));
}

void main() {
  testWidgets('the address search starts with My places and finds roads as you type', (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    late ProviderContainer c;
    await tester.runAsync(() async => c = await bootstrap());
    c.read(profileProvider.notifier).setAddress(wardCode: 'KTE', roadId: 'RD0007'); // in use, never saved
    c
        .read(addressesProvider.notifier)
        .put(const SavedAddress(id: 'w', label: 'Work', address: '', houseNo: '18', wardCode: 'ALM', roadId: 'RD0020'));
    await tester.runAsync(() => c.read(placeNamesProvider.future));

    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) => const SizedBox(),
          routes: [GoRoute(path: 'address', builder: (_, _) => const AddressSearchScreen())],
        ),
      ],
    );
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: c,
        child: MaterialApp.router(
          routerConfig: router,
          builder: (context, child) => ToastHost(child: child!),
        ),
      ),
    );
    router.push('/address');
    await settle(tester);

    // My places, the one in use first, and the location button; no list of roads.
    expect(find.text('My places'), findsOneWidget);
    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Work'), findsOneWidget);
    expect(find.text('Use my current location'), findsOneWidget);
    expect(find.text('Roads'), findsNothing);

    // Typing filters the places and lists the matching roads.
    await tester.enterText(find.byType(EditableText), 'Aluth');
    await settle(tester);
    expect(find.text('Work'), findsOneWidget);
    expect(find.text('Home'), findsNothing);
    expect(find.text('Roads'), findsOneWidget);
    expect(find.text('Use my current location'), findsNothing);

    // Choosing a place puts it in use and closes the search.
    await tester.tap(find.text('Work'));
    await settle(tester);
    expect(c.read(profileProvider).roadId, 'RD0020');
    expect(find.byType(AddressSearchScreen), findsNothing);

    await tester.pumpWidget(const SizedBox());
    c.dispose();
    await tester.pump(const Duration(seconds: 1)); // lets the stores' pending writes finish
  });
}
