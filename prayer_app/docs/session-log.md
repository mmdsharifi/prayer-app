# Session log

Short notes per milestone (spec 000 §9.5). Newest first.

## 2026-12-12 — M6 second review
- Web reminders go through the service worker (`registration.showNotification`); Android
  Chrome and iOS Home-Screen apps reject `new Notification()`. `sw.js` handles
  `notificationclick`: it focuses an open tab and posts `{type: 'notification-tap', route}`, or
  opens `./#route`. The constructor stays as a fallback, both inside try/catch.
- `ReminderScheduler.replan` catches every error in the queue (a throw used to leave `_queue`
  failed and skip all later replans) and does nothing after dispose.
- Muhasaba deed groups use two columns when the card is ≥ 560 px wide (MHS-01), so counters
  stay beside their titles on desktop.
- Still open from the review: reminder offer shown where notifications aren't supported;
  no hint when OS permission is revoked later; import drops unknown deed ids silently;
  baseline and journal saved in two writes; an open page doesn't roll over at midnight/maghrib.

## 2026-12-12 — M6 review fixes
- Muhasaba auto counts are additive: `MuhasabaSession` keeps what each source showed (KV
  `muhasaba.seen`, per calendar day) and adds only the growth to the current Muhasaba day
  (`journal.addAuto`). So counts after maghrib land on the next day, delete-all isn't refilled,
  and a source not read back yet (`tasbih.isLoaded`, `azkar.isRestored`, `reading.isLoaded`)
  is skipped instead of read as 0. First run seeds "seen" from today's journal (no doubling).
- Delete all = `MuhasabaSession.clearAll()` (journal + Quran reading log). Journal, reading
  log and tasbih writes are chained on one Future (no stale write after a clear).
- Import validates (real dates via `isIsoDate`, known deeds, counts capped), returns days or
  null, asks before replacing existing data, and says bad JSON apart from a wrong shape.
- Reminders: `_lastPlan` set only after the OS accepts; replans queued; web
  (`onlyWhileOpen`) reschedules every replan so the hourly timer picks up new slots.
- Dates: `addDays()` (calendar parts), never `add(Duration(days:))`. Quran pages count only
  after the reader scrolled by hand (`savePosition(countPage:)`).
- New rules in `tool/check_rules.dart`: `calendar-days`, `no-milestone-text`,
  `ordered-writes` (legacy `calendar-days` files baselined).

## 2026-12-12 — M6 Me, Muhasaba, reminders
- Muhasaba core in `lib/core/muhasaba/`: `deeds.dart` (20 good, 15 to avoid from
  `assets/alamal/deeds.json`; points and their subtitles dropped, D-1), `muhasaba_journal.dart`
  (KV `muhasaba`: `{days: {date: {deedId: n}}, manual: {date: [id]}, reviewed: [date]}`),
  `auto_fill.dart` (tasbih phrase → deed by folded opening words).
- `app/muhasaba_session.dart` syncs known counts (MHS-02): morning/evening from the shared azkar
  controller, Quran pages from `app/reading_log.dart` (KV `quran.read`, distinct pages per day,
  written on every `savePosition`), dhikr from the free counter. A hand-set item keeps its number.
  With the maghrib boundary, auto sync pauses from maghrib to midnight (sources are calendar days).
- Screens (`features/me/muhasaba_page.dart`): `/me/muhasaba`, `/me/muhasaba/review`,
  `/me/muhasaba/:date` (review route declared before `:date`). Week strip, 7/30-day bars, most
  consistent deed, privacy line, evening review ending with Sayyid al-Istighfar (Bukhari 6306).
- Me header (ME-01): greeting, reading streak, nights reviewed.
- Settings (SET-02) in `ui/settings/settings_more.dart`, a `part` of the settings page so it
  reuses `_section`/`_row`; hidden without `AppScope`, so the SET-01 tests are unchanged.
  Export/import is a JSON copy via the clipboard; delete-all asks first.
- Reminders: `core/reminders/reminder_plan.dart` (pure, 7-day window, ids kind×100+day),
  `app/reminder_scheduler.dart` (replans in `_applySettings` and hourly), `data/notify/`
  (`flutter_local_notifications` with UTC `TZDateTime` via `AppClock.toInstant` on iOS/Android;
  browser Notification + timers on web, next 24 h only; stub elsewhere). It cancels only its own
  ids. macOS is excluded: its AppDelegate owns the notification delegate for adhans.
- Permission is asked only from the Muhasaba offer card or a settings switch (NTF-01).
- Not done: Hijri correction setting (CAL-04, M7); notification action button and the gentler
  reminders after 3 idle days (NTF-04…06, M8); Android build folder still absent.

## 2026-12-11 — M5 Dhikr tab
- `core/dhikr/dhikr_library.dart` over `assets/dhikr/hisn.json` (132 Hisn chapters: Arabic and
  counts from the hisnmuslim.com API, Persian from its Persian edition, via `tool/extract_hisn.py`)
  and the HTML's 16 situation tiles (`assets/alamal/dhikr_tiles.json`), each topped up with its
  Hisn chapters. Set ids: `hisn-N`, tile keys, `witr` (32–33). `app/dhikr_session.dart` loads it.
- One `AzkarController` for Home and the tab; counts are per dhikr id per day, so a dhikr
  counted in one set is counted in every set that holds it (DHK-02).
- Tasbih (`features/dhikr/tasbih_page.dart`, `assets/dhikr/tasbih.json`): 13 presets with
  virtue and source, custom phrase/target, haptics, space key; counts per phrase per day.
- Audio (DHK-05): `app/dhikr_audio.dart` plays `/audio/ar/<id>.mp3`, matching daily/tile items
  to Hisn by normalised Arabic; stops Quran recitation; saved copies play first (setting on).
- Quran Arabic inside ﴿ ﴾ is drawn in the chosen Quran script (`dhikr_arabic_text.dart`).
- Share = copy to clipboard (`dhikr_copy_button.dart`), as hadith does.
- MOM-12 now opens `/dhikr/witr`; sleep adhkar are their own card MOM-12b (`/dhikr/hisn-28`).
- Not done: DHK-02's Muhasaba feed (M6), MOM-28 reference review.

## 2026-12-10 — M3 Quran audio
- Playback outlives the reader: `ui/quran/mini_player.dart` sits above the bottom bar (under
  the content beside the rail); tap opens the reader at the recited ayah (QRN-12, J3).
- Lock screen / notification / web Media Session via `audio_service` (`data/media_controls.dart`,
  started lazily on first play; tests use `NoMediaControls`). `audio_session` speech config;
  iOS `UIBackgroundModes: audio`. No Android folder yet (QRN-13).
- Offline surahs (QRN-15): `data/audio_downloads.dart` saves files as blobs
  (`audio.{reciter}.{SSS}{AAA}`, `.done` marker last), BlobStore gained `writeBytes` /
  `playableUri` (web object URL, native file URI). Download/cancel/delete in the ⋯ sheet.
- Whole-surah reciter (Minshawi with children) has no timings: `SurahTimeline` estimates the
  ayah from text length; label «حدود آیهٔ n», reader follows it, tapping an ayah seeks there.
- Web: `JustAudioEngine.play` stops before `setUrl` (a completed player replayed the old file).
- Weather: `is_day` from Open-Meteo; no «آفتابی»/sun icon at night.
- Quran scripts (QRN-16): Amiri Quran stays bundled; Scheherazade New, Lateef, Noto Naskh,
  Vazirmatn, Sahel are user downloads from jsDelivr (CORS open), saved as `font.{key}` blobs and
  registered with `dart:ui` `loadFontFromList`. Storage opens only when a downloaded script is in
  use or the Aa sheet opens (startup touching blobs hung widget tests). The ayah marker ۝n is
  always drawn in Amiri Quran: other fonts don't join ۝ with digits.

## 2026-12-10 — M2 Quran reading
- Only the Arabic ships (D-13): `assets/quran/quran.json` + `meta.json` from Tanzil via
  `tool/build_quran_assets.py` (inputs in `tool/sources/`, git-ignored). Font: Amiri Quran.
- Translations and tafsirs are packs (`assets/quran/packs.json`) downloaded from the QuranEnc
  API, 4 surahs at a time, stored whole in `BlobStore` (Cache API on web, files on native).
  All Sunni publishers (D-5, D-6): `persian_ih`, `kurdish_bamoki`, Mukhtasar fa/ckb, Saadi fa.
- `QuranSession` (on `AppSession.quran`): `loadLight()` for Home (meta, prefs, position),
  `load()` adds the 1.4 MB text. Reader routes sit on the root navigator so the Home ayah
  flies in (Hero); `appDirectionBuilder` makes every root route RTL.
- Reader: continuous list with a centre sliver (scrolls both ways from the target); the
  position is measured after layout on scroll end.
- Tests: `test/helpers/quran_fakes.dart` (MockClient over recorded fixtures, memory stores).
  Real file I/O, `compute` and `runAsync` asset loads hang in widget tests: decode assets with
  `bundle.load` + `utf8.decode`, and wait on setup by alternating `runAsync` and `pump`.
- The local server has no SPA fallback; deep links work as `#/quran/2/255`.
- Index: one search (surah, «جزء ۳», «صفحه ۲۵», «۲:۲۵۵», words in the Arabic or translation via
  `core/quran/quran_search.dart`, folded lazily), surahs grouped under sticky juz headers
  (`SliverMainAxisGroup` + pinned `SliverPersistentHeader`; the header child must fill its full
  extent or the sliver geometry asserts).
- Recitation (D-14): `core/quran/recitation.dart` (reciters, URLs, `RecitationPlan`),
  `app/recitation_session.dart` over `data/audio_engine.dart` (`just_audio`; tests use
  `test/helpers/fake_audio.dart`). EveryAyah per ayah; Minshawi's children edition is whole
  surahs from mp3quran (no ayah timings exist for it). EveryAyah's Husary Muallim is plain Husary.
- Not done: Mushaf mode (QRN-02), Bookmark/Share in the ayah sheet (QRN-05), pack update
  check (QuranEnc term: keep to the latest version), background/lock-screen audio (QRN-13),
  player on every tab, offline surah audio.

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
