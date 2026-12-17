import 'package:dumpster/app/router.dart';
import 'package:dumpster/config/app_config.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TabSpec tab(String id) => TabSpec(id: id, path: '/$id', icon: id, labelKey: 'tab.$id');
  final tabs = [
    for (final id in ['home', 'track', 'schedule', 'report', 'profile']) tab(id),
  ];

  test('Track leaves the bar once the collection is over, but not while it is on screen', () {
    expect(shownTabs(tabs, trackEnded: false, current: 0), [0, 1, 2, 3, 4]);
    expect(shownTabs(tabs, trackEnded: true, current: 0), [0, 2, 3, 4]);
    expect(shownTabs(tabs, trackEnded: true, current: 3), [0, 2, 3, 4]);
    // On Track when the truck passes: it stays until the citizen goes to another tab.
    expect(shownTabs(tabs, trackEnded: true, current: 1), [0, 1, 2, 3, 4]);
  });
}
