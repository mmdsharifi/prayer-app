import 'quran.dart';

/// One ayah found by its words, in the Arabic or in the translation.
class AyahHit {
  final AyahRef ref;
  final bool inTranslation;
  const AyahHit(this.ref, {this.inTranslation = false});
}

/// Everything the Quran index search found (QRN-01).
class QuranSearchResult {
  /// A typed address such as «2:255».
  final AyahRef? ayah;
  final List<SurahInfo> surahs;
  final List<int> juz;
  final List<int> pages;

  /// The first [QuranSearch.limit] ayah hits, and how many there are in all.
  final List<AyahHit> ayahs;
  final int ayahTotal;

  const QuranSearchResult({
    this.ayah,
    this.surahs = const [],
    this.juz = const [],
    this.pages = const [],
    this.ayahs = const [],
    this.ayahTotal = 0,
  });

  bool get isEmpty =>
      ayah == null &&
      surahs.isEmpty &&
      juz.isEmpty &&
      pages.isEmpty &&
      ayahs.isEmpty;
}

/// Search over surah names and numbers, juz, pages, ayah addresses and the
/// words of the Arabic text and the chosen translation.
///
/// Build once per text/translation pair: it folds every ayah up front.
class QuranSearch {
  static const limit = 50;

  /// Words shorter than this aren't searched in the text (too many hits).
  static const minWords = 2;

  final QuranMeta meta;
  final QuranText? _text;
  final PackContent? _translationPack;
  final List<AyahRef> _refs = [];
  final List<String> _arabic = [];
  final List<String> _translation = [];
  bool _folded = false;

  QuranSearch(this.meta, {QuranText? text, PackContent? translation})
    : _text = text,
      _translationPack = translation;

  /// Folds every ayah on the first word search.
  void _fold() {
    if (_folded) return;
    _folded = true;
    final text = _text;
    if (text == null) return;
    final tr = _translationPack;
    for (final s in meta.surahs) {
      for (var a = 1; a <= s.ayahCount; a++) {
        final r = AyahRef(s.number, a);
        _refs.add(r);
        _arabic.add(foldText(text.ayah(r)));
        if (tr != null) _translation.add(foldText(tr.text(r)));
      }
    }
  }

  static final _num = r'([0-9۰-۹٠-٩]+)';
  static final _ref = RegExp('^$_num\\s*[:：/.]\\s*$_num\$');
  static final _juz = RegExp('^(?:جزء|جزو|جز|juz)\\s*$_num\$');
  static final _page = RegExp('^(?:صفحه|صفحة|ص|page|p)\\s*$_num\$');

  QuranSearchResult search(String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return QuranSearchResult(surahs: meta.surahs);

    final ref = _ref.firstMatch(q);
    if (ref != null) {
      final r = AyahRef(_int(ref.group(1)!), _int(ref.group(2)!));
      return QuranSearchResult(ayah: meta.isValid(r) ? r : null);
    }
    final juz = _juz.firstMatch(q);
    if (juz != null) {
      final n = _int(juz.group(1)!);
      return QuranSearchResult(juz: [if (n >= 1 && n <= 30) n]);
    }
    final page = _page.firstMatch(q);
    if (page != null) {
      final n = _int(page.group(1)!);
      return QuranSearchResult(
        pages: [if (n >= 1 && n <= meta.pageStarts.length) n],
      );
    }
    final n = int.tryParse(latinDigits(q));
    if (n != null) {
      return QuranSearchResult(
        surahs: meta.search(q),
        juz: [if (n >= 1 && n <= meta.juzStarts.length) n],
        pages: [if (n >= 1 && n <= meta.pageStarts.length) n],
      );
    }

    final name = q.replaceFirst(RegExp(r'^(?:سوره|سورة|سورهٔ)\s+'), '');
    final words = foldText(q);
    final hits = <AyahHit>[];
    var total = 0;
    if (words.replaceAll(' ', '').length >= minWords) {
      _fold();
      for (var i = 0; i < _refs.length; i++) {
        final inArabic = _arabic[i].contains(words);
        final inTranslation =
            !inArabic &&
            _translation.isNotEmpty &&
            _translation[i].contains(words);
        if (!inArabic && !inTranslation) continue;
        total++;
        if (hits.length < limit) {
          hits.add(AyahHit(_refs[i], inTranslation: inTranslation));
        }
      }
    }
    return QuranSearchResult(
      surahs: meta.search(name),
      ayahs: hits,
      ayahTotal: total,
    );
  }

  static int _int(String s) => int.parse(latinDigits(s));

  /// Folds Arabic and Persian text for matching: no harakat, Quranic marks or
  /// tatweel; one form of alef, yeh, kaf, teh marbuta and hamza carriers;
  /// single spaces.
  static String foldText(String s) => s
      .toLowerCase()
      .replaceAll(RegExp('[\u064B-\u0670\u06D6-\u06ED\u0640]'), '')
      .replaceAll(RegExp('[أإآٱ]'), 'ا')
      .replaceAll(RegExp('[يىئ]'), 'ی')
      .replaceAll('ك', 'ک')
      .replaceAll('ة', 'ه')
      .replaceAll('ؤ', 'و')
      .replaceAll('\u200c', ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
}
