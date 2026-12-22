import '../features/home/status.dart';
import '../theme/tokens.dart' show StatusLook;
import '../ui/app_chip.dart' show Tone;

enum HeroValue { windowStart, eta, passedAt, delayStart, cancelled, noCollection }

/// Named actions, resolved in one place (features/actions.dart), so config never holds closures.
enum AppAction { openReminders, goSchedule, goTrack, goReport, startMissedReport, photoReport, callCouncil }

class HomeStateConfig {
  const HomeStateConfig({
    required this.chipKey,
    required this.tone,
    required this.look,
    required this.icon,
    required this.hero,
    required this.overKey,
    required this.leadKey,
    required this.subKey,
    required this.primaryKey,
    required this.primaryIcon,
    required this.primaryAction,
    required this.secondaryKey,
    required this.secondaryAction,
  });
  final String chipKey, overKey, leadKey, subKey, primaryKey, primaryIcon, secondaryKey;
  final Tone tone;
  final StatusLook look; // the status card's colours
  final String icon; // on the developer circle
  final HeroValue hero;
  final AppAction primaryAction, secondaryAction;
}

const homeStates = <CollectionState, HomeStateConfig>{
  CollectionState.scheduled: HomeStateConfig(
    chipKey: 'home.chip.scheduled',
    tone: Tone.neutral,
    look: StatusLook.scheduled,
    icon: 'clock',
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
    look: StatusLook.approaching,
    icon: 'truck',
    hero: HeroValue.eta, //
    overKey: 'home.over.today',
    leadKey: 'home.lead.approaching',
    subKey: 'home.sub.approaching',
    primaryKey: 'action.track',
    primaryIcon: 'truck',
    primaryAction: AppAction.goTrack,
    secondaryKey: 'action.notify',
    secondaryAction: AppAction.openReminders,
  ),
  CollectionState.completed: HomeStateConfig(
    chipKey: 'home.chip.passed',
    tone: Tone.positive,
    look: StatusLook.passed,
    icon: 'checkCircle',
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
    look: StatusLook.delayed,
    icon: 'alert',
    hero: HeroValue.delayStart, //
    overKey: 'home.over.delayed',
    leadKey: 'home.lead.delayed',
    subKey: 'home.sub.delayed',
    primaryKey: 'action.track',
    primaryIcon: 'truck',
    primaryAction: AppAction.goTrack,
    secondaryKey: 'action.notify',
    secondaryAction: AppAction.openReminders,
  ),
  CollectionState.cancelled: HomeStateConfig(
    chipKey: 'home.chip.cancelled',
    tone: Tone.notice,
    look: StatusLook.cancelled,
    icon: 'ban',
    hero: HeroValue.cancelled, //
    overKey: 'home.over.none',
    leadKey: 'home.lead.cancelled',
    subKey: 'home.sub.none',
    primaryKey: 'action.schedule',
    primaryIcon: 'calendar',
    primaryAction: AppAction.goSchedule,
    secondaryKey: 'action.remind',
    secondaryAction: AppAction.openReminders,
  ),
  CollectionState.none: HomeStateConfig(
    chipKey: 'home.chip.none',
    tone: Tone.neutral,
    look: StatusLook.none,
    icon: 'calendar',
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
