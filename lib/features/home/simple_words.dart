import '../../config/categories.dart';
import '../../data/models.dart';
import '../../data/providers.dart' show TripSetup;
import '../../i18n/strings.dart';
import '../../lib_util/format.dart';
import 'status.dart';

/// Today's collection in two plain sentences, for Simple mode: what is happening, and what to do. Shown
/// on the "truck is near" screen and read aloud.
({String title, String body}) simpleWords(CollectionStatus s, TripSetup? setup, DayPlan? next, Strings t) {
  String cat(CategoryId? c) => c == null ? '' : t.t(categories[c]!.labelKey);
  final roads = setup?.plan.roads ?? const [];
  final current = roads.indexWhere((r) => r.route.id == s.currentRoadId);
  final here = s.tracked && setup != null && current >= 0 && current >= setup.userIndex;
  final p = {
    'category': cat(s.category),
    'start': formatPlanned(s.window.start),
    'window': s.delay == null ? '' : formatWindow(s.delay!.start, s.delay!.end),
    'min': s.etaMin ?? 0,
    'time': s.passedAt == null ? '' : formatTime(s.passedAt!),
  };
  final after = next == null
      ? ''
      : t.t('simple.card.next', {
          'day': formatDayLong(next.date),
          'nextCategory': cat(next.category),
          'nextWindow': formatWindow(next.window.start, next.window.end),
        });
  final (title, body) = switch (s.state) {
    CollectionState.approaching when s.stale => ('stale', t.t('simple.card.stale.sub')),
    CollectionState.approaching when here => ('here', t.t('simple.card.here.sub')),
    CollectionState.approaching when !s.tracked || s.etaMin == null => ('out', t.t('simple.card.out.sub', p)),
    CollectionState.approaching => (s.etaMin! <= 1 ? 'one' : 'soon', t.t('simple.card.soon.sub', p)),
    CollectionState.scheduled => ('scheduled', t.t('simple.card.scheduled.sub', p)),
    CollectionState.delayed => ('delayed', t.t('simple.card.delayed.sub')),
    CollectionState.completed => (
      'passed',
      [t.t('simple.card.passed.sub'), after].where((x) => x.isNotEmpty).join(' '),
    ),
    CollectionState.cancelled => ('cancelled', after),
    CollectionState.none => ('none', after),
  };
  return (title: t.t('simple.card.$title', p), body: body);
}

/// [words] as one text for the voice: a time range's dash is said as a word.
String spoken(({String title, String body}) words, Strings t) =>
    '${words.title}. ${words.body}'.replaceAll('–', ' ${t.t('simple.read.to')} ');
