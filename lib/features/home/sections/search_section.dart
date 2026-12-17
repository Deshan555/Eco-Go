import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../i18n/strings.dart';
import '../../../theme/tokens.dart';
import '../../../theme/type.dart';
import '../../../ui/app_icon.dart';
import '../../../ui/app_text.dart';
import '../../../ui/pressable.dart';
import '../providers.dart';

/// The search bar under Home's header: the current collection address ("Find your road" as a
/// placeholder when there is none) and a round search button.
/// It looks like an input but is one button: tapping anywhere on it opens the road search
/// that sets the collection address.
class SearchSection extends ConsumerWidget {
  const SearchSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final address = ref.watch(addressLineProvider);
    final title = context.t('home.search.title');
    return Pressable(
      onTap: () => context.push('/profile/address'),
      semanticLabel: address.isEmpty ? title : '$title, $address',
      child: Container(
        padding: const EdgeInsets.fromLTRB(AppSpace.s20, AppSpace.s6, AppSpace.s6, AppSpace.s6),
        decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(AppRadius.pill)),
        child: Row(
          children: [
            Expanded(
              child: ExcludeSemantics(
                // The collection address when one is set; the placeholder otherwise.
                child: AppText(
                  address.isEmpty ? title : address,
                  style: AppType.body,
                  color: address.isEmpty ? AppColors.muted : AppColors.ink,
                  maxLines: 1,
                ),
              ),
            ),
            const SizedBox(width: AppSpace.s12),
            Container(
              width: 46,
              height: 46,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: AppColors.ink, shape: BoxShape.circle),
              child: AppIcon('search', size: 20, color: AppColors.onInk),
            ),
          ],
        ),
      ),
    );
  }
}
