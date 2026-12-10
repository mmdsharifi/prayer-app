/// A Moment rule as stored in `assets/moments.json` (spec 000 §4.1, MOM-26).
library;

/// How strong a narration's chain is (MOM-27).
enum Grade { sahih, hasan, daif, disputed }

/// Who the words come from (MOM-27): only marfu' text is attributed to the
/// Prophet ﷺ.
enum Kind { quran, marfu, mawquf }

/// Weather states a rule can react to (MOM-08…11).
enum WeatherTrigger { rain, heavyRain, thunder, wind, snow, rainStopped }

/// One alternative of a rule's `when` list. Every key it sets must match.
class MomentWhen {
  /// Prayer boundaries like `fajr`, `sunrise+20`, `dhuhr-10` or `lastThird`.
  final String? from;
  final String? to;

  /// Active for this many minutes after each of the five prayers.
  final int? afterPrayers;

  /// Islamic weekdays (1 = Monday … 7 = Sunday); the day starts at maghrib.
  final Set<int>? weekdays;
  final int? hijriMonth;

  /// Inclusive Hijri day range of the Islamic date.
  final ({int from, int to})? hijriDays;
  final WeatherTrigger? weather;

  const MomentWhen({
    this.from,
    this.to,
    this.afterPrayers,
    this.weekdays,
    this.hijriMonth,
    this.hijriDays,
    this.weather,
  });

  bool get hasWindow => from != null && to != null;
  bool get hasCalendar =>
      weekdays != null || hijriMonth != null || hijriDays != null;

  factory MomentWhen.fromJson(Map<String, dynamic> j) {
    final days = j['hijriDays'] as List?;
    final weather = j['weather'] as String?;
    final w = MomentWhen(
      from: j['from'] as String?,
      to: j['to'] as String?,
      afterPrayers: j['afterPrayers'] as int?,
      weekdays: (j['weekdays'] as List?)?.cast<int>().toSet(),
      hijriMonth: j['hijriMonth'] as int?,
      hijriDays: days == null
          ? null
          : (from: days[0] as int, to: days[1] as int),
      weather: weather == null ? null : WeatherTrigger.values.byName(weather),
    );
    if ((w.from == null) != (w.to == null)) {
      throw FormatException('"from" and "to" go together', j);
    }
    return w;
  }
}

class MomentRule {
  final String id;
  final int priority;
  final String title;
  final String arabic;
  final String? note;
  final String source;
  final Grade grade;
  final Kind kind;
  final Uri link;

  /// Target count for the counter, when the dhikr is repeated.
  final int? count;

  /// Hidden once this azkar set is done today (`morning` / `evening`).
  final String? hideWhenDone;

  /// Shown only when nothing else is active (MOM-21).
  final bool fallback;

  /// Initials of the person who checked the reference (MOM-28).
  final String? reviewedBy;
  final List<MomentWhen> when;

  const MomentRule({
    required this.id,
    required this.priority,
    required this.title,
    required this.arabic,
    required this.source,
    required this.grade,
    required this.kind,
    required this.link,
    this.note,
    this.count,
    this.hideWhenDone,
    this.fallback = false,
    this.reviewedBy,
    this.when = const [],
  });

  /// Throws [FormatException] when a required field is missing.
  factory MomentRule.fromJson(Map<String, dynamic> j) {
    String req(String k) {
      final v = j[k];
      if (v is! String || v.trim().isEmpty) {
        throw FormatException('moment ${j['id']}: missing "$k"');
      }
      return v;
    }

    return MomentRule(
      id: req('id'),
      priority: j['priority'] as int,
      title: req('title'),
      arabic: req('arabic'),
      note: j['note'] as String?,
      source: req('source'),
      grade: Grade.values.byName(req('grade')),
      kind: Kind.values.byName(req('kind')),
      link: Uri.parse(req('link')),
      count: j['count'] as int?,
      hideWhenDone: j['hideWhenDone'] as String?,
      fallback: j['fallback'] as bool? ?? false,
      reviewedBy: j['reviewedBy'] as String?,
      when: [
        for (final w in (j['when'] as List? ?? const []))
          MomentWhen.fromJson(Map<String, dynamic>.from(w as Map)),
      ],
    );
  }

  /// Parses the `rules` list of `moments.json`.
  static List<MomentRule> listFromJson(Object? json) {
    final rules = (json as Map)['rules'] as List;
    return [
      for (final r in rules) MomentRule.fromJson(Map<String, dynamic>.from(r as Map)),
    ];
  }
}
