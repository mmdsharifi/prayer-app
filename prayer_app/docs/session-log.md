# Session log

Short notes per milestone (spec 000 §9.5). Newest first.

## 2026-12-10 — M1 Moment engine
- `lib/core/moments/`: pure engine (`recommend`, `nextMomentChange`) over rules in
  `assets/moments.json`. A rule's `when` is a list of alternatives: prayer windows
  (`sunrise+20`, `lastThird`), `afterPrayers`, Islamic weekday / Hijri date (switching at
  maghrib, judged at the window's start), weather (`rain`, `heavyRain`, `thunder`, `wind`,
  `snow`, `rainStopped`).
- Home: `MomentCarousel` after the times bar (HOME-01). Tap opens the azkar set or
  `MomentPage` (counter); Quran links open the Quran tab until M2. "Hide for today" is
  stored in the KV store under `moments.hidden`.
- Weather now requests `wind_speed_10m`; "rain just stopped" is tracked in memory.
- Setting `showWeakNarrations` (off) gates da'if items (MOM-27, D-12).
- Not done: MOM-28 (human review of references, `reviewedBy` is null on every rule),
  MOM-33 *Bookmark* (needs BMK).
- Widget tests that render the Dashboard with real times run at 1280 px: in the test font
  every digit is a full em and the times bar overflows at phone widths (real fonts fit).
