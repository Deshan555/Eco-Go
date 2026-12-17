import 'package:flutter/widgets.dart';

import '../theme/tokens.dart';
import '../theme/type.dart';

/// The only way text is drawn. Styles come from [AppType], colours from [AppColors].
class AppText extends StatelessWidget {
  const AppText(this.text, {super.key, this.style, this.color, this.maxLines, this.align, this.tabular = false});

  final String text;
  final TextStyle? style;
  final Color? color; // ink when not given
  final int? maxLines;
  final TextAlign? align;
  final bool tabular;

  @override
  Widget build(BuildContext context) {
    final base = (style ?? AppType.body).copyWith(
      color: color ?? AppColors.ink,
      fontFeatures: tabular ? const [FontFeature.tabularFigures()] : null,
    );
    return Text(
      text,
      style: base,
      maxLines: maxLines,
      overflow: maxLines == null ? null : TextOverflow.ellipsis,
      textAlign: align,
    );
  }
}
