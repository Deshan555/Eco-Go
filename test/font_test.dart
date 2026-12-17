import 'package:dumpster/data/app_settings.dart';
import 'package:dumpster/theme/tokens.dart';
import 'package:dumpster/theme/type.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

// Profile > Font: Poppins by default, saved with the other settings, SF Pro only on Apple devices.
void main() {
  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    AppLook.fontFamily = 'Poppins';
  });

  test('Poppins is the default and the choice is saved', () {
    expect(const AppSettings().font, AppFont.poppins);
    expect(AppSettings.fromJson(const {}).font, AppFont.poppins);
    expect(AppSettings.fromJson(const {'font': 'nope'}).font, AppFont.poppins);
    for (final f in AppFont.values) {
      expect(AppSettings.fromJson(const AppSettings().copyWith(font: f).toJson()).font, f);
    }
  });

  test('the type scale draws in the chosen font', () {
    AppLook.fontFamily = AppFont.dmSans.family;
    expect(AppType.body.fontFamily, 'DMSans');
    expect(AppType.pageTitle.fontFamily, 'DMSans');
    AppLook.fontFamily = AppFont.inter.family;
    expect(AppType.button.fontFamily, 'Inter');
    AppLook.fontFamily = AppFont.geist.family;
    expect(AppType.caption.fontFamily, 'Geist');
  });

  test('SF Pro is the system font on iPhone and Poppins elsewhere', () {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    expect(AppFont.sfPro.available, isFalse);
    expect(AppFont.sfPro.family, 'Poppins');
    expect(AppFont.roboto.available, isTrue);

    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    expect(AppFont.sfPro.available, isTrue);
    expect(AppFont.sfPro.family, 'CupertinoSystemText');
  });
}
