import 'package:dumpster/features/home/address_header.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the Home greeting follows the time of day', () {
    String at(int h, [int m = 0]) => greetingKey(DateTime(2026, 12, 14, h, m));
    expect(at(1, 35), 'home.greet.night');
    expect(at(4, 59), 'home.greet.night');
    expect(at(5), 'home.greet.morning');
    expect(at(11, 59), 'home.greet.morning');
    expect(at(12), 'home.greet.afternoon');
    expect(at(16, 59), 'home.greet.afternoon');
    expect(at(17), 'home.greet.evening');
    expect(at(20, 59), 'home.greet.evening');
    expect(at(21), 'home.greet.night');
    expect(at(23, 59), 'home.greet.night');
  });
}
