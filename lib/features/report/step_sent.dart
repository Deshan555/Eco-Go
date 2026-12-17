import 'package:flutter/widgets.dart';

import '../../config/app_config.dart';
import '../../data/models.dart';
import '../../i18n/strings.dart';
import '../../lib_util/format.dart';
import '../../theme/tokens.dart';
import '../../theme/type.dart';
import '../../ui/app_card.dart';
import '../../ui/app_icon.dart';
import '../../ui/app_text.dart';
import '../../widgets/cards.dart';
import '../../ui/motion.dart';

/// Step 3: the reference number and what happens next.
class StepSent extends StatelessWidget {
  const StepSent({super.key, required this.report, required this.steps});
  final Report report;
  final List<OptionSpec> steps;

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.fromLTRB(AppSpace.page, AppSpace.s8, AppSpace.page, AppSpace.s24),
    children: [
      Semantics(
        liveRegion: true,
        child: AppCard.hero(
          child: Row(
            children: [
              PopIn(
                child: Container(
                  width: AppSize.iconCircle,
                  height: AppSize.iconCircle,
                  alignment: Alignment.center,
                  decoration: const BoxDecoration(color: AppColors.heroGlass, shape: BoxShape.circle),
                  child: const AppIcon('check', size: AppSize.iconAlone, color: AppColors.leaf),
                ),
              ),
              const SizedBox(width: AppSpace.s14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AppText(context.t('report.ref'), style: AppType.support, color: AppColors.onHero),
                    AppText(report.ref, style: AppType.sheetTitle, color: AppColors.onHero),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      const SizedBox(height: AppSpace.s20),
      StatusTimeline(
        steps: steps,
        doneCount: report.status + 1,
        firstSub: context.t('report.sentAt', {'time': formatTime(report.createdAt)}),
      ),
    ],
  );
}
