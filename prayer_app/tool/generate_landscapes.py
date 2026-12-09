#!/usr/bin/env python3
"""Generates assets/scenes/landscape_<phase>.svg (back: mountains, forest, lake) and
landscape_<phase>_front.svg (near bank, trees, meadow). The app draws lake ripples
between the two so water effects never cover the trees.

Element ids carry a type prefix (rock-, ground-, tree-, leaf-, glow-, ever-,
flower-) that SeasonColorMapper (lib/ui/background/season.dart) uses to
recolour the same file for spring/summer/autumn/winter.

Natural look comes from a few rules rather than hand-drawn detail:
  * Aerial perspective: every layer's colour is mixed toward the horizon sky
    colour by its distance, so far ridges fade into the sky.
  * One light source per phase: trees/ridges get a soft rim on the side facing
    the sun (east = right in the morning, west = left in the evening).
  * The lake mirrors the sky gradient and the far shore.
  * Deterministic noise (fixed seeds) so every phase has the same geography.

Only paths + linear/radial gradients + one clipPath are used (no filters or
masks) so flutter_svg renders it exactly. The app rasterizes it once.

Usage: python3 tool/generate_landscapes.py   (from prayer_app/)
"""
import math
import re
import os
import random

W, H = 1200, 700
LAKE_TOP, LAKE_BOTTOM = 498, 566  # ripples in ambient_particles.dart sit at y≈0.74–0.77
OUT = os.path.join(os.path.dirname(__file__), '..', 'assets', 'scenes')

# ───────────────────────── colour helpers ─────────────────────────

def hx(c):
    c = c.lstrip('#')
    return tuple(int(c[i:i + 2], 16) for i in (0, 2, 4))


def css(rgb):
    return '#%02x%02x%02x' % tuple(max(0, min(255, round(v))) for v in rgb)


def mix(a, b, t):
    a, b = hx(a) if isinstance(a, str) else a, hx(b) if isinstance(b, str) else b
    return tuple(a[i] + (b[i] - a[i]) * t for i in range(3))


def mixc(a, b, t):
    return css(mix(a, b, t))


# ───────────────────────── phases ─────────────────────────
# horizon/zenith match the sky gradients in LandscapeSvg.skyGradient.
# dark: how much the ground sinks toward night; light: sun/moon colour;
# sun_side: +1 light from the right (east), -1 from the left (west), 0 overhead.
PHASES = {
    'dawn':      dict(haze='#9d5b8f', horizon='#f9a8d4', zenith='#3b2370', light='#fde68a', dark=0.45, sun_side=+1, warmth=0.30, stars=False),
    'morning':   dict(haze='#b9d3e8', horizon='#dbeafe', zenith='#38bdf8', light='#fff7d6', dark=0.00, sun_side=+1, warmth=0.08, stars=False),
    'noon':      dict(haze='#a9cbe3', horizon='#d6eefc', zenith='#0284c7', light='#ffffff', dark=0.00, sun_side=0,  warmth=0.00, stars=False),
    'afternoon': dict(haze='#c9b99a', horizon='#fde7b0', zenith='#0ea5e9', light='#fde68a', dark=0.05, sun_side=-1, warmth=0.18, stars=False),
    'sunset':    dict(haze='#6b2f5c', horizon='#f59e0b', zenith='#4c1d95', light='#fb923c', dark=0.50, sun_side=-1, warmth=0.40, stars=False),
    'evening':   dict(haze='#3b2a6e', horizon='#4c1d95', zenith='#0f172a', light='#a5b4fc', dark=0.72, sun_side=-1, warmth=0.00, stars=True),
    'night':     dict(haze='#2a3a5c', horizon='#1e293b', zenith='#020617', light='#c7d2fe', dark=0.74, sun_side=+1, warmth=0.00, stars=True),
    'midnight':  dict(haze='#1f2b47', horizon='#0f172a', zenith='#020617', light='#c7d2fe', dark=0.8, sun_side=+1, warmth=0.00, stars=True),
}
NIGHT_INK = '#0b1026'

# Daylight base colours of the land (Zagros-like: olive rock, meadow greens).
BASE = dict(
    rock_far='#5b6c78', rock_mid='#55705f', rock_near='#466247',
    forest='#2f5a3a', shore='#4d7c3a', hill_back='#5d8f3e', hill_front='#4a7d32',
    meadow_dark='#2f5d27', foliage_dark='#1f4a2c', foliage_mid='#2f6b3a',
    foliage_light='#5e9b4a', cypress='#24533a', trunk='#4a3426',
)


def lit(base, p, haze=0.0):
    """Base daylight colour -> phase colour with darkness, warmth and haze."""
    c = mix(base, NIGHT_INK, p['dark'])
    c = mix(c, p['light'], p['warmth'] * 0.35)
    c = mix(c, p['haze'], haze)
    return css(c)


# ───────────────────────── geometry helpers ─────────────────────────

def ridge(seed, base_y, amp, roughness=0.55, points=48, peaks=()):
    """Midpoint-displacement ridge line across the full width."""
    rnd = random.Random(seed)
    n = 64
    ys = [0.0] * (n + 1)
    step, scale = n, amp
    ys[0], ys[n] = rnd.uniform(-amp, amp) * 0.4, rnd.uniform(-amp, amp) * 0.4
    while step > 1:
        half = step // 2
        for i in range(half, n, step):
            ys[i] = (ys[i - half] + ys[i + half]) / 2 + rnd.uniform(-scale, scale)
        step, scale = half, scale * roughness
    pts = []
    for i in range(points + 1):
        x = W * i / points
        f = i / points * n
        lo = int(f)
        y = ys[min(lo, n)] + (ys[min(lo + 1, n)] - ys[min(lo, n)]) * (f - lo)
        for (px, ph, pw) in peaks:  # sculpted landmark peaks
            y -= ph * math.exp(-((x - px) / pw) ** 2)
        pts.append((x, base_y + y))
    return pts


def smooth_path(pts, close_to=None):
    """Catmull-Rom through pts -> cubic Bézier path string."""
    d = [f'M{pts[0][0]:.0f} {pts[0][1]:.0f}']
    for i in range(len(pts) - 1):
        p0 = pts[i - 1] if i > 0 else pts[i]
        p1, p2 = pts[i], pts[i + 1]
        p3 = pts[i + 2] if i + 2 < len(pts) else p2
        c1 = (p1[0] + (p2[0] - p0[0]) / 6, p1[1] + (p2[1] - p0[1]) / 6)
        c2 = (p2[0] - (p3[0] - p1[0]) / 6, p2[1] - (p3[1] - p1[1]) / 6)
        d.append(f'C{c1[0]:.0f} {c1[1]:.0f} {c2[0]:.0f} {c2[1]:.0f} {p2[0]:.0f} {p2[1]:.0f}')
    if close_to is not None:
        d.append(f'L{W} {close_to} L0 {close_to}Z')
    return ''.join(d)


_uid = [0]


def tag(kind):
    """Unique id with a type prefix; the app recolours by prefix per season."""
    _uid[0] += 1
    return f'{kind}-{_uid[0]}'


def vgrad(gid, stops, kind=None):
    s = ''.join(f'<stop' + (f' id="{tag(kind)}"' if kind else '') + f' offset="{o}" stop-color="{c}"'
                + (f' stop-opacity="{a}"' if a != 1 else '') + '/>' for o, c, a in stops)
    return f'<linearGradient id="{gid}" x1="0" y1="0" x2="0" y2="1">{s}</linearGradient>'


def hgrad(gid, stops):
    s = ''.join(f'<stop offset="{o}" stop-color="{c}"' + (f' stop-opacity="{a}"' if a != 1 else '') + '/>'
                for o, c, a in stops)
    return f'<linearGradient id="{gid}" x1="0" y1="0" x2="1" y2="0">{s}</linearGradient>'


def conifer_band(seed, y_fn, x0, x1, min_h, max_h, density=0.9):
    """A single path of overlapping fir silhouettes standing on y_fn(x)."""
    rnd = random.Random(seed)
    d, x = [], x0
    while x < x1:
        h = rnd.uniform(min_h, max_h)
        w = h * rnd.uniform(0.34, 0.44)
        base = y_fn(x) + 2
        tip = base - h
        # Slightly ragged sides: two tiers read as branches at a distance.
        d.append(f'M{x - w / 2:.0f} {base:.0f}L{x - w * 0.18:.0f} {tip + h * 0.45:.0f}'
                 f'L{x - w * 0.3:.0f} {tip + h * 0.47:.0f}L{x:.0f} {tip:.0f}'
                 f'L{x + w * 0.3:.0f} {tip + h * 0.47:.0f}L{x + w * 0.18:.0f} {tip + h * 0.45:.0f}'
                 f'L{x + w / 2:.0f} {base:.0f}Z')
        x += w * rnd.uniform(0.45, 0.8) / density
    return ''.join(d)


def y_on(pts):
    def f(x):
        i = min(int(x / (W / (len(pts) - 1))), len(pts) - 2)
        (xa, ya), (xb, yb) = pts[i], pts[i + 1]
        return ya + (yb - ya) * (x - xa) / (xb - xa)
    return f


def blob(cx, cy, r, rnd, lobes=6):
    """Organic rounded foliage mass (integer coords keep the file small)."""
    pts = []
    for i in range(lobes):
        a = 2 * math.pi * i / lobes + rnd.uniform(-0.2, 0.2)
        rr = r * rnd.uniform(0.82, 1.08)
        pts.append((cx + math.cos(a) * rr, cy + math.sin(a) * rr * 0.86))
    d = [f'M{(pts[0][0] + pts[-1][0]) / 2:.0f} {(pts[0][1] + pts[-1][1]) / 2:.0f}']
    for i in range(lobes):
        p, q = pts[i], pts[(i + 1) % lobes]
        d.append(f'Q{p[0]:.0f} {p[1]:.0f} {(p[0] + q[0]) / 2:.0f} {(p[1] + q[1]) / 2:.0f}')
    return ''.join(d) + 'Z'


def deciduous(seed, x, ground, size, p, haze=0.0):
    """Broadleaf tree: trunk + three-tone canopy lit from the sun side."""
    rnd = random.Random(seed)
    side = p['sun_side']
    trunk = lit(BASE['trunk'], p, haze)
    dark, mid, light = (lit(BASE[k], p, haze) for k in ('foliage_dark', 'foliage_mid', 'foliage_light'))
    rim = mixc(light, p['light'], 0.35 if p['dark'] < 0.6 else 0.15)
    h = size * 1.9
    out = [f'<path d="M{x - size * 0.07:.1f} {ground:.1f}Q{x - size * 0.02:.1f} {ground - h * 0.4:.1f} {x - size * 0.03:.1f} {ground - h * 0.62:.1f}'
           f'L{x + size * 0.04:.1f} {ground - h * 0.62:.1f}Q{x + size * 0.03:.1f} {ground - h * 0.4:.1f} {x + size * 0.09:.1f} {ground:.1f}Z" fill="{trunk}"/>']
    cy = ground - h * 0.72
    masses = [(x + rnd.uniform(-0.35, 0.35) * size, cy + rnd.uniform(-0.25, 0.2) * size, size * rnd.uniform(0.42, 0.58))
              for _ in range(6)]
    masses.append((x, cy - size * 0.1, size * 0.62))
    out.append(f'<path id="{tag("tree")}" d="{"".join(blob(mx, my, r, rnd) for mx, my, r in masses)}" fill="{dark}"/>')
    # Mid tone: same masses shrunk and nudged toward the light (up + sun side).
    dx = side * size * 0.08
    out.append(f'<path id="{tag("leaf")}" d="{"".join(blob(mx + dx, my - size * 0.07, r * 0.78, rnd) for mx, my, r in masses)}" fill="{mid}"/>')
    # Rim light: small clusters only on the lit edge — never a cap over the top.
    lit_masses = sorted(masses, key=lambda m: (m[0] * (side or 0.0001)) - m[1] * 0.6, reverse=True)[:3]
    dxl = side * size * 0.2 if side else 0
    out.append(f'<path id="{tag("glow")}" d="{"".join(blob(mx + dxl, my - size * 0.14, r * 0.42, rnd, 5) for mx, my, r in lit_masses)}" fill="{rim}" opacity="0.75"/>')
    return ''.join(out)


def cypress(seed, x, ground, h, p, haze=0.0):
    """Tall slender cypress / poplar, common on Iranian farmland edges."""
    rnd = random.Random(seed)
    w = h * rnd.uniform(0.16, 0.2)
    c = lit(BASE['cypress'], p, haze)
    rimc = mixc(lit(BASE['foliage_light'], p, haze), p['light'], 0.2)
    body = (f'M{x:.1f} {ground - h:.1f}C{x + w * 0.75:.1f} {ground - h * 0.7:.1f} {x + w * 0.62:.1f} {ground - h * 0.15:.1f} {x + w * 0.1:.1f} {ground:.1f}'
            f'L{x - w * 0.1:.1f} {ground:.1f}C{x - w * 0.62:.1f} {ground - h * 0.15:.1f} {x - w * 0.75:.1f} {ground - h * 0.7:.1f} {x:.1f} {ground - h:.1f}Z')
    s = p['sun_side'] or 1
    rim = (f'M{x:.1f} {ground - h + 3:.1f}C{x + s * w * 0.7:.1f} {ground - h * 0.68:.1f} {x + s * w * 0.58:.1f} {ground - h * 0.2:.1f} {x + s * w * 0.2:.1f} {ground - 3:.1f}'
           f'C{x + s * w * 0.35:.1f} {ground - h * 0.3:.1f} {x + s * w * 0.4:.1f} {ground - h * 0.65:.1f} {x:.1f} {ground - h + 3:.1f}Z')
    return f'<path id="{tag("ever")}" d="{body}" fill="{c}"/><path id="{tag("ever")}" d="{rim}" fill="{rimc}" opacity="0.55"/>'


def grass_tufts(seed, y_fn, x0, x1, count, color, hmin=6, hmax=13):
    rnd = random.Random(seed)
    d = []
    for _ in range(count):
        x = rnd.uniform(x0, x1)
        y = y_fn(x) + rnd.uniform(1, 6)
        for _ in range(rnd.randint(3, 5)):
            bx = x + rnd.uniform(-4, 4)
            h = rnd.uniform(hmin, hmax)
            lean = rnd.uniform(-4, 4)
            d.append(f'M{bx - 1.1:.1f} {y:.1f}Q{bx + lean * 0.3:.1f} {y - h * 0.6:.1f} {bx + lean:.1f} {y - h:.1f}Q{bx + lean * 0.2 + 0.6:.1f} {y - h * 0.5:.1f} {bx + 1.1:.1f} {y:.1f}Z')
    return f'<path id="{tag("ground")}" d="{"".join(d)}" fill="{color}"/>'


def flowers(seed, y_fn, x0, x1, count, colors, p):
    rnd = random.Random(seed)
    groups = {c: [] for c in colors}
    for _ in range(count):
        x = rnd.uniform(x0, x1)
        y = y_fn(x) + rnd.uniform(8, 60)
        r = rnd.uniform(1.4, 2.4)
        groups[rnd.choice(colors)].append(f'M{x - r:.1f} {y:.1f}a{r:.1f} {r:.1f} 0 1 0 {2 * r:.1f} 0a{r:.1f} {r:.1f} 0 1 0 {-2 * r:.1f} 0Z')
    op = 0.85 if p['dark'] < 0.6 else 0.35
    return ''.join(f'<path id="{tag("flower")}" d="{"".join(v)}" fill="{lit(c, p) if p["dark"] > 0.6 else c}" opacity="{op}"/>' for c, v in groups.items() if v)


# ───────────────────────── scene ─────────────────────────

def build(name, p):
    _uid[0] = 0  # same ids in every phase
    defs, body = [], []
    hz, zen = p['horizon'], p['zenith']

    # Geography (identical for every phase).
    far = ridge(11, 372, 60, roughness=0.62, peaks=((300, 85, 55), (360, 40, 40), (820, 110, 60), (880, 60, 45), (1060, 50, 45)))
    second = ridge(23, 412, 38, roughness=0.6, peaks=((560, 50, 70), (980, 35, 60)))
    mid = ridge(37, 452, 22, roughness=0.5)
    shore = [(x, LAKE_TOP + 4 * math.sin(x / 90) - 3) for x in range(0, W + 1, 25)]
    near_bank = ridge(41, LAKE_BOTTOM - 4, 6, roughness=0.4)
    hill_back = ridge(53, 600, 26, roughness=0.45, peaks=((250, 22, 160), (930, 28, 180)))
    hill_front = ridge(67, 650, 22, roughness=0.45, peaks=((620, 18, 200),))

    # 1. Far range: almost sky-coloured, faint sun-side rim.
    defs.append(vgrad('gFar', kind='rock', stops=[(0, lit(BASE['rock_far'], p, 0.4), 1), (1, lit(BASE['rock_far'], p, 0.72), 1)]))
    body.append(f'<path d="{smooth_path(far, H)}" fill="url(#gFar)"/>')
    if p['dark'] < 0.8:
        rim_dx = 6 * (p['sun_side'] or 0)
        shifted = [(x + rim_dx, y + 3) for x, y in far]
        body.append(f'<path d="{smooth_path(far)}L{W} {far[-1][1] + 10:.0f}L{smooth_path(list(reversed(shifted)))[1:]}Z" fill="{mixc(p["light"], hz, 0.3)}" opacity="{0.22 if p["dark"] < 0.4 else 0.12}"/>')

    # 2. Second range + haze at its foot.
    defs.append(vgrad('gSecond', kind='rock', stops=[(0, lit(BASE['rock_mid'], p, 0.45), 1), (1, lit(BASE['rock_mid'], p, 0.72), 1)]))
    body.append(f'<path d="{smooth_path(second, H)}" fill="url(#gSecond)"/>')
    defs.append(vgrad('gHaze', [(0, p['haze'], 0), (0.55, p['haze'], 0.4 if p['dark'] < 0.7 else 0.3), (1, p['haze'], 0)]))
    body.append(f'<rect x="0" y="400" width="{W}" height="80" fill="url(#gHaze)"/>')

    # 3. Mid range, forested ridgeline.
    defs.append(vgrad('gMid', kind='ground', stops=[(0, lit(BASE['rock_near'], p, 0.28), 1), (1, lit(BASE['rock_near'], p, 0.45), 1)]))
    body.append(f'<path d="{smooth_path(mid, H)}" fill="url(#gMid)"/>')
    body.append(f'<path id="{tag("ever")}" d="{conifer_band(5, y_on(mid), 0, W, 10, 20, 0.55)}" fill="{lit(BASE["forest"], p, 0.32)}"/>')

    # 4. Far-shore forest (darker, closer) standing on the shoreline.
    forest_col = lit(BASE['forest'], p, 0.12)
    defs.append(vgrad('gShoreLand', kind='ground', stops=[(0, lit(BASE['shore'], p, 0.25), 1), (1, lit(BASE['shore'], p, 0.1), 1)]))
    body.append(f'<path d="{smooth_path([(x, y - 14 - 6 * math.sin(x / 70)) for x, y in shore], LAKE_TOP + 2)}" fill="url(#gShoreLand)"/>')
    shore_forest = conifer_band(9, lambda x: LAKE_TOP - 12 - 6 * math.sin(x / 70), 0, W, 14, 32, 0.8)
    body.append(f'<path id="{tag("ever")}" d="{shore_forest}" fill="{forest_col}"/>')

    # 5. Lake: mirrored sky, mirrored forest, soft glints.
    lake_top_col = mixc(hz, lit('#3b6e8f', p), 0.25)
    lake_bot_col = mixc(zen, lit('#1e4a63', p), 0.55)
    defs.append(vgrad('gLake', [(0, lake_top_col, 1), (1, lake_bot_col, 1)], kind='water'))
    defs.append(f'<clipPath id="cLake"><rect x="0" y="{LAKE_TOP}" width="{W}" height="{LAKE_BOTTOM - LAKE_TOP + 8}"/></clipPath>')
    body.append(f'<rect x="0" y="{LAKE_TOP}" width="{W}" height="{LAKE_BOTTOM - LAKE_TOP + 8}" fill="url(#gLake)"/>')
    body.append(f'<g clip-path="url(#cLake)" opacity="0.38"><g transform="translate(0 {2 * LAKE_TOP}) scale(1 -1)">'
                f'<path id="{tag("ever")}" d="{shore_forest}" fill="{mixc(forest_col, lake_bot_col, 0.3)}"/></g></g>')
    defs.append(hgrad('gGlint', [(0, p['light'], 0), (0.5, p['light'], 0.5 if p['dark'] < 0.6 else 0.22), (1, p['light'], 0)]))
    rnd = random.Random(77)
    glints = ''.join(f'<rect x="{rnd.uniform(80, 1000):.0f}" y="{rnd.uniform(LAKE_TOP + 10, LAKE_BOTTOM - 6):.0f}" width="{rnd.uniform(60, 200):.0f}" height="1.4" rx="0.7" fill="url(#gGlint)"/>' for _ in range(9))
    body.append(glints)

    # Everything above is the back layer (behind the lake's animated ripples);
    # from here on is the front layer, drawn over them.
    split = len(body)

    # 6. Near bank + hills with light from above/sun side.
    bank_col = lit(BASE['hill_back'], p, 0.05)
    body.append(f'<path id="{tag("ground")}" d="{smooth_path(near_bank, H)}" fill="{bank_col}"/>')
    defs.append(vgrad('gHillBack', kind='ground', stops=[(0, mixc(lit(BASE['hill_back'], p), p['light'], 0.12), 1), (1, lit(BASE['meadow_dark'], p), 1)]))
    body.append(f'<path d="{smooth_path(hill_back, H)}" fill="url(#gHillBack)"/>')

    # 7. Trees: a centre grove (visible on phones), side groves for wide screens.
    hb = y_on(hill_back)
    trees = []
    for i, (tx, sz) in enumerate([(120, 80), (215, 58), (380, 46), (1000, 92), (1100, 64), (830, 40)]):
        trees.append(deciduous(100 + i, tx, hb(tx) + 4, sz, p))
    for i, (tx, th) in enumerate([(470, 128), (497, 108), (522, 140), (680, 118), (704, 96), (300, 84), (318, 70)]):
        trees.append(cypress(200 + i, tx, hb(tx) + 3, th, p))
    body.append(''.join(trees))

    # Shore-side small trees for scale.
    nb = y_on(near_bank)
    body.append(''.join(deciduous(300 + i, tx, nb(tx) + 2, sz, p, 0.08) for i, (tx, sz) in enumerate([(560, 20), (760, 24), (640, 16)])))

    # 8. Front meadow.
    defs.append(vgrad('gHillFront', kind='ground', stops=[(0, mixc(lit(BASE['hill_front'], p), p['light'], 0.1), 1), (1, lit(BASE['meadow_dark'], p, 0), 1)]))
    body.append(f'<path d="{smooth_path(hill_front, H)}" fill="url(#gHillFront)"/>')
    hf = y_on(hill_front)
    body.append(grass_tufts(401, hb, 0, W, 22, lit('#3f7a2c', p), 5, 10))
    body.append(grass_tufts(402, hf, 0, W, 30, lit('#2f6623', p), 8, 16))
    body.append(flowers(501, hf, 0, W, 50, ['#ffffff', '#fde68a', '#f9a8d4', '#c4b5fd'], p))

    def svg(parts):
        content = ''.join(parts)
        used = [d for d in defs if f'#{re.search(r'id="([^"]+)"', d).group(1)})' in content]
        return (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {W} {H}" preserveAspectRatio="xMidYMid slice">'
                f'<defs>{"".join(used)}</defs>{content}</svg>\n')

    return svg(body[:split]), svg(body[split:])


if __name__ == '__main__':
    for name, p in PHASES.items():
        back, front = build(name, p)
        for suffix, svg in (('', back), ('_front', front)):
            path = os.path.join(OUT, f'landscape_{name}{suffix}.svg')
            with open(path, 'w') as f:
                f.write(svg)
            print(f'{path}: {len(svg) / 1024:.1f} KB')
