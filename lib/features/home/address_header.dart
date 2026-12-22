import 'package:flutter/widgets.dart';

import '../../widgets/skyline_backdrop.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/providers.dart';
import '../../data/stores/stores.dart';
import '../../i18n/strings.dart';
import '../../lib_util/format.dart';
import '../../theme/tokens.dart';
import '../../theme/type.dart';
import '../../ui/app_icon.dart';
import '../../ui/app_text.dart';
import '../../ui/controls.dart';
import '../alerts/providers.dart';
import 'providers.dart';

/// Which greeting suits [time]: morning from 05:00, afternoon from 12:00, evening from 17:00 and
/// night from 21:00.
String greetingKey(DateTime time) {
  final h = time.hour;
  if (h >= 5 && h < 12) return 'home.greet.morning';
  if (h >= 12 && h < 17) return 'home.greet.afternoon';
  if (h >= 17 && h < 21) return 'home.greet.evening';
  return 'home.greet.night';
}

/// Home's header: a greeting with the citizen's first name, the Alerts bell beside it, and today's date. The bell carries the number of unread alerts.
class HomeHeader extends ConsumerWidget {
  const HomeHeader({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unread = ref.watch(unreadCountProvider);
    final name = ref.watch(profileProvider.select((p) => p.name)).trim().split(' ').first;
    final today = ref.watch(todayProvider);
    ref.watch(minuteTickProvider); // looks at the clock again every half minute
    final greeting = context.t(greetingKey(ref.watch(clockProvider)()));
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // The greeting and, level with it, the Alerts bell.
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Semantics(
                header: true,
                child: AppText(
                  name.isEmpty ? greeting : context.t('home.greet', {'greeting': greeting, 'name': name}),
                  style: AppType.pageTitle,
                  maxLines: 2,
                ),
              ),
            ),
            const SizedBox(width: AppSpace.s12),
            CircleButton(
              onTap: () => context.push('/alerts'),
              label: context.t(unread > 0 ? 'a11y.alertsUnread' : 'a11y.alerts', {'count': unread}),
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  const AppIcon('bell'),
                  if (unread > 0) Positioned(top: -9, right: -10, child: _Badge(unread)),
                ],
              ),
            ),
          ],
        ),
        AppText(formatDayLong(today), style: AppType.support, color: AppColors.muted),
      ],
    );
    // Simple mode: just the words, with no picture behind them.
    if (ref.watch(settingsProvider.select((s) => s.simpleMode))) return content;
    return SkylineBackdrop(child: content);
  }
}

class _Badge extends StatelessWidget {
  const _Badge(this.count);
  final int count;
  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: MediaQuery.withNoTextScaling(
      child: Container(
        constraints: const BoxConstraints(minWidth: 18, minHeight: 18),
        padding: const EdgeInsets.symmetric(horizontal: 4),
        alignment: Alignment.center,
        decoration: BoxDecoration(color: AppColors.good, borderRadius: BorderRadius.circular(AppRadius.pill)),
        child: AppText(count > 9 ? '9+' : '$count', style: AppType.micro, color: AppColors.onLeaf),
      ),
    ),
  );
}
