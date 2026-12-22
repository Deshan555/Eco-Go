import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/providers.dart';
import '../../../data/speaker.dart';
import '../../../i18n/strings.dart';
import '../../../ui/app_button.dart';
import '../../../ui/toast.dart';
import '../providers.dart';
import '../simple_words.dart';

/// Reads today's collection aloud in the app's language; pressed again, it stops.
class ReadAloudButton extends ConsumerWidget {
  const ReadAloudButton({super.key, this.variant = ButtonVariant.quiet});
  final ButtonVariant variant;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reading = ref.watch(readAloudProvider);
    return AppButton(
      label: context.t(reading ? 'simple.read.stop' : 'simple.read'),
      icon: reading ? 'stop' : 'volume',
      variant: variant,
      height: 64,
      onTap: () async {
        final s = ref.read(collectionStatusProvider).value;
        if (s == null) return;
        final toast = ToastHost.of(context), t = Strings.instance;
        final words = simpleWords(s, ref.read(tripSetupProvider).value, ref.read(nextCollectionProvider).value, t);
        final ok = await ref.read(readAloudProvider.notifier).toggle(spoken(words, t), t.locale);
        if (!ok) toast.show(t.t('simple.read.none'));
      },
    );
  }
}
