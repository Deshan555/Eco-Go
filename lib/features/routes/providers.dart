import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models.dart';
import '../../data/providers.dart';

/// One ward with its collection routes and the council roads not surveyed yet, both by name.
typedef WardRoutes = ({Ward ward, List<RouteSummary> routes, List<RouteSummary> unsurveyed});

/// Every ward with its roads, for the wards and routes page.
final wardDirectoryProvider = FutureProvider<List<WardRoutes>>((ref) async {
  final repo = ref.watch(routesRepositoryProvider);
  int byName(RouteSummary a, RouteSummary b) => a.name.toLowerCase().compareTo(b.name.toLowerCase());
  return [
    for (final ward in await repo.wards())
      (
        ward: ward,
        routes: [...await repo.routesInWard(ward.code)]..sort(byName),
        unsurveyed: [...await repo.unsurveyedInWard(ward.code)]..sort(byName),
      ),
  ];
});

/// The wards of [directory] whose name or code contains [query], with all their roads, and the
/// roads of other wards whose name contains it. An empty query keeps everything.
List<WardRoutes> filterDirectory(List<WardRoutes> directory, String query) {
  final q = query.trim().toLowerCase();
  if (q.isEmpty) return directory;
  bool hit(RouteSummary r) => r.name.toLowerCase().contains(q) || r.id.toLowerCase() == q;
  return [
    for (final w in directory)
      if (w.ward.name.toLowerCase().contains(q) || w.ward.code.toLowerCase() == q)
        w
      else if (w.routes.any(hit) || w.unsurveyed.any(hit))
        (ward: w.ward, routes: w.routes.where(hit).toList(), unsurveyed: w.unsurveyed.where(hit).toList()),
  ];
}

/// A route with its line and stops in [ward], and the names of the wards it runs through.
typedef RouteDetail = ({RouteSummary route, RouteGeometry? geometry, Ward ward, List<String> wardNames});

final routeDetailProvider = FutureProvider.autoDispose.family<RouteDetail?, (String ward, String id)>((ref, key) async {
  final repo = ref.watch(routesRepositoryProvider);
  final route = await repo.route(key.$2);
  final wards = await repo.wards();
  final ward = wards.where((w) => w.code == key.$1).firstOrNull;
  if (route == null || ward == null) return null;
  final names = {for (final w in wards) w.code: w.name};
  return (
    route: route,
    geometry: route.surveyed ? await repo.geometry(ward.code, route.id) : null,
    ward: ward,
    wardNames: [for (final code in route.wards) names[code] ?? code],
  );
});
