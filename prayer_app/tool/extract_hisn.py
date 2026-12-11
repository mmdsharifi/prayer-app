"""Builds assets/dhikr/hisn.json from hisnmuslim.com (Hisn al-Muslim).

    python3 -I tool/extract_hisn.py <cache-dir>

Arabic text, repeat count and audio come from the site's API
(`/api/ar/husn_ar.json` and `/api/ar/<chapter>.json`). The Persian
translation is only on the site's Persian pages (`/i/fa/<n>`); each dhikr
there carries the same audio id as the API's dhikr ID, which joins the two.
Responses are cached in <cache-dir> so a rerun does not hit the site again.
"""

import html
import json
import os
import re
import sys
import subprocess
import time

API = 'http://www.hisnmuslim.com/api/ar/'
FA = 'https://www.hisnmuslim.com/i/fa/'
OUT = os.path.join(os.path.dirname(__file__), '..', 'assets', 'dhikr', 'hisn.json')
VERSION = 2


def fetch(url, cache, name):
    path = os.path.join(cache, name)
    if os.path.exists(path):
        with open(path, encoding='utf-8-sig') as f:
            return f.read()
    # curl, not urllib: it uses the system certificate store.
    r = subprocess.run(
        ['curl', '-sL', '-m', '30', '-A', 'prayer-app-data-build', '-w', '\n%{http_code}', url],
        capture_output=True, check=True,
    )
    body, _, code = r.stdout.decode('utf-8-sig').rpartition('\n')
    if code == '404':
        return None
    if code != '200':
        raise RuntimeError(f'{url} -> HTTP {code}')
    text = body
    with open(path, 'w', encoding='utf-8') as f:
        f.write(text)
    time.sleep(0.3)  # be polite to a small volunteer site
    return text


def clean(s):
    s = html.unescape(re.sub(r'<[^>]+>', ' ', s or ''))
    s = s.replace('‏', '').replace('\r', '')
    s = re.sub(r'[ \t]+', ' ', s)
    s = re.sub(r'\s*\n\s*', '\n', s)
    return s.strip()


BISMILLAH = 'بسم الله الرحمن الرحيم'
PERSIAN = re.compile('[پچژگکی]')


def tidy_ar(s):
    """Drops the site's (( )) quote marks, marks ayah ends inside ﴿ ﴾ with ۝
    as the daily sets do, and puts each surah of a multi-surah dhikr (the
    three Quls) on its own paragraph, apart from the instructions."""
    s = s.replace('((', '').replace('))', '')
    s = re.sub(r'﴿[^﴾]*﴾', lambda m: re.sub(r'\s*\*\s*', ' ۝ ', m.group(0)), s)
    if s.count(BISMILLAH + ' ﴿') >= 2:
        parts = re.split(r'\s*(?=' + BISMILLAH + r' ﴿)', s)
        tail = re.match(r'(.*﴾\.?)\s*(.*)$', parts[-1], re.S)
        if tail and tail.group(2):
            parts[-1:] = [tail.group(1), tail.group(2)]
        s = '\n\n'.join(p.strip() for p in parts if p.strip())
    s = re.sub(r'[ \t]+', ' ', s)
    return re.sub(r' *\n *', '\n', s).strip()


def tidy_fa(s):
    """Drops lines of Quran Arabic the Persian edition repeats (they show in
    the Arabic already) and gives each surah of a multi-surah dhikr its own
    paragraph."""
    lines = [l for l in s.split('\n') if not ('﴿' in l and not PERSIAN.search(l))]
    s = '\n'.join(lines).strip()
    marker = 'به نام خداوند بخشند'
    if s.count(marker) >= 2:
        parts = re.split(r'[\s«،,]*(?=' + marker + ')', s)
        s = '\n\n'.join(p.strip() for p in parts if p.strip())
    return s.strip()


def fa_pages(cache):
    """{dhikr id: (persian, meaning)}, {dhikr id: persian chapter title} and,
    for blocks the site left without an audio id, {page number: (title,
    [(persian, meaning)])} to match by position."""
    texts, titles, orphans = {}, {}, {}
    misses = 0
    n = 0
    while misses < 3:
        page = fetch(f'{FA}{n}', cache, f'fa_{n}.html')
        n += 1
        if page is None:
            misses += 1
            continue
        page_n = n - 1
        misses = 0
        post = page.split('class="site-post"', 1)[-1]
        m = re.search(r'<h2 class="chapter-title">(.*?)</h2>', post, re.S)
        title = clean(m.group(1)) if m else ''
        for block in post.split('<div class="thikr">')[1:]:
            a = re.search(r'audio/ar/(\d*)\.mp3', block)
            if not a:
                continue
            body = re.sub(r'<span class="player">.*?</span>', '', block, flags=re.S)
            parts = body.split('<div class="meaning">', 1)
            fa = clean(parts[0])
            meaning = clean(parts[1].split('</div>', 1)[0]) if len(parts) > 1 else ''
            if not a.group(1):
                orphans.setdefault(page_n, (title, []))[1].append((fa, meaning))
                continue
            texts[int(a.group(1))] = (fa, meaning)
            titles[int(a.group(1))] = title
    return texts, titles, orphans


def main():
    cache = sys.argv[1]
    os.makedirs(cache, exist_ok=True)
    index = json.loads(fetch(API + 'husn_ar.json', cache, 'ar_index.json'))
    chapters_ar = next(iter(index.values()))
    fa, fa_titles, orphans = fa_pages(cache)

    chapters, missing = [], []
    for ch in chapters_ar:
        data = json.loads(fetch(f'{API}{ch["ID"]}.json', cache, f'ar_{ch["ID"]}.json'))
        items = []
        orphan_title, orphan_texts = orphans.get(int(ch['ID']), ('', []))
        for k, d in enumerate(next(iter(data.values()))):
            did = int(d['ID'])
            text, meaning = fa.get(did, ('', ''))
            if not text and k < len(orphan_texts):
                text, meaning = orphan_texts[k]
            if not text:
                missing.append(did)
            item = {
                'id': did,
                'ar': tidy_ar(clean(d.get('ARABIC_TEXT'))),
                'fa': tidy_fa(text),
                'repeat': int(d.get('REPEAT') or 1),
            }
            # The recitation, played from the site (DHK-05).
            if (d.get('AUDIO') or '').endswith(f'/{did}.mp3'):
                item['audio'] = did
            if meaning:
                item['note'] = meaning
            items.append(item)
        title_fa = next((fa_titles[i['id']] for i in items if i['id'] in fa_titles), orphan_title)
        chapters.append({
            'id': int(ch['ID']),
            'titleAr': clean(ch['TITLE']),
            'titleFa': title_fa,
            'items': items,
        })

    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    out = {
        'version': VERSION,
        'source': {'name': 'حصن المسلم', 'url': 'https://www.hisnmuslim.com/'},
        'chapters': chapters,
    }
    with open(OUT, 'w', encoding='utf-8') as f:
        json.dump(out, f, ensure_ascii=False, separators=(',', ':'))
    n = sum(len(c['items']) for c in chapters)
    print(f'chapters {len(chapters)} · dhikr {n} · without Persian {len(missing)} {missing[:20]}')


if __name__ == '__main__':
    main()
