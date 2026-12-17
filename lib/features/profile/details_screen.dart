import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/stores/stores.dart';
import '../../i18n/strings.dart';
import '../../theme/tokens.dart';
import '../../theme/type.dart';
import '../../ui/app_icon.dart';
import '../../ui/app_scaffold.dart';
import '../../ui/app_text.dart';

/// My details: read-only. The citizen cannot change their name, mobile number, NIC or email in the app.
class DetailsScreen extends ConsumerWidget {
  const DetailsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = ref.watch(profileProvider);
    final rows = [
      ('user', 'details.name', p.name),
      ('call', 'details.mobile', p.phone),
      ('idCard', 'details.nic', p.nic),
      ('mail', 'details.email', p.email),
    ];
    return AppScaffold(
      title: context.t('profile.row.details'),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(AppSpace.page, AppSpace.s8, AppSpace.page, AppSpace.s24),
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.s16, vertical: AppSpace.s6),
            decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(AppRadius.card)),
            child: Column(
              children: [
                for (final (icon, key, value) in rows)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: AppSpace.s10),
                    child: Row(
                      children: [
                        IconTile(icon),
                        const SizedBox(width: AppSpace.s12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              AppText(context.t(key), style: AppType.caption, color: AppColors.muted),
                              AppText(value.isEmpty ? '—' : value, style: AppType.rowTitle),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
