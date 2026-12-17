import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/providers.dart';

/// Counts down to [until], rebuilding once a second with the minutes and seconds left (never below zero).
class EtaCountdown extends ConsumerStatefulWidget {
  const EtaCountdown({super.key, required this.until, required this.builder});
  final DateTime until;
  final Widget Function(BuildContext context, int minutes, int seconds) builder;

  @override
  ConsumerState<EtaCountdown> createState() => _EtaCountdownState();
}

class _EtaCountdownState extends ConsumerState<EtaCountdown> {
  late final Timer _timer = Timer.periodic(const Duration(seconds: 1), (_) => setState(() {}));

  @override
  void initState() {
    super.initState();
    _timer; // start ticking
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final left = widget.until.difference(ref.watch(clockProvider)()).inSeconds;
    final s = left < 0 ? 0 : left;
    return widget.builder(context, s ~/ 60, s % 60);
  }
}
