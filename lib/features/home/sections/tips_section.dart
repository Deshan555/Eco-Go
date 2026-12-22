import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/providers.dart' show clockProvider;
import '../../../i18n/strings.dart';
import '../../../theme/tokens.dart';
import '../../../theme/type.dart';
import '../../../ui/app_icon.dart';
import '../../../ui/app_text.dart';
import 'notices_section.dart';

/// One waste tip: its topic (which picks the drawing on its card) and its text.
typedef Tip = ({String topic, String text});

/// One card of a [TipSlider]: the small icon and title at its top, its text, and the picture (an
/// asset from [TipArt]) soft in its bottom-right corner.
typedef TipCardData = ({String icon, String title, String text, String art});

/// The pictures on tip cards: transparent stickers, shown soft in the card's bottom-right corner.
abstract final class TipArt {
  static const megaphone = 'assets/images/tips/megaphone.png';
  static const lightbulb = 'assets/images/tips/lightbulb.png';
  static const stats = 'assets/images/tips/stats.png';
  static const breakdown = 'assets/images/tips/breakdown.png';
  static const recycling = 'assets/images/tips/recycling.png';
  static const calendar = 'assets/images/tips/calendar.png';
  static const all = [megaphone, lightbulb, stats, breakdown, recycling, calendar];
}

/// The picture on a waste tip's card, by its topic.
const tipArt = {
  'reduce': TipArt.lightbulb,
  'habits': TipArt.lightbulb,
  'compost': TipArt.lightbulb,
  'reuse': TipArt.recycling,
  'recycle': TipArt.recycling,
  'sort': TipArt.breakdown,
  'collection': TipArt.calendar,
  'hazard': TipArt.megaphone,
  'special': TipArt.megaphone,
  'facts': TipArt.stats,
};

/// [tip] as a card titled [title].
TipCardData tipCard(Tip tip, String title) =>
    (icon: 'lightbulb', title: title, text: tip.text, art: tipArt[tip.topic] ?? TipArt.lightbulb);

/// The waste tips shipped with the app (`assets/data/tips.json`, 500 of them). English only for now.
final tipsProvider = FutureProvider<List<Tip>>((ref) async {
  final raw = jsonDecode(await rootBundle.loadString('assets/data/tips.json')) as List;
  return [for (final t in raw.cast<Map<String, dynamic>>()) (topic: t['topic'] as String, text: t['text'] as String)];
});

/// How many waste tips are shown each day.
const dailyTips = 4;

/// [count] of [total] tips for [day], by index: the same all day, others the next day.
List<int> tipsForDay(DateTime day, int total, int count) {
  final seed = day.year * 10000 + day.month * 100 + day.day;
  return (List.generate(total, (i) => i)..shuffle(Random(seed))).take(count).toList();
}

/// "Notices & tips": the council's notices, then today's waste tips, sliding one after another.
class NoticesTipsSection extends StatelessWidget {
  const NoticesTipsSection({super.key, required this.limit});
  final int limit; // how many notices to show

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(AppSpace.s4, 0, AppSpace.s4, AppSpace.s10),
        child: Semantics(header: true, child: AppText(context.t('home.tips.title'), style: AppType.sectionTitle)),
      ),
      NoticesSection(limit: limit, gapAfter: AppSpace.cardGap),
      const _TodaysTips(),
    ],
  );
}

/// Today's [dailyTips] waste tips in a [TipSlider]: the same all day, others the next day.
class _TodaysTips extends ConsumerWidget {
  const _TodaysTips();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tips = ref.watch(tipsProvider).value ?? const <Tip>[];
    if (tips.isEmpty) return const SizedBox.shrink();
    final now = ref.watch(clockProvider)();
    final title = context.t('home.tips.tip');
    return TipSlider(cards: [for (final i in tipsForDay(now, tips.length, dailyTips)) tipCard(tips[i], title)]);
  }
}

/// [cards], one full-width card at a time: they slide on by themselves, can be swiped, and the dots
/// along the card's bottom show which one is up. [large] cards are taller, with bigger text and
/// picture and no icon before the title: the lead card at the top of a page.
class TipSlider extends StatefulWidget {
  const TipSlider({super.key, required this.cards, this.large = false, this.artOpacity = tipArtOpacity});
  final double artOpacity; // how strongly each card's picture shows
  final List<TipCardData> cards;
  final bool large;
  @override
  State<TipSlider> createState() => _TipSliderState();
}

class _TipSliderState extends State<TipSlider> {
  static const _every = Duration(seconds: 50); // how long each card stays before the next slides in
  static const _start = 1680; // a multiple of 2 to 8, so the first card is up first

  // Pages count up without end and show card `page % count`, so the last slides on to the first.
  final _pages = PageController(initialPage: _start);
  Timer? _timer;
  int _page = _start;

  @override
  void initState() {
    super.initState();
    _restart();
  }

  /// Starts the wait for the next tip again, so a tip the user has just swiped to gets its full time.
  void _restart() {
    _timer?.cancel();
    _timer = Timer.periodic(_every, (_) {
      if (!_pages.hasClients) return;
      MediaQuery.disableAnimationsOf(context)
          ? _pages.jumpToPage(_page + 1)
          : _pages.nextPage(duration: AppMotion.screen, curve: AppMotion.curve);
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Decoded up front, so no card's picture pops in as it slides on.
    for (final art in {for (final c in widget.cards) c.art}) {
      precacheImage(AssetImage(art), context);
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final today = widget.cards;
    if (today.isEmpty) return const SizedBox.shrink();
    final large = widget.large;
    if (today.length == 1) return _TipCard(today.single, dots: false, large: large, artOpacity: widget.artOpacity);
    final shown = _page % today.length;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        // As tall as the longest of today's tips, so the cards below do not jump as they slide.
        for (final tip in today)
          Visibility(
            visible: false,
            maintainSize: true,
            maintainAnimation: true,
            maintainState: true,
            child: _TipCard(tip, large: large, artOpacity: widget.artOpacity),
          ),
        // Wider than the card by the gap on each side, so the cards are full width at rest and
        // a gap shows between them only while one slides.
        Positioned(
          top: 0,
          bottom: 0,
          left: -AppSpace.s6,
          right: -AppSpace.s6,
          child: PageView.builder(
            controller: _pages,
            clipBehavior: Clip.none,
            onPageChanged: (page) {
              setState(() => _page = page);
              _restart();
            },
            itemBuilder: (context, page) => Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.s6),
              child: _TipCard(today[page % today.length], large: large, artOpacity: widget.artOpacity),
            ),
          ),
        ),
        // Which tip is up, inside the card along its bottom edge; it stays put as the cards slide.
        Positioned(
          left: 0,
          right: 0,
          bottom: AppSpace.s12,
          child: IgnorePointer(
            child: ExcludeSemantics(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 0; i < today.length; i++)
                    AnimatedContainer(
                      duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : AppMotion.base,
                      margin: const EdgeInsets.symmetric(horizontal: 3),
                      width: i == shown ? 18 : 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: i == shown ? AppColors.ink : AppColors.faint,
                        borderRadius: BorderRadius.circular(AppRadius.pill),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// A background touch: the text over the picture stays easy to read.
const tipArtOpacity = 0.16;

class _TipCard extends StatelessWidget {
  const _TipCard(this.tip, {this.dots = true, this.large = false, this.artOpacity = tipArtOpacity});
  final double artOpacity;
  final TipCardData tip;
  final bool dots; // leave room along the bottom for the slider's dots
  final bool large; // see [TipSlider.large]

  Size get _artSize => large ? const Size(132, 108) : const Size(96, 78);
  static const _largeMinHeight = 150.0;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    constraints: BoxConstraints(minHeight: large ? _largeMinHeight : 0),
    clipBehavior: Clip.antiAlias,
    // Large: the card colour with a soft green glow from the picture's corner, like Schedule's day
    // card. Small: the light green gradient; in dark mode, the plain card colour.
    decoration: BoxDecoration(
      color: AppColors.surface,
      gradient: large
          ? LinearGradient(
              begin: Alignment.bottomRight,
              end: Alignment.topLeft,
              colors: [
                Color.alphaBlend(AppColors.accent.withValues(alpha: 0.18), AppColors.surface),
                AppColors.surface,
              ],
              stops: const [0, 0.75],
            )
          : AppColors.palette.dark
          ? null
          : AppColors.topCardGradient,
      borderRadius: BorderRadius.circular(AppRadius.row),
    ),
    child: Stack(
      children: [
        // The tip's picture, soft, tucked into the bottom-right corner behind the text.
        Positioned(
          right: -10,
          bottom: -12,
          child: ExcludeSemantics(
            child: Opacity(
              opacity: artOpacity,
              child: Image.asset(tip.art, width: _artSize.width, height: _artSize.height, fit: BoxFit.contain),
            ),
          ),
        ),
        Padding(
          // Room along the bottom for the slider's dots.
          padding: EdgeInsets.fromLTRB(
            AppSpace.s16,
            large ? AppSpace.s18 : AppSpace.s14,
            AppSpace.s16,
            AppSpace.s14 + (dots ? 6 + AppSpace.s12 : 0),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (large)
                AppText(tip.title, style: AppType.leadTitle, maxLines: 1)
              else
                Row(
                  children: [
                    AppIcon(tip.icon, size: 16),
                    const SizedBox(width: AppSpace.s6),
                    Expanded(child: AppText(tip.title, style: AppType.rowValue, maxLines: 1)),
                  ],
                ),
              SizedBox(height: large ? AppSpace.s8 : AppSpace.s6),
              AppText(tip.text, style: large ? AppType.lead : AppType.support, color: AppColors.muted),
            ],
          ),
        ),
      ],
    ),
  );
}
