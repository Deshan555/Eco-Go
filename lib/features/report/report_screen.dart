import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../config/app_config.dart';
import '../../config/report_art.dart';
import '../../data/providers.dart';
import '../../data/stores/stores.dart';
import '../../i18n/strings.dart';
import '../../theme/tokens.dart';
import '../../theme/type.dart';
import '../../ui/app_text.dart';
import '../../ui/pressable.dart';
import '../../ui/app_card.dart';
import '../../ui/app_icon.dart';
import '../../ui/states.dart';
import '../../widgets/cards.dart';
import '../../widgets/skyline_backdrop.dart';
import '../home/providers.dart';
import '../../ui/motion.dart';

/// A report topic as a card in the grid: its tinted card with soft circles behind, the topic's
/// icon on a soft disc, and its name. Ringed in green while it is pressed.
class TopicCard extends StatefulWidget {
  const TopicCard({super.key, required this.topic, required this.onTap});
  final TopicSpec topic;
  final VoidCallback onTap;

  @override
  State<TopicCard> createState() => _TopicCardState();
}

class _TopicCardState extends State<TopicCard> {
  bool _down = false;

  void _press(bool down) {
    if (_down != down) setState(() => _down = down);
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.topic;
    final tint = ReportArt.tintFor(t.id);
    final deco = AppColors.palette.dark ? const Color(0x14FFFFFF) : const Color(0x80FFFFFF);
    final disc = AppColors.palette.dark ? const Color(0x1FFFFFFF) : const Color(0xB3FFFFFF);
    // Pressable gives the shrink; the ring only watches the pointer, it does not take the tap.
    return Listener(
      onPointerDown: (_) => _press(true),
      onPointerUp: (_) => _press(false),
      onPointerCancel: (_) => _press(false),
      child: Pressable(
        onTap: widget.onTap,
        semanticLabel: '${context.t(t.labelKey)}. ${context.t(t.subKey)}',
        child: AnimatedContainer(
          duration: AppMotion.press,
          curve: AppMotion.curve,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: tint,
            borderRadius: BorderRadius.circular(AppRadius.row),
            border: Border.all(color: _down ? AppColors.leaf : tint, width: 2),
          ),
          child: Stack(
            // The icon and label fill the card and sit in its middle, however short the label is.
            fit: StackFit.expand,
            children: [
              // The background decoration: a large soft circle up right, a small ring down left.
              Positioned(
                top: -34,
                right: -30,
                child: Container(
                  width: 96,
                  height: 96,
                  decoration: BoxDecoration(color: deco, shape: BoxShape.circle),
                ),
              ),
              Positioned(
                bottom: -22,
                left: -18,
                child: Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: deco, width: 8),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(AppSpace.s8, AppSpace.s14, AppSpace.s8, AppSpace.s12),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    // The topic's icon on a soft disc.
                    Container(
                      width: 56,
                      height: 56,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(color: disc, shape: BoxShape.circle),
                      child: AppIcon(t.icon, size: 26),
                    ),
                    const SizedBox(height: AppSpace.s10),
                    AppText(
                      context.t(t.labelKey),
                      style: AppType.tag.copyWith(fontWeight: FontWeight.w600, height: 1.25),
                      align: TextAlign.center,
                      maxLines: 3,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The topics Report shows in Simple mode, in this order of the config's list; "other" takes the rest.
const simpleTopics = {'missed', 'dumping', 'roadside', 'other'};

/// A topic as one large row, in Simple mode: its icon on its tint, its name and what it is for.
class _SimpleTopicRow extends StatelessWidget {
  const _SimpleTopicRow({required this.topic, required this.onTap});
  final TopicSpec topic;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => AppCard(
    onTap: onTap,
    semanticLabel: '${context.t(topic.labelKey)}. ${context.t(topic.subKey)}',
    child: Row(
      children: [
        Container(
          width: 60,
          height: 60,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: ReportArt.tintFor(topic.id), shape: BoxShape.circle),
          child: AppIcon(topic.icon, size: 28),
        ),
        const SizedBox(width: AppSpace.s16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AppText(context.t(topic.labelKey), style: AppType.button),
              const SizedBox(height: AppSpace.s2),
              AppText(context.t(topic.subKey), style: AppType.support, color: AppColors.muted),
            ],
          ),
        ),
        const SizedBox(width: AppSpace.s8),
        AppIcon('forward', color: AppColors.muted),
      ],
    ),
  );
}

/// Report landing: the topics from config (the main ones as large rows in Simple mode) and the user's reports.
class ReportScreen extends ConsumerWidget {
  const ReportScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final config = ref.watch(configProvider);
    final reports = ref.watch(reportsProvider);
    final today = ref.watch(todayProvider);
    final simple = ref.watch(settingsProvider.select((s) => s.simpleMode));
    // The same header as Schedule: it stays put while the rest scrolls under it.
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(
            AppSpace.page,
            MediaQuery.paddingOf(context).top + AppSpace.pageTop,
            AppSpace.page,
            AppSpace.s12,
          ),
          child: Reveal(
            child: SkylineHeader(title: context.t('report.title'), subtitle: context.t('report.sub')),
          ),
        ),
        Expanded(
          child: CustomScrollView(
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(AppSpace.page, AppSpace.headerGap, AppSpace.page, 0),
                sliver: SliverList.list(
                  children: staggered(start: 1, [
                    if (simple)
                      for (final t in config.topics.where((t) => simpleTopics.contains(t.id)))
                        Padding(
                          padding: const EdgeInsets.only(bottom: AppSpace.cardGap),
                          child: _SimpleTopicRow(topic: t, onTap: () => context.push('/report/new?topic=${t.id}')),
                        )
                    else ...[
                      // The topics, three to a row; the cards in a row share its height.
                      for (var r = 0; r < config.topics.length; r += 3) ...[
                        if (r > 0) const SizedBox(height: AppSpace.s10),
                        IntrinsicHeight(
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              for (var i = r; i < r + 3; i++) ...[
                                if (i > r) const SizedBox(width: AppSpace.s10),
                                Expanded(
                                  child: i < config.topics.length
                                      ? Reveal(
                                          index: i + 2,
                                          offset: 10,
                                          child: TopicCard(
                                            topic: config.topics[i],
                                            onTap: () => context.push('/report/new?topic=${config.topics[i].id}'),
                                          ),
                                        )
                                      : const SizedBox(),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ],
                    const SizedBox(height: AppSpace.sectionTop),
                    SectionLabel(context.t('report.mine')),
                    const SizedBox(height: AppSpace.sectionBottom),
                    if (reports.isEmpty)
                      EmptyState(
                        illustration: 'no_reports',
                        title: context.t('report.empty.title'),
                        body: context.t('report.empty.body'),
                        compact: true,
                      ),
                  ]),
                ),
              ),
              SliverPadding(
                padding: EdgeInsets.fromLTRB(
                  AppSpace.page,
                  0,
                  AppSpace.page,
                  AppSpace.navClearance + (simple ? AppSpace.s18 : 0),
                ),
                sliver: SliverList.separated(
                  itemCount: reports.length,
                  separatorBuilder: (_, _) => const SizedBox(height: AppSpace.cardGap),
                  itemBuilder: (_, i) => Reveal(
                    key: ValueKey(reports[i].ref),
                    index: i + 4,
                    child: ReportCard(
                      report: reports[i],
                      topics: config.topics,
                      steps: config.reportSteps,
                      today: today,
                      onTap: () => context.push('/report/view?ref=${Uri.encodeQueryComponent(reports[i].ref)}'),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
