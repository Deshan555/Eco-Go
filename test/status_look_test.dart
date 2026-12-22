import 'dart:math';

import 'package:dumpster/config/home_states.dart';
import 'package:dumpster/features/home/status.dart';
import 'package:dumpster/i18n/strings.dart';
import 'package:dumpster/theme/tokens.dart';
import 'package:dumpster/widgets/status_hero.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

double _contrast(Color a, Color b) {
  final x = a.computeLuminance(), y = b.computeLuminance();
  return (max(x, y) + 0.05) / (min(x, y) + 0.05);
}

void main() {
  test('every state has its own colours, and they can be read', () {
    expect(homeStates.values.map((c) => c.look.start).toSet(), hasLength(CollectionState.values.length));
    homeStates.forEach((state, c) {
      final look = c.look;
      for (final ground in [look.start, look.middle, look.end]) {
        expect(_contrast(AppColors.onDeep, ground), greaterThan(4.5), reason: '${state.name}: text');
        expect(_contrast(look.tint, ground), greaterThan(4.5), reason: '${state.name}: tint text');
        // The small grey text over the skyline's lines.
        final line = Color.alphaBlend(look.tint.withValues(alpha: StatusHero.skylineOpacity), ground);
        final muted = Color.alphaBlend(AppColors.onDeepMuted, line);
        expect(_contrast(muted, line), greaterThan(4.5), reason: '${state.name}: muted text on the skyline');
      }
    });
  });

  for (final code in Strings.supported) {
    testWidgets('the card of every state fits a narrow screen in $code', (tester) async {
      tester.view.physicalSize = const Size(320, 1200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      rootBundle.clear();
      await tester.runAsync(() => Strings.load(code));
      final t = Strings.instance.t;
      const params = {
        'window': '10:00–13:00',
        'day': 'Wednesday',
        'nextCategory': 'Recyclables',
        'category': 'Organic',
      };
      for (final MapEntry(key: state, value: c) in homeStates.entries) {
        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: SingleChildScrollView(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: StatusHero(
                  key: ValueKey(state),
                  big: state == CollectionState.cancelled ? t('home.chip.cancelled') : '10:00',
                  look: c.look,
                  category: t('cat.org'),
                  lead: t(c.leadKey, params),
                  sub: t(c.subKey, {...params, 'reason': t('delay.repair'), 'start': '07:00'}),
                  sideLabel: t('home.hero.was'),
                  sideValue: '07:00',
                  progress: 0.5,
                  reached: 1,
                  primaryLabel: t(c.primaryKey),
                  primaryIcon: c.primaryIcon,
                  onPrimary: () {},
                  secondaryLabel: t(c.secondaryKey, params),
                  secondaryIcon: 'bell',
                  onSecondary: () {},
                ),
              ),
            ),
          ),
        );
        await tester.pump(const Duration(seconds: 1));
        expect(tester.takeException(), isNull, reason: '${state.name} in $code');
        expect(find.text(t(c.primaryKey)), findsOneWidget);
      }
      await tester.pumpWidget(const SizedBox());
      await tester.runAsync(() => Strings.load('en'));
    });
  }
}
