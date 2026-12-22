import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/stores/stores.dart';
import '../../i18n/strings.dart';
import '../../theme/tokens.dart';
import '../../theme/type.dart';
import '../../ui/app_card.dart';
import '../../ui/app_icon.dart';
import '../../ui/app_scaffold.dart';
import '../../ui/app_text.dart';
import '../../ui/setting_row.dart';

/// Simple mode: one switch, and what it changes.
class SimpleModeScreen extends ConsumerWidget {
  const SimpleModeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    return AppScaffold(
      title: context.t('simple.title'),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(AppSpace.page, 0, AppSpace.page, AppSpace.s24),
        children: [
          // The picture fills its card edge to edge; it brings its own background.
          ExcludeSemantics(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.card),
              child: AspectRatio(
                aspectRatio: 16 / 9,
                child: Image.asset('assets/images/simple_mode.webp', fit: BoxFit.cover),
              ),
            ),
          ),
          const SizedBox(height: AppSpace.cardGap),
          SettingsCard(
            children: [
              SettingRow(
                icon: 'accessibility',
                title: context.t('simple.switch'),
                subtitle: context.t('simple.switch.sub'),
                on: settings.simpleMode,
                onTap: () =>
                    ref.read(settingsProvider.notifier).set(settings.copyWith(simpleMode: !settings.simpleMode)),
              ),
            ],
          ),
          const SizedBox(height: AppSpace.sectionTop),
          SectionLabel(context.t('simple.about')),
          const SizedBox(height: AppSpace.sectionBottom),
          for (final (icon, key) in const [
            ('home', 'simple.about.home'),
            ('type', 'simple.about.text'),
            ('volume', 'simple.about.help'),
            ('check', 'simple.about.same'),
          ])
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.s4, vertical: AppSpace.s8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AppIcon(icon),
                  const SizedBox(width: AppSpace.s14),
                  Expanded(child: AppText(context.t(key), style: AppType.body)),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
