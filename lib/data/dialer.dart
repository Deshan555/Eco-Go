import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

/// Opens the phone's dialer with a number filled in; the citizen presses call. False when it cannot be
/// opened (a tablet, say). Override in tests.
final dialerProvider = Provider<Future<bool> Function(String number)>(
  (ref) => (number) async {
    try {
      return await launchUrl(Uri(scheme: 'tel', path: number.replaceAll(RegExp(r'[^0-9+]'), '')));
    } on Object catch (e) {
      debugPrint('Opening the dialer failed: $e');
      return false;
    }
  },
);
