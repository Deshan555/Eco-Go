import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../auth/auth_widgets.dart';

import '../../data/models.dart';
import '../../data/providers.dart';
import '../../data/stores/stores.dart';
import '../../i18n/strings.dart';
import '../../lib_util/format.dart';
import '../../theme/tokens.dart';
import '../../theme/type.dart';
import '../../ui/app_card.dart';
import '../../ui/app_icon.dart';
import '../../ui/app_scaffold.dart';
import '../../ui/app_text.dart';
import '../../ui/controls.dart';
import '../../ui/pressable.dart';
import '../alerts/providers.dart';
import '../home/providers.dart';

/// Reminder ids and the "how early" choices used by this screen. Saved with the other reminders.
const nearAlert = 'near', arriveAlert = 'arrive', delayAlert = 'delays', leadOption = 'lead';
const leadChoices = ['road1', 'road2', 'min10'];

/// Alerts & settings: today's alerts, who and where they are for, and when to send them.
class AlertSettingsScreen extends ConsumerWidget {
  const AlertSettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Strings.instance;
    final profile = ref.watch(profileProvider);
    final config = ref.watch(configProvider);
    final reminders = ref.watch(remindersProvider);
    final address = ref.watch(addressLineProvider);
    final today = ref.watch(todayProvider);
    final alerts = ref.watch(alertsProvider).where((a) => dateOnly(a.at) == today).toList();
    final on = reminders.isOn(nearAlert);
    void save(ReminderSettings next) => ref.read(remindersProvider.notifier).save(next);

    Widget card(List<Widget> children, {EdgeInsets padding = EdgeInsets.zero}) => Container(
      margin: const EdgeInsets.only(bottom: AppSpace.cardGap),
      padding: padding,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(AppRadius.card)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
    );

    Widget heading(String key) => Padding(
      padding: const EdgeInsets.fromLTRB(AppSpace.s4, AppSpace.s14, AppSpace.s4, AppSpace.s10),
      child: SectionLabel(context.t(key)),
    );

    Widget row({
      Widget? leading,
      required String title,
      String? subtitle,
      Widget? trailing,
      VoidCallback? onTap,
      bool enabled = true,
      bool? toggled,
      bool strong = false,
    }) => Semantics(
      toggled: toggled,
      child: Pressable(
        onTap: enabled ? onTap : null,
        button: toggled == null && onTap != null,
        child: Opacity(
          opacity: enabled ? 1 : 0.5,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.s16, vertical: AppSpace.s12),
            child: Row(
              children: [
                if (leading != null) ...[leading, const SizedBox(width: AppSpace.s14)],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      AppText(
                        title,
                        style: AppType.button.copyWith(fontWeight: strong ? FontWeight.w600 : FontWeight.w500),
                      ),
                      if (subtitle != null) AppText(subtitle, style: AppType.body, color: AppColors.muted),
                    ],
                  ),
                ),
                if (trailing != null) ...[const SizedBox(width: AppSpace.s8), trailing],
              ],
            ),
          ),
        ),
      ),
    );

    Widget textButton(String label, VoidCallback onTap) => Pressable(
      onTap: onTap,
      semanticLabel: label,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: kHit),
        child: Center(widthFactor: 1, child: AppText(label, style: AppType.rowValue)),
      ),
    );

    Widget switchRow(String id, String key, {bool enabled = true}) => row(
      title: context.t('alertset.$key'),
      subtitle: context.t('alertset.$key.sub'),
      trailing: AppSwitch(value: enabled && reminders.isOn(id)),
      toggled: enabled && reminders.isOn(id),
      enabled: enabled,
      onTap: () => save(reminders.toggle(id)),
    );

    final lead = reminders.option[leadOption] ?? leadChoices.last;
    final place = [address, profile.city].where((s) => s.isNotEmpty).join(', ');

    return AppScaffold(
      title: context.t('alertset.title'),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(AppSpace.page, 0, AppSpace.page, 30),
        children: [
          heading('alertset.today'),
          card([
            if (!on)
              row(leading: const AppIcon('bellOff'), title: context.t('alertset.today.off'))
            else if (alerts.isEmpty)
              row(leading: const AppIcon('bell'), title: context.t('alertset.today.none'))
            else
              for (final a in alerts)
                row(
                  leading: const IconTile('truck'),
                  title: t.t(a.titleKey, a.params),
                  subtitle: t.t(a.bodyKey, a.params),
                  trailing: AppText(
                    '${a.at.hour.toString().padLeft(2, '0')}:${a.at.minute.toString().padLeft(2, '0')}',
                    style: AppType.tag,
                    color: AppColors.muted,
                    tabular: true,
                  ),
                ),
          ]),
          heading('profile.row.details'),
          card([
            row(
              leading: const IconTile('user'),
              title: profile.name,
              subtitle: [
                profile.phone,
                if (profile.nic.isNotEmpty) context.t('alertset.nic', {'nic': profile.nic}),
                if (profile.email.isNotEmpty) profile.email,
              ].join('\n'),
              trailing: textButton(context.t('profile.signOut'), () => logOut(context, ref)),
            ),
          ]),
          heading('profile.row.address'),
          card([
            row(
              leading: const IconTile('pin'),
              title: context.t('profile.address.home'),
              subtitle: place,
              trailing: textButton(context.t('profile.change'), () => context.push('/profile/address')),
            ),
          ]),
          heading('alertset.alerts'),
          card([
            switchRow(nearAlert, 'near'),
            Padding(
              padding: const EdgeInsets.fromLTRB(AppSpace.s12, 0, AppSpace.s12, AppSpace.s12),
              child: IgnorePointer(
                ignoring: !on,
                child: Opacity(
                  opacity: on ? 1 : 0.5,
                  child: MediaQuery.withClampedTextScaling(
                    maxScaleFactor: 1,
                    child: SegmentedControl<String>(
                      options: {for (final c in leadChoices) c: context.t('alertset.lead.$c')},
                      value: lead,
                      onChanged: (v) => save(reminders.pick(leadOption, v)),
                    ),
                  ),
                ),
              ),
            ),
            const RowDivider(),
            switchRow(arriveAlert, 'arrive', enabled: on),
            const RowDivider(),
            switchRow(delayAlert, 'delays', enabled: on),
          ]),
          heading('profile.row.language'),
          card([
            for (final l in config.languages)
              row(
                title: l.label,
                strong: true,
                trailing: l.code == profile.locale ? const AppIcon('checkCircle') : null,
                onTap: () => ref.read(profileProvider.notifier).setLocale(l.code),
              ),
          ]),
          Padding(
            padding: const EdgeInsets.fromLTRB(AppSpace.s4, 0, AppSpace.s4, AppSpace.s12),
            child: AppText(context.t('profile.row.language.sub'), style: AppType.support, color: AppColors.muted),
          ),
          heading('alertset.privacy'),
          card([
            AppText('${context.t('privacy.line1')} ${context.t('privacy.line2')}', style: AppType.body),
          ], padding: const EdgeInsets.all(AppSpace.s16)),
          const SizedBox(height: AppSpace.s4),
          AppText(
            context.t('alertset.footer'),
            style: AppType.caption,
            color: AppColors.muted,
            align: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
