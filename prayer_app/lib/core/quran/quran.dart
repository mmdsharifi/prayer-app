// Quran models and pure helpers (spec 000 §5.2–5.3). No Flutter imports.

/// A verse address, 1-based.
class AyahRef implements Comparable<AyahRef> {
  final int surah;
  final int ayah;
  const AyahRef(this.surah, this.ayah);

  static AyahRef fromJson(Object? j) {
    final l = j as List;
    return AyahRef(l[0] as int, l[1] as int);
  }

  List<int> toJson() => [surah, ayah];

  @override
  int compareTo(AyahRef o) =>
      surah != o.surah ? surah - o.surah : ayah - o.ayah;

  bool operator <(AyahRef o) => compareTo(o) < 0;
  bool operator <=(AyahRef o) => compareTo(o) <= 0;

  @override
  bool operator ==(Object other) =>
      other is AyahRef && other.surah == surah && other.ayah == ayah;
  @override
  int get hashCode => surah * 1000 + ayah;
  @override
  String toString() => '$surah:$ayah';
}

class SurahInfo {
  final int number;
  final String arabic;
  final String persian;
  final String transliteration;
  final int ayahCount;
  final bool meccan;

  const SurahInfo({
    required this.number,
    required this.arabic,
    required this.persian,
    required this.transliteration,
    required this.ayahCount,
    required this.meccan,
  });

  factory SurahInfo.fromJson(Map<String, dynamic> j) {
    for (final k in const ['n', 'ar', 'fa', 'tr', 'ayahs', 'type']) {
      if (j[k] == null) throw FormatException('surah: missing "$k"');
    }
    return SurahInfo(
      number: j['n'] as int,
      arabic: j['ar'] as String,
      persian: j['fa'] as String,
      transliteration: j['tr'] as String,
      ayahCount: j['ayahs'] as int,
      meccan: j['type'] == 'meccan',
    );
  }
}

/// Bundled metadata: surahs, juz and page starts, sajdas (assets/quran/meta.json).
class QuranMeta {
  final List<SurahInfo> surahs;

  /// First ayah of each juz (30) and each mushaf page (604).
  final List<AyahRef> juzStarts;
  final List<AyahRef> pageStarts;
  final Set<AyahRef> sajdas;

  QuranMeta({
    required this.surahs,
    required this.juzStarts,
    required this.pageStarts,
    required this.sajdas,
  });

  factory QuranMeta.fromJson(Map<String, dynamic> j) => QuranMeta(
    surahs: [
      for (final s in j['suras'] as List)
        SurahInfo.fromJson(s as Map<String, dynamic>),
    ],
    juzStarts: [for (final r in j['juz'] as List) AyahRef.fromJson(r)],
    pageStarts: [for (final r in j['pages'] as List) AyahRef.fromJson(r)],
    sajdas: {
      for (final r in j['sajdas'] as List)
        AyahRef((r as List)[0] as int, r[1] as int),
    },
  );

  SurahInfo surah(int n) => surahs[n - 1];

  int get ayahTotal => surahs.fold(0, (a, s) => a + s.ayahCount);

  bool isValid(AyahRef r) =>
      r.surah >= 1 &&
      r.surah <= surahs.length &&
      r.ayah >= 1 &&
      r.ayah <= surah(r.surah).ayahCount;

  /// The 1-based index of the range in [starts] containing [r].
  static int _indexIn(List<AyahRef> starts, AyahRef r) {
    var lo = 0, hi = starts.length - 1;
    while (lo < hi) {
      final mid = (lo + hi + 1) ~/ 2;
      if (starts[mid] <= r) {
        lo = mid;
      } else {
        hi = mid - 1;
      }
    }
    return lo + 1;
  }

  int pageOf(AyahRef r) => _indexIn(pageStarts, r);
  int juzOf(AyahRef r) => _indexIn(juzStarts, r);

  /// Surahs matching [query] by number, Persian, Arabic or Latin name,
  /// ignoring Arabic/Persian letter variants and the article «ال».
  List<SurahInfo> search(String query) {
    final q = _fold(query);
    if (q.isEmpty) return surahs;
    final n = int.tryParse(latinDigits(q));
    if (n != null) {
      // The exact number first, then the ones it starts (2 → 2, 20…29, 200…).
      return [
        for (final s in surahs)
          if (s.number == n) s,
        for (final s in surahs)
          if (s.number != n && '${s.number}'.startsWith('$n')) s,
      ];
    }
    return [
      for (final s in surahs)
        if (_fold(s.persian).contains(q) ||
            _fold(s.arabic).contains(q) ||
            s.transliteration.toLowerCase().contains(q))
          s,
    ];
  }

  /// Parses labels like «سوره البقرة: ۲۵۵» or «سوره طه: ۲۵-۲۷» to their first
  /// ayah. Null when the surah or ayah isn't found.
  AyahRef? parseLabel(String label) {
    final m = RegExp(
      r'^(?:سوره|سورة)?\s*(.+?)\s*[:：]\s*([0-9۰-۹٠-٩]+)',
    ).firstMatch(label.trim());
    if (m == null) return null;
    final name = _fold(m.group(1)!);
    final ayah = int.tryParse(latinDigits(m.group(2)!));
    if (ayah == null) return null;
    for (final s in surahs) {
      if (_fold(s.arabic) == name || _fold(s.persian) == name) {
        final r = AyahRef(s.number, ayah);
        return isValid(r) ? r : null;
      }
    }
    return null;
  }

  static String _fold(String s) {
    var t = s
        .trim()
        .toLowerCase()
        .replaceAll(RegExp('[يى]'), 'ی')
        .replaceAll('ك', 'ک')
        .replaceAll('\u200c', '')
        .replaceAll(RegExp('[أإآٱ]'), 'ا')
        .replaceAll('ة', 'ه')
        .replaceAll('ؤ', 'و')
        .replaceAll(' ', '')
        .replaceAll(RegExp('[ً-ٰٟ]'), '');
    if (t.startsWith('ال') && t.length > 3) t = t.substring(2);
    return t;
  }
}

/// Persian and Arabic-Indic digits to Latin ones.
String latinDigits(String s) => s.replaceAllMapped(RegExp('[۰-۹٠-٩]'), (m) {
  final c = m.group(0)!.codeUnitAt(0);
  return '${c >= 0x06F0 ? c - 0x06F0 : c - 0x0660}';
});

/// The bundled Arabic text (assets/quran/quran.json), unmodified Tanzil.
class QuranText {
  final List<List<String>> surahs;

  /// Each surah's own bismillah line; null for al-Fatiha (where it is ayah 1)
  /// and at-Tawba.
  final List<String?> bismillah;
  final String copyright;

  QuranText({
    required this.surahs,
    required this.bismillah,
    required this.copyright,
  });

  factory QuranText.fromJson(Map<String, dynamic> j) => QuranText(
    surahs: [
      for (final s in j['suras'] as List)
        [for (final a in s as List) a as String],
    ],
    bismillah: [for (final b in j['bismillah'] as List) b as String?],
    copyright: j['copyright'] as String,
  );

  String ayah(AyahRef r) => surahs[r.surah - 1][r.ayah - 1];
}

enum PackKind { translation, tafsir }

/// A downloadable translation or tafsir (assets/quran/packs.json).
class PackInfo {
  final String key;
  final PackKind kind;
  final String lang;
  final String title;
  final String by;
  final double approxMb;
  final bool isDefault;

  const PackInfo({
    required this.key,
    required this.kind,
    required this.lang,
    required this.title,
    required this.by,
    required this.approxMb,
    this.isDefault = false,
  });

  factory PackInfo.fromJson(Map<String, dynamic> j) {
    for (final k in const ['key', 'kind', 'lang', 'title', 'by']) {
      if (j[k] == null) throw FormatException('pack: missing "$k"');
    }
    return PackInfo(
      key: j['key'] as String,
      kind: j['kind'] == 'tafsir' ? PackKind.tafsir : PackKind.translation,
      lang: j['lang'] as String,
      title: j['title'] as String,
      by: j['by'] as String,
      approxMb: (j['approxMb'] as num?)?.toDouble() ?? 0,
      isDefault: j['default'] == true,
    );
  }

  /// Where the publisher's page is (credited on screen, QuranEnc terms).
  String get sourceUrl => 'https://quranenc.com/en/browse/$key';
}

/// A downloaded pack: one text per ayah (may be empty where the publisher
/// explains several ayahs together), plus footnotes.
class PackContent {
  final String key;

  /// The publisher's version when it reports one (translations), else null.
  final String? version;
  final DateTime fetchedAt;
  final List<List<String>> texts;
  final List<List<String>> footnotes;

  PackContent({
    required this.key,
    required this.version,
    required this.fetchedAt,
    required this.texts,
    required this.footnotes,
  });

  String text(AyahRef r) => texts[r.surah - 1][r.ayah - 1];
  String footnote(AyahRef r) => footnotes[r.surah - 1][r.ayah - 1];

  Map<String, dynamic> toJson() => {
    'key': key,
    'version': version,
    'fetchedAt': fetchedAt.toIso8601String(),
    'texts': texts,
    'footnotes': footnotes,
  };

  factory PackContent.fromJson(Map<String, dynamic> j) => PackContent(
    key: j['key'] as String,
    version: j['version'] as String?,
    fetchedAt: DateTime.parse(j['fetchedAt'] as String),
    texts: [
      for (final s in j['texts'] as List)
        [for (final t in s as List) t as String],
    ],
    footnotes: [
      for (final s in j['footnotes'] as List)
        [for (final t in s as List) t as String],
    ],
  );
}

/// Reader preferences (QRN-03), stored in the KV store.
class QuranPrefs {
  /// Arabic size step 0..4 → scale 0.8, 1.0, 1.2, 1.4, 1.6.
  final int sizeStep;
  final String? translation;
  final String? tafsir;
  final bool showTranslation;
  final bool showTafsir;

  /// The Arabic script, a [QuranFont] key (QRN-16).
  final String font;

  const QuranPrefs({
    this.sizeStep = 1,
    this.translation,
    this.tafsir,
    this.showTranslation = true,
    this.showTafsir = false,
    this.font = 'amiri_quran',
  });

  static const sizeSteps = [0.8, 1.0, 1.2, 1.4, 1.6];
  double get scale => sizeSteps[sizeStep.clamp(0, sizeSteps.length - 1)];

  QuranPrefs copyWith({
    int? sizeStep,
    String? Function()? translation,
    String? Function()? tafsir,
    bool? showTranslation,
    bool? showTafsir,
    String? font,
  }) => QuranPrefs(
    sizeStep: sizeStep ?? this.sizeStep,
    translation: translation != null ? translation() : this.translation,
    tafsir: tafsir != null ? tafsir() : this.tafsir,
    showTranslation: showTranslation ?? this.showTranslation,
    showTafsir: showTafsir ?? this.showTafsir,
    font: font ?? this.font,
  );

  Map<String, dynamic> toJson() => {
    'size': sizeStep,
    'translation': translation,
    'tafsir': tafsir,
    'showTranslation': showTranslation,
    'showTafsir': showTafsir,
    'font': font,
  };

  factory QuranPrefs.fromJson(Map<String, dynamic> j) => QuranPrefs(
    sizeStep: (j['size'] as int?) ?? 1,
    translation: j['translation'] as String?,
    tafsir: j['tafsir'] as String?,
    showTranslation: j['showTranslation'] as bool? ?? true,
    showTafsir: j['showTafsir'] as bool? ?? false,
    font: j['font'] as String? ?? 'amiri_quran',
  );
}
