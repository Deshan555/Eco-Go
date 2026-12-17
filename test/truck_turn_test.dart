import 'package:dumpster/features/track/markers.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the truck picture is turned by what lies between two squares of the sheet', () {
    // 7.5 degrees between squares: the leftover is at most half of that either way.
    expect(TruckSprite.leftoverFor(0), 0);
    expect(TruckSprite.leftoverFor(7.5), closeTo(0, 1e-9));
    expect(TruckSprite.leftoverFor(9), closeTo(1.5, 1e-9));
    expect(TruckSprite.leftoverFor(14), closeTo(-1, 1e-9));
    expect(TruckSprite.leftoverFor(-2), closeTo(-2, 1e-9));
    expect(TruckSprite.leftoverFor(359), closeTo(-1, 1e-9));
    for (var h = 0.0; h < 720; h += 0.7) {
      expect(TruckSprite.leftoverFor(h).abs(), lessThanOrEqualTo(TruckSprite.step / 2 + 1e-9));
    }
    // The square and the leftover together make up the heading.
    expect(TruckSprite.frameFor(9), TruckSprite.frameFor(7.5));
  });
}
