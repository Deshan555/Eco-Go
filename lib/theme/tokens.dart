import 'package:flutter/widgets.dart';

/// One set of colours: light or dark, normal or high contrast.
class AppPalette {
  const AppPalette({
    required this.dark,
    required this.bg,
    required this.surface,
    required this.ink,
    required this.onInk,
    required this.muted,
    required this.faint,
    required this.line,
    required this.done,
    required this.chip,
    required this.glass,
    required this.good,
    required this.goodBg,
    required this.accentSoft,
    required this.danger,
    required this.missed,
    required this.navBar,
    required this.letterbox,
    required this.barTrack,
    required this.mapBackground,
    required this.pastelGreen,
    required this.pastelButter,
    required this.pastelPeach,
    required this.pastelSky,
    required this.pastelLilac,
  });
  final bool dark;
  final Color bg, surface, ink, onInk, muted, faint, line, done, chip, glass, good, goodBg, accentSoft;
  final Color danger, missed, navBar, letterbox, barTrack, mapBackground;
  final Color pastelGreen, pastelButter, pastelPeach, pastelSky, pastelLilac;

  static const light = AppPalette(
    dark: false,
    bg: Color(0xFFE6E6E4),
    surface: Color(0xFFF5F5F3),
    ink: Color(0xFF292A2C),
    onInk: Color(0xFFFFFFFF),
    muted: Color(0xFF6C6D70),
    faint: Color(0xFFA4A5A7),
    line: Color(0xFFDCDCD9),
    done: Color(0xFFB7B8BA),
    chip: Color(0x0F000000),
    glass: Color(0xE6FFFFFF),
    good: Color(0xFF23893F),
    goodBg: Color(0xFFCBEBD2),
    accentSoft: Color(0xFFE4F4E7),
    danger: Color(0xFFD9443F),
    missed: Color(0xFFD32F2F),
    navBar: Color(0xFF292A2C),
    letterbox: Color(0xFFD9DADF),
    barTrack: Color(0xFFEDEEF1),
    mapBackground: Color(0xFFE9E9E6),
    pastelGreen: Color(0xFFDDF1D6),
    pastelButter: Color(0xFFFFEDC2),
    pastelPeach: Color(0xFFFFE0D2),
    pastelSky: Color(0xFFD8E8FB),
    pastelLilac: Color(0xFFE6E1F7),
  );

  static const night = AppPalette(
    dark: true,
    bg: Color(0xFF121314),
    surface: Color(0xFF1F2022),
    ink: Color(0xFFEDEDEA),
    onInk: Color(0xFF1B1C1E),
    muted: Color(0xFFA3A4A8),
    faint: Color(0xFF6A6B6F),
    line: Color(0xFF323336),
    done: Color(0xFF4A4B4F),
    chip: Color(0x14FFFFFF),
    glass: Color(0x1AFFFFFF),
    good: Color(0xFF5CC877),
    goodBg: Color(0xFF1F4A2B),
    accentSoft: Color(0xFF1C2E22),
    danger: Color(0xFFF0625D),
    missed: Color(0xFFF0625D),
    navBar: Color(0xFF34363A),
    letterbox: Color(0xFF060607),
    barTrack: Color(0xFF2A2B2E),
    mapBackground: Color(0xFF1A1B1D),
    pastelGreen: Color(0xFF26331F),
    pastelButter: Color(0xFF3A3119),
    pastelPeach: Color(0xFF3A261D),
    pastelSky: Color(0xFF1D2A3A),
    pastelLilac: Color(0xFF2A2540),
  );

  /// High contrast: stronger text and clearer cards.
  AppPalette get highContrast => dark
      ? _with(
          bg: const Color(0xFF000000),
          surface: const Color(0xFF242528),
          ink: const Color(0xFFFFFFFF),
          muted: const Color(0xFFD2D3D6),
          faint: const Color(0xFFA3A4A8),
          line: const Color(0xFF75767A),
          navBar: const Color(0xFF3A3C40), // lighter than the cards, so the bar stands out
        )
      : _with(
          bg: const Color(0xFFDADAD7),
          surface: const Color(0xFFFFFFFF),
          ink: const Color(0xFF0E0F10),
          muted: const Color(0xFF3C3D40),
          faint: const Color(0xFF6C6D70),
          line: const Color(0xFF8A8B8E),
          navBar: const Color(0xFF0E0F10),
          glass: const Color(0x14000000), // white discs would vanish on the white cards
        );

  AppPalette _with({
    required Color bg,
    required Color surface,
    required Color ink,
    required Color muted,
    required Color faint,
    required Color line,
    required Color navBar,
    Color? glass,
  }) => AppPalette(
    dark: dark,
    bg: bg,
    surface: surface,
    ink: ink,
    onInk: onInk,
    muted: muted,
    faint: faint,
    line: line,
    done: faint,
    chip: chip,
    glass: glass ?? this.glass,
    good: good,
    goodBg: goodBg,
    accentSoft: accentSoft,
    danger: danger,
    missed: missed,
    navBar: navBar,
    letterbox: letterbox,
    barTrack: barTrack,
    mapBackground: mapBackground,
    pastelGreen: pastelGreen,
    pastelButter: pastelButter,
    pastelPeach: pastelPeach,
    pastelSky: pastelSky,
    pastelLilac: pastelLilac,
  );
}

/// CMC One design tokens. Names follow the design system ("CMC One.pdf").
/// Build every screen from three layers: [bg] page, [surface] cards, [ink] text and icons.
/// The values come from the palette in use (light or dark, normal or high contrast), so they are
/// read when a widget builds and are never `const`.
abstract final class AppColors {
  static AppPalette palette = AppPalette.light;

  static Color get bg => palette.bg; // the page
  static Color get surface => palette.surface; // cards on the page
  static const raised = Color(0xFFFFFFFF); // the open navigation tile, thumbs, marker rings
  static Color get ink => palette.ink; // text, icons, and the fill of primary buttons and selected pills
  static Color get onInk => palette.onInk; // content on an ink fill; never write white directly
  static Color get muted => palette.muted; // secondary text
  static Color get faint => palette.faint; // chevrons and off-state marks; never text
  static Color get line => palette.line; // dividers inside a card
  static Color get done => palette.done; // finished parts: passed road
  static Color get chip => palette.chip; // icon discs, neutral chips on a surface
  static Color get glass => palette.glass; // setting-row discs, secondary pills, chips over the map
  static Color get good => palette.good; // what belongs to the citizen. A mark, not a text colour
  static Color get goodBg => palette.goodBg; // stronger green tint behind ink text
  static Color get accentSoft => palette.accentSoft; // idle pill, soft highlight: a light tint of [accent]
  static Color get danger => palette.danger; // errors, destructive actions
  static Color get missed => palette.missed; // a missed stop, an input's error ring
  static Color get navBar => palette.navBar;
  static const onNavBar = Color(0xFFFFFFFF);
  static Color get letterbox => palette.letterbox; // around the app on a wide screen
  static Color get barTrack => palette.barTrack;
  static Color get mapBackground => palette.mapBackground;
  // The app's accent: fresh green fills for the main action, reached steps and the user's own marks.
  static const accent = Color(0xFF2FA84F);
  static const onAccent = Color(0xFFFFFFFF); // text and icons on an accent fill
  static const accentLight = Color(0xFF8BD69D); // line drawings tinted on the deep green card
  // The light green gradient of the top cards (tips) and the hero card.
  static const heroStart = Color(0xFFEFF9F0); // top-left
  static const hero = Color(0xFFDCF1E0);
  static const heroEnd = Color(0xFFC6E8CD); // bottom-right
  static const onHero = Color(0xFF292A2C); // everything on the hero card, in both themes
  static const heroGlass = Color(0xE6FFFFFF); // chips on the hero card
  // Home's status card: deep green in both themes, with [accent] as its one accent.
  static const deepStart = Color(0xFF17472A); // gradient, left
  static const deep = Color(0xFF0B2814);
  static const deepEnd = Color(0xFF07200F); // right
  static const onDeep = Color(0xFFFFFFFF);
  static const onDeepMuted = Color(0xC7FFFFFF); // second lines on the status card
  static const deepGlass = Color(0x1AFFFFFF); // chips and the info row on the status card
  static const deepPanel = Color(0xD10D2716); // the sentence row: solid enough to read over the drawing
  static const onDeepDanger = Color(0xFFFF8A84); // errors and required marks on the deep green
  static const deepLine = Color(0x33FFFFFF); // outlines and the progress track on the status card
  static const mapGlass = Color(0xE6FFFFFF); // chips and labels over the (always light) map
  static const onMap = Color(0xFF292A2C);
  static const leaf = accent; // ticks, the truck, the place pin
  static const onLeaf = Color(0xFFFFFFFF);
  static const truckPath = Color(0xFF2F6FED); // only the truck's route line on the map
  static const routeLabel = Color(0xFF1B4DB3); // names of the trip's roads, written along the route line
  static Color get pastelGreen => palette.pastelGreen; // garbage collection
  static Color get pastelButter => palette.pastelButter; // notices of a change
  static Color get pastelPeach => palette.pastelPeach; // report an issue
  static Color get pastelSky => palette.pastelSky;
  static Color get pastelLilac => palette.pastelLilac; // a report handed to a crew
  static const scrim = Color(0x75121314); // modal barrier (not in the design system)
  static const transparent = Color(0x00000000);

  /// Backgrounds of the built-in avatars; the same in every theme.
  static const avatars = [
    Color(0xFFDDF1D6), Color(0xFFFFEDC2), Color(0xFFFFE0D2), Color(0xFFD8E8FB), Color(0xFFE6DEFA), //
    Color(0xFFFBDDE8), Color(0xFFFFF4B8), Color(0xFFD3EFEE), Color(0xFFEDE5D6), Color(0xFFDDE2F8),
  ];

  /// A top card (tips): the strong end of the light green at the top-left, paling to the bottom-right.
  static const topCardGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [heroEnd, hero, heroStart],
  );

  static const heroGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [heroStart, hero, heroEnd],
  );
}

/// App-wide choices from Profile > Accessibility that widgets read directly.
abstract final class AppLook {
  static bool wideSpacing = false; // more space between letters and words
  static bool haptics = false; // a short vibration on every press
  static bool longToasts = false; // messages stay on screen for 30 seconds
  static bool pastel = false; // a pastel colour on each setting-row disc
  static bool navLabels = false; // names under the icons of the navigation bar
  static String fontFamily = 'Poppins'; // the chosen typeface (Profile > Font)
}

abstract final class AppRadius {
  static const card = 26.0; // cards, the hero card, sheets, chips
  static const row = 20.0; // a block inside a card
  static const navBar = 32.0; // the floating navigation bar: a full capsule
  static const navItem = 24.0; // the open item's tile: a circle
  static const pill = 9999.0; // anything short: buttons, inputs, pills, segmented controls
}

abstract final class AppSpace {
  static const s2 = 2.0, s4 = 4.0, s6 = 6.0, s8 = 8.0, s10 = 10.0, s12 = 12.0, s14 = 14.0;
  static const s16 = 16.0, s18 = 18.0, s20 = 20.0, s24 = 24.0, s26 = 26.0;
  static const page = s20; // left and right page margin
  static const pageTop = s16; // a tab page starts this far from the top
  static const headerGap =
      s8; // above the content under a skyline header (after its 12 px padding): just clears the skyline
  static const cardGap = s12; // between cards in a list
  static const sectionTop = s26, sectionBottom = s12; // around a section title

  /// Bottom padding so the last item clears the floating navigation bar (64 bar + 12 gap + 20 air).
  static const navClearance = 96.0;
}

abstract final class AppSize {
  static const appMaxWidth = 430.0;
  static const buttonHeight = 56.0;
  static const segHeight = 46.0;
  static const roundButton = 42.0;
  static const iconCircle = 44.0; // an icon that heads a card, on a chip disc
  static const rowIcon = 40.0; // an icon in a setting row, on a glass disc
  static const navBarHeight = 64.0;
  static const navBarGap = 12.0; // between the floating navigation bar and the bottom of the screen
  static const icon = 20.0, iconDense = 18.0, iconNav = 22.0, iconAlone = 24.0;
}

const double kHit = 44; // minimum touch target

/// The colours of Home's status card in one state, the same in every theme: a deep gradient (left to
/// right) under white text, one accent for the bar and the main button, and a light tint for
/// the skyline. The state is always named in words too, never told by colour alone.
class StatusLook {
  const StatusLook(
    this.start,
    this.middle,
    this.end, {
    required this.accent,
    required this.onAccent,
    required this.tint,
  });
  final Color start, middle, end, accent, onAccent, tint;

  LinearGradient get gradient => LinearGradient(colors: [start, middle, end]);

  static const _ink = Color(0xFF16181A);

  /// On its way: the app's own green.
  static const approaching = StatusLook(
    AppColors.deepStart,
    AppColors.deep,
    AppColors.deepEnd, //
    accent: AppColors.accent,
    onAccent: AppColors.onAccent,
    tint: AppColors.accentLight,
  );

  /// Planned, not out yet: blue.
  static const scheduled = StatusLook(
    Color(0xFF1D3F66),
    Color(0xFF11263F),
    Color(0xFF0B1A2C), //
    accent: Color(0xFF7DB5F5),
    onAccent: _ink,
    tint: Color(0xFFA9CEF8),
  );

  /// Late: amber.
  static const delayed = StatusLook(
    Color(0xFF58370D),
    Color(0xFF3F270A),
    Color(0xFF2A1906), //
    accent: Color(0xFFF6B94A),
    onAccent: _ink,
    tint: Color(0xFFFBD48D),
  );

  /// The truck has been: teal.
  static const passed = StatusLook(
    Color(0xFF104A4C),
    Color(0xFF0B3638),
    Color(0xFF072527), //
    accent: Color(0xFF54CFC0),
    onAccent: _ink,
    tint: Color(0xFF96E3D9),
  );

  /// Not coming today: red.
  static const cancelled = StatusLook(
    Color(0xFF6E2226),
    Color(0xFF431316),
    Color(0xFF2D0C0F), //
    accent: Color(0xFFFF9C96),
    onAccent: _ink,
    tint: Color(0xFFFFBDB9),
  );

  /// Nothing planned: grey.
  static const none = StatusLook(
    Color(0xFF3B4046),
    Color(0xFF2A2D31),
    Color(0xFF1C1E21), //
    accent: Color(0xFFE4E6E8),
    onAccent: _ink,
    tint: Color(0xFFD0D3D6),
  );
}

/// Shadows belong only to things that float: over the map, and the navigation bar. Cards have none.
abstract final class AppShadows {
  static const marker = [BoxShadow(color: Color(0x42000000), blurRadius: 4)];
  static const pin = [BoxShadow(color: Color(0x42000000), blurRadius: 6, offset: Offset(0, 2))];
  static const onMap = [BoxShadow(color: Color(0x42000000), blurRadius: 12, offset: Offset(0, 2))];
  static const navBar = [BoxShadow(color: Color(0x38000000), blurRadius: 24, offset: Offset(0, 8))];
}

/// One duration and one curve, so the app moves as a whole.
abstract final class AppMotion {
  static const base = Duration(milliseconds: 300); // kMotion: selection, fills, switches, sheets settling
  static const curve = Curves.easeOutCubic; // kCurve
  static const press = Duration(milliseconds: 140); // tappable things shrink to 96%
  static const pressScale = 0.96;
  static const enter = Duration(milliseconds: 460); // content fades in and rises
  static const enterRise = 16.0;
  static const stagger = Duration(milliseconds: 55); // list items start this far apart
  static const staggerMax = 10;
  static const screen = Duration(milliseconds: 420); // screens change with a fade and a slight upward slide
  static const screenRise = 20.0;
  static const reduced = Duration(milliseconds: 1); // Reduce motion: things appear in place
  static const progress = Duration(milliseconds: 800); // the truck's progress bar follows a new fix
  static const toast = Duration(milliseconds: 2600);
  static const toastLong = Duration(seconds: 30); // "Keep messages on screen longer"
}
