import 'package:flutter/services.dart' show TextInputAction;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../config/ward_colors.dart';
import '../../data/models.dart';
import '../../data/stores/stores.dart';
import '../../i18n/strings.dart';
import '../../lib_util/format.dart';
import '../../theme/tokens.dart';
import '../../theme/type.dart';
import '../../ui/app_chip.dart';
import '../../ui/app_icon.dart';
import '../../ui/app_input.dart';
import '../../ui/app_scaffold.dart';
import '../../ui/app_text.dart';
import '../../ui/controls.dart';
import '../../ui/pressable.dart';
import '../../ui/states.dart';
import 'providers.dart';

/// "Day", "Night" or "Day · Night" for a route's shifts; a route with none listed runs by day.
String shiftLine(BuildContext context, RouteSummary r) =>
    (r.shifts.isEmpty ? const [Shift.day] : r.shifts).map((s) => context.t('routes.shift.${s.name}')).join(' · ');

/// Every ward and its collection routes, searchable. The user's ward comes first and opens by
/// itself; a search opens every ward it finds something in.
class WardsScreen extends ConsumerStatefulWidget {
  const WardsScreen({super.key});
  @override
  ConsumerState<WardsScreen> createState() => _WardsScreenState();
}

class _WardsScreenState extends ConsumerState<WardsScreen> {
  String _query = '';
  Set<String>? _open; // codes of the wards opened by hand; starts with the user's ward

  @override
  Widget build(BuildContext context) {
    final directory = ref.watch(wardDirectoryProvider);
    final (myWard, myRoad) = ref.watch(profileProvider.select((p) => (p.wardCode, p.roadId)));
    final open = _open ??= {myWard};
    final all = directory.value ?? const <WardRoutes>[];
    final routeCount = {for (final w in all) ...w.routes.map((r) => r.id)}.length;
    // The user's ward first, then the rest as the council lists them.
    final shown = [
      for (final w in filterDirectory(all, _query))
        if (w.ward.code == myWard) w,
      for (final w in filterDirectory(all, _query))
        if (w.ward.code != myWard) w,
    ];
    final searching = _query.trim().isNotEmpty;

    return AppScaffold(
      title: context.t('routes.title'),
      subtitle: all.isEmpty ? null : context.t('routes.sub', {'wards': all.length, 'routes': routeCount}),
      action: CircleButton(
        onTap: () => context.push('/fleet'),
        label: context.t('profile.row.fleet'),
        child: const AppIcon('truck'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(AppSpace.page, AppSpace.s4, AppSpace.page, AppSpace.s12),
            child: AppInput(
              hint: context.t('routes.hint'),
              action: TextInputAction.search,
              prefix: AppIcon('search', size: AppSize.iconDense, color: AppColors.muted),
              onChanged: (v) => setState(() => _query = v),
            ),
          ),
          Expanded(
            child: switch (directory) {
              AsyncValue(hasValue: false, hasError: false) => ListView(
                padding: const EdgeInsets.symmetric(horizontal: AppSpace.page),
                children: [
                  for (var i = 0; i < 5; i++) ...[const Skeleton(height: 76), const SizedBox(height: AppSpace.cardGap)],
                ],
              ),
              _ when shown.isEmpty => Padding(
                padding: const EdgeInsets.all(AppSpace.page),
                child: AppText(
                  context.t('routes.none', {'query': _query.trim()}),
                  style: AppType.body,
                  color: AppColors.muted,
                  align: TextAlign.center,
                ),
              ),
              _ => ListView.separated(
                padding: const EdgeInsets.fromLTRB(AppSpace.page, 0, AppSpace.page, AppSpace.s24),
                itemCount: shown.length,
                separatorBuilder: (_, _) => const SizedBox(height: AppSpace.cardGap),
                itemBuilder: (context, i) {
                  final w = shown[i];
                  final code = w.ward.code;
                  return _WardCard(
                    entry: w,
                    mine: code == myWard,
                    myRoad: myRoad,
                    open: searching || open.contains(code),
                    onToggle: searching
                        ? null
                        : () => setState(() => open.contains(code) ? open.remove(code) : open.add(code)),
                  );
                },
              ),
            },
          ),
        ],
      ),
    );
  }
}

/// A ward: its name and how many roads it has, opening to a list of them.
class _WardCard extends StatelessWidget {
  const _WardCard({
    required this.entry,
    required this.mine,
    required this.myRoad,
    required this.open,
    required this.onToggle,
  });
  final WardRoutes entry;
  final bool mine, open;
  final String myRoad;
  final VoidCallback? onToggle; // null while searching: every ward found stays open

  @override
  Widget build(BuildContext context) {
    final (:ward, :routes, :unsurveyed) = entry;
    final counts = [
      context.t(routes.length == 1 ? 'routes.count.one' : 'routes.count', {'count': routes.length}),
      if (unsurveyed.isNotEmpty) context.t('routes.unsurveyed.count', {'count': unsurveyed.length}),
    ].join(' · ');
    final animate = !MediaQuery.disableAnimationsOf(context);
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(AppRadius.card)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Pressable(
            onTap: onToggle,
            semanticLabel: '${ward.name}, $counts',
            child: Padding(
              padding: const EdgeInsets.all(AppSpace.s14),
              child: Row(
                children: [
                  SizedBox.square(
                    dimension: AppSize.iconCircle,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: mine ? AppColors.accentSoft : AppColors.chip,
                        shape: BoxShape.circle,
                      ),
                      child: Center(
                        child: MediaQuery.withNoTextScaling(
                          child: AppText(ward.code, style: AppType.tag, color: AppColors.ink, maxLines: 1),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpace.s12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(child: AppText(ward.name, style: AppType.rowTitle, maxLines: 1)),
                            if (mine) ...[
                              const SizedBox(width: AppSpace.s8),
                              StatusChip(label: context.t('routes.yourWard'), tone: Tone.positive),
                            ],
                          ],
                        ),
                        AppText(counts, style: AppType.support, color: AppColors.muted),
                      ],
                    ),
                  ),
                  if (onToggle != null) ...[
                    const SizedBox(width: AppSpace.s8),
                    AnimatedRotation(
                      turns: open ? 0.5 : 0,
                      duration: animate ? AppMotion.base : Duration.zero,
                      child: AppIcon('down', size: AppSize.iconDense, color: AppColors.muted),
                    ),
                  ],
                ],
              ),
            ),
          ),
          AnimatedSize(
            duration: animate ? AppMotion.base : Duration.zero,
            curve: AppMotion.curve,
            alignment: Alignment.topCenter,
            child: !open
                ? const SizedBox(width: double.infinity)
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final r in routes) _RouteRow(route: r, wardCode: ward.code, mine: r.id == myRoad),
                      for (final r in unsurveyed) _RouteRow(route: r, wardCode: ward.code, mine: r.id == myRoad),
                      const SizedBox(height: AppSpace.s6),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

/// One road of a ward: its shift, stops and length, or that it has not been surveyed yet.
class _RouteRow extends StatelessWidget {
  const _RouteRow({required this.route, required this.wardCode, required this.mine});
  final RouteSummary route;
  final String wardCode;
  final bool mine;

  @override
  Widget build(BuildContext context) {
    final r = route;
    final detail = r.surveyed
        ? [
            shiftLine(context, r),
            context.t(r.stopCount == 1 ? 'routes.stops.one' : 'routes.stops', {'count': r.stopCount}),
            formatDistance(r.distanceM.toDouble()),
          ].join(' · ')
        : context.t('routes.notSurveyed');
    return Pressable(
      onTap: () => context.push('/profile/routes/${r.id}?ward=$wardCode'),
      semanticLabel: '${r.name}, $detail${mine ? ', ${context.t('routes.yourRoad')}' : ''}',
      child: Container(
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: AppColors.line)),
        ),
        padding: const EdgeInsets.fromLTRB(AppSpace.s14, AppSpace.s12, AppSpace.s10, AppSpace.s12),
        child: Row(
          children: [
            AppIcon(
              r.surveyed ? 'route' : 'pin',
              size: AppSize.iconDense,
              color: r.surveyed ? wardColor(wardCode) : AppColors.faint,
            ),
            const SizedBox(width: AppSpace.s12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AppText(
                    r.name,
                    style: AppType.rowValue,
                    color: r.surveyed ? AppColors.ink : AppColors.muted,
                    maxLines: 1,
                  ),
                  AppText(detail, style: AppType.caption, color: AppColors.muted, maxLines: 1),
                ],
              ),
            ),
            if (mine) ...[
              const SizedBox(width: AppSpace.s8),
              StatusChip(label: context.t('routes.yourRoad'), tone: Tone.accent),
            ],
            const SizedBox(width: AppSpace.s4),
            AppIcon('forward', size: 18, color: AppColors.faint),
          ],
        ),
      ),
    );
  }
}
