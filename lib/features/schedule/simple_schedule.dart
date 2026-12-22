import '../../config/categories.dart';

/// How strongly the picture in the corner of a Schedule card shows: only just, so the text comes first.
const scheduleDecoOpacity = 0.1;

/// The bin of each waste type.
String binPicture(CategoryId c) => switch (c) {
  CategoryId.org => 'assets/illustrations/bin_organic.webp',
  CategoryId.rec => 'assets/illustrations/bin_recyclable.webp',
  CategoryId.res => 'assets/illustrations/bin_residual.webp',
};
