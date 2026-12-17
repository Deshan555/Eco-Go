import 'package:flutter/widgets.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../theme/tokens.dart';
import '../theme/type.dart';
import 'app_button.dart';
import 'app_text.dart';

/// A pulsing placeholder block. Loading uses skeletons, never spinners.
class Skeleton extends StatefulWidget {
  const Skeleton({super.key, this.width, required this.height, this.radius = AppRadius.card});
  final double? width;
  final double height, radius;

  @override
  State<Skeleton> createState() => _SkeletonState();
}

class _SkeletonState extends State<Skeleton> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 900));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    MediaQuery.disableAnimationsOf(context) ? _c.stop() : _c.repeat(reverse: true);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: FadeTransition(
      opacity: Tween(begin: 0.55, end: 1.0).animate(_c),
      child: Container(
        width: widget.width,
        height: widget.height,
        decoration: BoxDecoration(color: AppColors.chip, borderRadius: BorderRadius.circular(widget.radius)),
      ),
    ),
  );
}

class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.illustration, required this.title, this.body, this.compact = false});
  final String illustration; // file name in assets/illustrations, without extension
  final String title;
  final String? body;
  final bool compact;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.symmetric(vertical: compact ? AppSpace.s16 : AppSpace.s26, horizontal: AppSpace.s16),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ExcludeSemantics(child: SvgPicture.asset('assets/illustrations/$illustration.svg', width: compact ? 88 : 132)),
        const SizedBox(height: AppSpace.s12),
        AppText(title, style: AppType.sectionTitle, align: TextAlign.center),
        if (body != null) ...[
          const SizedBox(height: AppSpace.s4),
          AppText(body!, color: AppColors.muted, align: TextAlign.center),
        ],
      ],
    ),
  );
}

class ErrorState extends StatelessWidget {
  const ErrorState({super.key, required this.title, required this.body, required this.retryLabel, this.onRetry});
  final String title, body, retryLabel;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(AppSpace.s24),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        AppText(title, style: AppType.sectionTitle, align: TextAlign.center),
        const SizedBox(height: AppSpace.s4),
        AppText(body, color: AppColors.muted, align: TextAlign.center),
        if (onRetry != null) ...[
          const SizedBox(height: AppSpace.s16),
          AppButton(label: retryLabel, onTap: onRetry, variant: ButtonVariant.soft),
        ],
      ],
    ),
  );
}
