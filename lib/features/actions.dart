import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import '../config/home_states.dart';
import 'reminders/reminders_sheet.dart';

/// The one place where named actions from config become navigation.
void runAction(BuildContext context, AppAction action) {
  switch (action) {
    case AppAction.openReminders:
      showRemindersSheet(context);
    case AppAction.goSchedule:
      context.go('/schedule');
    case AppAction.goTrack:
      context.go('/track');
    case AppAction.goReport:
      context.go('/report');
    case AppAction.startMissedReport:
      context.push('/report/new?topic=missed');
  }
}

/// Screens that open over the current one; every other path is a tab and replaces the stack.
const pushedPaths = {'/alerts'};

/// Opens a path named in data (an alert's target): pushed screens are pushed, tabs are switched to.
void openPath(BuildContext context, String path) => pushedPaths.contains(path) ? context.push(path) : context.go(path);

AppAction? actionByName(String? name) => AppAction.values.where((a) => a.name == name).firstOrNull;
