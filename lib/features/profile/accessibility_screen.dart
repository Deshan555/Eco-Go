import 'package:flutter/material.dart' show Slider, SliderTheme, SliderThemeData, RoundSliderThumbShape;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/app_settings.dart';
import '../../data/stores/stores.dart';
import '../../i18n/strings.dart';
import '../../theme/tokens.dart';
import '../../theme/type.dart';
import '../../ui/app_card.dart';
import '../../ui/app_scaffold.dart';
import '../../ui/app_text.dart';
import '../../ui/setting_row.dart';

/// Accessibility: every option applies to the whole app at once, is saved on the phone,
/// and is added on top of the phone's own accessibility settings.
class AccessibilityScreen extends ConsumerWidget {
  const AccessibilityScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(settingsProvider);
    void set(AppSettings next) => ref.read(settingsProvider.notifier).set(next);

    Widget toggle(String icon, String key, bool on, AppSettings Function(bool) change) => SettingRow(
      icon: icon,
      title: context.t('access.$key'),
      subtitle: context.t('access.$key.sub'),
      on: on,
      onTap: () => set(change(!on)),
    );

    List<Widget> section(String titleKey) => [
      const SizedBox(height: AppSpace.sectionTop),
      SectionLabel(context.t(titleKey)),
      const SizedBox(height: AppSpace.sectionBottom),
    ];

    return AppScaffold(
      title: context.t('access.title'),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(AppSpace.page, 0, AppSpace.page, AppSpace.s24),
        children: [
          ...section('access.text').skip(1),
          _TextSizeCard(
            scale: s.textScale,
            onChanged: (v) => set(s.copyWith(textScale: v)),
          ),
          const SizedBox(height: AppSpace.cardGap),
          SettingsCard(
            children: [
              toggle('bold', 'bold', s.boldText, (v) => s.copyWith(boldText: v)),
              toggle('letterText', 'spacing', s.wideSpacing, (v) => s.copyWith(wideSpacing: v)),
            ],
          ),
          ...section('access.display'),
          SettingsCard(
            children: [
              toggle('contrast', 'contrast', s.highContrast, (v) => s.copyWith(highContrast: v)),
              toggle('wind', 'motion', s.reduceMotion, (v) => s.copyWith(reduceMotion: v)),
            ],
          ),
          ...section('access.touch'),
          SettingsCard(
            children: [
              toggle('panelBottom', 'navLabels', s.navLabels, (v) => s.copyWith(navLabels: v)),
              toggle('bellRing', 'longToasts', s.longToasts, (v) => s.copyWith(longToasts: v)),
              toggle('vibrate', 'haptics', s.haptics, (v) => s.copyWith(haptics: v)),
            ],
          ),
        ],
      ),
    );
  }
}

/// Text size: five stops. While the thumb is dragged only the sample and the percentage change;
/// the app's text size changes when the thumb is released.
class _TextSizeCard extends StatefulWidget {
  const _TextSizeCard({required this.scale, required this.onChanged});
  final double scale;
  final ValueChanged<double> onChanged;

  @override
  State<_TextSizeCard> createState() => _TextSizeCardState();
}

class _TextSizeCardState extends State<_TextSizeCard> {
  static const _stops = AppSettings.textScales;
  late int _index = _stops.indexOf(widget.scale).clamp(0, _stops.length - 1);

  @override
  void didUpdateWidget(_TextSizeCard old) {
    super.didUpdateWidget(old);
    if (old.scale != widget.scale) _index = _stops.indexOf(widget.scale).clamp(0, _stops.length - 1);
  }

  String _percent(int i) => '${(_stops[i] * 100).round()}%';

  @override
  Widget build(BuildContext context) {
    // The sample shows the chosen size itself, whatever the app's current text size is.
    final system = MediaQuery.textScalerOf(context).scale(100) / 100 / widget.scale;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: AppText(context.t('access.size'), style: AppType.rowTitle)),
              AppText(_percent(_index), style: AppType.rowTitleLive),
            ],
          ),
          AppText(context.t('access.size.sub'), style: AppType.caption, color: AppColors.muted),
          const SizedBox(height: AppSpace.s12),
          // ignore: avoid_unnecessary_containers
          Container(
            height: 76,
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.s14),
            alignment: Alignment.centerLeft,
            decoration: BoxDecoration(color: AppColors.chip, borderRadius: BorderRadius.circular(18)),
            child: MediaQuery.withNoTextScaling(
              child: Text(
                context.t('access.size.sample'),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppType.rowTitle.copyWith(
                  fontSize: 15 * system * _stops[_index],
                  height: 1.3,
                  fontWeight: FontWeight.w400,
                  color: AppColors.ink,
                ),
              ),
            ),
          ),
          const SizedBox(height: AppSpace.s6),
          MediaQuery.withNoTextScaling(
            child: Column(
              children: [
                Row(
                  children: [
                    Text(
                      'A',
                      style: AppType.support.copyWith(fontWeight: FontWeight.w500, color: AppColors.muted),
                    ),
                    Expanded(
                      child: SliderTheme(
                        data: SliderThemeData(
                          trackHeight: 6,
                          activeTrackColor: AppColors.ink,
                          inactiveTrackColor: AppColors.line,
                          thumbColor: AppColors.ink,
                          overlayColor: AppColors.chip,
                          activeTickMarkColor: AppColors.onInk,
                          inactiveTickMarkColor: AppColors.muted,
                          valueIndicatorColor: AppColors.ink,
                          valueIndicatorTextStyle: AppType.tag.copyWith(color: AppColors.onInk),
                          thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 10),
                        ),
                        child: Slider(
                          value: _index.toDouble(),
                          max: (_stops.length - 1).toDouble(),
                          divisions: _stops.length - 1,
                          label: _percent(_index),
                          semanticFormatterCallback: (v) => _percent(v.round()),
                          onChanged: (v) => setState(() => _index = v.round()),
                          onChangeEnd: (v) => widget.onChanged(_stops[v.round()]),
                        ),
                      ),
                    ),
                    Text(
                      'A',
                      style: AppType.sheetTitle.copyWith(fontWeight: FontWeight.w500, color: AppColors.muted),
                    ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpace.s20),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      for (var i = 0; i < _stops.length; i++)
                        Text(
                          _percent(i),
                          style: AppType.tag.copyWith(
                            color: i == _index ? AppColors.ink : AppColors.muted,
                            fontWeight: i == _index ? FontWeight.w600 : FontWeight.w400,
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
