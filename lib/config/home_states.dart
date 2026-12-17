import '../features/home/status.dart';
import '../ui/app_chip.dart' show Tone;

enum HeroValue { windowStart, eta, passedAt, delayStart, noCollection }

/// Named actions, resolved in one place (features/actions.dart), so config never holds closures.
enum AppAction { openReminders, goSchedule, goTrack, goReport, startMissedReport }

class HomeStateConfig {
  const HomeStateConfig({
    required this.chipKey,
    required this.tone,
    required this.hero,
    required this.overKey,
    required this.leadKey,
    required this.subKey,
    required this.primaryKey,
    required this.primaryIcon,
    required this.primaryAction,
    required this.secondaryKey,
    required this.secondaryAction,
    this.showProgress = false,
  });
  final String chipKey, overKey, leadKey, subKey, primaryKey, primaryIcon, secondaryKey;
  final Tone tone;
  final HeroValue hero;
  final AppAction primaryAction, secondaryAction;
  final bool showProgress;
}

const homeStates = <CollectionState, HomeStateConfig>{
  CollectionState.scheduled: HomeStateConfig(
    chipKey: 'home.chip.scheduled',
    tone: Tone.neutral,
    hero: HeroValue.windowStart, //
    overKey: 'home.over.today',
    leadKey: 'home.lead.scheduled',
    subKey: 'home.sub.scheduled',
    primaryKey: 'action.remind',
    primaryIcon: 'bell',
    primaryAction: AppAction.openReminders,
    secondaryKey: 'action.schedule',
    secondaryAction: AppAction.goSchedule,
  ),
  CollectionState.approaching: HomeStateConfig(
    chipKey: 'home.chip.approaching',
    tone: Tone.positive,
    hero: HeroValue.eta, //
    overKey: 'home.over.today',
    leadKey: 'home.lead.approaching',
    subKey: 'home.sub.approaching',
    primaryKey: 'action.track',
    primaryIcon: 'truck',
    primaryAction: AppAction.goTrack,
    secondaryKey: 'action.notify',
    secondaryAction: AppAction.openReminders,
    showProgress: true,
  ),
  CollectionState.completed: HomeStateConfig(
    chipKey: 'home.chip.passed',
    tone: Tone.positive,
    hero: HeroValue.passedAt, //
    overKey: 'home.over.today',
    leadKey: 'home.lead.completed',
    subKey: 'home.sub.completed',
    primaryKey: 'action.reportMissed',
    primaryIcon: 'flag',
    primaryAction: AppAction.startMissedReport,
    secondaryKey: 'action.next',
    secondaryAction: AppAction.goSchedule,
  ),
  CollectionState.delayed: HomeStateConfig(
    chipKey: 'home.chip.delayed',
    tone: Tone.notice,
    hero: HeroValue.delayStart, //
    overKey: 'home.over.delayed',
    leadKey: 'home.lead.delayed',
    subKey: 'home.sub.delayed',
    primaryKey: 'action.track',
    primaryIcon: 'truck',
    primaryAction: AppAction.goTrack,
    secondaryKey: 'action.notify',
    secondaryAction: AppAction.openReminders,
    showProgress: true,
  ),
  CollectionState.none: HomeStateConfig(
    chipKey: 'home.chip.none',
    tone: Tone.neutral,
    hero: HeroValue.noCollection, //
    overKey: 'home.over.none',
    leadKey: 'home.lead.none',
    subKey: 'home.sub.none',
    primaryKey: 'action.schedule',
    primaryIcon: 'calendar',
    primaryAction: AppAction.goSchedule,
    secondaryKey: 'action.remind',
    secondaryAction: AppAction.openReminders,
  ),
};
