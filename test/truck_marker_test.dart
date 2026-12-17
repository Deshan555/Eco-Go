import 'package:dumpster/features/track/markers.dart';
import 'package:dumpster/ui/app_icon.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<void> pump(WidgetTester tester, {required bool moving, required bool stale}) => tester.pumpWidget(
    Directionality(
      textDirection: TextDirection.ltr,
      child: Center(
        child: TruckMarker(stale: stale, moving: moving),
      ),
    ),
  );

  final exhaust = find.byWidgetPredicate(
    (w) => w is CustomPaint && w.painter.runtimeType.toString() == '_ExhaustPainter',
  );
  final offline = find.byWidgetPredicate((w) => w is AppIcon && w.name == 'offline');

  testWidgets('a driving truck puffs exhaust; a stopped one does not; an offline one shows its badge', (tester) async {
    await pump(tester, moving: true, stale: false);
    expect(exhaust, findsOneWidget);
    expect(offline, findsNothing);

    await pump(tester, moving: false, stale: false);
    expect(exhaust, findsNothing);
    expect(offline, findsNothing);

    // Offline: no exhaust even if it was moving when the signal was lost.
    await pump(tester, moving: true, stale: true);
    expect(exhaust, findsNothing);
    expect(offline, findsOneWidget);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets("the card's truck picture shows the same three looks", (tester) async {
    Future<void> picture({required bool moving, required bool grey}) => tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Center(
          child: TruckPicture(moving: moving, grey: grey),
        ),
      ),
    );
    final road = find.byWidgetPredicate((w) => w is CustomPaint && w.painter.runtimeType.toString() == '_RoadPainter');

    await picture(moving: true, grey: false);
    expect(exhaust, findsOneWidget);
    expect(road, findsOneWidget);

    await picture(moving: false, grey: false);
    expect(exhaust, findsNothing);
    expect(road, findsNothing);
    expect(offline, findsNothing);

    await picture(moving: true, grey: true);
    expect(exhaust, findsNothing);
    expect(offline, findsOneWidget);

    await tester.pumpWidget(const SizedBox());
  });
}
