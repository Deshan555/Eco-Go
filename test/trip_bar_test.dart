import 'package:dumpster/theme/tokens.dart';
import 'package:dumpster/ui/progress_bar.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('a delay is a stretch in its own colour after the part done', (tester) async {
    Future<List<(int, Color?)>> parts(double delay) async {
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Center(
            child: SizedBox(
              width: 200,
              child: TripBar(value: 0.2, step: 1, delay: delay, label: 'Delayed'),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final boxes = find.descendant(of: find.byType(FractionallySizedBox), matching: find.byType(DecoratedBox));
      return [
        for (final e in boxes.evaluate())
          (e.size!.width.round(), ((e.widget as DecoratedBox).decoration as BoxDecoration).color),
      ];
    }

    expect(await parts(0.4), [(120, TripBar.delayColor), (40, AppColors.accent)]);
    expect(await parts(0), [(40, AppColors.accent)]);
  });

  testWidgets('the bar fills as the truck gets closer, and the phone vibrates near and here, once each', (
    tester,
  ) async {
    var vibrations = 0;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'HapticFeedback.vibrate') vibrations++;
      return null;
    });
    Future<double> filled(double value, int step) async {
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Center(
            child: SizedBox(
              width: 200,
              child: TripBar(value: value, step: step, label: 'Step $step'),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel('Step $step'), findsOneWidget);
      return tester.getSize(find.byType(DecoratedBox).last).width;
    }

    expect(await filled(0, 1), 0);
    expect(await filled(0.5, 1), 100);
    expect(vibrations, 0);
    expect(await filled(0.8, 2), 160); // one road away
    expect(vibrations, 1);
    expect(await filled(0.85, 2), 170);
    expect(vibrations, 1);
    expect(await filled(0.97, 3), 200); // on the citizen's road: full
    expect(vibrations, 2);
    expect(await filled(1, 4), 200); // done
    expect(vibrations, 2);
  });
}
