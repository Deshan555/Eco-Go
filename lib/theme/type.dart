import 'package:flutter/widgets.dart';

import 'tokens.dart';

// The chosen font (Profile > Font) has no Sinhala or Tamil glyphs; they fall back to the phone's own fonts.
const _fallback = ['Noto Sans Sinhala', 'Noto Sans Tamil'];

TextStyle _s(double size, double height, FontWeight weight, [double spacing = 0]) => TextStyle(
  fontFamily: AppLook.fontFamily,
  fontFamilyFallback: _fallback,
  fontSize: size,
  height: height / size,
  fontWeight: weight,
  letterSpacing: spacing + (AppLook.wideSpacing ? 0.7 : 0),
  wordSpacing: AppLook.wideSpacing ? 2.5 : null,
);

const _regular = FontWeight.w400, _medium = FontWeight.w500, _semi = FontWeight.w600;

/// CMC One type scale. Titles are large and light with tight tracking; never bold a page title.
/// Emphasis comes from weight 500, not size. Use 600 only for the one thing that is live or reached.
abstract final class AppType {
  // Titles
  static TextStyle get heroTitle => _s(46, 54, _semi, -1.5); // the hero card's headline: the countdown
  static TextStyle get brandTitle => _s(38, 44, _regular, -1.1); // the app's name
  static TextStyle get onboardingTitle => _s(27, 34, _regular, -0.7); // a long hero headline
  static TextStyle get authTitle => _s(25, 32, _regular, -0.6);
  static TextStyle get pageTitle => _s(24, 31, _regular, -0.5);
  static TextStyle get sheetTitle => _s(22, 29, _regular, -0.4);
  static TextStyle get sectionTitle => _s(18, 25, _regular, -0.3);
  // Text
  static TextStyle get button => _s(16, 22, _medium);
  static TextStyle get rowTitle => _s(15, 21, _medium);
  static TextStyle get rowTitleLive =>
      _s(15, 21, _semi); // live or reached: the road the truck is on, a step that is done
  static TextStyle get leadTitle => _s(20, 27, _regular, -0.4); // the title of a page's lead card
  static TextStyle get lead => _s(16, 24, _regular); // the text of a page's lead card
  static TextStyle get body => _s(14, 21, _regular);
  static TextStyle get rowValue => _s(14, 20, _medium);
  static TextStyle get support => _s(13, 19, _regular); // a second line, in muted
  static TextStyle get caption => _s(12, 17, _regular); // explanations
  static TextStyle get tag => _s(11.5, 15, _medium); // status tags and chips
  static TextStyle get micro => _s(10, 13, _medium); // map attribution, badge counts
}
