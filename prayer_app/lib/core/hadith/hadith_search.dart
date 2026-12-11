import '../quran/quran_search.dart' show QuranSearch;
import 'hadith.dart';

/// Full-text search over hadith titles, Persian and Arabic (HDT-02): an
/// in-memory inverted index of folded words (ي/ی, ك/ک, ة/ه, alef forms,
/// ZWNJ, no harakat). Built in slices with [addSlice] so the UI keeps its
/// frame rate (HDT-06); queries are word-prefix AND matches.
class HadithIndex {
  /// Items indexed per slice (HDT-06: ~200 per frame).
  static const sliceSize = 200;
  static const limit = 100;

  final List<Hadith> _docs = [];
  final Map<String, List<int>> _postings = {};
  final Set<String> _ids = {};

  int get length => _docs.length;

  /// Anything that isn't a Latin or Arabic-script letter or digit. A plain
  /// character class: Unicode property classes are ~100× slower here.
  static final _split = RegExp(
    '[^0-9a-z\u0621-\u064A\u0660-\u0669\u066E-\u06D3\u06D5'
    '\u06F0-\u06FF\u0750-\u077F]+',
  );

  /// Folded words of [s].
  static Iterable<String> words(String s) => QuranSearch.foldText(
    s.replaceAll('ۀ', 'ه'),
  ).split(_split).where((w) => w.isNotEmpty);

  /// Indexes [items] (skipping ids already in); returns how many were added.
  int addSlice(Iterable<Hadith> items) {
    var added = 0;
    for (final h in items) {
      if (!_ids.add(h.id)) continue;
      final doc = _docs.length;
      _docs.add(h);
      final seen = <String>{};
      for (final w in [
        ...words(h.title),
        ...words(h.persian),
        ...words(h.arabic),
      ]) {
        if (seen.add(w)) (_postings[w] ??= []).add(doc);
      }
      added++;
    }
    return added;
  }

  /// Replaces a doc with a richer copy (starter → pack) without re-indexing.
  void upgrade(Hadith h) {
    final i = _docs.indexWhere((d) => d.id == h.id);
    if (i >= 0) _docs[i] = h;
  }

  /// Hits for [query], titles first, then by id; at most [limit].
  ({List<Hadith> hits, int total}) search(String query) {
    final terms = words(query).toList();
    if (terms.isEmpty) return (hits: const [], total: 0);
    Set<int>? docs;
    for (var i = 0; i < terms.length; i++) {
      final t = terms[i];
      // Every word but the last must match whole; the last may be a prefix
      // (typing as you go).
      final match = <int>{};
      if (i == terms.length - 1) {
        for (final e in _postings.entries) {
          if (e.key.startsWith(t)) match.addAll(e.value);
        }
      } else {
        match.addAll(_postings[t] ?? const []);
      }
      docs = docs == null ? match : docs.intersection(match);
      if (docs.isEmpty) break;
    }
    final folded = QuranSearch.foldText(query.trim());
    final ranked = docs!.map((d) => _docs[d]).toList()
      ..sort((a, b) {
        final ta = QuranSearch.foldText(a.title).contains(folded) ? 0 : 1;
        final tb = QuranSearch.foldText(b.title).contains(folded) ? 0 : 1;
        if (ta != tb) return ta - tb;
        return a.id.compareTo(b.id);
      });
    return (hits: ranked.take(limit).toList(), total: ranked.length);
  }
}
