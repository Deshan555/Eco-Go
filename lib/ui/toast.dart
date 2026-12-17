import 'dart:async';

import 'package:flutter/widgets.dart';

import '../theme/tokens.dart';
import '../theme/type.dart';
import 'app_icon.dart';
import 'app_text.dart';

/// Wraps the app and shows one toast at a time above the tab bar.
class ToastHost extends StatefulWidget {
  const ToastHost({super.key, required this.child});
  final Widget child;

  static ToastHostState of(BuildContext context) => context.findAncestorStateOfType<ToastHostState>()!;

  @override
  State<ToastHost> createState() => ToastHostState();
}

class ToastHostState extends State<ToastHost> {
  String? _text;
  bool _visible = false;
  Timer? _timer;

  void show(String text) {
    _timer?.cancel();
    setState(() {
      _text = text;
      _visible = true;
    });
    _timer = Timer(AppLook.longToasts ? AppMotion.toastLong : AppMotion.toast, () {
      if (mounted) setState(() => _visible = false);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.disableAnimationsOf(context);
    final bottom = MediaQuery.paddingOf(context).bottom + AppSize.navBarHeight + AppSize.navBarGap + AppSpace.s16;
    return Stack(
      children: [
        widget.child,
        Positioned(
          left: AppSpace.page,
          right: AppSpace.page,
          bottom: bottom,
          child: IgnorePointer(
            child: AnimatedSlide(
              offset: _visible || reduce ? Offset.zero : const Offset(0, 0.6),
              duration: AppMotion.base,
              curve: AppMotion.curve,
              child: AnimatedOpacity(
                opacity: _visible ? 1 : 0,
                duration: reduce ? AppMotion.reduced : AppMotion.base,
                child: Semantics(
                  liveRegion: true,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: AppSpace.s18, vertical: AppSpace.s14),
                    decoration: BoxDecoration(
                      color: AppColors.ink,
                      borderRadius: BorderRadius.circular(AppRadius.card),
                    ),
                    child: Row(
                      children: [
                        AppIcon('check', size: AppSize.iconDense, color: AppColors.onInk),
                        const SizedBox(width: 10),
                        Expanded(
                          child: AppText(_text ?? '', style: AppType.rowValue, color: AppColors.onInk),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
