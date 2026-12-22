import 'package:dumpster/i18n/strings.dart';
import 'package:dumpster/widgets/status_hero.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final code in Strings.supported) {
    testWidgets('the live card fits a narrow screen in $code; its last row and the rest of it open different things', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 1200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      rootBundle.clear();
      await tester.runAsync(() => Strings.load(code));
      final t = Strings.instance.t;
      final tapped = <String>[];
      final next = '${t('home.hero.tomorrow')} · ${t('cat.rec')} · 07:00–10:00';
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: SingleChildScrollView(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: StatusHero(
                big: t('home.hero.countdown', {'min': 11, 'sec': '56'}),
                steadyBig: true,
                category: t('cat.org'),
                showActions: false,
                lead: t('home.lead.approaching'),
                sub: t('home.sub.approaching.yours'),
                sideLabel: t('home.hero.estimated'),
                sideValue: '5:41 PM',
                progress: 0.5,
                reached: 1,
                primaryLabel: t('action.track'),
                primaryIcon: 'truck',
                onPrimary: () => tapped.add('track'),
                secondaryLabel: t('action.notify'),
                secondaryIcon: 'bell',
                onSecondary: () {},
                next: (dot: const Color(0xFF3E78C9), text: next, onTap: () => tapped.add('schedule')),
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(seconds: 1));
      expect(tester.takeException(), isNull);
      await tester.ensureVisible(find.text(next));
      await tester.pump();
      await tester.tap(find.text(next));
      await tester.pump(const Duration(seconds: 1));
      expect(tapped, ['schedule']);
      await tester.ensureVisible(find.text(t('home.lead.approaching')));
      await tester.pump();
      await tester.tap(find.text(t('home.lead.approaching')));
      await tester.pump(const Duration(seconds: 1));
      expect(tapped, ['schedule', 'track']);
      await tester.pumpWidget(const SizedBox());
      await tester.runAsync(() => Strings.load('en'));
    });
  }
}
