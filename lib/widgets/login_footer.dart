import 'package:flutter/widgets.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../theme/tokens.dart';

/// A low Colombo skyline (City Hall, the Lotus Tower, roadside trees) on its street line, for the
/// foot of the splash screen, Log in and Create account. The light drawing was supplied; the dark
/// one is the same drawing in the dark surface's greys.
class LoginFooter extends StatelessWidget {
  const LoginFooter({super.key});

  static const light = 'assets/illustrations/login_footer_light.svg';
  static const dark = 'assets/illustrations/login_footer_dark.svg';
  static const aspectRatio = 700 / 176;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: AspectRatio(
      aspectRatio: aspectRatio,
      child: SvgPicture.asset(AppColors.palette.dark ? dark : light, fit: BoxFit.contain),
    ),
  );
}
