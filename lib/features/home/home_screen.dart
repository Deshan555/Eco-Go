import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../config/app_config.dart';
import '../../data/providers.dart';
import '../../data/stores/stores.dart';
import '../../theme/tokens.dart';
import '../track/map_prefetch.dart';
import 'address_header.dart';
import 'providers.dart';
import 'sections/map_card_section.dart';
import 'sections/my_reports_section.dart';
import 'sections/nearby_section.dart';
import 'sections/notices_section.dart';
import 'sections/places_section.dart';
import 'sections/read_aloud_section.dart';
import 'sections/road_line_section.dart';
import 'sections/search_section.dart';
import 'sections/simple_actions_section.dart';
import 'sections/status_hero_section.dart';
import 'sections/tips_section.dart';
import 'sections/week_strip_section.dart';
import 'status.dart';
import '../../ui/motion.dart';
import '../../ui/sticky_card.dart';

typedef SectionBuilder = Widget Function(Map<String, dynamic> props);

/// Add a home section by writing a widget and registering it here,
/// then list it in assets/config/home.json.
final sectionRegistry = <String, SectionBuilder>{
  'statusHero': (p) => const StatusHeroSection(),
  'roadLine': (p) => RoadLineSection(before: p['before'] as int? ?? 1, after: p['after'] as int? ?? 2),
  'simpleActions': (p) => const SimpleActionsSection(),
  'readAloud': (p) => const ReadAloudButton(),
  'search': (p) => const SearchSection(),
  'mapCard': (p) => const MapCardSection(),
  'places': (p) => const PlacesSection(),
  'nearYou': (p) => const NearbySection(),
  'weekStrip': (p) => const WeekStripSection(),
  'noticesTips': (p) => NoticesTipsSection(limit: p['limit'] as int? ?? 1),
  'notices': (p) => NoticesSection(limit: p['limit'] as int? ?? 1),
  'myReports': (p) => MyReportsSection(limit: p['limit'] as int? ?? 1),
};

/// Reads home.json (home_simple.json in Simple mode) and keeps the sections whose `when` matches the current state.
final homeSectionsProvider = Provider<List<HomeSectionSpec>>((ref) {
  final state = ref.watch(collectionStatusProvider.select((s) => s.value?.state));
  final tracked = ref.watch(collectionStatusProvider.select((s) => s.value?.tracked ?? true));
  final config = ref.watch(configProvider);
  final simple = ref.watch(settingsProvider.select((s) => s.simpleMode));
  return [
    for (final s in simple ? config.homeSimple : config.home)
      if (sectionRegistry.containsKey(s.type) &&
          (s.when == null || (state != null && tracked && s.when!.contains(state.name))))
        s,
  ];
});

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sections = ref.watch(homeSectionsProvider);
    final pin = sections.indexWhere((s) => s.pinned);
    // The bottom bar is 18 px taller with its names.
    final labels = ref.watch(settingsProvider.select((s) => s.showNavLabels));
    final clearance = AppSpace.navClearance + (labels ? AppSpace.s18 : 0);
    ref.watch(mapPrefetchProvider); // the Track map of today's trip, kept on the phone ahead of time
    // The header stays put; the sections scroll under it.
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          // The bottom gap holds the skyline, which hangs 12 px below the header's text.
          padding: EdgeInsets.fromLTRB(
            AppSpace.page,
            MediaQuery.paddingOf(context).top + AppSpace.pageTop,
            AppSpace.page,
            AppSpace.s12,
          ),
          child: const Reveal(child: HomeHeader()),
        ),
        Expanded(
          // The sections above the pinned one scroll away; the pinned one then stays at the top
          // while the ones below it scroll under it.
          child: CustomScrollView(
            slivers: [
              const SliverToBoxAdapter(child: SizedBox(height: AppSpace.s4)),
              if (pin < 0)
                _sectionList(sections, 0, sections.length, bottom: clearance)
              else ...[
                if (pin > 0) _sectionList(sections, 0, pin, bottom: AppSpace.cardGap),
                StickyCard(child: _section(sections, pin)),
                _sectionList(sections, pin + 1, sections.length, bottom: clearance),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

Widget _section(List<HomeSectionSpec> sections, int i) =>
    Reveal(key: ValueKey(sections[i].id), index: i + 1, child: sectionRegistry[sections[i].type]!(sections[i].props));

/// Sections [from] to [to] (not included), a card gap apart, with [bottom] space after the last.
Widget _sectionList(List<HomeSectionSpec> sections, int from, int to, {required double bottom}) => SliverPadding(
  padding: EdgeInsets.fromLTRB(AppSpace.page, 0, AppSpace.page, bottom),
  sliver: SliverList.separated(
    itemCount: to - from,
    separatorBuilder: (_, _) => const SizedBox(height: AppSpace.cardGap),
    itemBuilder: (_, i) => _section(sections, from + i),
  ),
);

/// Exposed for tests.
List<String> statesIn(List<HomeSectionSpec> specs) =>
    [for (final s in specs) ...?s.when].where((n) => CollectionState.values.any((c) => c.name == n)).toList();
