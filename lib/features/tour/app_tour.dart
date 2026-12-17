import 'dart:math' as math;

import 'package:flutter/services.dart' show HapticFeedback;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/stores/stores.dart';
import '../../i18n/strings.dart';
import '../../theme/tokens.dart';
import '../../theme/type.dart';
import '../../ui/app_button.dart';
import '../../ui/app_text.dart';
import '../../ui/pressable.dart';

/// One stop of the app tour: the tab page it opens ([branch], an index into the shell's branches)
/// and the tab-bar item it points at. The welcome has no item: its card sits in the middle.
/// [id] picks the strings: `tour.<id>.title` and `tour.<id>.body`.
class TourStep {
  const TourStep({required this.id, required this.branch, this.target});
  final String id;
  final int branch;
  final GlobalKey? target;
}

/// The guided tour a new account gets on its first look at the app, and that "App tour" in Profile
/// replays. A welcome card, then one stop per tab: the tab's page opens behind a dark veil, its item
/// on the bar shows through a lit ring, and a card above the bar says what the page is for.
/// Next, Back and Skip move through it; tapping the lit item is Next too, and Android back steps
/// back (from the welcome, it ends the tour). At the end the citizen is back on the tab they were on.
class AppTour extends ConsumerStatefulWidget {
  const AppTour({super.key, required this.steps, required this.start, required this.show});
  final List<TourStep> steps;
  final int start; // the branch open when the tour began, returned to at the end
  final ValueChanged<int> show; // opens a branch

  @override
  ConsumerState<AppTour> createState() => _AppTourState();
}

class _AppTourState extends ConsumerState<AppTour> {
  int _step = 0;
  Rect? _hole; // the lit ring around the current step's tab item, in this widget's coordinates
  Offset? _lastCentre; // where the ring last was: with no item to light it shrinks away there
  late final int _start = widget.start;

  int get _last => widget.steps.length - 1;
  TourStep get _current => widget.steps[math.min(_step, _last)];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.show(_current.branch);
    });
  }

  void _go(int step) {
    setState(() => _step = step.clamp(0, _last));
    widget.show(_current.branch);
  }

  void _finish() {
    widget.show(_start);
    ref.read(sessionProvider.notifier).finishTour();
  }

  void _next() => _step >= _last ? _finish() : _go(_step + 1);
  void _back() => _step == 0 ? _finish() : _go(_step - 1);

  /// Where the current step's tab item is: read after layout, as the bar puts it.
  void _measure() {
    if (!mounted) return;
    Rect? hole;
    final item = _current.target?.currentContext?.findRenderObject();
    final self = context.findRenderObject();
    if (item is RenderBox && self is RenderBox && item.attached && item.hasSize) {
      final r = MatrixUtils.transformRect(item.getTransformTo(self), Offset.zero & item.size);
      hole = Rect.fromCenter(center: r.center, width: math.min(r.width - 4, 60), height: r.height - 8);
    }
    if (hole != _hole) {
      setState(() {
        _hole = hole;
        _lastCentre = hole?.center ?? _lastCentre;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    // Looked at again after every frame: the bar can move (rotation, Track leaving the bar).
    WidgetsBinding.instance.addPostFrameCallback((_) => _measure());
    final reduce = MediaQuery.disableAnimationsOf(context);
    final pad = MediaQuery.paddingOf(context);
    final step = _current;
    final welcome = step.target == null;
    final hole = welcome ? null : _hole;
    final tabSteps = widget.steps.where((s) => s.target != null).length;
    final tabNumber = widget.steps.take(math.min(_step, _last) + 1).where((s) => s.target != null).length;

    final card = _TourCard(
      key: ValueKey(step.id),
      step: step,
      welcome: welcome,
      counter: welcome ? null : context.t('tour.step', {'n': tabNumber, 'total': tabSteps}),
      last: _step >= _last,
      onNext: _next,
      onBack: _back,
      onSkip: _finish,
    );

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        HapticFeedback.selectionClick();
        _back();
      },
      child: BlockSemantics(
        child: LayoutBuilder(
          builder: (context, box) => Stack(
            children: [
              // The veil, with the ring cut out of it. Taps on the veil do nothing; on the ring, Next.
              Positioned.fill(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapUp: (d) {
                    if (hole != null && hole.inflate(8).contains(d.localPosition)) {
                      HapticFeedback.lightImpact(); // the lit tab works like Next, and feels like it
                      _next();
                    }
                  },
                  child: TweenAnimationBuilder<Rect?>(
                    // No item to light: an empty ring, at the bottom middle or where the last one was.
                    tween: RectTween(
                      end:
                          hole ??
                          Rect.fromCenter(
                            center: _lastCentre ?? Offset(box.maxWidth / 2, box.maxHeight),
                            width: 0,
                            height: 0,
                          ),
                    ),
                    duration: reduce ? AppMotion.reduced : AppMotion.screen,
                    curve: AppMotion.curve,
                    builder: (context, rect, _) => CustomPaint(painter: _VeilPainter(rect)),
                  ),
                ),
              ),
              // The card: in the middle for the welcome, just above the lit item otherwise.
              if (hole == null)
                Positioned.fill(
                  child: SafeArea(
                    child: Center(
                      child: Padding(
                        padding: const EdgeInsets.all(AppSpace.page),
                        child: _Switch(reduce: reduce, child: card),
                      ),
                    ),
                  ),
                )
              else ...[
                Positioned(
                  left: AppSpace.page,
                  right: AppSpace.page,
                  top: pad.top + AppSpace.s12,
                  bottom: box.maxHeight - hole.top + AppSpace.s16,
                  child: Align(
                    alignment: Alignment.bottomCenter,
                    child: _Switch(reduce: reduce, child: card),
                  ),
                ),
                // The card's little point, over the lit item.
                Positioned(
                  left: (hole.center.dx - 9).clamp(AppSpace.page + 20, box.maxWidth - AppSpace.page - 38),
                  top: hole.top - AppSpace.s16 - 1,
                  child: CustomPaint(size: const Size(18, 9), painter: _PointPainter(AppColors.surface)),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Swaps one step's card for the next with a short fade and a slight rise.
class _Switch extends StatelessWidget {
  const _Switch({required this.reduce, required this.child});
  final bool reduce;
  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
    duration: reduce ? AppMotion.reduced : AppMotion.base,
    switchInCurve: AppMotion.curve,
    switchOutCurve: AppMotion.curve,
    layoutBuilder: (current, previous) => Stack(alignment: Alignment.bottomCenter, children: [...previous, ?current]),
    transitionBuilder: (child, t) => FadeTransition(
      opacity: t,
      child: SlideTransition(
        position: Tween(begin: const Offset(0, 0.04), end: Offset.zero).animate(t),
        child: child,
      ),
    ),
    child: child,
  );
}

class _TourCard extends ConsumerWidget {
  const _TourCard({
    super.key,
    required this.step,
    required this.welcome,
    required this.counter,
    required this.last,
    required this.onNext,
    required this.onBack,
    required this.onSkip,
  });
  final TourStep step;
  final bool welcome, last;
  final String? counter;
  final VoidCallback onNext, onBack, onSkip;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final name = ref.watch(profileProvider.select((p) => p.name)).trim().split(' ').first;
    final title = welcome
        ? (name.isEmpty ? context.t('tour.welcome.title.anon') : context.t('tour.welcome.title', {'name': name}))
        : context.t('tour.${step.id}.title');
    const buttonHeight = 48.0;
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: AppSize.appMaxWidth),
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadius.card),
          boxShadow: AppShadows.navBar,
        ),
        padding: const EdgeInsets.fromLTRB(AppSpace.s20, AppSpace.s16, AppSpace.s20, AppSpace.s20),
        child: Semantics(
          scopesRoute: true,
          namesRoute: true,
          explicitChildNodes: true,
          label: context.t('tour.a11y'),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (welcome)
                  const SizedBox(height: AppSpace.s4)
                else
                  // "2 of 5", and Skip at the right.
                  Row(
                    children: [
                      Expanded(
                        child: AppText(counter ?? '', style: AppType.tag, color: AppColors.muted),
                      ),
                      Pressable(
                        onTap: onSkip,
                        haptic: true,
                        semanticLabel: context.t('tour.skip'),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: AppSpace.s4, vertical: AppSpace.s8),
                          child: AppText(context.t('tour.skip'), style: AppType.rowValue, color: AppColors.muted),
                        ),
                      ),
                    ],
                  ),
                Semantics(header: true, liveRegion: true, child: AppText(title, style: AppType.leadTitle)),
                const SizedBox(height: AppSpace.s6),
                AppText(context.t('tour.${step.id}.body'), style: AppType.body, color: AppColors.muted),
                const SizedBox(height: AppSpace.s20),
                Row(
                  children: [
                    Expanded(
                      child: AppButton(
                        label: context.t(welcome ? 'tour.later' : 'tour.back'),
                        variant: ButtonVariant.quiet,
                        height: buttonHeight,
                        haptic: true,
                        onTap: welcome ? onSkip : onBack,
                      ),
                    ),
                    const SizedBox(width: AppSpace.s10),
                    Expanded(
                      child: AppButton(
                        label: context.t(
                          welcome
                              ? 'tour.start'
                              : last
                              ? 'tour.done'
                              : 'tour.next',
                        ),
                        height: buttonHeight,
                        onTap: onNext,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The dark veil over the app, with a lit, ringed hole at [hole] (none: the veil is whole).
class _VeilPainter extends CustomPainter {
  _VeilPainter(this.hole);
  final Rect? hole;

  static const _veil = Color(0xB3121314);

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()..addRect(Offset.zero & size);
    final h = hole;
    if (h == null || h.isEmpty) {
      canvas.drawPath(path, Paint()..color = _veil);
      return;
    }
    final ring = RRect.fromRectAndRadius(h, Radius.circular(h.shortestSide / 2));
    path
      ..addRRect(ring)
      ..fillType = PathFillType.evenOdd;
    canvas
      ..drawPath(path, Paint()..color = _veil)
      ..drawRRect(
        ring.inflate(3),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5
          ..color = AppColors.accent,
      );
  }

  @override
  bool shouldRepaint(_VeilPainter old) => old.hole != hole;
}

/// A small downward triangle joining the card to the lit item.
class _PointPainter extends CustomPainter {
  _PointPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) => canvas.drawPath(
    Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width / 2, size.height)
      ..close(),
    Paint()..color = color,
  );

  @override
  bool shouldRepaint(_PointPainter old) => old.color != color;
}
