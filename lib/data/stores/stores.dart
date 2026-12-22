import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app_settings.dart';
import '../models.dart';
import '../providers.dart';

/// Demo user and service address. Key: profile.v1
class ProfileStore extends Notifier<Profile> {
  static const key = 'profile.v1';
  @override
  Profile build() {
    final saved = ref.watch(jsonStoreProvider).read(key);
    if (saved is Map<String, dynamic>) return Profile.fromJson(saved);
    return Profile.fromJson(ref.watch(configProvider).demo['user'] as Map<String, dynamic>);
  }

  void _save(Profile p) {
    state = p;
    ref.read(jsonStoreProvider).write(key, p.toJson());
  }

  /// Changing the address in use also changes the saved place it came from, so the place in use
  /// and the profile's address stay the same thing.
  void setAddress({required String wardCode, required String roadId}) =>
      _move(state.copyWith(wardCode: wardCode, roadId: roadId));

  /// Makes the saved place [a] the collection address in use. The address being left stays in My
  /// places: when it was never saved as a place, it is saved now, unnamed (shown as "Home").
  void useAddress(SavedAddress a) {
    final places = ref.read(addressesProvider.notifier);
    final leaving = !isInUse(a, state) && state.roadId.isNotEmpty;
    if (leaving && !ref.read(addressesProvider).any((x) => isInUse(x, state))) {
      places.put(
        SavedAddress(
          id: 'a${DateTime.now().microsecondsSinceEpoch}',
          label: '',
          address: '',
          houseNo: state.houseNo,
          wardCode: state.wardCode,
          roadId: state.roadId,
        ),
      );
    }
    _save(state.copyWith(wardCode: a.wardCode, roadId: a.roadId, houseNo: a.houseNo));
  }

  void _move(Profile next) {
    ref
        .read(addressesProvider.notifier)
        .moveInUse(
          from: (houseNo: state.houseNo, wardCode: state.wardCode, roadId: state.roadId),
          to: (houseNo: next.houseNo, wardCode: next.wardCode, roadId: next.roadId),
        );
    _save(next);
  }

  /// Becomes [p] (a sample citizen from demo.json), keeping this phone's language.
  void load(Profile p) => _save(p.copyWith(locale: state.locale));

  /// A new account: no house number left from whoever used this phone before. Its road is chosen next.
  void startAddress() => _save(state.copyWith(houseNo: ''));
  void setHouseNo(String houseNo) => _move(state.copyWith(houseNo: houseNo));
  void setLocale(String locale) => _save(state.copyWith(locale: locale));
  void setPicture(String? picture) => _save(state.withPicture(picture));
  void setIdentity({required String name, required String phone, String? email}) =>
      _save(state.withIdentity(name: name, phone: phone, email: email));
}

final profileProvider = NotifierProvider<ProfileStore, Profile>(ProfileStore.new);

/// Reminder toggles and options. Key: reminders.v1
class RemindersStore extends Notifier<ReminderSettings> {
  static const key = 'reminders.v1';
  @override
  ReminderSettings build() {
    final saved = ref.watch(jsonStoreProvider).read(key);
    final specs = ref.watch(configProvider).reminders;
    final defaults = ReminderSettings(
      on: {for (final s in specs) s.id: s.defaultOn},
      option: {
        for (final s in specs)
          if (s.defaultOption != null) s.id: s.defaultOption!,
      },
    );
    if (saved is! Map<String, dynamic>) return defaults;
    // What was saved wins; a reminder added since then (such as the live trip card) starts at its default.
    final s = ReminderSettings.fromJson(saved);
    return ReminderSettings(on: {...defaults.on, ...s.on}, option: {...defaults.option, ...s.option});
  }

  void save(ReminderSettings s) {
    state = s;
    ref.read(jsonStoreProvider).write(key, s.toJson());
  }
}

final remindersProvider = NotifierProvider<RemindersStore, ReminderSettings>(RemindersStore.new);

/// The user's reports, newest first. Key: reports.v1
class ReportsStore extends Notifier<List<Report>> {
  static const key = 'reports.v1';
  @override
  List<Report> build() {
    final saved = ref.watch(jsonStoreProvider).read(key);
    if (saved is List) return [for (final r in saved) Report.fromJson(r as Map<String, dynamic>)];
    return const [];
  }

  void _save(List<Report> list) {
    state = list;
    ref.read(jsonStoreProvider).write(key, [for (final r in list) r.toJson()]);
  }

  void seed(Report r) {
    if (ref.read(jsonStoreProvider).read(key) == null) _save([r]);
  }

  /// The next reference number, e.g. CMC-D1-24117.
  String nextRef() {
    final demo = ref.read(configProvider).demo;
    final prefix = demo['refPrefix'] as String;
    final seedRef = (demo['seedReport'] as Map<String, dynamic>)['ref'];
    final mine = state.where((r) => r.ref != seedRef).length;
    return '$prefix${(demo['firstReportNumber'] as int) + mine}';
  }

  void add(Report r) => _save([r, ...state]);
  void addAll(List<Report> rs) => _save([...rs, ...state]);
  void clear() => _save(const []);
}

final reportsProvider = NotifierProvider<ReportsStore, List<Report>>(ReportsStore.new);

/// Ids of alerts the user has read. Key: alerts.read.v1
class AlertReadStore extends Notifier<Set<String>?> {
  static const key = 'alerts.read.v1';
  @override
  Set<String>? build() {
    final saved = ref.watch(jsonStoreProvider).read(key);
    return saved is List ? saved.cast<String>().toSet() : null; // null = nothing saved yet, use seed flags
  }

  void markRead(Iterable<String> ids, {required Set<String> current}) {
    state = {...current, ...ids};
    ref.read(jsonStoreProvider).write(key, state!.toList());
  }
}

final alertReadProvider = NotifierProvider<AlertReadStore, Set<String>?>(AlertReadStore.new);

/// Alerts created on the device (report submitted, simulator events). Key: alerts.local.v1
class LocalAlertsStore extends Notifier<List<AlertItem>> {
  static const key = 'alerts.local.v1';
  @override
  List<AlertItem> build() {
    final saved = ref.watch(jsonStoreProvider).read(key);
    if (saved is List) return [for (final a in saved) AlertItem.fromJson(a as Map<String, dynamic>)];
    return const [];
  }

  void add(AlertItem a) {
    state = [a, ...state].take(30).toList();
    ref.read(jsonStoreProvider).write(key, [for (final x in state) x.toJson()]);
  }
}

final localAlertsProvider = NotifierProvider<LocalAlertsStore, List<AlertItem>>(LocalAlertsStore.new);

/// Whether someone is signed in, and the guided tour of the tabs: [toured] once this phone has been
/// through it (or skipped it), and [tourPending] while it is to be shown. It shows the first time
/// someone with an account, or the demo, reaches the tabs, and again when "App tour" in Help is
/// chosen. A new account first chooses its collection address ([addressPending]). [introSeen]: the
/// onboarding, which opens the app after a fresh install, has been seen or skipped. Key: session.v1
class Session {
  const Session({
    this.signedIn = false,
    this.tourPending = false,
    this.toured = false,
    this.addressPending = false,
    this.introSeen = false,
  });
  final bool signedIn, tourPending, toured, addressPending, introSeen;

  Session copyWith({bool? signedIn, bool? tourPending, bool? toured, bool? addressPending, bool? introSeen}) => Session(
    signedIn: signedIn ?? this.signedIn,
    tourPending: tourPending ?? this.tourPending,
    toured: toured ?? this.toured,
    addressPending: addressPending ?? this.addressPending,
    introSeen: introSeen ?? this.introSeen,
  );
}

class SessionStore extends Notifier<Session> {
  static const key = 'session.v1';
  @override
  Session build() {
    final saved = ref.watch(jsonStoreProvider).read(key);
    if (saved is! Map<String, dynamic>) return const Session();
    final signedIn = saved['signedIn'] == true, toured = saved['toured'] == true;
    return Session(
      signedIn: signedIn,
      toured: toured,
      // Someone signed in before the tour existed has not seen it: it shows on their next visit.
      tourPending: saved['tourPending'] == true || (signedIn && !toured),
      addressPending: signedIn && saved['addressPending'] == true,
      // Saved before this was kept: the app has been used here, so it is not a fresh install.
      introSeen: saved['introSeen'] != false,
    );
  }

  void _save(Session s) {
    state = s;
    ref.read(jsonStoreProvider).write(key, {
      'signedIn': s.signedIn,
      'tourPending': s.tourPending,
      'toured': s.toured,
      'addressPending': s.addressPending,
      'introSeen': s.introSeen,
    });
  }

  /// The tour of the tabs follows unless this phone has seen it already; [tour] shows it anyway.
  void signIn({bool tour = false}) => _save(state.copyWith(signedIn: true, tourPending: tour || !state.toured));

  /// The onboarding was finished or skipped: it does not open the app again on this phone.
  void finishIntro() => _save(state.copyWith(introSeen: true));

  /// A new account: signed in, with its collection address to choose. The onboarding has shown what the
  /// app does, so the tour of the tabs does not follow by itself; "App tour" in Help shows it.
  void signUp() => _save(state.copyWith(signedIn: true, tourPending: false, toured: true, addressPending: true));
  void signOut() => _save(Session(toured: state.toured, introSeen: state.introSeen));

  /// The new account's collection address is chosen: the tour can start.
  void addressChosen() {
    if (state.addressPending) _save(state.copyWith(addressPending: false));
  }

  void startTour() => _save(state.copyWith(tourPending: true));
  void finishTour() => _save(state.copyWith(tourPending: false, toured: true));
}

final sessionProvider = NotifierProvider<SessionStore, Session>(SessionStore.new);

/// Appearance and accessibility choices. Key: settings.v1
class SettingsStore extends Notifier<AppSettings> {
  static const key = 'settings.v1';
  @override
  AppSettings build() {
    final saved = ref.watch(jsonStoreProvider).read(key);
    return saved is Map<String, dynamic> ? AppSettings.fromJson(saved) : const AppSettings();
  }

  void set(AppSettings s) {
    state = s;
    ref.read(jsonStoreProvider).write(key, s.toJson());
  }
}

final settingsProvider = NotifierProvider<SettingsStore, AppSettings>(SettingsStore.new);

/// Places the citizen saved, oldest first, shown as "My places" on Home. Separate from the
/// collection address, which is the profile's. Key: addresses.v1
class AddressesStore extends Notifier<List<SavedAddress>> {
  static const key = 'addresses.v1';
  static const max = 10;
  @override
  List<SavedAddress> build() {
    final saved = ref.watch(jsonStoreProvider).read(key);
    if (saved is List) return [for (final a in saved) SavedAddress.fromJson(a as Map<String, dynamic>)];
    return const [];
  }

  void _save(List<SavedAddress> list) {
    state = list;
    ref.read(jsonStoreProvider).write(key, [for (final a in list) a.toJson()]);
  }

  /// Adds [a], or replaces the saved address with the same id.
  void put(SavedAddress a) => _save(
    state.any((x) => x.id == a.id) ? [for (final x in state) x.id == a.id ? a : x] : [...state, a].take(max).toList(),
  );

  void remove(String id) => _save([
    for (final x in state)
      if (x.id != id) x,
  ]);

  /// The place at [from] (the address in use) now points at [to].
  void moveInUse({required PlaceAt from, required PlaceAt to}) {
    if (from == to || !state.any((a) => a.isAt(houseNo: from.houseNo, wardCode: from.wardCode, roadId: from.roadId))) {
      return;
    }
    _save([
      for (final a in state)
        a.isAt(houseNo: from.houseNo, wardCode: from.wardCode, roadId: from.roadId)
            ? a.moveTo(houseNo: to.houseNo, wardCode: to.wardCode, roadId: to.roadId)
            : a,
    ]);
  }
}

typedef PlaceAt = ({String houseNo, String wardCode, String roadId});

final addressesProvider = NotifierProvider<AddressesStore, List<SavedAddress>>(AddressesStore.new);

/// Whether [a] is the collection address in use.
bool isInUse(SavedAddress a, Profile p) => a.isAt(houseNo: p.houseNo, wardCode: p.wardCode, roadId: p.roadId);

/// "My places": the address in use first, then the other saved places, oldest first. When the
/// address in use was never saved (set in Profile, or a sample profile) it still leads, unnamed,
/// with the id [SavedAddress.currentId].
final placesProvider = Provider<List<SavedAddress>>((ref) {
  final saved = ref.watch(addressesProvider);
  final p = ref.watch(profileProvider);
  final inUse = saved.where((a) => isInUse(a, p)).firstOrNull;
  return [
    if (inUse != null)
      inUse
    else if (p.roadId.isNotEmpty)
      SavedAddress(
        id: SavedAddress.currentId,
        label: '',
        address: '',
        houseNo: p.houseNo,
        wardCode: p.wardCode,
        roadId: p.roadId,
      ),
    for (final a in saved)
      if (a != inUse) a,
  ];
});

/// Road and ward names for the places' lines ("42 Church Rd · Mattakkuliya").
final placeNamesProvider = FutureProvider<({Map<String, String> roads, Map<String, String> wards})>((ref) async {
  final repo = ref.watch(routesRepositoryProvider);
  final ids = {
    for (final a in ref.watch(placesProvider))
      if (a.hasRoad) a.roadId,
  };
  return (
    roads: {for (final id in ids) id: (await repo.route(id))?.name ?? ''},
    wards: {for (final w in await repo.wards()) w.code: w.name},
  );
});

/// What the citizen did when the truck reached their address on one day.
class Handover {
  const Handover({required this.date, this.prompted = false, this.done = false, this.photos = const [], this.at});
  final String date; // yyyy-MM-dd
  final bool prompted; // the sheet has opened on its own once
  final bool done; // the citizen slid to confirm
  final List<String> photos; // file paths on this phone
  final DateTime? at;

  Map<String, dynamic> toJson() => {
    'date': date,
    'prompted': prompted,
    'done': done,
    'photos': photos,
    'at': at?.toIso8601String(),
  };
  factory Handover.fromJson(Map<String, dynamic> j) => Handover(
    date: j['date'] as String,
    prompted: j['prompted'] as bool? ?? false,
    done: j['done'] as bool? ?? false,
    photos: [for (final p in j['photos'] as List? ?? const []) p as String],
    at: j['at'] == null ? null : DateTime.tryParse(j['at'] as String),
  );
}

/// The latest hand-over (only one day is kept). Key: handover.v1
class HandoverStore extends Notifier<Handover?> {
  static const key = 'handover.v1';
  @override
  Handover? build() {
    final saved = ref.watch(jsonStoreProvider).read(key);
    return saved is Map<String, dynamic> ? Handover.fromJson(saved) : null;
  }

  /// The record for [date], or an empty one.
  Handover forDay(String date) => state?.date == date ? state! : Handover(date: date);

  void _save(Handover h) {
    state = h;
    ref.read(jsonStoreProvider).write(key, h.toJson());
  }

  void markPrompted(String date) {
    final h = forDay(date);
    _save(Handover(date: date, prompted: true, done: h.done, photos: h.photos, at: h.at));
  }

  void markDone(String date, {required List<String> photos, required DateTime at}) =>
      _save(Handover(date: date, prompted: true, done: true, photos: photos, at: at));
}

final handoverProvider = NotifierProvider<HandoverStore, Handover?>(HandoverStore.new);
