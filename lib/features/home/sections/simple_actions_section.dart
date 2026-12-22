import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../config/home_states.dart';
import '../../../i18n/strings.dart';
import '../../../theme/tokens.dart';
import '../../../theme/type.dart';
import '../../../ui/app_card.dart';
import '../../../ui/app_icon.dart';
import '../../../ui/app_text.dart';
import '../../../ui/pressable.dart';
import '../../actions.dart';
import '../providers.dart';
import '../status.dart';

/// The order of the rows in [state]: what the full Home's status card offers first and second
/// ([homeStates]), then the rest. So: follow the truck while it is out, report once it has passed.
/// Following the truck is only there with a truck to follow. The report with a photo comes right after
/// the missed collection, and calling the council is always last.
List<AppAction> simpleActionOrder(CollectionState? state) {
  final first = homeStates[state];
  return {
    if (first != null) ...[first.primaryAction, first.secondaryAction],
    AppAction.goSchedule,
    AppAction.openReminders,
    AppAction.startMissedReport,
  }.expand((a) => a == AppAction.startMissedReport ? [a, AppAction.photoReport] : [a]).followedBy(const [
    AppAction.callCouncil,
  ]).toList();
}

/// Home in Simple mode: the few things people come for, one large row each, with an icon, the most
/// useful one now at the top ([simpleActionOrder]). The last line leads to turning Simple mode off.
class SimpleActionsSection extends ConsumerWidget {
  const SimpleActionsSection({super.key});

  /// Each action's string key and icon.
  static const _rows = {
    AppAction.goTrack: ('track', 'truck'),
    AppAction.goSchedule: ('schedule', 'calendar'),
    AppAction.openReminders: ('remind', 'bell'),
    AppAction.startMissedReport: ('missed', 'flag'),
    AppAction.photoReport: ('photo', 'camera'),
    AppAction.callCouncil: ('call', 'call'),
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(collectionStatusProvider.select((s) => s.value?.state));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(AppSpace.s4, AppSpace.s8, AppSpace.s4, AppSpace.sectionBottom),
          child: SectionLabel(context.t('simple.actions')),
        ),
        for (final action in simpleActionOrder(state))
          if (_rows[action] case (final id, final icon))
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpace.cardGap),
              child: _BigRow(
                icon: icon,
                title: context.t('simple.$id'),
                body: context.t('simple.$id.sub'),
                onTap: () => runAction(context, action),
              ),
            ),
        Pressable(
          onTap: () => context.push('/profile/simple'),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: kHit),
            child: Center(
              child: AppText(
                context.t('simple.leave'),
                style: AppType.rowValue,
                color: AppColors.muted,
                align: TextAlign.center,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _BigRow extends StatelessWidget {
  const _BigRow({required this.icon, required this.title, required this.body, required this.onTap});
  final String icon, title, body;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => AppCard(
    onTap: onTap,
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 60),
      child: Row(
        children: [
          Container(
            width: 60,
            height: 60,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: AppColors.accentSoft, shape: BoxShape.circle),
            child: AppIcon(icon, size: 28),
          ),
          const SizedBox(width: AppSpace.s16),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppText(title, style: AppType.button),
                const SizedBox(height: AppSpace.s2),
                AppText(body, style: AppType.support, color: AppColors.muted),
              ],
            ),
          ),
          const SizedBox(width: AppSpace.s8),
          AppIcon('forward', color: AppColors.muted),
        ],
      ),
    ),
  );
}
