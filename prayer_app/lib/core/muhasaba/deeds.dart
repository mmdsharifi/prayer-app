import 'package:flutter/foundation.dart';

/// Which group a deed sits in on the Today screen (MHS-01).
enum DeedKind { good, avoid }

/// One item of the daily review, from the HTML's «محاسبه اعمال روزانه».
///
/// The HTML's points are dropped on purpose (D-1: counts only, no score).
@immutable
class Deed {
  final String id;
  final DeedKind kind;
  final String title;

  /// 1 for once-a-day items (a check instead of a stepper).
  final int? max;

  /// The ayah or hadith behind it, with translation and reference (MHS-03).
  final String arabic;
  final String fa;
  final String ref;

  /// "To avoid" items: what it harms.
  final String harm;

  const Deed({
    required this.id,
    required this.kind,
    required this.title,
    this.max,
    this.arabic = '',
    this.fa = '',
    this.ref = '',
    this.harm = '',
  });

  bool get isCheck => max == 1;

  static Deed fromJson(Map<String, dynamic> j, DeedKind kind) => Deed(
    id: j['id'] as String,
    kind: kind,
    title: j['title'] as String? ?? '',
    max: _onceADay.contains(j['id']) ? 1 : (j['max'] as num?)?.toInt(),
    arabic: j['arabic'] as String? ?? '',
    fa: j['fa'] as String? ?? '',
    ref: j['ref'] as String? ?? '',
    harm: j['harm'] as String? ?? '',
  );

  /// Items that happen once a day: shown as a check.
  static const _onceADay = {'morning', 'evening', 'duha', 'witr'};
}

/// Good deeds then things to avoid, as in `assets/alamal/deeds.json`.
@immutable
class DeedCatalog {
  final List<Deed> good;
  final List<Deed> avoid;
  const DeedCatalog(this.good, this.avoid);

  static DeedCatalog fromJson(Map<String, dynamic> j) => DeedCatalog(
    [
      for (final g in (j['good'] as List).cast<Map<String, dynamic>>())
        Deed.fromJson(g, DeedKind.good),
    ],
    [
      for (final g in (j['sins'] as List).cast<Map<String, dynamic>>())
        Deed.fromJson(g, DeedKind.avoid),
    ],
  );

  List<Deed> get all => [...good, ...avoid];

  Deed? byId(String id) {
    for (final d in all) {
      if (d.id == id) return d;
    }
    return null;
  }
}
