import 'dart:async';

import 'package:animations/animations.dart';
import 'package:flutter/material.dart' show Scaffold;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../config/app_config.dart';
import '../../data/models.dart';
import '../../data/providers.dart';
import '../../i18n/strings.dart';
import '../../theme/tokens.dart';
import '../../ui/app_button.dart';
import '../../ui/app_icon.dart';
import '../../ui/controls.dart';
import 'report_draft.dart';
import 'send_report.dart';
import 'step_details.dart';
import 'step_review.dart';
import 'step_sent.dart';

/// The 3-step report flow: details, review, confirmation. Full screen, no tab bar.
class ReportFlowScreen extends ConsumerStatefulWidget {
  const ReportFlowScreen({super.key, required this.topicId});
  final String topicId;

  @override
  ConsumerState<ReportFlowScreen> createState() => _ReportFlowScreenState();
}

class _ReportFlowScreenState extends ConsumerState<ReportFlowScreen> {
  int _step = 1;
  bool _reverse = false;
  ReportDraft _draft = const ReportDraft();
  Report? _sent;
  List<({String label, String review})> _collections = const [];

  TopicSpec get _topic {
    final topics = ref.read(configProvider).topics;
    return topics.firstWhere((t) => t.id == widget.topicId, orElse: () => topics.last);
  }

  bool get _missed => _topic.id == 'missed';

  @override
  void initState() {
    super.initState();
    unawaited(_loadCollections());
  }

  Future<void> _loadCollections() async {
    final out = await recentCollections(ref);
    if (mounted) setState(() => _collections = out);
  }

  void _go(int step) => setState(() {
    _reverse = step < _step;
    _step = step;
  });

  void _next() {
    if (_step == 1) return _go(2);
    if (_step == 3) return context.pop();
    _sent = sendReport(
      ref,
      topic: _topic,
      draft: _draft,
      collection: _missed && _collections.isNotEmpty ? _collections[_draft.collection].review : null,
    );
    _go(3);
  }

  @override
  Widget build(BuildContext context) {
    final config = ref.watch(configProvider);
    final topicName = context.t(_topic.labelKey);
    final reduce = MediaQuery.disableAnimationsOf(context);
    final step = switch (_step) {
      1 => StepDetails(
        key: const ValueKey(1),
        draft: _draft,
        onChanged: (d) => setState(() => _draft = d),
        collections: _missed ? [for (final c in _collections) c.label] : const [],
        showNeighbours: _missed,
        topicId: _topic.id,
      ),
      2 => StepReview(
        key: const ValueKey(2),
        draft: _draft,
        topic: topicName,
        collection: _missed && _collections.isNotEmpty ? _collections[_draft.collection].review : null,
        onContact: (c) => setState(() => _draft = _draft.copyWith(contact: c)),
      ),
      _ => StepSent(key: const ValueKey(3), report: _sent!, steps: config.reportSteps),
    };
    return PopScope(
      // Android back: step 2 goes to step 1; steps 1 and 3 close the flow.
      canPop: _step != 2,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _go(1);
      },
      child: Scaffold(
        backgroundColor: AppColors.bg,
        body: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(AppSpace.page, AppSpace.pageTop, AppSpace.page, AppSpace.s12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    PageHeader(
                      title: context.t(
                        _step == 1 ? (_missed ? 'report.step1.missed' : 'report.step1.other') : 'report.step$_step',
                      ),
                      subtitle: _step == 3
                          ? context.t('report.over.sent', {'topic': topicName})
                          : context.t('report.over.step', {'topic': topicName, 'step': _step}),
                      action: CircleButton(
                        onTap: () => context.pop(),
                        label: context.t('a11y.close'),
                        child: const AppIcon('close'),
                      ),
                    ),
                    const SizedBox(height: AppSpace.s14),
                    SegmentProgress(count: 3, current: _step),
                  ],
                ),
              ),
              Expanded(
                child: PageTransitionSwitcher(
                  duration: reduce ? AppMotion.reduced : AppMotion.base,
                  reverse: _reverse,
                  transitionBuilder: (child, animation, secondary) => reduce
                      ? FadeTransition(opacity: animation, child: child)
                      : SharedAxisTransition(
                          animation: animation,
                          secondaryAnimation: secondary,
                          transitionType: SharedAxisTransitionType.horizontal,
                          fillColor: AppColors.bg,
                          child: child,
                        ),
                  child: step,
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(AppSpace.page, AppSpace.s12, AppSpace.page, AppSpace.s12),
                child: AppButton(
                  label: context.t('report.next.$_step'),
                  onTap: _draft.photo == PhotoState.uploading ? null : _next,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
