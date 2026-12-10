import '../prayer_schedule.dart' show faDigits;
import 'quran.dart';

/// How a reciter's audio is split.
enum RecitationSource {
  /// One file per ayah (EveryAyah): the reader follows and repeats ayahs.
  perAyah,

  /// One file per surah (mp3quran): whole surahs only, no ayah timings.
  perSurah,
}

/// A reciter whose audio streams from a public CDN (QRN-05, D-14).
class Reciter {
  final String key;
  final String name;

  /// One line on the style, shown under the name.
  final String style;
  final RecitationSource source;

  /// Folder URL ending in `/`.
  final String base;

  /// Slow or teaching recitation, suggested for learners.
  final bool forLearning;

  const Reciter({
    required this.key,
    required this.name,
    required this.style,
    required this.source,
    required this.base,
    this.forLearning = false,
  });

  bool get followsAyahs => source == RecitationSource.perAyah;

  static String _pad(int n) => n.toString().padLeft(3, '0');

  /// EveryAyah names files SSSAAA.mp3.
  Uri ayahUrl(AyahRef r) =>
      Uri.parse('$base${_pad(r.surah)}${_pad(r.ayah)}.mp3');

  /// mp3quran names files SSS.mp3.
  Uri surahUrl(int surah) => Uri.parse('$base${_pad(surah)}.mp3');

  /// The file name without `.mp3` (`018010`, `018`): the offline key (QRN-15).
  static String fileId(Uri url) =>
      url.pathSegments.last.replaceFirst(RegExp(r'\.mp3$'), '');

  static const _everyAyah = 'https://everyayah.com/data/';

  static const all = <Reciter>[
    Reciter(
      key: 'ayman_suwaid',
      name: 'ایمن رشدی سوید',
      style: 'ترتیل آهسته با تجوید دقیق',
      source: RecitationSource.perAyah,
      base: '${_everyAyah}Ayman_Sowaid_64kbps/',
      forLearning: true,
    ),
    Reciter(
      key: 'minshawi_children',
      name: 'محمد صدیق المنشاوی',
      style: 'مصحف معلم، همراه تکرار کودکان (پخش کل سوره)',
      source: RecitationSource.perSurah,
      base: 'https://cdn.mp3quran.net/audio/muhammad-minshawi/r3/',
      forLearning: true,
    ),
    Reciter(
      key: 'husary',
      name: 'محمود خلیل الحصری',
      style: 'ترتیل آرام و روشن',
      source: RecitationSource.perAyah,
      base: '${_everyAyah}Husary_128kbps/',
      forLearning: true,
    ),
    Reciter(
      key: 'minshawi',
      name: 'محمد صدیق المنشاوی',
      style: 'ترتیل',
      source: RecitationSource.perAyah,
      base: '${_everyAyah}Minshawy_Murattal_128kbps/',
    ),
    Reciter(
      key: 'akhdar',
      name: 'ابراهیم الأخضر',
      style: 'ترتیل آهسته',
      source: RecitationSource.perAyah,
      base: '${_everyAyah}Ibrahim_Akhdar_64kbps/',
      forLearning: true,
    ),
    Reciter(
      key: 'alafasy',
      name: 'مشاری العفاسی',
      style: 'ترتیل',
      source: RecitationSource.perAyah,
      base: '${_everyAyah}Alafasy_128kbps/',
    ),
  ];

  static Reciter byKey(String? key) =>
      all.firstWhere((r) => r.key == key, orElse: () => all.first);
}

/// Listening preferences, stored with the reader's (QRN-05).
class RecitationPrefs {
  static const speeds = [0.5, 0.75, 1.0, 1.25];
  static const repeats = [1, 3, 5, 10];

  final String reciter;
  final double speed;

  /// Times each ayah plays before moving on.
  final int repeat;

  /// After each play, wait as long as the ayah took, to recite it back.
  final bool pauseToRepeat;

  const RecitationPrefs({
    this.reciter = 'ayman_suwaid',
    this.speed = 1.0,
    this.repeat = 1,
    this.pauseToRepeat = false,
  });

  RecitationPrefs copyWith({
    String? reciter,
    double? speed,
    int? repeat,
    bool? pauseToRepeat,
  }) => RecitationPrefs(
    reciter: reciter ?? this.reciter,
    speed: speed ?? this.speed,
    repeat: repeat ?? this.repeat,
    pauseToRepeat: pauseToRepeat ?? this.pauseToRepeat,
  );

  Map<String, dynamic> toJson() => {
    'reciter': reciter,
    'speed': speed,
    'repeat': repeat,
    'pause': pauseToRepeat,
  };

  factory RecitationPrefs.fromJson(Map<String, dynamic> j) {
    final speed = (j['speed'] as num?)?.toDouble() ?? 1.0;
    final repeat = j['repeat'] as int? ?? 1;
    return RecitationPrefs(
      reciter: Reciter.byKey(j['reciter'] as String?).key,
      speed: speeds.contains(speed) ? speed : 1.0,
      repeat: repeats.contains(repeat) ? repeat : 1,
      pauseToRepeat: j['pause'] as bool? ?? false,
    );
  }
}

/// One clip to play: an ayah, the bismillah before a surah, or a surah.
class Clip {
  /// The ayah shown as playing (ayah 1 for a whole surah or a bismillah).
  final AyahRef ref;
  final Uri url;
  final bool isBismillah;
  final bool wholeSurah;

  const Clip(
    this.ref,
    this.url, {
    this.isBismillah = false,
    this.wholeSurah = false,
  });
}

/// «سورهٔ X · آیهٔ n» for [clip] (QRN-12, QRN-13). For a whole surah,
/// [estimated] is the ayah guessed from the playback position (QRN-11).
String clipLabel(QuranMeta meta, Clip clip, {int? estimated}) {
  final surah = 'سورهٔ ${meta.surah(clip.ref.surah).persian}';
  if (clip.wholeSurah) {
    return estimated == null
        ? surah
        : '$surah · حدود آیهٔ ${faDigits('$estimated')}';
  }
  if (clip.isBismillah) return '$surah · بسم‌الله';
  return '$surah · آیهٔ ${faDigits('${clip.ref.ayah}')}';
}

/// Where each ayah starts in a whole-surah recording that has no timings,
/// estimated from text length (QRN-11): the isti'adha and bismillah come
/// first, then each ayah in proportion to its letters.
class SurahTimeline {
  static const _istiadha = 'اعوذ بالله من الشیطان الرجیم';
  static final _marks = RegExp(r'[\u064B-\u0670\u06D6-\u06ED\u0640\s]');

  /// Start of ayah i + 1, as a fraction of the recording.
  final List<double> starts;
  const SurahTimeline._(this.starts);

  factory SurahTimeline.of(QuranText text, int surah) {
    int weight(String s) => s.replaceAll(_marks, '').length;
    final ayahs = text.surahs[surah - 1];
    var t = weight(_istiadha) + weight(text.bismillah[surah - 1] ?? '');
    final at = <int>[];
    for (final a in ayahs) {
      at.add(t);
      t += weight(a);
    }
    return SurahTimeline._([for (final x in at) t == 0 ? 0 : x / t]);
  }

  /// The ayah (1-based) playing at [fraction] of the recording.
  int ayahAt(double fraction) {
    var i = 0;
    while (i + 1 < starts.length && starts[i + 1] <= fraction) {
      i++;
    }
    return i + 1;
  }
}

/// What plays and in what order (pure; the player only runs it).
class RecitationPlan {
  /// After the user scrolls, the reader waits this long before following
  /// the recited ayah again (QRN-11).
  static const followPause = Duration(
    seconds: 3,
  ); // Timer-like wait, not motion

  final QuranMeta meta;
  final Reciter reciter;

  const RecitationPlan(this.meta, this.reciter);

  /// The first clip when starting at [from]. A surah started at ayah 1 opens
  /// with the bismillah (EveryAyah keeps it only as 1:1), except al-Fatiha,
  /// where it is ayah 1, and at-Tawba, which has none.
  Clip start(AyahRef from) {
    if (!reciter.followsAyahs) {
      return Clip(
        AyahRef(from.surah, 1),
        reciter.surahUrl(from.surah),
        wholeSurah: true,
      );
    }
    if (from.ayah == 1 && from.surah != 1 && from.surah != 9) {
      return Clip(
        from,
        reciter.ayahUrl(const AyahRef(1, 1)),
        isBismillah: true,
      );
    }
    return Clip(from, reciter.ayahUrl(from));
  }

  /// The clip after [done], which has now played [times] times (1-based);
  /// null at the end of the Quran.
  Clip? next(Clip done, {required int times, required int repeat}) {
    if (done.isBismillah) return Clip(done.ref, reciter.ayahUrl(done.ref));
    if (!done.wholeSurah && times < repeat) return done;
    final after = done.wholeSurah ? null : _nextAyah(done.ref);
    if (done.wholeSurah || after == null) {
      final s = done.ref.surah + 1;
      if (s > meta.surahs.length) return null;
      return start(AyahRef(s, 1));
    }
    return after.surah == done.ref.surah
        ? Clip(after, reciter.ayahUrl(after))
        : start(after);
  }

  /// The ayah before [r] (stays at 1:1).
  AyahRef previous(AyahRef r) {
    if (r.ayah > 1) return AyahRef(r.surah, r.ayah - 1);
    if (r.surah == 1) return r;
    final s = meta.surah(r.surah - 1);
    return reciter.followsAyahs
        ? AyahRef(s.number, s.ayahCount)
        : AyahRef(s.number, 1);
  }

  /// The ayah after [r] in reading order, or the next surah's first.
  AyahRef? following(AyahRef r) {
    if (!reciter.followsAyahs) {
      return r.surah < meta.surahs.length ? AyahRef(r.surah + 1, 1) : null;
    }
    return _nextAyah(r) ??
        (r.surah < meta.surahs.length ? AyahRef(r.surah + 1, 1) : null);
  }

  /// Every file [surah] needs offline (QRN-15): the surah file, or the
  /// bismillah (as [start] plays it) and then each ayah.
  List<Uri> files(int surah) {
    if (!reciter.followsAyahs) return [reciter.surahUrl(surah)];
    final first = start(AyahRef(surah, 1));
    return [
      if (first.isBismillah) first.url,
      for (var a = 1; a <= meta.surah(surah).ayahCount; a++)
        reciter.ayahUrl(AyahRef(surah, a)),
    ];
  }

  AyahRef? _nextAyah(AyahRef r) => r.ayah < meta.surah(r.surah).ayahCount
      ? AyahRef(r.surah, r.ayah + 1)
      : null;
}
