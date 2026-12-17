import 'package:flutter/material.dart' show showModalBottomSheet;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../config/app_config.dart';
import '../../config/categories.dart';
import '../../data/models.dart';
import '../../data/notifications.dart';
import '../../data/providers.dart';
import '../../data/schedule_repository.dart';
import '../../data/stores/stores.dart';
import '../../i18n/strings.dart';
import '../../lib_util/format.dart';
import '../../theme/tokens.dart';
import '../../theme/type.dart';
import '../../ui/app_button.dart';
import '../../ui/app_icon.dart';
import '../../ui/app_text.dart';
import '../../ui/controls.dart';
import '../../ui/pressable.dart';
import '../../ui/toast.dart';
import '../home/providers.dart';
import 'summary.dart';
import '../../ui/motion.dart';

/// The one reminders sheet, opened from Home, Track, Schedule, Alerts and Profile.
Future<void> showRemindersSheet(BuildContext context) => showModalBottomSheet<void>(
  context: context,
  useRootNavigator: true,
  isScrollControlled: true,
  useSafeArea: true,
  backgroundColor: AppColors.transparent,
  barrierColor: AppColors.scrim,
  elevation: 0,
  builder: (_) => const RemindersSheet(),
);

class RemindersSheet extends ConsumerStatefulWidget {
  const RemindersSheet({super.key});
  @override
  ConsumerState<RemindersSheet> createState() => _RemindersSheetState();
}

class _RemindersSheetState extends ConsumerState<RemindersSheet> {
  late ReminderSettings _draft = ref.read(remindersProvider);

  Future<void> _save() async {
    final toast = ToastHost.of(context);
    final strings = Strings.instance;
    final specs = ref.read(configProvider).reminders;
    final scheduler = ref.read(reminderSchedulerProvider), schedule = ref.read(scheduleRepositoryProvider);
    final ward = ref.read(profileProvider).wardCode, now = ref.read(clockProvider)();
    ref.read(remindersProvider.notifier).save(_draft);
    final evening = _draft.isOn('evening');
    final message = evening
        ? strings.t('rem.saved.evening', {'time': reminderOption(specs, _draft, 'evening', strings)})
        : strings.t('rem.saved');
    Navigator.of(context).pop();
    toast.show(message);
    await scheduleEveningReminders(
      scheduler: scheduler,
      schedule: schedule,
      wardCode: ward,
      now: now,
      settings: _draft,
    );
  }

  @override
  Widget build(BuildContext context) {
    final specs = ref.watch(configProvider).reminders;
    final address = ref.watch(addressLineProvider);
    return Container(
      decoration: BoxDecoration(
        color: AppColors.bg,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(AppRadius.card)),
      ),
      padding: EdgeInsets.fromLTRB(
        AppSpace.page,
        AppSpace.s10,
        AppSpace.page,
        AppSpace.s20 + MediaQuery.paddingOf(context).bottom,
      ),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            const Center(child: SheetGrabber()),
            const SizedBox(height: 14),
            Semantics(header: true, child: AppText(context.t('rem.title'), style: AppType.sheetTitle)),
            AppText(context.t('rem.for', {'address': address}), style: AppType.support, color: AppColors.muted),
            const SizedBox(height: AppSpace.s6),
            for (final (i, spec) in specs.indexed) ...[
              const SizedBox(height: AppSpace.cardGap),
              Reveal(
                index: i + 2,
                child: ReminderRow(
                  spec: spec,
                  on: _draft.isOn(spec.id),
                  option: _draft.option[spec.id],
                  onToggle: () => setState(() => _draft = _draft.toggle(spec.id)),
                  onOption: (v) => setState(() => _draft = _draft.pick(spec.id, v)),
                ),
              ),
            ],
            const SizedBox(height: AppSpace.s16),
            AppText(context.t('rem.note'), style: AppType.caption, color: AppColors.muted),
            const SizedBox(height: AppSpace.s16),
            AppButton(label: context.t('rem.save'), onTap: _save),
          ],
        ),
      ),
    );
  }
}

class SheetGrabber extends StatelessWidget {
  const SheetGrabber({super.key});
  @override
  Widget build(BuildContext context) => Container(
    width: 40,
    height: 5,
    decoration: BoxDecoration(color: AppColors.done, borderRadius: BorderRadius.circular(AppRadius.pill)),
  );
}

/// One reminder as a card, like the other lists in the app: its icon (green while on), what it
/// does, and a switch. While it is on, its choices sit under it as one segmented row.
class ReminderRow extends StatelessWidget {
  const ReminderRow({
    super.key,
    required this.spec,
    required this.on,
    required this.option,
    required this.onToggle,
    required this.onOption,
  });
  final ReminderSpec spec;
  final bool on;
  final String? option;
  final VoidCallback onToggle;
  final ValueChanged<String> onOption;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(AppSpace.s16),
    decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(AppRadius.card)),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          toggled: on,
          label: context.t(spec.titleKey),
          hint: context.t(spec.subKey),
          excludeSemantics: true,
          child: Pressable(
            onTap: onToggle,
            button: false,
            child: Row(
              children: [
                IconTile.row(
                  spec.icon,
                  bg: on ? AppColors.accentSoft : AppColors.chip,
                  fg: on ? AppColors.leaf : AppColors.muted,
                ),
                const SizedBox(width: AppSpace.s12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      AppText(context.t(spec.titleKey), style: AppType.rowTitle, maxLines: 1),
                      AppText(context.t(spec.subKey), style: AppType.support, color: AppColors.muted, maxLines: 2),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpace.s8),
                AppSwitch(value: on),
              ],
            ),
          ),
        ),
        AnimatedSize(
          duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : AppMotion.base,
          curve: AppMotion.curve,
          alignment: Alignment.topLeft,
          child: on && spec.options.isNotEmpty
              ? Padding(
                  padding: const EdgeInsets.only(top: AppSpace.s14),
                  child: SegmentedControl<String>(
                    options: {for (final o in spec.options) o.id: context.t(o.labelKey)},
                    value: option ?? spec.options.first.id,
                    onChanged: onOption,
                  ),
                )
              : const SizedBox(width: double.infinity),
        ),
      ],
    ),
  );
}

/// Schedules the evening-before notification for each collection in the next two weeks.
Future<void> scheduleEveningReminders({
  required ReminderScheduler scheduler,
  required ScheduleRepository schedule,
  required String wardCode,
  required DateTime now,
  required ReminderSettings settings,
}) async {
  if (!settings.isOn('evening')) return scheduler.scheduleEvening(const []);
  if (!await scheduler.ensurePermission()) return;
  final hhmm = (settings.option['evening'] ?? '20:00').split(':');
  final t = Strings.instance;
  final items = <({DateTime at, String title, String body})>[];
  for (var i = 1; i <= 14; i++) {
    final day = await schedule.day(wardCode, now.add(Duration(days: i)));
    if (day.category == null) continue;
    final eve = day.date.subtract(const Duration(days: 1));
    final at = DateTime(eve.year, eve.month, eve.day, int.parse(hhmm[0]), int.parse(hhmm[1]));
    if (!at.isAfter(now)) continue;
    final cat = t.t(categories[day.category]!.labelKey);
    items.add((
      at: at,
      title: t.t('alert.tomorrow.title', {'category': cat}),
      body: t.t('alert.tomorrow.body', {'category': cat, 'start': formatPlanned(day.window.start)}),
    ));
  }
  await scheduler.scheduleEvening(items);
}
