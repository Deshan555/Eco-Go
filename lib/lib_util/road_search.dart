/// Matching what a citizen types with the council's road names, which are short ("Church Rd",
/// "Muthuwella Mw"). "Church Road", "42 church rd, Colombo 15", "Malwatta" for "Malwaththa Rd" and a
/// ward's name all find their roads, and so does a small typing mistake.
library;

import 'dart:math' show min;

/// Long forms, as the road names write them.
const _short = {
  'road': 'rd', 'street': 'st', 'saint': 'st', 'lane': 'ln', 'mawatha': 'mw', 'mawata': 'mw', 'mawathe': 'mw', //
  'place': 'pl', 'junc': 'junction',
};

/// Say nothing about which road it is: left out when the whole text matches nothing.
const _kinds = {'rd', 'st', 'ln', 'mw', 'pl', 'no', 'colombo'};

/// The words of [text], each with its common spellings made one (th / t, dh / d, w / v, ee / i, doubled letters).
List<String> _words(String text) => [
  for (final w in text.toLowerCase().replaceAll(RegExp("['’]"), '').split(RegExp('[^a-z0-9]+')))
    if (w.isNotEmpty) _spell(_short[w] ?? w),
];

String _spell(String word) => word
    .replaceAll('th', 't')
    .replaceAll('dh', 'd')
    .replaceAll('w', 'v')
    .replaceAll('ee', 'i')
    .replaceAll('oo', 'u')
    .replaceAllMapped(RegExp(r'([a-z])\1+'), (m) => m[1]!);

/// The [roads] that [query] may mean, best first: every word typed starts or is inside a word of the
/// road's name or area. When none does, the house number, "Road" and "Colombo" are left out, and then
/// near spellings count too.
List<T> matchRoads<T>(
  String query,
  Iterable<T> roads, {
  required String Function(T) name,
  required String Function(T) area,
  int limit = 20,
}) {
  final typed = _words(query);
  if (typed.isEmpty) return const [];
  final all = [for (final r in roads) (road: r, name: _words(name(r)), area: _words(area(r)))];
  final telling = [
    for (final w in typed)
      if (!_kinds.contains(w) && !w.contains(RegExp('[0-9]'))) w,
  ];

  List<T> pass(List<String> words, {bool near = false}) {
    if (words.isEmpty) return const [];
    final found = <({T road, int score, int order})>[];
    for (final (i, r) in all.indexed) {
      var score = 0;
      for (final w in words) {
        final s = _score(w, r.name, r.area, near: near);
        if (s == null) {
          score = -1;
          break;
        }
        score += s;
      }
      if (score >= 0) found.add((road: r.road, score: score, order: i));
    }
    found.sort((a, b) => a.score != b.score ? a.score.compareTo(b.score) : a.order.compareTo(b.order));
    return [for (final f in found.take(limit)) f.road];
  }

  for (final search in [() => pass(typed), () => pass(telling), () => pass(telling, near: true)]) {
    final found = search();
    if (found.isNotEmpty) return found;
  }
  return const [];
}

/// How well [word] fits a road, 0 the best; null when it does not.
int? _score(String word, List<String> name, List<String> area, {required bool near}) {
  // Joined too, for initials: "kcc perera" is K.C.C. Perera Mw.
  if (name.first.startsWith(word) || (word.length > 1 && name.join().startsWith(word))) return 0;
  if (name.any((n) => n.startsWith(word))) return 1;
  if (word.length > 2 && (name.any((n) => n.contains(word)) || name.join().contains(word))) return 2;
  if (area.any((a) => a.startsWith(word))) return 3;
  if (near && word.length > 3) {
    final allowed = word.length > 6 ? 2 : 1;
    // Against the start of a longer word too, so a mistake is forgiven while still typing.
    bool close(String n) =>
        _distance(word, n) <= allowed ||
        (n.length > word.length && _distance(word, n.substring(0, word.length)) <= allowed);
    if (name.any(close)) return 4;
    if (area.any(close)) return 5;
  }
  return null;
}

/// Letters to add, drop, change or swap with the next one to get from [a] to [b].
int _distance(String a, String b) {
  var before = <int>[], row = [for (var j = 0; j <= b.length; j++) j];
  for (var i = 1; i <= a.length; i++) {
    final next = [i];
    for (var j = 1; j <= b.length; j++) {
      final same = a[i - 1] == b[j - 1];
      var best = [row[j - 1] + (same ? 0 : 1), row[j] + 1, next[j - 1] + 1].reduce(min);
      if (i > 1 && j > 1 && a[i - 1] == b[j - 2] && a[i - 2] == b[j - 1]) best = min(best, before[j - 2] + 1);
      next.add(best);
    }
    before = row;
    row = next;
  }
  return row.last;
}
