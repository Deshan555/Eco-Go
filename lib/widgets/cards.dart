import 'package:flutter/widgets.dart';

import '../config/app_config.dart';
import '../config/report_art.dart';
import '../data/models.dart';
import '../i18n/strings.dart';
import '../lib_util/format.dart';
import '../theme/tokens.dart';
import '../theme/type.dart';
import '../ui/app_card.dart';
import '../ui/app_chip.dart';
import '../ui/app_icon.dart';
import '../ui/app_text.dart';
import '../ui/motion.dart';

/// An icon, a title and a sentence. The butter tint marks a change to the plan (a delay, a holiday).
class NoticeCard extends StatelessWidget {
  const NoticeCard({super.key, required this.icon, required this.title, required this.body, this.warning = true});
  final String icon, title, body;
  final bool warning;

  @override
  Widget build(BuildContext context) => AppCard(
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        IconTile(
          icon,
          bg: warning ? AppColors.pastelButter : AppColors.chip,
          fg: warning ? AppColors.ink : AppColors.ink,
        ),
        const SizedBox(width: AppSpace.s12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AppText(title, style: AppType.rowTitle),
              const SizedBox(height: 2),
              AppText(body, style: AppType.support, color: AppColors.muted),
            ],
          ),
        ),
      ],
    ),
  );
}

/// A filled banner for one short message, e.g. the holiday change on Schedule.
class InfoBanner extends StatelessWidget {
  const InfoBanner({super.key, required this.icon, this.title, required this.body, this.tone = Tone.notice});
  final String icon, body;
  final String? title;
  final Tone tone;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (tone) {
      Tone.notice => (AppColors.pastelButter, AppColors.ink),
      Tone.neutral => (AppColors.surface, AppColors.muted),
      _ => (AppColors.accentSoft, AppColors.ink),
    };
    return Container(
      padding: const EdgeInsets.all(AppSpace.s16),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(AppRadius.card)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppIcon(icon, color: fg),
          const SizedBox(width: AppSpace.s12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (title != null) AppText(title!, style: AppType.rowValue, color: fg),
                AppText(body, color: fg),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// "Roadside garbage, Ferguson Rd" for a report.
String reportTitle(BuildContext context, Report r, List<TopicSpec> topics) {
  final topic = topics.where((t) => t.id == r.topicId).firstOrNull;
  return [if (topic != null) context.t(topic.shortKey), r.place].where((s) => s.isNotEmpty).join(', ');
}

class ReportCard extends StatelessWidget {
  const ReportCard({
    super.key,
    required this.report,
    required this.topics,
    required this.steps,
    this.onTap,
    this.today,
  });
  final Report report;
  final List<TopicSpec> topics;
  final List<OptionSpec> steps;
  final VoidCallback? onTap;
  final DateTime? today;

  @override
  Widget build(BuildContext context) {
    // The status comes from the report itself; one this version does not know gets a plain chip.
    final step = report.status >= 0 && report.status < steps.length ? steps[report.status] : null;
    final isToday = today != null && sameDay(today!, report.createdAt);
    final date = isToday ? context.t('report.today') : formatDate(report.createdAt);
    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.s18, vertical: AppSpace.s24),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // One line each, so every report card has the same height; a long title ends in "…".
                AppText(reportTitle(context, report, topics), style: AppType.rowTitle, maxLines: 1),
                const SizedBox(height: AppSpace.s4),
                AppText('${report.ref} · $date', style: AppType.caption, color: AppColors.muted, maxLines: 1),
              ],
            ),
          ),
          const SizedBox(width: AppSpace.s12),
          ReportStatusChip(step: step),
        ],
      ),
    );
  }
}

/// A report's status as a tag: its name on its own tint. [step] null: a plain "status unknown" tag.
class ReportStatusChip extends StatelessWidget {
  const ReportStatusChip({super.key, required this.step});
  final OptionSpec? step;

  @override
  Widget build(BuildContext context) {
    final step = this.step;
    final tint = step == null ? null : statusTint(step.id);
    final label = step == null ? context.t('report.status.unknown') : context.t(step.labelKey);
    if (tint == null) return StatusChip(label: label);
    return AnimatedContainer(
      duration: AppMotion.base,
      curve: AppMotion.curve,
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.s12, vertical: AppSpace.s6),
      decoration: BoxDecoration(color: tint, borderRadius: BorderRadius.circular(AppRadius.pill)),
      child: AppText(label, style: AppType.tag, color: AppColors.ink, maxLines: 1),
    );
  }
}

/// The five report steps as a vertical timeline.
class StatusTimeline extends StatelessWidget {
  const StatusTimeline({super.key, required this.steps, required this.doneCount, required this.firstSub});
  final List<OptionSpec> steps;
  final int doneCount; // steps completed; the next one is "current"
  final String firstSub;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (var i = 0; i < steps.length; i++)
        Reveal(
          index: i + 2,
          offset: 10,
          child: _TimelineStep(
            label: context.t(steps[i].labelKey),
            sub: i == 0
                ? firstSub
                : (steps[i].subKey != null && i <= doneCount || i == steps.length - 1 && steps[i].subKey != null)
                ? context.t(steps[i].subKey!)
                : context.t('report.status.waiting'),
            done: i < doneCount,
            current: i == doneCount,
            last: i == steps.length - 1,
          ),
        ),
    ],
  );
}

class _TimelineStep extends StatelessWidget {
  const _TimelineStep({
    required this.label,
    required this.sub,
    required this.done,
    required this.current,
    required this.last,
  });
  final String label, sub;
  final bool done, current, last;

  @override
  Widget build(BuildContext context) => IntrinsicHeight(
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Column(
          children: [
            Container(
              width: 24,
              height: 24,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: done ? AppColors.leaf : AppColors.surface,
                border: done ? null : Border.all(color: current ? AppColors.good : AppColors.done, width: 2),
              ),
              child: done ? const AppIcon('check', size: 13, color: AppColors.onLeaf) : null,
            ),
            if (!last)
              Expanded(
                child: Container(
                  width: 2,
                  constraints: const BoxConstraints(minHeight: 18),
                  color: done ? AppColors.leaf : AppColors.done,
                ),
              ),
          ],
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(top: 1, bottom: 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppText(
                  label,
                  style: done ? AppType.rowTitleLive : (current ? AppType.rowTitle : AppType.body),
                  color: done || current ? AppColors.ink : AppColors.muted,
                ),
                AppText(sub, style: AppType.caption, color: AppColors.muted),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}
