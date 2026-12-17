import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models.dart';
import '../../data/providers.dart';
import '../../data/stores/stores.dart';
import '../../i18n/strings.dart';
import '../../lib_util/format.dart';
import '../../theme/tokens.dart';
import '../../theme/type.dart';
import '../../ui/app_card.dart';
import '../../ui/app_chip.dart';
import '../../ui/app_icon.dart';
import '../../ui/app_text.dart';
import '../../ui/list_row.dart';
import '../../ui/states.dart';
import '../actions.dart';
import '../home/providers.dart';
import '../reminders/reminders_sheet.dart';
import '../reminders/summary.dart';
import 'providers.dart';
import '../../ui/motion.dart';
import '../../ui/controls.dart';

class AlertsScreen extends ConsumerWidget {
  const AlertsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final alerts = ref.watch(alertsProvider);
    final read = ref.watch(readAlertIdsProvider);
    final today = ref.watch(todayProvider);
    final unread = alerts.any((a) => !read.contains(a.id));
    final summary = remindersSummary(
      ref.watch(configProvider).reminders,
      ref.watch(remindersProvider),
      Strings.instance,
    );

    // Group by day, newest first.
    final groups = <DateTime, List<AlertItem>>{};
    for (final a in alerts) {
      groups.putIfAbsent(dateOnly(a.at), () => []).add(a);
    }
    final days = groups.keys.toList();
    void mark(Iterable<String> ids) => ref.read(alertReadProvider.notifier).markRead(ids, current: read);

    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: EdgeInsets.fromLTRB(
            AppSpace.page,
            MediaQuery.paddingOf(context).top + AppSpace.pageTop,
            AppSpace.page,
            0,
          ),
          sliver: SliverList.list(
            children: staggered([
              PageHeader(
                title: context.t('alerts.title'),
                action: CircleButton(
                  onTap: unread ? () => mark(alerts.map((a) => a.id)) : null,
                  label: context.t('alerts.markAll'),
                  child: AppIcon('check', color: unread ? AppColors.ink : AppColors.faint),
                ),
              ),
              const SizedBox(height: AppSpace.s12),
              AppCard.hero(
                padding: const EdgeInsets.all(AppSpace.s6),
                child: ListRow(
                  onHero: true,
                  title: context.t('alerts.reminders'),
                  subtitle: summary,
                  leading: const IconTile.row('sliders', bg: AppColors.heroGlass, fg: AppColors.onHero),
                  onTap: () => showRemindersSheet(context),
                ),
              ),
              if (alerts.isEmpty)
                EmptyState(
                  illustration: 'no_alerts',
                  title: context.t('alerts.empty.title'),
                  body: context.t('alerts.empty.body'),
                ),
            ]),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(AppSpace.page, 0, AppSpace.page, AppSpace.navClearance),
          sliver: SliverList.builder(
            itemCount: days.length,
            itemBuilder: (context, i) => Reveal(
              key: ValueKey(days[i]),
              index: i + 2,
              child: _AlertGroup(
                day: days[i],
                today: today,
                items: groups[days[i]]!,
                read: read,
                onOpen: (a) {
                  mark([a.id]);
                  openPath(context, a.target);
                },
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _AlertGroup extends StatelessWidget {
  const _AlertGroup({
    required this.day,
    required this.today,
    required this.items,
    required this.read,
    required this.onOpen,
  });
  final DateTime day, today;
  final List<AlertItem> items;
  final Set<String> read;
  final ValueChanged<AlertItem> onOpen;

  @override
  Widget build(BuildContext context) {
    final diff = today.difference(day).inDays;
    final label = diff == 0
        ? context.t('alerts.today')
        : diff == 1
        ? context.t('alerts.yesterday')
        : formatDayShort(day);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: AppSpace.sectionTop),
        SectionLabel(label),
        const SizedBox(height: AppSpace.sectionBottom),
        // One card per alert, spaced like the other lists in the app.
        for (var i = 0; i < items.length; i++) ...[
          if (i > 0) const SizedBox(height: AppSpace.cardGap),
          AlertRow(alert: items[i], unread: !read.contains(items[i].id), onTap: () => onOpen(items[i])),
        ],
      ],
    );
  }
}

/// One alert as a card, like the notices on Schedule: its icon on a tinted disc, the title with
/// its time, and up to two lines of text. A green dot marks it unread.
class AlertRow extends StatelessWidget {
  const AlertRow({super.key, required this.alert, required this.unread, required this.onTap});
  final AlertItem alert;
  final bool unread;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tone = Tone.values.where((t) => t.name == alert.tone).firstOrNull ?? Tone.neutral;
    final (bg, fg) = toneColors(tone);
    final title = context.t(alert.titleKey, alert.params), body = context.t(alert.bodyKey, alert.params);
    return AppCard(
      onTap: onTap,
      semanticLabel: [if (unread) context.t('a11y.unread'), title, body, formatTime(alert.at)].join('. '),
      child: ExcludeSemantics(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            IconTile(alert.icon, bg: bg, fg: tone == Tone.notice ? AppColors.ink : fg),
            const SizedBox(width: AppSpace.s12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: AppText(title, style: unread ? AppType.rowTitle : AppType.rowValue, maxLines: 1)),
                      const SizedBox(width: AppSpace.s8),
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: AppText(formatTime(alert.at), style: AppType.caption, color: AppColors.muted),
                      ),
                      AnimatedSize(
                        duration: AppMotion.base,
                        curve: AppMotion.curve,
                        child: unread
                            ? Container(
                                width: 8,
                                height: 8,
                                margin: const EdgeInsets.only(left: AppSpace.s6, top: 7),
                                decoration: BoxDecoration(color: AppColors.good, shape: BoxShape.circle),
                              )
                            : const SizedBox.shrink(),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  AppText(body, style: AppType.support, color: AppColors.muted, maxLines: 2),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
