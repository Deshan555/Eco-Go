import 'package:flutter/material.dart' show Scaffold;
import 'package:flutter/widgets.dart';

import '../theme/tokens.dart';
import '../widgets/skyline_backdrop.dart';
import 'controls.dart';

/// A pushed screen: the page title, at most one round action on the right, and a scrolling body.
/// No back arrow: the phone's own Back (or the iOS back swipe) leaves the screen.
class AppScaffold extends StatelessWidget {
  const AppScaffold({
    super.key,
    required this.title,
    required this.body,
    this.subtitle,
    this.action,
    this.below,
    this.skyline = false,
  });
  final String title;
  final String? subtitle;
  final Widget? action;
  final Widget body;

  /// More of the header, under the title; it stays put while [body] scrolls under it.
  final Widget? below;

  /// The Colombo skyline behind the title, as on Schedule.
  final bool skyline;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppColors.bg,
    body: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(
            AppSpace.page,
            MediaQuery.paddingOf(context).top + AppSpace.pageTop,
            AppSpace.page,
            AppSpace.s12,
          ),
          child: _header(),
        ),
        Expanded(
          child: MediaQuery.removePadding(context: context, removeTop: true, child: body),
        ),
      ],
    ),
  );

  Widget _header() {
    final header = skyline
        ? SkylineHeader(title: title, subtitle: subtitle, action: action)
        : PageHeader(title: title, subtitle: subtitle, action: action);
    if (below == null) return header;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      // The gap clears the skyline, which hangs below the title.
      children: [
        header,
        const SizedBox(height: AppSpace.s12 + AppSpace.headerGap),
        below!,
      ],
    );
  }
}
