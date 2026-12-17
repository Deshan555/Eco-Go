import '../../config/app_config.dart';
import '../../data/models.dart';
import '../../i18n/strings.dart';

String _optionLabel(ReminderSpec spec, ReminderSettings s, Strings t) {
  final o = spec.options.where((o) => o.id == s.option[spec.id]).firstOrNull;
  return o == null ? '' : t.t(o.labelKey);
}

/// "Evening before, 8:00 PM · 10 min before · Passed"
String remindersSummary(List<ReminderSpec> specs, ReminderSettings s, Strings t) {
  final parts = [
    for (final spec in specs)
      if (s.isOn(spec.id)) t.t('rem.${spec.id}.summary', {'option': _optionLabel(spec, s, t)}),
  ];
  return parts.isEmpty ? t.t('rem.off') : parts.join(' · ');
}

/// The label of the chosen option for one reminder, e.g. "8:00 PM".
String reminderOption(List<ReminderSpec> specs, ReminderSettings s, String id, Strings t) {
  final spec = specs.where((x) => x.id == id).firstOrNull;
  return spec == null ? '' : _optionLabel(spec, s, t);
}
