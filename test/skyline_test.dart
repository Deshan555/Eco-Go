import 'package:dumpster/widgets/skyline_backdrop.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the skyline shows day art by day, night art at night, and eases through dusk and dawn', () {
    double at(int h, [int m = 0]) => skylineNight(DateTime(2026, 12, 14, h, m));
    expect(at(12), 0);
    expect(at(7), 0);
    expect(at(17), 0);
    expect(at(23), 1);
    expect(at(2), 1);
    expect(at(19), 1);
    expect(at(18, 15), closeTo(0.5, 0.01)); // the middle of dusk
    expect(at(6, 15), closeTo(0.5, 0.01)); // the middle of dawn
    expect(at(18), lessThan(at(18, 30)));
    expect(at(6), greaterThan(at(6, 30)));
  });
}
