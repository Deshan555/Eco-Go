import 'package:dumpster/config/app_config.dart';
import 'package:dumpster/config/report_art.dart';
import 'package:dumpster/i18n/strings.dart';
import 'package:dumpster/ui/app_icon.dart';
import 'package:dumpster/widgets/cards.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

void main() {
  final bundle = FileAssetBundle();
  late AppConfig config;
  late Strings strings;
  setUpAll(() async {
    config = await AppConfig.load(bundle: bundle);
    strings = await Strings.load('en', bundle: bundle);
  });

  test('every report picture is a known icon', () {
    final all = [ReportArt.photoUpload, ReportArt.mapLocation, for (final g in ReportArt.guides.values) g.icon];
    for (final name in all) {
      expect(appIcons.containsKey(name), isTrue, reason: name);
    }
    for (final g in ReportArt.guides.entries) {
      expect(config.topics.any((t) => t.id == g.key), isTrue, reason: g.key);
      expect(strings.t(g.value.textKey), isNot(g.value.textKey), reason: g.value.textKey);
    }
  });

  test('every report status has its tint, rejected included', () {
    for (final id in [...config.reportSteps.map((s) => s.id), 'rejected']) {
      expect(statusTint(id), isNotNull, reason: id);
    }
    expect(statusTint('archived'), isNull);
  });

  testWidgets("a report's chip shows its own status, and a plain one when the status is unknown", (tester) async {
    Future<void> chip(OptionSpec? step) => tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: ReportStatusChip(step: step),
      ),
    );

    await chip(config.reportSteps[2]);
    expect(find.text('Assigned to a crew'), findsOneWidget);
    expect(find.byType(AppIcon), findsNothing); // a tag: words only

    await chip(const OptionSpec(id: 'rejected', labelKey: 'report.status.rejected'));
    expect(find.text('Rejected'), findsOneWidget);

    await chip(null);
    expect(find.text('Status unknown'), findsOneWidget);
    expect(find.byType(AppIcon), findsNothing);
  });
}
