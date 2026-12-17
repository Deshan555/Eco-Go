import 'package:flutter/services.dart' show HapticFeedback;
import 'package:flutter/widgets.dart';

import '../theme/tokens.dart';
import '../theme/type.dart';
import 'app_icon.dart';
import 'app_text.dart';

/// A track with a knob to drag from left to right. Reaching the end confirms; letting go earlier
/// sends the knob back. For screen readers it is one button.
class SlideToConfirm extends StatefulWidget {
  const SlideToConfirm({super.key, required this.label, required this.onConfirmed});
  final String label;
  final VoidCallback onConfirmed;

  @override
  State<SlideToConfirm> createState() => _SlideToConfirmState();
}

class _SlideToConfirmState extends State<SlideToConfirm> {
  static const _height = 60.0, _knob = 52.0, _pad = 4.0;
  double _x = 0; // the knob's offset from its start
  bool _dragging = false, _done = false;

  void _confirm() {
    if (_done) return;
    setState(() => _done = true);
    HapticFeedback.mediumImpact();
    widget.onConfirmed();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: widget.label,
    onTap: _confirm,
    child: ExcludeSemantics(
      child: LayoutBuilder(
        builder: (context, box) {
          final max = box.maxWidth - _knob - _pad * 2;
          final x = _done ? max : _x.clamp(0.0, max);
          return GestureDetector(
            onHorizontalDragStart: (_) => setState(() => _dragging = true),
            onHorizontalDragUpdate: (d) => setState(() => _x = (_x + d.delta.dx).clamp(0.0, max)),
            onHorizontalDragEnd: (_) {
              if (_x >= max * 0.9) return _confirm();
              setState(() {
                _dragging = false;
                _x = 0;
              });
            },
            child: Container(
              height: _height,
              decoration: BoxDecoration(
                color: AppColors.accentSoft,
                borderRadius: BorderRadius.circular(AppRadius.pill),
              ),
              child: Stack(
                alignment: Alignment.centerLeft,
                children: [
                  // The part already covered fills with the accent behind the knob.
                  AnimatedContainer(
                    duration: _dragging ? Duration.zero : AppMotion.base,
                    curve: AppMotion.curve,
                    width: x + _knob + _pad * 2,
                    height: _height,
                    decoration: BoxDecoration(
                      color: AppColors.accent,
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                    ),
                  ),
                  Center(
                    child: Padding(
                      padding: const EdgeInsets.only(left: _knob + _pad, right: AppSpace.s12),
                      child: Opacity(
                        opacity: (1 - x / (max <= 0 ? 1 : max) * 1.4).clamp(0.0, 1.0),
                        child: AppText(widget.label, style: AppType.rowTitle, maxLines: 1, align: TextAlign.center),
                      ),
                    ),
                  ),
                  AnimatedPositioned(
                    duration: _dragging ? Duration.zero : AppMotion.base,
                    curve: AppMotion.curve,
                    left: _pad + x,
                    child: Container(
                      width: _knob,
                      height: _knob,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(color: AppColors.ink, shape: BoxShape.circle),
                      child: AppIcon(_done ? 'check' : 'forward', size: 22, color: AppColors.onInk),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    ),
  );
}
