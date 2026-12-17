import 'dart:ui' show Color;

import '../theme/tokens.dart';

/// Every picture the Report screens use, in one place. They are Lucide icons, by their name in
/// `appIcons`, so a name is never written twice.
abstract final class ReportArt {
  /// The tint of each topic's card in the report grid, by topic id; others get the chip colour.
  static Color tintFor(String topicId) => switch (topicId) {
    'missed' => AppColors.pastelGreen,
    'dumping' => AppColors.pastelButter,
    'bin' => AppColors.pastelSky,
    'roadside' => AppColors.pastelPeach,
    'drain' => AppColors.pastelSky,
    'other' => AppColors.pastelLilac,
    _ => AppColors.chip,
  };

  static const photoUpload = 'image'; // no photo added yet
  static const mapLocation = 'mapPinned'; // no place picked on the phone yet

  /// A short guide at the top of the form, for the topics where a picture helps: the icon and the
  /// text's key.
  static const guides = <String, ({String icon, String textKey})>{
    'missed': (icon: 'truck', textKey: 'report.guide.missed'),
    'bin': (icon: 'bin', textKey: 'report.guide.bin'),
    'drain': (icon: 'droplets', textKey: 'report.guide.drain'),
  };
}

/// The tint of a report's status tag, by the status id in report_steps.json. The words always come
/// from the status's label, so a status never relies on colour alone. An id without a tint gets a
/// plain tag.
Color? statusTint(String id) => switch (id) {
  'submitted' => AppColors.pastelSky,
  'received' => AppColors.pastelGreen,
  'assigned' => AppColors.pastelLilac,
  'progress' => AppColors.pastelButter,
  'resolved' => AppColors.goodBg,
  'rejected' => AppColors.pastelPeach,
  _ => null,
};
