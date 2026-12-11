import '../dhikr_model.dart';
import '../prayer_schedule.dart' show faDigits;

/// One openable dhikr set (DHK-02): a Hisn al-Muslim chapter, a situation
/// tile, or the daily morning/evening sets.
class DhikrSet {
  final String id;
  final String title;
  final List<DhikrItem> items;
  const DhikrSet({required this.id, required this.title, required this.items});
}

/// A grid category on the Dhikr tab (DHK-01): a titled list of sets.
class DhikrGroup {
  final String id;
  final String title;

  /// `CupertinoIcons.<name>` from the mapping file; the UI resolves it.
  final String icon;
  final List<String> setIds;
  const DhikrGroup({
    required this.id,
    required this.title,
    required this.icon,
    required this.setIds,
  });
}

/// A situation tile (rain, travel, illness, …) and the set it opens.
class DhikrSituation {
  final String id;
  final String title;
  final String setId;
  const DhikrSituation({
    required this.id,
    required this.title,
    required this.setId,
  });
}

/// The merged dhikr library (DHK-01): the curated morning/evening sets,
/// Hisn al-Muslim's 132 chapters (Arabic from the hisnmuslim.com API,
/// Persian from its Persian edition) in six groups, and the HTML's 16
/// situation tiles, each topped up with its Hisn chapters. The HTML's six
/// dhikr categories are all inside Hisn al-Muslim, so they add nothing.
class DhikrLibrary {
  final Map<String, DhikrSet> sets;
  final List<DhikrGroup> groups;
  final List<DhikrSituation> situations;

  /// The free counter's preset phrases (DHK-04).
  final List<String> tasbihPhrases;

  /// One line of each preset's virtue and its hadith source.
  final Map<String, ({String virtue, String source})> tasbihVirtues;

  /// Recitations (DHK-05): Hisn items by dhikr id, and by [audioKey] so a
  /// dhikr from the daily sets or a tile with the same words plays too.
  final Map<String, Uri> audioById;
  final Map<String, Uri> audioByKey;

  const DhikrLibrary({
    required this.sets,
    required this.groups,
    required this.situations,
    required this.tasbihPhrases,
    this.tasbihVirtues = const {},
    this.audioById = const {},
    this.audioByKey = const {},
  });

  /// hisnmuslim.com's recording of dhikr [id].
  static Uri audioUrl(int id) =>
      Uri.parse('https://www.hisnmuslim.com/audio/ar/$id.mp3');

  /// The recording for [z], or null when Hisn al-Muslim has none with
  /// these words (an evening wording of a morning dhikr, say).
  Uri? audioFor(DhikrItem z) =>
      audioById[z.id] ?? audioByKey[audioKey(z.arabic)];

  /// [arabicKey] past an opening isti'adha or basmala, which some sources
  /// include and others leave out.
  static String audioKey(String s) {
    var f = _fold(s.length > 400 ? s.substring(0, 400) : s);
    for (final p in const ['اعوذباللهمنالشيطانالرجيم', 'بسماللهالرحمنالرحيم']) {
      if (f.startsWith(p) && f.length > p.length + 10) {
        f = f.substring(p.length);
      }
    }
    return f.length > 40 ? f.substring(0, 40) : f;
  }

  static const sourceName = 'حصن المسلم';
  static const sourceUrl = 'https://www.hisnmuslim.com/';

  /// Situation tile → the Hisn al-Muslim chapters that belong to it.
  /// Morning and evening open the curated daily sets instead.
  static const tileChapters = <String, List<int>>{
    'night': [32, 33],
    'home': [10, 11],
    'deceased': [52, 53, 54, 55, 56, 57, 58, 59, 60],
    'mosque': [12, 13, 14, 15],
    'travel': [95, 96, 97, 98, 99, 100, 101, 102, 103, 104, 105],
    'garments': [2, 3, 4, 5],
    'toilet': [6, 7],
    'food': [68, 69, 70, 71, 72, 76],
    'rain': [61, 62, 63, 64, 65, 66],
    'marriage': [79, 80, 81, 47, 48],
    'sleep': [28, 29, 30, 31, 1],
    'ablutions': [8, 9],
    'animals': [95, 99, 110, 111],
    'sickness': [49, 50, 51, 124, 125],
  };

  static String hisnSetId(int chapter) => 'hisn-$chapter';

  /// Night is the night prayer and witr; its HTML items are sleep du'as,
  /// so they join sleep, which also holds waking (Hisn chapter 1).
  static const tileTitles = {
    'night': 'نماز شب و وتر',
    'sleep': 'خواب و بیداری',
  };
  static const tileItemsTo = {'night': 'sleep'};

  /// Sleep follows night on the grid; the rest keep the HTML's order.
  static const tileAfter = {'sleep': 'night'};

  /// Sets made of several Hisn chapters, opened from a Moment card:
  /// witr = its qunut du'a (32) and the dhikr after its salam (33).
  static const combinedSets = <String, (String, List<int>)>{
    'witr': ('اذکار نماز وتر', [32, 33]),
  };

  static DhikrLibrary parse({
    required DhikrSet morning,
    required DhikrSet evening,
    required Map<String, dynamic> hisn,
    required Map<String, dynamic> groups,
    required Map<String, dynamic> tiles,
    required Map<String, dynamic> tasbih,
  }) {
    final sets = <String, DhikrSet>{morning.id: morning, evening.id: evening};
    final audioById = <String, Uri>{};
    final audioByKey = <String, Uri>{};

    for (final ch in (hisn['chapters'] as List).cast<Map<String, dynamic>>()) {
      final chapter = ch['id'] as int;
      final id = hisnSetId(chapter);
      final title = (ch['titleFa'] as String?)?.trim().isNotEmpty == true
          ? (ch['titleFa'] as String).trim()
          : ch['titleAr'] as String;
      final items = <DhikrItem>[
        for (final (i, z)
            in (ch['items'] as List).cast<Map<String, dynamic>>().indexed)
          DhikrItem(
            id: 'h${z['id']}',
            category: id,
            order: i + 1,
            count: (z['repeat'] as int?) ?? 1,
            title: title,
            arabic: z['ar'] as String? ?? '',
            translationFa: z['fa'] as String? ?? '',
            translationKu: '',
            virtue: z['note'] as String? ?? '',
            source: '$sourceName، شماره ${faDigits('${z['id']}')}',
          ),
      ];
      sets[id] = DhikrSet(id: id, title: title, items: items);
      for (final (i, z)
          in (ch['items'] as List).cast<Map<String, dynamic>>().indexed) {
        if (z['audio'] case final int a) {
          audioById[items[i].id] = audioUrl(a);
          audioByKey.putIfAbsent(audioKey(items[i].arabic), () => audioUrl(a));
        }
      }
    }

    for (final MapEntry(key: id, value: (title, chapters))
        in combinedSets.entries) {
      final items = [for (final c in chapters) ...?sets[hisnSetId(c)]?.items];
      sets[id] = DhikrSet(
        id: id,
        title: title,
        items: [for (final (i, z) in items.indexed) _withSet(z, id, i + 1)],
      );
    }

    final dhikrGroups = <DhikrGroup>[
      for (final g
          in (groups['categories'] as List).cast<Map<String, dynamic>>())
        DhikrGroup(
          id: g['id'] as String,
          title: g['name_fa'] as String,
          icon: (g['icon'] as String? ?? '').replaceFirst(
            'CupertinoIcons.',
            '',
          ),
          // The mapping lists 0-based chapter positions; Hisn ids are 1-based.
          setIds: [
            for (final i in (g['chapters'] as List).cast<int>())
              if (sets.containsKey(hisnSetId(i + 1))) hisnSetId(i + 1),
          ],
        ),
    ];

    final situations = <DhikrSituation>[];
    final tileList = (tiles['tiles'] as List)
        .cast<Map<String, dynamic>>()
        .toList();
    for (final MapEntry(key: tile, value: after) in tileAfter.entries) {
      final t = tileList.indexWhere((x) => x['id'] == tile);
      if (t < 0) continue;
      final moving = tileList.removeAt(t);
      tileList.insert(tileList.indexWhere((x) => x['id'] == after) + 1, moving);
    }
    // HTML items listed under one tile that belong to another.
    final itemsOf = <String, List<(String, int, Map<String, dynamic>)>>{};
    for (final t in tileList) {
      final from = t['id'] as String;
      for (final (i, z)
          in (t['items'] as List? ?? const [])
              .cast<Map<String, dynamic>>()
              .indexed) {
        itemsOf.putIfAbsent(tileItemsTo[from] ?? from, () => []).add((
          from,
          i,
          z,
        ));
      }
    }

    for (final t in tileList) {
      final tile = t['id'] as String;
      final title = tileTitles[tile] ?? t['title'] as String;
      if (tile == 'morning' || tile == 'evening') {
        situations.add(DhikrSituation(id: tile, title: title, setId: tile));
        continue;
      }
      final id = 'tile-$tile';
      final seen = <String>{};
      final items = <DhikrItem>[];
      void add(DhikrItem item) {
        if (seen.add(arabicKey(item.arabic))) items.add(item);
      }

      for (final (from, i, z)
          in itemsOf[tile] ?? const <(String, int, Map<String, dynamic>)>[]) {
        add(
          DhikrItem(
            id: 'tile-$from-$i',
            category: id,
            order: 0,
            count: 1,
            title: z['title'] as String? ?? title,
            arabic: z['arabic'] as String? ?? '',
            translationFa: z['fa'] as String? ?? '',
            translationKu: '',
            virtue: '',
            source: z['ref'] as String? ?? '',
          ),
        );
      }
      for (final chapter in tileChapters[tile] ?? const <int>[]) {
        for (final z
            in sets[hisnSetId(chapter)]?.items ?? const <DhikrItem>[]) {
          add(z);
        }
      }
      final ordered = [
        for (final (i, z) in items.indexed) _withSet(z, id, i + 1),
      ];
      sets[id] = DhikrSet(id: id, title: title, items: ordered);
      situations.add(DhikrSituation(id: tile, title: title, setId: id));
    }

    return DhikrLibrary(
      sets: sets,
      groups: dhikrGroups,
      situations: situations,
      tasbihPhrases: [
        for (final p in tasbih['phrases'] as List)
          p is Map ? p['ar'] as String : p as String,
      ],
      tasbihVirtues: {
        for (final p in (tasbih['phrases'] as List).whereType<Map>())
          p['ar'] as String: (
            virtue: p['virtue'] as String? ?? '',
            source: p['source'] as String? ?? '',
          ),
      },
      audioById: audioById,
      audioByKey: audioByKey,
    );
  }

  /// Copies [z] into set [setId]. The id stays, so a dhikr counted in one
  /// set is counted everywhere it appears that day.
  static DhikrItem _withSet(DhikrItem z, String setId, int order) => DhikrItem(
    id: z.id,
    category: setId,
    order: order,
    count: z.count,
    title: z.title,
    arabic: z.arabic,
    translationFa: z.translationFa,
    translationKu: z.translationKu,
    virtue: z.virtue,
    source: z.source,
  );

  /// Arabic folded for duplicate detection: no harakat, tatweel or
  /// punctuation; alef/yeh/teh-marbuta variants unified; first 40 letters.
  static String arabicKey(String s) {
    final folded = _fold(s);
    return folded.length > 40 ? folded.substring(0, 40) : folded;
  }

  static String _fold(String s) {
    return s
        .replaceAll(RegExp('[ً-ٰٟۖ-ۭـ]'), '')
        .replaceAll(RegExp('[أإآٱ]'), 'ا')
        .replaceAll('ى', 'ي')
        .replaceAll('ة', 'ه')
        .replaceAll(RegExp('[^ء-ي]'), '');
  }
}
