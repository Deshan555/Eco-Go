import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../theme/tokens.dart';

/// The one press-feedback widget: anything tappable shrinks to 96% while pressed (140 ms, ease-out).
class Pressable extends StatefulWidget {
  const Pressable({
    super.key,
    required this.child,
    this.onTap,
    this.haptic = false,
    this.semanticLabel,
    this.button = true,
    this.selected,
  });

  final Widget child;
  final VoidCallback? onTap;
  final bool haptic; // light haptic, for primary actions
  final String? semanticLabel;
  final bool button;
  final bool? selected;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _down = false;
  DateTime _downAt = DateTime(0);

  void _set(bool v) {
    if (widget.onTap == null || _down == v) return;
    if (v) {
      _downAt = DateTime.now();
      setState(() => _down = true);
      return;
    }
    // Hold the pressed look briefly, so even a quick tap is seen, then spring back.
    final left = AppMotion.press - DateTime.now().difference(_downAt);
    if (left <= Duration.zero) {
      setState(() => _down = false);
    } else {
      Future<void>.delayed(left, () {
        if (mounted) setState(() => _down = false);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.disableAnimationsOf(context);
    return Semantics(
      // A labelled control is its own node, so its label is never merged into a neighbour's.
      container: widget.semanticLabel != null,
      button: widget.button,
      enabled: widget.onTap != null,
      label: widget.semanticLabel,
      selected: widget.selected,
      excludeSemantics: widget.semanticLabel != null,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => _set(true),
        onTapUp: (_) => _set(false),
        onTapCancel: () => _set(false),
        onTap: widget.onTap == null
            ? null
            : () {
                if (widget.haptic || AppLook.haptics) HapticFeedback.lightImpact();
                widget.onTap!();
              },
        child: AnimatedScale(
          scale: _down ? AppMotion.pressScale : 1,
          duration: reduce ? AppMotion.reduced : AppMotion.press,
          curve: Curves.easeOut,
          child: widget.child,
        ),
      ),
    );
  }
}
