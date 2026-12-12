import '../dhikr/dhikr_library.dart' show DhikrLibrary;

/// Deeds whose counts the app can fill in itself (MHS-02).
const autoDeedIds = {
  'morning',
  'evening',
  'quran',
  'istighfar',
  'hamd',
  'tasbih',
  'akbar',
  'tahlil',
  'hawla',
  'salawat',
};

/// Folded Arabic openings → the deed a counter phrase counts towards.
const _phraseDeeds = [
  ('استغفر', 'istighfar'),
  ('الحمدلله', 'hamd'),
  ('سبحانالله', 'tasbih'),
  ('اللهاكبر', 'akbar'),
  ('لاالهالاالله', 'tahlil'),
  ('لاحولولاقوه', 'hawla'),
  ('اللهمصلعلي', 'salawat'),
];

/// The deed a tasbih phrase counts towards, by its opening words; null for
/// phrases that aren't one of the Muhasaba dhikrs.
String? deedForPhrase(String arabic) {
  final key = DhikrLibrary.arabicKey(arabic);
  for (final (start, id) in _phraseDeeds) {
    if (key.startsWith(start)) return id;
  }
  return null;
}

/// Today's known counts (MHS-02): morning and evening adhkar finished,
/// Quran pages read, and the free counter's phrases by deed.
Map<String, int> autoCounts({
  required bool morningDone,
  required bool eveningDone,
  required int quranPages,
  required Map<String, int> tasbih,
}) {
  final out = <String, int>{
    for (final id in autoDeedIds) id: 0,
    'morning': morningDone ? 1 : 0,
    'evening': eveningDone ? 1 : 0,
    'quran': quranPages,
  };
  for (final e in tasbih.entries) {
    final id = deedForPhrase(e.key);
    if (id != null) out[id] = out[id]! + e.value;
  }
  return out;
}
