# Prayer App Design System

Code lives in `lib/ui/design/` — import `design/design_system.dart`.

## Principles
- **The sky is the hero.** Content floats as frosted glass over a living, time-of-day scene. Never cover the top of the sky with opaque UI.
- **Calm, legible, Persian-first.** RTL, Estedad, generous line height for Arabic/Persian text.
- **Roles, not hex.** Widgets ask for `c.textMuted` / `c.accent`, never `Color(0xFF…)`.

## Colour roles (`AppColors`)
| Role | Dark | Light | Use |
|---|---|---|---|
| `textPrimary` | white | slate-900 | headings, values |
| `textSecondary` | slate-300 | slate-600 | body copy |
| `textMuted` | slate-400 | slate-500 | subtitles, meta |
| `accent` / `accentSoft` | sky-400 | sky-600 | links, icons, icon badges |
| `active` / `activeStrong` | emerald-400 | emerald-700 | current prayer, done |
| `highlight` / `highlightStrong` | amber-200 | amber-700 | sun, Ramadan, sunnah |
| `danger` | rose-400 | rose-600 | errors |
| `divider`, `subtleFill` | white 8% / 6% | black 6% / 4% | separators, inset rows |
| `glass*`, `glassRim`, `shadow`, `glow` | — | — | `LiquidGlassCard` only |

Get them with `AppColors.of(isDark)` or `context.colors` (under `AppTheme`).

## Type scale (`AppText`)
`display 24` · `headline 17.5` · `title 15.5` · `cardTitle 13.5` · `body 12.5` · `label 11.5` · `caption 10.5` · `micro 9.5`
Use `AppText.body.c(c.textSecondary)`.
Faces follow the script (spec 000 §7.3): Estedad for fa/ar/ckb/ur, `AppSans` (Google Sans Flex, roundness 15) for Latin locales.
Brand moments only (app name, hero lines, share cards): `AppText.brandHero 40` · `brandTitle 24` · `brandLine 19`, applied with `.brand(context)`, which picks `AppSansRounded` (roundness 60) in Latin and Estedad in RTL.
Scripture: `AppText.quran(scale)` (22 × user scale 0.8–1.6, line height 2.1), `arabic` 16 / 1.9, `translation` 13.5 / 1.8. Never use the UI scale for Qur'an text.

## Layout & shape
- Spacing (`Space`): 2 · 4 · 8 · 12 · 14 · 16 · 24 · 32. Card gap 14, page gutter 24, content max-width 880.
- Radii (`Radii`): 6 · 8 · 12 · 16 · **18 (card)** · 24 · pill.
- Glass (`Glass`): blur 30, rim 0.9 dark / 1.2 light.
- Navigation (`AppShell`): glass bottom bar (`Space.navBar` 64) under 600 dp, rail from 600, extended rail from 1200 (`Breakpoints`). Other tabs use `TabScaffold` so the sky stays behind every screen.

## Motion (`Motion`)
press 140ms · fast 200 · base 300 · slow 500 · scene 1400. UI uses `easeOutCubic`; scene changes use `easeInOutCubic`.
Every animation is one of the named patterns in `lib/ui/design/motion.dart` (spec 000 §6): `fadeThrough` (tab switch, out 90 ms then in with scale 0.92→1), `sharedAxisX` (push/pop), `containerTransform`, `hero`, `sheet` (+ `sheetSpring`), `carousel`, `listInsert`, `press`, `count`, `toggle`. Get them through `Motion.of(context, pattern)`: under reduce-motion it returns a 120 ms cross-fade. Raw `Duration(...)` outside `lib/ui/design/` fails `tool/check_rules.dart`.

## Background (`SceneBackdrop`)
Layers, back to front:
1. Landscape SVG scene (sky → sun/moon → terrain → particles), with subtle scroll parallax (off when reduce-motion is on).
2. **Atmosphere scrim**: vertical gradient tinted by `SceneAtmosphere.tint(phase)` — clear at the top, deeper behind the cards. Deepens a little as you scroll.
3. Edge vignette.
4. Static film grain (prevents gradient banding).
