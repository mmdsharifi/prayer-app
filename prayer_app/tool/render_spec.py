#!/usr/bin/env python3
"""Render a spec in docs/specs/*.md to a standalone HTML page for reading.

Usage: python3 tool/render_spec.py docs/specs/000-islamic-reference.md

A small Markdown subset (headings, paragraphs, lists, tables, code blocks,
blockquotes, bold, inline code, links). Mobbin screen links get a thumbnail
gallery under the section that cites them.
"""
import html
import re
import sys
from pathlib import Path

# Mobbin screen id -> (app, image url). Image URLs expire ~30 days after
# 2026-12-10; the mobbin_url links stay valid.
MOBBIN = {
    '429adfc3-b185-499a-bc72-1c9ba0d36fce': ('Headway: Read / Listen toggle', 'https://mobbin.com/api/mcp/short/bp8A5pwG'),
    '9f487f5f-2f6c-4cd5-94ab-01616381033a': ('Matter: docked mini-player', 'https://mobbin.com/api/mcp/short/R738YSUF'),
    '84cd6e03-e4e3-4dbc-a7b1-671990c1e75b': ('ChatGPT: floating player bar', 'https://mobbin.com/api/mcp/short/KXEwKynX'),
    '8c4317cb-96fb-4fe0-a752-58da310a3f2c': ('Headspace: calm full player', 'https://mobbin.com/api/mcp/short/THQBZxdD'),
    '25ed226b-ecaf-4770-b84a-3e3f8f86bc71': ('Lightyear: scrubber + speed', 'https://mobbin.com/api/mcp/short/02a5ryjn'),
    'c38932bb-9c60-45b7-8944-94d4353c1bba': ('stoic.: time-of-day check-in', 'https://mobbin.com/api/mcp/short/uRTANOlx'),
    'cbdb39b3-1b28-4f56-9f1f-543c042780a7': ('Open: week strip + check-in', 'https://mobbin.com/api/mcp/short/quJNnwiS'),
    'd02f5f0b-11a0-4b9f-8f22-f8244ce4db15': ('How We Feel: reflection step', 'https://mobbin.com/api/mcp/short/xtBVnrOt'),
    'ed5cdc1a-8d78-4637-93f1-c6004a4fbf0e': ('Life Reset: paged reading', 'https://mobbin.com/api/mcp/short/5YhvhFiK'),
    'eb583bfa-de58-4548-8db9-1693007fc35f': ('Atoms: forgiving streaks, unscheduled habits', 'https://mobbin.com/api/mcp/short/zYSPkvsi'),
    'b8a45b5a-177f-48dc-b6af-19fe969afd03': ('Imprint: streak freezes', 'https://mobbin.com/api/mcp/short/9buEqZzY'),
    '9a2d8636-168b-4bf5-b45e-40c2f18a1829': ('5 Minute Journal: morning / evening cards', 'https://mobbin.com/api/mcp/short/SPdreAsS'),
    'c6c9906c-9389-4654-b801-64f7bad865ae': ('WHOOP: weekly dot grid with targets', 'https://mobbin.com/api/mcp/short/nJvLWUKY'),
    '290d2250-0025-4b54-8522-9cea52258fda': ('Joi: day anchored to times', 'https://mobbin.com/api/mcp/short/1qdVyclu'),
    '9f870e67-8546-49b6-8786-e479e6b87256': ('YouTube Music: synced lyrics + share', 'https://mobbin.com/api/mcp/short/qZbkEW47'),
    '5bd11b62-52a7-4ba2-b82f-35055f2b379f': ('Messenger: lyrics with scrubber', 'https://mobbin.com/api/mcp/short/Q4nKdrnJ'),
}


def inline(t: str) -> str:
    t = html.escape(t, quote=False)
    t = re.sub(r'`([^`]+)`', r'<code>\1</code>', t)
    t = re.sub(r'\*\*([^*]+)\*\*', r'<strong>\1</strong>', t)
    t = re.sub(r'(?<![\w*])_([^_]+)_(?!\w)', r'<em>\1</em>', t)
    t = re.sub(r'(?<!\*)\*([^*\s][^*]*)\*(?!\*)', r'<em>\1</em>', t)
    t = re.sub(r'\[([^\]]+)\]\(([^)]+)\)', r'<a href="\2" target="_blank" rel="noopener">\1</a>', t)
    return t


def gallery(ids):
    cards = []
    for i in ids:
        if i not in MOBBIN:
            continue
        label, img = MOBBIN[i]
        local = Path(__file__).resolve().parent.parent / 'docs/specs/img' / f'mobbin-{i[:8]}.jpg'
        if local.exists():  # local copy: works offline and after the Mobbin links expire
            img = f'img/{local.name}'
        url = f'https://mobbin.com/screens/{i}'
        cards.append(
            f'<a class="shot" href="{url}" target="_blank" rel="noopener">'
            f'<img loading="lazy" src="{img}" alt="{html.escape(label)}"><span>{html.escape(label)}</span></a>'
        )
    return f'<div class="gallery">{"".join(cards)}</div>' if cards else ''


def render(md: str) -> tuple[str, str]:
    out, toc = [], []
    lines = md.split('\n')
    i, section_ids = 0, []
    para: list[str] = []

    def flush_para():
        if para:
            out.append(f'<p>{inline(" ".join(para))}</p>')
            para.clear()

    def flush_gallery():
        if section_ids:
            out.append(gallery(list(dict.fromkeys(section_ids))))
            section_ids.clear()

    while i < len(lines):
        line = lines[i]
        section_ids.extend(re.findall(r'mobbin\.com/screens/([0-9a-f-]{36})', line))
        if line.startswith('```'):
            flush_para()
            j = i + 1
            while j < len(lines) and not lines[j].startswith('```'):
                j += 1
            out.append(f'<pre><code>{html.escape(chr(10).join(lines[i + 1:j]))}</code></pre>')
            i = j + 1
            continue
        m = re.match(r'^(#{1,4}) (.*)', line)
        if m:
            flush_para()
            flush_gallery()
            level, text = len(m.group(1)), m.group(2)
            slug = re.sub(r'[^a-z0-9]+', '-', text.lower()).strip('-')
            if level <= 3:
                toc.append((level, slug, text))
            out.append(f'<h{level} id="{slug}">{inline(text)}</h{level}>')
            i += 1
            continue
        if line.startswith('|'):
            flush_para()
            rows = []
            while i < len(lines) and lines[i].startswith('|'):
                rows.append([c.strip() for c in lines[i].strip().strip('|').split('|')])
                section_ids.extend(re.findall(r'mobbin\.com/screens/([0-9a-f-]{36})', lines[i]))
                i += 1
            head, body = rows[0], [r for r in rows[1:] if not re.match(r'^:?-+:?$', r[0] or '-')]
            th = ''.join(f'<th>{inline(c)}</th>' for c in head)
            trs = ''.join('<tr>' + ''.join(f'<td>{inline(c)}</td>' for c in r) + '</tr>' for r in body)
            out.append(f'<div class="table"><table><thead><tr>{th}</tr></thead><tbody>{trs}</tbody></table></div>')
            continue
        if re.match(r'^\s*(- |\d+\. )', line):
            flush_para()
            ordered = bool(re.match(r'^\s*\d+\. ', line))
            items = []
            while i < len(lines) and (re.match(r'^\s*(- |\d+\. )', lines[i]) or (lines[i].startswith('  ') and lines[i].strip())):
                if re.match(r'^\s*(- |\d+\. )', lines[i]):
                    items.append(re.sub(r'^\s*(- |\d+\. )', '', lines[i]))
                else:
                    items[-1] += ' ' + lines[i].strip()
                i += 1
            tag = 'ol' if ordered else 'ul'
            lis = ''.join(
                f'<li class="{"task done" if it.startswith("[x]") else "task" if it.startswith("[ ]") else ""}">'
                f'{inline(re.sub(r"^\[[ x]\] ", "", it))}</li>'
                for it in items
            )
            out.append(f'<{tag}>{lis}</{tag}>')
            continue
        if line.startswith('> '):
            flush_para()
            quote = []
            while i < len(lines) and lines[i].startswith('>'):
                quote.append(lines[i].lstrip('> '))
                i += 1
            out.append(f'<blockquote>{inline(" ".join(quote))}</blockquote>')
            continue
        if line.strip() == '---':
            flush_para()
            out.append('<hr>')
        elif not line.strip():
            flush_para()
        else:
            para.append(line.strip())
        i += 1
    flush_para()
    flush_gallery()
    toc_html = ''.join(
        f'<a class="l{lvl}" href="#{slug}">{inline(text)}</a>' for lvl, slug, text in toc
    )
    return '\n'.join(out), toc_html


CSS = """
:root{--bg:#0f172a;--card:#111c33;--line:#22304d;--text:#e2e8f0;--muted:#94a3b8;--accent:#38bdf8;--active:#34d399;--hl:#fde68a}
@media (prefers-color-scheme: light){:root{--bg:#f8fafc;--card:#fff;--line:#e2e8f0;--text:#0f172a;--muted:#64748b;--accent:#0284c7;--active:#047857;--hl:#b45309}}
*{box-sizing:border-box}html{scroll-behavior:smooth}
body{margin:0;background:var(--bg);color:var(--text);font:15px/1.7 "Vazirmatn","Estedad",-apple-system,system-ui,sans-serif}
.layout{display:grid;grid-template-columns:260px minmax(0,1fr);max-width:1240px;margin:auto}
nav{position:sticky;top:0;height:100vh;overflow:auto;padding:28px 16px;border-right:1px solid var(--line);font-size:13px}
nav a{display:block;color:var(--muted);text-decoration:none;padding:3px 8px;border-radius:6px}
nav a:hover{color:var(--text);background:var(--line)}nav a.l3{padding-left:22px;font-size:12px}nav a.l1{color:var(--text);font-weight:600}
main{padding:32px 48px 120px;min-width:0}
h1{font-size:28px;line-height:1.3}h2{margin-top:56px;padding-top:16px;border-top:1px solid var(--line)}h3{margin-top:32px;color:var(--accent)}
code{background:var(--line);padding:1px 6px;border-radius:5px;font-size:.88em}
pre{background:var(--card);border:1px solid var(--line);border-radius:12px;padding:16px;overflow:auto}pre code{background:none;padding:0}
.table{overflow:auto;border:1px solid var(--line);border-radius:12px;margin:16px 0}
table{border-collapse:collapse;width:100%;font-size:13.5px}th,td{padding:8px 12px;border-bottom:1px solid var(--line);text-align:left;vertical-align:top}
th{background:var(--card);position:sticky;top:0}tr:last-child td{border-bottom:none}
blockquote{margin:16px 0;padding:12px 16px;border-left:3px solid var(--hl);background:var(--card);border-radius:0 12px 12px 0}
a{color:var(--accent)}strong{color:var(--text)}
li.task{list-style:none;margin-left:-20px}li.task::before{content:"☐ ";color:var(--muted)}li.task.done::before{content:"☑ ";color:var(--active)}
.gallery{display:grid;grid-template-columns:repeat(auto-fill,minmax(170px,1fr));gap:16px;margin:20px 0 8px}
.shot{display:flex;flex-direction:column;gap:8px;text-decoration:none;color:var(--muted);font-size:12px}
.shot img{width:100%;border-radius:14px;border:1px solid var(--line);background:var(--card);transition:transform .2s cubic-bezier(.33,1,.68,1)}
.shot:hover img{transform:translateY(-3px)}
.note{font-size:12px;color:var(--muted)}
@media (max-width:860px){.layout{grid-template-columns:1fr}nav{display:none}main{padding:20px 18px 80px}}
"""


def main():
    src = Path(sys.argv[1])
    body, toc = render(src.read_text(encoding='utf-8'))
    title = src.stem
    page = f"""<!doctype html><html lang="en"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1"><title>{title}</title>
<style>{CSS}</style></head><body><div class="layout"><nav>{toc}</nav><main>
<p class="note">Generated from <code>{src.as_posix()}</code> by <code>tool/render_spec.py</code>. Edit the Markdown, then re-run. Screenshots are Mobbin references, inlined from <code>docs/specs/img/</code>; click one to open it on Mobbin.</p>
{body}</main></div></body></html>"""
    out = src.with_suffix('.html')
    out.write_text(page, encoding='utf-8')
    print(out)


if __name__ == '__main__':
    main()
