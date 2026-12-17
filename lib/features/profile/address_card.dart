import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/providers.dart';
import '../../data/stores/stores.dart';
import '../../i18n/strings.dart';
import '../../theme/tokens.dart';
import '../../theme/type.dart';
import '../../ui/app_button.dart';
import '../../ui/app_card.dart';
import '../../ui/app_chip.dart';
import '../../ui/app_icon.dart';
import '../../ui/app_text.dart';
import '../../widgets/cards.dart';
import '../home/providers.dart';

/// The service address: verified badge, council, ward, and the way to change it.
class AddressCard extends ConsumerWidget {
  const AddressCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final address = ref.watch(addressLineProvider);
    final city = ref.watch(profileProvider.select((p) => p.city));
    final ward = ref.watch(userWardProvider).value;
    final road = ref.watch(userRoadProvider).value;
    final council = ref.watch(configProvider).demo['council'] as String;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const IconTile('home'),
              const SizedBox(width: AppSpace.s12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: AppSpace.s8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        AppText(context.t('profile.address.home'), style: AppType.rowTitle),
                        StatusChip(
                          label: context.t('profile.address.verified'),
                          tone: Tone.positive,
                          leading: AppIcon('check', size: 11, color: AppColors.ink),
                        ),
                      ],
                    ),
                    AppText(
                      [address, city].where((s) => s.isNotEmpty).join(', '),
                      style: AppType.support,
                      color: AppColors.muted,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpace.s12),
          Row(
            children: [
              Expanded(
                child: _Fact(label: context.t('profile.council'), value: council),
              ),
              const SizedBox(width: AppSpace.s8),
              Expanded(
                child: _Fact(label: context.t('profile.ward'), value: ward?.name ?? '—'),
              ),
            ],
          ),
          if (road != null && !road.surveyed) ...[
            const SizedBox(height: AppSpace.s12),
            InfoBanner(icon: 'info', body: context.t('track.unavailable.road'), tone: Tone.neutral),
          ],
          const SizedBox(height: AppSpace.s12),
          AppButton(
            label: context.t('profile.address.change'),
            variant: ButtonVariant.soft,
            height: AppSize.segHeight,
            onTap: () => context.push('/profile/address'),
          ),
        ],
      ),
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact({required this.label, required this.value});
  final String label, value;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: AppSpace.s12, vertical: 10),
    decoration: BoxDecoration(color: AppColors.chip, borderRadius: BorderRadius.circular(AppRadius.row)),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppText(label, style: AppType.caption, color: AppColors.muted),
        AppText(value, style: AppType.rowValue, maxLines: 1),
      ],
    ),
  );
}
