import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../theme/tokens.dart' show AppLook;

/// What the live trip card on the lock screen and in the notification shade shows: Track's trip card,
/// as text the app has already translated. Where the truck is now and the citizen's address, the four
/// [steps] with [reached] of them done (0 hides them), when it arrives and which truck.
@immutable
class LiveTripCard {
  const LiveTripCard({
    required this.title,
    required this.detail,
    required this.fromLabel,
    required this.fromRoad,
    required this.fromSub,
    required this.toLabel,
    required this.toRoad,
    required this.toSub,
    required this.steps,
    required this.reached,
    required this.whenLabel,
    required this.when,
    required this.truckLine,
    required this.channelName,
    required this.channelDescription,
    this.stale = false,
    this.ongoing = true,
    this.route = '/track',
    this.timeout = const Duration(minutes: 15),
  });

  final String title; // the plain title, where the card itself isn't drawn: "~9 min · Recyclables"
  final String detail; // the plain text: "Now on Crow Island 2nd Ln, 2 roads away. Expected at 9:51 PM."
  final String fromLabel, fromRoad, fromSub; // "Truck now", "St. Mary's Ln", "Mattakkuliya"
  final String toLabel, toRoad, toSub; // "Your address", "Church Rd", "42 Church Rd"
  final List<String> steps; // On route, Near you, Here, Completed
  final int reached;
  final String whenLabel, when; // "Estimated arrival", "1:05 PM"
  final String truckLine; // "Organic waste truck · Carekleen"
  final String channelName, channelDescription; // the notification channel, as the phone's settings list it
  final bool stale; // no fresh position: the truck is drawn grey
  final bool ongoing; // false once the truck has been: the card can be swiped away
  final String route; // opened when the card is tapped
  final Duration timeout; // the card goes by itself if no update comes (the app was closed)

  Map<String, Object?> toMap() => {
    'title': title,
    'detail': detail,
    'fromLabel': fromLabel,
    'fromRoad': fromRoad,
    'fromSub': fromSub,
    'toLabel': toLabel,
    'toRoad': toRoad,
    'toSub': toSub,
    'steps': steps,
    'reached': reached,
    'whenLabel': whenLabel,
    'when': when,
    'truckLine': truckLine,
    'channelName': channelName,
    'channelDescription': channelDescription,
    'stale': stale,
    'ongoing': ongoing,
    'route': route,
    'timeoutMs': timeout.inMilliseconds,
  };
}

/// Shows and clears the live trip card. On Android it is a notification drawn by the system from
/// the app's layouts (android/.../LiveTripNotifications.kt); elsewhere nothing happens.
abstract interface class LiveTripNotifier {
  Future<void> show(LiveTripCard card);
  Future<void> clear();

  /// [go] opens a route in the app when the card is tapped, also when the tap started the app.
  void onOpen(void Function(String route) go);
}

class NoopLiveTripNotifier implements LiveTripNotifier {
  const NoopLiveTripNotifier();
  @override
  Future<void> show(LiveTripCard card) async {}
  @override
  Future<void> clear() async {}
  @override
  void onOpen(void Function(String route) go) {}
}

class AndroidLiveTripNotifier implements LiveTripNotifier {
  static const _channel = MethodChannel('cmc/live_trip');
  String? _last; // what the card shows now: an update only goes out when it changes

  @override
  Future<void> show(LiveTripCard card) async {
    // With the font the app draws in, so the card's text matches it (NotifText.kt).
    final m = {...card.toMap(), 'font': AppLook.fontFamily};
    final key = m.toString();
    if (key == _last) return;
    _last = key;
    try {
      await _channel.invokeMethod<void>('show', m);
    } on Object catch (e) {
      debugPrint('Live trip card failed: $e');
    }
  }

  @override
  Future<void> clear() async {
    if (_last == null) return;
    _last = null;
    try {
      await _channel.invokeMethod<void>('clear');
    } on Object catch (e) {
      debugPrint('Clearing the live trip card failed: $e');
    }
  }

  @override
  void onOpen(void Function(String route) go) {
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'open' && call.arguments is String) go(call.arguments as String);
    });
    // A tap on the card that started the app: its route waits on the Android side until asked for.
    _channel
        .invokeMethod<String>('takeRoute')
        .then((route) {
          if (route != null && route.isNotEmpty) go(route);
        })
        .catchError((Object e) => debugPrint('Reading the card route failed: $e'));
  }
}

final liveTripNotifierProvider = Provider<LiveTripNotifier>((ref) => const NoopLiveTripNotifier());
