#!/usr/bin/env python3
"""Extracts reference data from the Alamal HTML into versioned assets.

    python3 -I tool/extract_alamal.py <alamal.html>
    python3 -I tool/extract_alamal.py --starter-from-packs

The second form rebuilds only hadith_starter.json from the committed packs.

The HTML is a *data* source only (spec 000 §2.3); nothing visual is taken.
Writes (and only writes) to:
  assets/alamal/{deeds,reciters,asma,kabaer,dhikr_categories,dhikr_tiles,tasbih,hadith_starter}.json
  web/packs/hadith/<category>.json.gz + manifest.json

Deterministic (DATA-01): sorted keys where order doesn't matter, fixed gzip
mtime, no timestamps. JS literals are parsed with a small tokenizer, never
evaluated.
"""
import gzip
import hashlib
import json
import os
import re
import sys

VERSION = 1
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ASSETS = os.path.join(ROOT, 'assets', 'alamal')
PACKS = os.path.join(ROOT, 'web', 'packs', 'hadith')

# Hadith categories, in the HTML's order, with their Persian names.
CATEGORIES = [
    ('quran', 'قرآن کریم و علوم آن'),
    ('hadith', 'حدیث و علوم آن'),
    ('aqidah', 'عقیده'),
    ('fiqh', 'فقه و اصول فقه'),
    ('dawah', 'دعوت و احتساب'),
    ('sirah', 'سیرت و تاریخ'),
    ('fadail', 'فضائل و آداب'),
]
STARTER_PER_CATEGORY = 8
# Sub-topics the daily hadith prefers on their days (HDT-04); the starter
# carries a few of each so the preference works before any download.
STARTER_TOPICS = ('jumuah', 'ramadan', 'hajj')
STARTER_PER_TOPIC = 3
STARTER_FIELDS = ('id', 'cat', 'sub', 'title', 'ar', 'fa', 'grade', 'takhrij')


def _sahih_shortest(items):
    sahih = [h for h in items if h['fa'] and h['grade'].startswith('صحیح')]
    return sorted(sahih, key=lambda h: (len(h['fa']), h['id']))


def build_starter(corpus):
    """The shortest sahih items per category, plus a few per daily topic."""
    picked = []
    for cat, _ in CATEGORIES:
        picked += _sahih_shortest(h for h in corpus if h['cat'] == cat)[:STARTER_PER_CATEGORY]
    ids = {h['id'] for h in picked}
    for topic in STARTER_TOPICS:
        extra = [h for h in _sahih_shortest(h for h in corpus if h['sub'] == topic) if h['id'] not in ids]
        for h in extra[:STARTER_PER_TOPIC]:
            picked.append(h)
            ids.add(h['id'])
    return [{k: h[k] for k in STARTER_FIELDS} for h in picked]


# ── JS literal parsing ──────────────────────────────────────────────────────

_TOKEN = re.compile(
    r"""\s*(?:
        (?P<str>'(?:[^'\\]|\\.)*'|"(?:[^"\\]|\\.)*")
      | (?P<num>-?\d+(?:\.\d+)?)
      | (?P<word>[A-Za-z_$][\w$]*)
      | (?P<punct>[\[\]{}:,])
      | (?P<comment>//[^\n]*|/\*.*?\*/)
    )""",
    re.S | re.X,
)
_ESCAPES = {'n': '\n', 't': '\t', 'r': '\r', '\\': '\\', "'": "'", '"': '"', '/': '/'}


def _unquote(s):
    body, out, i = s[1:-1], [], 0
    while i < len(body):
        ch = body[i]
        if ch == '\\':
            nxt = body[i + 1]
            if nxt == 'u':
                out.append(chr(int(body[i + 2:i + 6], 16)))
                i += 6
                continue
            out.append(_ESCAPES.get(nxt, nxt))
            i += 2
            continue
        out.append(ch)
        i += 1
    return ''.join(out)


def _tokens(src, start):
    pos = start
    while True:
        m = _TOKEN.match(src, pos)
        if not m:
            raise ValueError(f'unexpected input at {pos}: {src[pos:pos + 40]!r}')
        pos = m.end()
        if m.group('comment'):
            continue
        kind = m.lastgroup
        yield kind, m.group(kind), pos


def parse_js_value(src, start):
    """Parses the array/object literal starting at src[start]."""
    it = _tokens(src, start)

    def value(tok):
        kind, text, _ = tok
        if kind == 'str':
            return _unquote(text)
        if kind == 'num':
            return float(text) if '.' in text else int(text)
        if kind == 'word':
            return {'true': True, 'false': False, 'null': None}[text]
        if text == '[':
            items = []
            while True:
                t = next(it)
                if t[1] == ']':
                    return items
                items.append(value(t))
                t = next(it)
                if t[1] == ']':
                    return items
                assert t[1] == ',', t
        if text == '{':
            obj = {}
            while True:
                t = next(it)
                if t[1] == '}':
                    return obj
                key = _unquote(t[1]) if t[0] == 'str' else t[1]
                assert next(it)[1] == ':'
                obj[key] = value(next(it))
                t = next(it)
                if t[1] == '}':
                    return obj
                assert t[1] == ',', t
        raise ValueError(f'unexpected token {tok}')

    return value(next(it))


def js_array(src, name):
    m = re.search(r'(?:var|const|let)\s+' + re.escape(name) + r'\s*=\s*\[', src)
    if not m:
        raise SystemExit(f'missing array {name}')
    return parse_js_value(src, m.end() - 1)


# ── Writers ─────────────────────────────────────────────────────────────────

def dump(obj):
    return (json.dumps(obj, ensure_ascii=False, indent=1) + '\n').encode('utf-8')


def write(path, data):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, 'wb') as f:
        f.write(data)


def clean(s):
    return re.sub(r'\s+', ' ', s or '').strip()


# ── Extraction ──────────────────────────────────────────────────────────────

def deed(d, extra=None):
    out = {
        'id': d['id'],
        'title': clean(d['t']),
        'subtitle': clean(d.get('s')),
        'points': d['p'],
        'arabic': clean(d['ar']),
        'fa': clean(d['fa']),
        'ref': clean(d['ref']),
    }
    if 'harm' in d:
        out['harm'] = clean(re.sub(r'^زیان:\s*', '', d['harm']))
    if extra is not None:
        out['extra'] = extra
    return out


_NUM_PREFIX = re.compile(r'^[0-9۰-۹]+\.\s*')


def hadith(h, legacy_id):
    out = {
        'id': h['id'] or legacy_id,
        'cat': h['cat'],
        'sub': h.get('sub') or '',
        'title': clean(h['title']),
        'ar': (h.get('hadith_text_ar') or '').strip(),
        'fa': (h.get('hadith_text') or '').strip(),
        'explanation': (h.get('explanation') or '').strip(),
        'benefits': (h.get('benefits') or '').strip(),
        'grade': clean(h.get('grade')).strip('[]').strip(),
        'takhrij': clean(h.get('takhrij')).strip('[]').strip(),
        'link': h.get('link') or '',
    }
    if h.get('coll'):
        out['collection'] = clean(h['coll'])
    return out


def starter_from_packs():
    corpus = []
    for cat, _ in CATEGORIES:
        with gzip.open(os.path.join(PACKS, f'{cat}.json.gz'), 'rt', encoding='utf-8') as f:
            corpus += json.load(f)['items']
    starter = build_starter(corpus)
    write(os.path.join(ASSETS, 'hadith_starter.json'), dump({'version': VERSION, 'items': starter}))
    print(f'starter {len(starter)}')


def main():
    if sys.argv[1:] == ['--starter-from-packs']:
        return starter_from_packs()
    if len(sys.argv) != 2:
        raise SystemExit(__doc__)
    with open(sys.argv[1], encoding='utf-8') as f:
        src = f.read()

    # Deeds (muhasaba): the base lists plus the sins a later patch appended.
    good = [deed(d) for d in js_array(src, 'GOOD')]
    sins = [deed(d, extra=False) for d in js_array(src, 'SINS')]
    sins += [deed(d, extra=True) for d in js_array(src, 'extraSins')]
    write(os.path.join(ASSETS, 'deeds.json'), dump({'version': VERSION, 'good': good, 'sins': sins}))

    reciters = [
        {k: r[k] for k in ('key', 'name', 'ayahFolder', 'surahServer')}
        for r in js_array(src, 'RECITERS_AYAH_V18')
    ]
    write(os.path.join(ASSETS, 'reciters.json'), dump({'version': VERSION, 'reciters': reciters}))

    names = [
        {'arabic': a, 'name': clean(n), 'meaning': clean(m)}
        for a, n, m in js_array(src, 'ASMA_LIST')
    ]
    write(os.path.join(ASSETS, 'asma.json'), dump({'version': VERSION, 'names': names}))

    kabaer = [
        {
            'title': clean(_NUM_PREFIX.sub('', k['t'])),
            'arabic': clean(k['ar']),
            'fa': clean(k['fa']),
            'ref': clean(k['ref']),
        }
        for k in js_array(src, 'KABAER_ITEMS') + js_array(src, 'EXTENDED_KABAER')
    ]
    write(os.path.join(ASSETS, 'kabaer.json'), dump({'version': VERSION, 'items': kabaer}))

    categories = [
        {
            'id': c['id'].removeprefix('cat-'),
            'title': clean(c['title']),
            'items': [
                {
                    'title': clean(i.get('h')),
                    'arabic': clean(i.get('ar')),
                    'fa': clean(i.get('fa')),
                    'ref': clean(i.get('src')),
                }
                for i in c['items']
            ],
        }
        for c in js_array(src, 'CATEGORIES_33')
    ]
    write(
        os.path.join(ASSETS, 'dhikr_categories.json'),
        dump({'version': VERSION, 'categories': categories}),
    )

    # Dhikr situation tiles (DHK-01) and the free counter's phrases (DHK-04).
    tiles = [
        {
            'id': t['id'],
            'title': clean(t['label']),
            'items': [
                {
                    'title': clean(i.get('h')),
                    'arabic': clean(i.get('ar')),
                    'fa': clean(i.get('fa')),
                    'ref': clean(i.get('src')),
                }
                for i in t['dhikr']
            ],
        }
        for t in js_array(src, 'TILES_5903')
    ]
    write(os.path.join(ASSETS, 'dhikr_tiles.json'), dump({'version': VERSION, 'tiles': tiles}))
    sel = re.search(r'<select id="hd-sel"[^>]*>(.*?)</select>', src, re.S).group(1)
    phrases = [clean(v) for v in re.findall(r'<option value="([^"]+)"', sel)]
    write(os.path.join(ASSETS, 'tasbih.json'), dump({'version': VERSION, 'phrases': phrases}))

    # Hadith: per-category gzip packs (downloaded on demand) + a small starter.
    m = re.search(r'<script type="application/json" id="sahih-data">(.*?)</script>', src, re.S)
    raw = json.loads(m.group(1))
    legacy = 0
    corpus = []
    for h in raw:
        lid = None
        if not h['id']:
            legacy += 1
            lid = f'l{legacy:03d}'
        corpus.append(hadith(h, lid))
    ids = [h['id'] for h in corpus]
    assert len(ids) == len(set(ids)), 'hadith ids must be unique'

    manifest = {'version': VERSION, 'total': len(corpus), 'files': []}
    for cat, title in CATEGORIES:
        items = sorted((h for h in corpus if h['cat'] == cat), key=lambda h: h['id'])
        body = json.dumps(
            {'version': VERSION, 'category': cat, 'items': items},
            ensure_ascii=False,
            separators=(',', ':'),
        ).encode('utf-8')
        packed = gzip.compress(body, compresslevel=9, mtime=0)
        name = f'{cat}.json.gz'
        write(os.path.join(PACKS, name), packed)
        manifest['files'].append({
            'category': cat,
            'title': title,
            'file': name,
            'count': len(items),
            'bytes': len(packed),
            'sha256': hashlib.sha256(packed).hexdigest(),
        })
    assert sum(f['count'] for f in manifest['files']) == len(corpus), 'unknown category'
    write(os.path.join(PACKS, 'manifest.json'), dump(manifest))
    write(
        os.path.join(ASSETS, 'hadith_starter.json'),
        dump({'version': VERSION, 'items': build_starter(corpus)}),
    )

    print(
        f'deeds {len(good)}+{len(sins)} · reciters {len(reciters)} · names {len(names)} · '
        f'kabaer {len(kabaer)} · dhikr categories {len(categories)} · '
        f'tiles {len(tiles)} · tasbih {len(phrases)} · '
        f'hadith {len(corpus)} in {len(manifest["files"])} packs '
        f'({sum(f["bytes"] for f in manifest["files"]) / 1024:.0f} KB gz)'
    )


if __name__ == '__main__':
    main()
