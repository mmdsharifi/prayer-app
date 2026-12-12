# Spec 000: From prayer dashboard to Islamic reference app

Status: **Accepted** (decisions in §11 taken as recommended, 2026-12-10) · Owner: Mohammad · Last updated: 2026-12-10

This spec turns the app from one dashboard into a complete, calm Islamic companion:
**Quran · Dhikr · Hadith · Muhasaba (محاسبه اعمال) · Bookmarks · Settings**, all tied together
by a **Moment engine** that suggests the right dhikr for right now.

It is written to be built **spec-first, test-first**: every requirement has an ID
(`MOM-03`, `QRN-12`…), and every ID must be covered by at least one test whose name starts with
that ID. A feature is done when its IDs are green in code *and* checked in the browser (§9).

> **Data source rule:** `alamal_islamic_knowledge_revised-7.html` is a *data reference only*
> (deeds list, hadith corpus, reciters, reminder rules, 99 Names, major sins, dhikr categories).
> No layout, colour, icon or styling is taken from it. Visuals come only from `DESIGN.md`.

---

## 1. Goals and non-goals

**Goals**
1. One app that works the same on **iOS, Android, web (PWA), macOS and Windows**, adapting its
   layout to screen size rather than shipping per-platform designs.
2. **Context first:** the home screen answers "what should I do now?" (next prayer, the dhikr of
   this moment, where I left off in the Quran).
3. **Deep links everywhere:** any ayah, dhikr or hadith on Home opens its full context
   (tap the ayah → the Quran reader at that ayah, then keep reading).
4. **Quiet, consistent craft:** one motion language, one type scale, one glass material.
5. **No regressions:** every feature is protected by tests before more features land on it.
6. **Qibla and calendar:** a Qibla direction that works with or without a compass, and a
   Hijri/Jalali/Gregorian calendar showing occasions and each day's prayer times (§5.10–5.11).
7. **Low-literacy friendly:** a user who can't read Arabic well can *listen* to a whole set of
   adhkar with its repetitions in one tap, from a reminder that arrives at the right time.
8. **International:** RTL and LTR languages (fa, ar, ckb, ur, en first), and every item can be
   shared as a beautiful image.

**Non-goals (this spec)**
- Accounts, cloud sync or social features. Everything stays on the device.
- Fatwa or Q&A content, and tafsir written by us. We only show sourced text.

---

## 2. Research summary

### 2.1 Platform navigation (one adaptive shell)
| Width (dp) | Material 3 window class | Navigation | Layout |
|---|---|---|---|
| < 600 | compact (phones) | **Bottom navigation bar**, 5 destinations (matches the iOS tab bar) | single pane; sheets slide up from the bottom |
| 600–839 | medium (tablet portrait, small windows) | **Navigation rail** | single pane, wider gutters |
| ≥ 840 | expanded (tablet landscape, desktop, web) | **Navigation rail** (expanded to labels at ≥ 1200) | **list–detail**: e.g. surah list + reader, hadith list + hadith |

- Both Material 3 and Apple's HIG cap primary destinations at **5**. Everything else lives one
  level down.
- On iOS the bar must respect the home indicator. On Android it must respect predictive back
  (`PopScope`). On desktop and web the rail adds **keyboard shortcuts** (§6.4).
- RTL: the first destination sits on the **right** (Flutter mirrors this automatically). Back
  chevrons point right.

### 2.2 Interaction patterns borrowed (pattern, not look)
| Need | Pattern | Seen in |
|---|---|---|
| Read ↔ listen in one place | Segmented **Read / Listen** toggle + **Aa** button for typography | [Headway reader](https://mobbin.com/screens/429adfc3-b185-499a-bc72-1c9ba0d36fce?utm_source=claude&utm_medium=ai-assistant&utm_source_platform=mcp) |
| Audio that follows you | **Mini-player docked above the nav bar**, expands to a full player sheet | [Matter](https://mobbin.com/screens/9f487f5f-2f6c-4cd5-94ab-01616381033a?utm_source=claude&utm_medium=ai-assistant&utm_source_platform=mcp), [ChatGPT](https://mobbin.com/screens/84cd6e03-e4e3-4dbc-a7b1-671990c1e75b?utm_source=claude&utm_medium=ai-assistant&utm_source_platform=mcp) |
| Calm player | Large play/pause, ±10 s, speed chip, scrubber with time | [Headspace](https://mobbin.com/screens/8c4317cb-96fb-4fe0-a752-58da310a3f2c?utm_source=claude&utm_medium=ai-assistant&utm_source_platform=mcp), [Lightyear](https://mobbin.com/screens/25ed226b-ecaf-4770-b84a-3e3f8f86bc71?utm_source=claude&utm_medium=ai-assistant&utm_source_platform=mcp) |
| Daily self-review | **Time-of-day check-in** ("Evening review"), one question per step, gentle **week strip** | [stoic.](https://mobbin.com/screens/c38932bb-9c60-45b7-8944-94d4353c1bba?utm_source=claude&utm_medium=ai-assistant&utm_source_platform=mcp), [Open](https://mobbin.com/screens/cbdb39b3-1b28-4f56-9f1f-543c042780a7?utm_source=claude&utm_medium=ai-assistant&utm_source_platform=mcp), [How We Feel](https://mobbin.com/screens/d02f5f0b-11a0-4b9f-8f22-f8244ce4db15?utm_source=claude&utm_medium=ai-assistant&utm_source_platform=mcp) |
| Paged long reading | Page indicator ("2 of 6") with prev/next, swipe between pages | [Life Reset](https://mobbin.com/screens/ed5cdc1a-8d78-4637-93f1-c6004a4fbf0e?utm_source=claude&utm_medium=ai-assistant&utm_source_platform=mcp) |
| Azkar "play all" with text that follows the audio | **Synced-lyrics view**: current line bright and centred, others dimmed, a Share button on the view | [YouTube Music](https://mobbin.com/screens/9f870e67-8546-49b6-8786-e479e6b87256?utm_source=claude&utm_medium=ai-assistant&utm_source_platform=mcp), [Messenger](https://mobbin.com/screens/5bd11b62-52a7-4ba2-b82f-35055f2b379f?utm_source=claude&utm_medium=ai-assistant&utm_source_platform=mcp) |
| Habit building | Habit as a sentence ("I will…, every…, so that I become…"); **forgiving** streaks (missing unscheduled days doesn't break them); streak freezes; weekly dot grid with targets; a day anchored to times | [Atoms](https://mobbin.com/screens/eb583bfa-de58-4548-8db9-1693007fc35f?utm_source=claude&utm_medium=ai-assistant&utm_source_platform=mcp) ([create flow](https://mobbin.com/flows/b0e6577f-912a-4c0a-925a-28e4dae1e7b5?tab=screens&utm_source=claude&utm_medium=ai-assistant&utm_source_platform=mcp)), [Imprint](https://mobbin.com/screens/b8a45b5a-177f-48dc-b6af-19fe969afd03?utm_source=claude&utm_medium=ai-assistant&utm_source_platform=mcp), [WHOOP](https://mobbin.com/screens/c6c9906c-9389-4654-b801-64f7bad865ae?utm_source=claude&utm_medium=ai-assistant&utm_source_platform=mcp), [Joi](https://mobbin.com/screens/290d2250-0025-4b54-8522-9cea52258fda?utm_source=claude&utm_medium=ai-assistant&utm_source_platform=mcp), [5 Minute Journal](https://mobbin.com/screens/9a2d8636-168b-4bf5-b45e-40c2f18a1829?utm_source=claude&utm_medium=ai-assistant&utm_source_platform=mcp) |
| Dhikr counting | Full-screen tap target, segmented progress, haptic on each count | already in the app (`azkar_story_view`) |

Domain apps worth studying for behaviour (not visuals): Quran.com / Quran.com app (verse-by-verse
↔ mushaf toggle, word-by-word, audio follow-along), Tarteel (memorisation, ayah repeat ranges),
Pillars (minimal prayer UI), Muslim Pro (breadth, and what clutter to avoid).

### 2.3 What the HTML gives us (data inventory)
| Data | Size | Where it goes |
|---|---|---|
| Good deeds (`GOOD`) with points, ayah, Persian translation and reference | 20 | Muhasaba |
| Sins (`SINS` + a later `extraSins` patch) with weight, ayah and harm note | 7 + 8 | Muhasaba |
| Daily history (`aamal-history-v2`: `{date: {g, s}}`) and 7/30-day chart | — | Muhasaba history |
| Sahih/Hasan hadith (`sahih-data`): `id, title, hadith_text_ar, hadith_text, explanation, benefits, grade, takhrij, link, cat, sub` | **2,453** | Hadith |
| Hadith categories (7) and keyword sub-topics (jumuah, hajj, ramadan, tawbah, salah, …) | — | Hadith filters, Moment engine |
| Reciters, each with an everyayah per-ayah folder and an mp3quran surah server | 5 (Suwaid, Dossary, Alafasy, Ghamdi, Shatri) | Quran audio (mapped to Quran.com ids, §5.3) |
| Time reminders: Duha (morning), Witr (night), Mon/Thu fasting (Sun/Wed), Ayyam al-Bid (12th Hijri) | 4 rules | Moment engine |
| Dhikr categories: morning, evening, toilet, home/mosque, food/sleep, misc + 16 situation tiles (rain, travel, illness, …) | — | Dhikr library (merged with `hisnulmuslim_grouped.json`) |
| 99 Names with Persian meaning | 99 | Library (later phase) |
| Major sins (kabaer) with ayah and reference | 25 | Library (later phase) |

An extraction script (`tool/extract_alamal.py`, same approach as `extract_prayer_times.py`) turns
these into versioned JSON assets. A data test checks counts, required fields and that the Arabic
is non-empty:
- **DATA-01** `tool/extract_alamal.py` is deterministic (same input → byte-identical output) and
  writes only to `assets/alamal/` and `web/packs/`.
- **DATA-02** The deeds asset has 20 good deeds and 15 sins (7 base, 8 flagged `extra`). Each has `id`, `title`, `points`,
  `arabic`, `fa` and `ref`; sins also have `harm`.
- **DATA-03** The reciters asset has 5 reciters, each with `key`, `name`, `ayahFolder` and
  `surahServer` (https).
- **DATA-04** The Names asset has 99 entries (Arabic, Persian name, meaning), and the major-sins
  asset has 25 items, each with `arabic` and `ref`.
- **DATA-05** The hadith pack has 2,453 hadiths split by category into `web/packs/hadith/*.json.gz`,
  with a `manifest.json` (version, per-file count, bytes and sha256). Counts add up, and **no
  hadith file is in the app bundle** (`pubspec.yaml` assets are checked) or in the service
  worker's precache list. Ids are unique: the 178 older items that have no id get `l001`… in
  source order. The starter set (`assets/alamal/hadith_starter.json`, 9 short sahih items per
  category) is the only hadith data that ships with the app.

---

## 3. Information architecture

```
┌──────────── 5 destinations (right → left in RTL) ────────────┐
 خانه Home │ قرآن Quran │ اذکار Dhikr │ حدیث Hadith │ من Me
└──────────────────────────────────────────────────────────────┘
Home    : next prayer · Moment carousel · Qibla shortcut · today card → Calendar · continue reading · daily ayah · daily hadith · muhasaba nudge
Quran   : index (surah | juz | page) → reader (verses ↔ mushaf) · audio · tafsir · bookmarks
Dhikr   : moment picks · categories (morning, evening, after prayer, sleep, situations…) · counter
Hadith  : daily hadith · categories → list → hadith detail · search
Me      : muhasaba (today, history) · bookmarks · reading streak · settings · about
```

Settings move from the header gear to **Me → Settings**. The gear stays on Home as a shortcut on
expanded layouts only.

### 3.1 Routes (also the web URLs and deep links)
| Route | Screen |
|---|---|
| `/` | Home |
| `/quran`, `/quran/surah/:s`, `/quran/:s/:a`, `/quran/page/:p`, `/quran/juz/:j` | Quran index / reader |
| `/dhikr`, `/dhikr/:category`, `/dhikr/:category/:id` | Dhikr |
| `/hadith`, `/hadith/c/:cat`, `/hadith/:id` | Hadith |
| `/qibla` | Qibla (opened from Home and Me) |
| `/calendar`, `/calendar/:yyyy-mm-dd` | Calendar and day detail |
| `/me`, `/me/muhasaba`, `/me/muhasaba/:date`, `/me/bookmarks`, `/me/settings` | Me |

Use `go_router` with a `StatefulShellRoute` so each tab keeps its own stack and scroll position.
Web gets real URLs under `/prayer-app/`, so browser back/forward and refresh work.

**NAV-01** (M0: the five tab roots and `/me/settings`; each later milestone adds its routes.) Every route above opens directly from a cold start (web URL or deep link).
**NAV-02** Switching tabs keeps each tab's stack and scroll offset.
**NAV-03** Re-tapping the active tab pops to its root, and a second tap scrolls to the top.
**NAV-04** Under 600 dp a bottom bar is shown; from 600 dp a rail; at ≥ 840 dp list–detail.
**NAV-05** Android back and the iOS edge swipe pop inside the tab first, then go to Home, then exit.

---

## 4. The Moment engine (smart recommendations)

The heart of "smart sections": a **pure function** with no I/O, so it is fully testable with a
fixed clock.

```dart
List<Recommendation> recommend(MomentContext ctx); // ranked, deduplicated, max 6
class MomentContext {
  DateTime now;                         // AppClock.now()
  Map<String, String> todayTimes;       // fajr..isha (+ tomorrow fajr for night windows)
  HijriDate hijri;                      // from celestial_math / prayer_schedule
  SkyCondition? weather;                // from weather_codes.dart (rain, snow, thunder, wind…)
  DhikrProgress progress;               // morning/evening done today?
  bool isRamadan;
}
class Recommendation { String id; int priority; String titleFa; String arabic; String? noteFa;
  String source; Uri deepLink; Window window; }
```

### 4.1 Rules (v1)
Windows use prayer times, not wall-clock hours. The HTML used fixed hours (6–12 for Duha); we
improve on that.

| ID | Window | Recommendation | Source | Priority |
|---|---|---|---|---|
| MOM-01 | fajr → sunrise+20 | Morning adhkar (hide once done) | Hisn al-Muslim | 90 |
| MOM-02 | **sunrise+20 → dhuhr−10** | **Duha prayer** (2–8 rak'ahs) | Muslim 720 | 70 |
| MOM-03 | asr → maghrib | Evening adhkar (hide once done) | Hisn al-Muslim | 90 |
| MOM-04 | each prayer → +20 min | After-prayer adhkar (tasbih 33/33/34, Ayat al-Kursi) | Muslim 597 | 95 |
| MOM-05 | **Thu maghrib → Fri maghrib** | **Salawat on the Prophet ﷺ**, اللَّهُمَّ صَلِّ عَلَى مُحَمَّدٍ وَعَلَى آلِ مُحَمَّدٍ… | Abu Dawud 1047 | 80 |
| MOM-06 | Thu maghrib → Fri maghrib | Surah al-Kahf (deep link `/quran/surah/18`) | Hakim, Bayhaqi (grading disputed: show it) | 75 |
| MOM-07 | Fri asr → Fri maghrib | The hour of answered du'a | Bukhari 935 | 85 |
| MOM-08 | **weather = rain** | **اللَّهُمَّ صَيِّبًا نَافِعًا** (Hisn 64) | Bukhari 1032 | 88 |
| MOM-08b | rain just stopped (rain → clear within 2 h) | مُطِرْنَا بِفَضْلِ اللَّهِ وَرَحْمَتِهِ (Hisn 65) | Bukhari 846, Muslim 71 | 84 |
| MOM-08c | heavy rain / storm codes | اللَّهُمَّ حَوَالَيْنَا وَلَا عَلَيْنَا (Hisn 63) | Bukhari 1014, Muslim 897 | 89 |
| MOM-09 | weather = thunder | سُبْحَانَ الَّذِي يُسَبِّحُ الرَّعْدُ بِحَمْدِهِ (Hisn 62), labelled **a saying of Ibn al-Zubayr (mawquf)**, not of the Prophet ﷺ | Muwatta | 88 |
| MOM-10 | weather = strong wind | اللَّهُمَّ إِنِّي أَسْأَلُكَ خَيْرَهَا… (Hisn 61) | Muslim 899 | 86 |
| MOM-11 | weather = snow | Dhikr of the season (see §11 D-4: there is no specific sunnah dhikr for snow) | — | 60 |
| MOM-12 | isha+30 → fajr | Witr and qiyam reminder; opens `/dhikr/witr` (Hisn chapters 32–33: qunut and the dhikr after witr) | Abu Dawud 1416 | 65 |
| MOM-12b | isha+30 → fajr | Sleep adhkar, a card of its own; opens the Hisn sleep chapter `/dhikr/hisn-28` | Bukhari 247 | 64 |
| MOM-13 | last third of night | Du'a and istighfar in the last third | Bukhari 1145 | 78 |
| MOM-14 | Sun/Wed after maghrib | "Tomorrow is a sunnah fast (Mon/Thu)" | Muslim 1162, Tirmidhi 747 | 55 |
| MOM-15 | Hijri 12 (after maghrib) → 15 | Ayyam al-Bid fasting | Nasa'i 2420, Abu Dawud 2449 (grading disputed) | 55 |
| MOM-18 | first evening of a Hijri month (after maghrib, day 29/30 → 1) | Du'a on seeing the crescent: اللَّهُمَّ أَهِلَّهُ عَلَيْنَا بِالْيُمْنِ وَالْإِيمَانِ (Hisn 67) | Tirmidhi 3451 (hasan per some: show grade) | 70 |
| MOM-19 | 1–10 Dhul-Hijjah | Takbir, tahlil and tahmid in the ten days | Bukhari (Book of Eids, 969 and mu'allaq reports) | 80 |
| MOM-19b | 9 Dhul-Hijjah (Arafah) | Fasting Arafah (Muslim 1162). The du'a «لا إله إلا الله وحده…» is shown **with its weak grade** | Muslim 1162; Tirmidhi 3585 (da'if) | 90 |
| MOM-19c | Eid al-Fitr eve → Eid prayer; Eid al-Adha days | Eid takbir | Quran 2:185; Bukhari 969 | 85 |
| MOM-16b | Ramadan, last 10 nights | Laylat al-Qadr du'a: اللَّهُمَّ إِنَّكَ عَفُوٌّ تُحِبُّ الْعَفْوَ فَاعْفُ عَنِّي | Tirmidhi 3513, Ibn Majah 3850 | 93 |
| MOM-16c | 9–10 Muharram | Fasting Ashura (and Tasu'a) | Muslim 1134, 1162 | 60 |
| MOM-16 | Ramadan | Iftar du'a «ذَهَبَ الظَّمَأُ…» near maghrib (Hisn 68; the «اللهم لك صمت» addition is weak, so it is not used); suhoor reminder near fajr | Abu Dawud 2357 (hasan) | 92 |
| MOM-17 | always | Fallback: سُبْحَانَ اللَّهِ وَبِحَمْدِهِ | Bukhari 6405 | 10 |

**Engine requirements**
- **MOM-20** Output is sorted by priority, then by how soon the window ends.
- **MOM-21** Results are deduplicated by `id`, with at most 6. The fallback appears only when
  nothing else is active.
- **MOM-22** Windows that cross midnight work (isha → tomorrow's fajr).
- **MOM-23** "Islamic day" rules (Friday, Hijri date) switch at **maghrib**, not midnight.
- **MOM-24** It uses the user's chosen time zone (`AppClock`) and city times, including minute
  adjustments.
- **MOM-25** With no weather data (offline), weather rules are skipped silently.
- **MOM-27** **Grading policy:**
  - Every rule carries `grade` (sahih / hasan / da'if / disputed) and `kind` (Quran / marfu' /
    mawquf), and the card shows them.
  - **Da'if items are off by default**, with a setting to show them labelled. Nothing is
    attributed to the Prophet ﷺ unless it is marfu'.
  - A data test enforces both fields on every rule.
- **MOM-28** Before release, every rule's reference is checked against sunnah.com (or the Hisn
  al-Muslim edition we cite) by a person, and the reviewer's initials go into `moments.json`.
- **MOM-26** Every rule's text and source come from a JSON asset (`assets/moments.json`), so
  content can change without code. A data test checks that every rule has a source.

**Home carousel (MOM-30…)**
- **MOM-30** Home shows a horizontally paged carousel of the active recommendations, with a page
  indicator. One card shows when there is only one.
- **MOM-31** Tapping a card opens its deep link (a dhikr counter, the Quran at Kahf, …). (M1: Quran links open the Quran tab until M2 adds `/quran/surah/:s`.)
- **MOM-32** The carousel re-evaluates at each window boundary (a timer to the next change, not
  polling) and animates insertions and removals.
- **MOM-33** Long-press or the "…" menu offers *Bookmark* and *Hide for today*. (M1: *Hide for today* only; *Bookmark* lands with BMK.)

---

## 5. Features

Each feature lists its user stories, acceptance criteria (IDs) and test notes.

### 5.1 Home (HOME)
- **HOME-01** (M1: header, times bar and the Moment carousel; later milestones add the rest.) Order: header → next prayer and times bar → **Moment carousel** → *Continue reading*
  (last Quran position, with a progress ring) → daily ayah → daily hadith → muhasaba nudge (after
  maghrib, if today isn't reviewed).
- **HOME-02** Tapping the daily ayah opens `/quran/:s/:a`. The ayah text **morphs** (Hero) into
  the reader, the reader scrolls so the ayah is centred and highlights it for 1.2 s, and the user
  can keep reading forward and backward.
- **HOME-03** Tapping the daily hadith opens `/hadith/:id` with the same container transform.
- **HOME-04** The daily ayah and hadith are deterministic per Hijri day (seeded), so tests and two
  devices agree.

### 5.2 Quran (QRN)
**Reading**
- **QRN-01** Index: the 114 surahs (Persian name, Arabic name, ayah count, Makki/Madani) under
  one search field (no segments), grouped under 30 sticky juz headers (each surah under the juz it
  starts in; a juz header shows where the juz starts and opens the reader with that ayah at the
  top). The search finds a surah by name or number, a juz («جزء ۳»), a
  page («صفحه ۲۵»), an ayah address («۲:۲۵۵») and ayahs by their words in the Arabic text
  (harakat and Uthmani marks ignored) or the chosen translation; a bare number lists the surah,
  juz and page with that number. Letter variants (ي/ی, ك/ک, أ/ا, ة/ه) are folded. Ayah hits show
  the first 50 and the total. Translations and tafsirs are reached from a «ترجمه و تفسیر» link in the header (opposite
  the title) and from the Aa sheet.
- **QRN-02** (M2: Verses mode, continuous across surahs; Mushaf mode later.) Reader modes: **Verses** (ayah cards: Arabic + optional Persian translation +
  optional tafsir, expandable) and **Mushaf** (page-by-page Madani layout, swipe or arrows, with
  the page number shown).
- **QRN-03** An **Aa** sheet controls Arabic size (5 steps), translation on/off, tafsir on/off and
  the reciter. Changes apply live and are remembered.
- **QRN-04** Reading position (surah:ayah or page) is saved on every scroll settle and offered as
  *Continue reading* on Home and in the Quran index.
- **QRN-05** (M2: Play from here, Copy and Tafsir; Bookmark and Share arrive with BMK and SHR.) Long-press (mobile) or right-click (desktop) on an ayah opens a sheet: Play from here,
  Bookmark, Copy, Share, Tafsir.
- **QRN-06** Arabic uses a Quran font (§7.2) with line height ≥ 2.0 and correct ayah-end markers
  (۝ with Arabic-Indic digits).
- **QRN-07** Offline: the Arabic text is bundled, and a downloaded translation or tafsir stays readable offline (D-13). Surah metadata (names,
  counts) is bundled and never needs the network.

**Listening**
- **QRN-10** Reciters (owner's choice, D-14), learners first: Ayman Rushdi Suwaid
  (`Ayman_Sowaid_64kbps`), al-Minshawi's teaching mushaf with children repeating (mp3quran
  `muhammad-minshawi/r3`, whole surahs), al-Husary (`Husary_128kbps`), al-Minshawi murattal
  (`Minshawy_Murattal_128kbps`), Ibrahim al-Akhdar (`Ibrahim_Akhdar_64kbps`) and Alafasy
  (`Alafasy_128kbps`). Per-ayah URLs are `https://everyayah.com/data/{folder}/{SSS}{AAA}.mp3`;
  whole-surah URLs are `{folder}/{SSS}.mp3`. A per-ayah surah opens with the bismillah (`001001`),
  except surahs 1 and 9. Slow and teaching reciters carry an «آموزشی» badge.
- **QRN-11** Play from any ayah: the header button (from the top ayah), the play button at the start of each ayah
  or the ayah sheet; tapping the ayah playing pauses it. Tapping a surah's header card plays
  that surah alone (bismillah to its last ayah, then stops). Per-ayah playback highlights the
  current ayah and scrolls it into view, except within 3 s of the user scrolling. Whole-surah
  reciters play surah after surah without highlighting.
- **QRN-12** Playback goes on when the reader closes. In the reader the full player docks at the
  bottom: the surah and ayah on a full-width first row (with the reciter, and the speed and repeat
  when set), then previous/next ayah and play/pause. On every other screen a mini-player sits
  above the tab bar (or at the foot of the content beside the rail) with the surah and ayah,
  play/pause, next and close; tapping it opens the reader at the ayah being recited. The *more*
  sheet (⋯) sets the reciter, speed (0.5/0.75/1/1.25), repeat each ayah (1/3/5/10)
  and *pause to repeat*: after each ayah, silence as long as the ayah, to recite it back.
  Settings are kept (`quran.audio`).
- **QRN-13** Background audio and lock-screen controls on iOS and Android (`audio_service`), media
  keys on desktop, and the Media Session API on web. The lock screen shows the surah and ayah as
  the title and the reciter as the artist; play, pause, next, previous and stop drive the same
  player. iOS declares the `audio` background mode.
- **QRN-14** Network errors show inline retry (the player's message; play retries). They never
  crash the reader or block reading.
- **QRN-15** Offline recitation: the *more* sheet downloads the current surah for the chosen reciter
  (every ayah file plus the bismillah, or the one surah file), with progress and cancel, and deletes
  it. Saved files live in blob storage (`audio.{reciter}.{SSS}{AAA}` / `audio.{reciter}.{SSS}`) and
  play before the network; a surah plays offline once downloaded.
- **QRN-16** Quran script: the Aa sheet offers the bundled Amiri Quran and open-source (OFL)
  fonts the user downloads on first choice: Scheherazade New, Lateef, Noto Naskh Arabic, and the
  plain Persian faces Vazirmatn and Sahel for beginners (marks they lack fall back to Amiri
  Quran). Fonts are never bundled; they are stored as blobs (`font.{key}`), registered at
  runtime, remembered in the reader settings, and can be deleted.

### 5.3 Quran data (QDATA)
- **QDATA-01** All network access goes through `QuranRepository` (an abstract interface). Tests
  use `FakeQuranRepository` loaded from recorded JSON fixtures in `test/fixtures/quran/`. **Tests
  never hit the network.**
- **QDATA-02** **Only the Arabic text is bundled** (Tanzil Uthmani, unmodified, with its
  copyright block; plus surah, juz, page and sajda metadata, Appendix A), so the Quran always
  opens offline. **Translations and tafsirs are packs the user downloads** (QDATA-05, D-13).
  **Audio streams** from everyayah per-ayah files (the same folders the HTML uses, with no auth).
  Quran.com / Quran Foundation is an *optional* adapter for extras (word-by-word, chapter
  timings) behind the same interface. Adapters map to our models.
- **QDATA-03** (M2: a downloaded pack is stored whole, versioned by the publisher's version where it reports one.) Responses are cached (memory → persistent store) by key `{source}:{kind}:{id}`, with
  a version so a cache format change invalidates cleanly.
- **QDATA-04** A contract test checks that each adapter handles the recorded fixture and fails
  loudly on a missing required field.
- **QDATA-05** Packs download on demand from the QuranEnc API (`/api/v1/translation/sura/{key}/{s}`,
  CORS-open, so no server of ours), with progress and cancel. A pack is stored only when all 114
  surahs arrived, in a large-blob store (Cache API on web, files on native; not localStorage,
  whose ~5 MB cap is smaller than As-Saadi). It can be deleted. The first pack of a kind becomes
  the selected one.
- **QDATA-06** The catalog (`assets/quran/packs.json`) lists each pack with its title, publisher
  and approximate size, shown before download. Pack text is shown unmodified with its publisher
  and QuranEnc.com credited (QuranEnc terms). Every pack is from an Ahl al-Sunnah wal-Jama'ah
  publisher (D-6).

### 5.4 Dhikr (DHK)
- **DHK-01** The top of the tab is "Now" (the Moment engine's dhikr picks, without weather), then
  today's morning/evening progress, the free counter, the HTML's 16 situation tiles (rain, travel,
  illness, …) and Hisn al-Muslim's 132 chapters in the six groups of `category_mapping.json`.
  Hisn al-Muslim's Arabic and repeat counts come from the hisnmuslim.com API and its Persian from
  the site's Persian edition (`tool/extract_hisn.py` → `assets/dhikr/hisn.json`), credited on the
  tab. Each situation tile holds the HTML's items plus its Hisn chapters, without duplicates
  ("night" is «نماز شب و وتر», Hisn 32–33; its HTML sleep du'as move to «خواب و بیداری», which
  holds sleep 28–31 and waking 1 and follows night on the grid). On phones the tiles are two per
  row, icon beside the title; wide screens show eight per row. The
  HTML's six dhikr categories are all inside Hisn al-Muslim, so they add nothing. Routes:
  `/dhikr/tasbih`, `/dhikr/c/:group`, `/dhikr/:set` and `/dhikr/:set/:n`, over the shell.
- **DHK-02** Opening a set uses the existing story counter (`azkar_story_view`). Home and the tab
  share one controller, so progress is the same in both; it is kept per day and survives a
  restart. A dhikr keeps its id in every set it appears in, so counting it once counts it
  everywhere that day. Completion feeds the Moment engine (MOM-01/03) and Muhasaba (morning/evening
  adhkar ticked automatically).
- **DHK-03** Each dhikr shows Arabic, Persian translation, repeat count, virtue (if any) and
  source, and has bookmark and share actions. The extractor drops the site's `(( ))` quote marks,
  marks ayah ends inside ﴿ ﴾ with ۝, and sets each surah of a multi-surah dhikr (the three Quls:
  Hisn 70, 76, 99) on its own paragraph, as the daily sets do; Quran Arabic the Persian edition
  repeats is left out of the Persian. The witr chapters (32 qunut, 33 after the salam) also form
  the set `/dhikr/witr`, which the witr Moment card (MOM-12) opens.
- **DHK-04** A free counter (tasbih) with 13 presets (`assets/dhikr/tasbih.json`), each with one
  line of its virtue and its hadith source (Bukhari, Muslim, or Tirmidhi graded sahih/hasan); the
  chosen dhikr is the page's bold title with its virtue under it, above the ring, and the phrase
  chips sit at the bottom within reach of the thumb. A custom phrase,
  targets 33/99/100 or custom, and haptics (a light tick per count, a stronger one per round).
  Tap the ring or press space. Counts are per phrase and per day; the phrase and target are kept.
- **DHK-05** Every dhikr with a recording on hisnmuslim.com (`/audio/ar/<id>.mp3`) has a play
  button beside its bookmark: Hisn items by id, and any dhikr of the daily sets or tiles whose
  Arabic matches a Hisn item (past an opening isti'adha or basmala). One recitation plays at a
  time; it stops the Quran recitation, and ends when the reader moves to another dhikr. A saved
  copy plays first. Settings → Content "ذخیرهٔ صوت اذکار پس از پخش" (on by default) keeps a
  recitation on the device after it has played once, so it plays offline next time.
- **DHK-06** Quran passages inside a dhikr (marked ﴿ ﴾; Ayat al-Kursi in the daily sets is
  marked too) are set in the Quran script chosen in the Quran tab (QRN-16), the rest in the
  dhikr style. The story counter shows "n از m بار"; its space-key hint shows only on computers,
  and on phones the button fills the width between the arrows.

### 5.5 Hadith (HDT)
- **HDT-01** Corpus: 2,453 hadiths from the HTML (`sahih-data`, about 5.4 MB of JSON). **It is
  not in the app bundle.** A tiny *starter set* (about 60 hadiths, under 60 KB gzipped) ships
  inside the app, so Home's daily hadith and the Hadith tab work on first open.
- **HDT-05** **Hadith pack download:** a "Download all hadiths (≈ 1.9 MB)" card shows its size
  and progress (and can be cancelled or resumed). The pack is 7 per-category `.json.gz` files
  served as static files next to the web build, so they cost nothing to host. Each file has a
  checksum and a `version`, and only a changed file is re-downloaded on update.
- **HDT-06** **Storage that doesn't slow the app:**
  - Web: files live in the Cache API, managed by our service worker. We request
    `navigator.storage.persist()`.
  - Native: files go to the app's support directory.
  - Nothing is parsed at startup. A category is parsed when it is first opened, and the search
    index is built **in slices of ~200 items per frame** (web has no isolates; native uses
    `Isolate.run`). Scrolling stays at 60 fps while it builds.
  - Safari may evict storage after 7 days of no use. We keep a "downloaded at" marker, and if
    files are missing we show "Download again" instead of an error.
- **HDT-07** First open stays fast: the hadith feature is a **deferred import** on web
  (`deferred as`), so its code isn't in the initial bundle either.
  *(M4 note: the JS build splits it into its own part file; dart2wasm doesn't split deferred
  libraries yet, so the wasm build still contains it. The import stays deferred so wasm picks it up
  when the compiler supports it.)*
- **HDT-02** Browse by the 7 categories and sub-topics. Full-text search over Persian and Arabic
  is normalised (ي/ی, ك/ک, ة/ه, alef forms, ZWNJ) and diacritics-insensitive, using an in-memory
  inverted index. The first results come back in < 100 ms after indexing. (Drift + SQLite FTS5 is
  the upgrade path if the corpus grows past ~20k items; see D-8.)
- **HDT-03** The detail view shows Arabic, Persian, explanation and benefits (collapsible), plus
  grade, source, bookmark, share and copy.
- **HDT-04** The daily hadith rotates by Hijri day and prefers the active Moment topic (e.g. the
  Friday sub-topic on Fridays).

### 5.6 Muhasaba: daily self-review (MHS)
Inspired by the HTML's «محاسبه اعمال روزانه». Private, local and gentle.
- **MHS-01** **Today** screen: two groups, *Good deeds* (20 from HTML) and *To avoid* (15), each
  with a −/+ stepper (or a check for once-a-day items: morning and evening adhkar, duha, witr).
  The HTML's points and "= n امتیاز" subtitles are not shown (D-1).
- **MHS-02** Items fill automatically where the app knows: morning and evening adhkar done, Quran
  pages read (distinct mushaf pages where the reader came to rest that day), dhikr counts (the free
  counter's phrases, by their opening words). The user can always correct them; a corrected item
  keeps the user's number for that day.
- **MHS-03** Each item expands to show its ayah or hadith with translation and reference (from the
  HTML).
- **MHS-04** **Evening review**: a reminder after isha (time configurable, default isha+60)
  opens a short step-by-step check-in. It ends with a calm summary and a du'a of istighfar,
  **never a "verdict"** (see §11 D-1 on scoring).
- **MHS-05** **History**: a week strip and a 7/30-day chart of good deeds and sins, plus "most
  consistent deed". Data is stored per day: `{date: {deedId: count}}`, a richer format than the
  HTML's totals, so charts can recompute.
- **MHS-06** A day closes at **maghrib** (Islamic day) or midnight, set in Settings; the default
  is midnight for simplicity. After maghrib the next day's record starts empty; what the app
  counts from then on (adhkar, the free counter, Quran pages) is added to it, so nothing done
  between maghrib and midnight is lost.
- **MHS-07** A privacy line is always visible: "Only on this device". Export and delete-all are in
  Settings.

### 5.7 Bookmarks (BMK)
- **BMK-01** One store for ayahs, dhikrs, hadiths and moment cards: `{type, id, createdAt, note?}`,
  plus a display snapshot (`label`, `detail?`) so the list renders offline without loading the
  Quran text or a hadith pack.
- **BMK-02** **Me → Bookmarks** has filter chips by type, newest first, and swipe or "…" to
  remove, with an undo snackbar.
- **BMK-03** The bookmark toggle animates the same way everywhere (§6.3).

### 5.8 Me and Settings (ME / SET)
- **ME-01** The header shows a greeting by time of day and small stats (reading streak, days
  reviewed). There are no badges or leaderboards.
- **SET-01** Existing settings (city, time zone, adjustments, theme) move here unchanged. Their
  tests must keep passing.
- **SET-02** (M6: all but Hijri correction, which lands with CAL-04 in M7.) New settings: notifications (§5.9), Hijri date correction (CAL-04), Quran (reciter, font size, translation, tafsir),
  Muhasaba (day boundary, reminder time), data (export, import, delete all).

### 5.9 Notifications (NTF)
- **NTF-01** Local notifications only (`flutter_local_notifications`): evening muhasaba, morning
  and evening adhkar, Friday Kahf, and optional Duha. All are off by default and asked for
  in-context (the first time the user opens Muhasaba), not at launch. Anchors as in NTF-04
  (fajr+15, asr+15, Thursday maghrib, sunrise+20; muhasaba at isha + the review time). iOS and
  Android only: the macOS build keeps its native adhan notifications and their delegate, so the
  settings say reminders aren't available there yet.
- **NTF-02** Schedules are recomputed from prayer times for the next 7 days whenever city, time
  zone or adjustments change (iOS limits pending notifications to 64).
- **NTF-04** **Adhkar reminders that start the adhkar:**
  - Default anchors: fajr + 15 min → morning adhkar; asr + 15 → evening adhkar; isha + 60 →
    sleep adhkar; Thursday maghrib → Kahf and salawat.
  - The notification text is short and kind. Its action button **«پخش اذکار»** opens the azkar
    player (§5.12) in play-all mode, already playing. This is one tap, with no reading needed.
- **NTF-05** If the user hasn't opened the app for 3 days, reminders get gentler (one a day,
  then pause after 7 days), so they never nag.
- **NTF-06** Platform limits:
  - iOS keeps only 64 pending notifications. We schedule a rolling 7-day window and reschedule
    on every app open and every settings change.
  - Android: use **inexact** alarms (no exact-alarm permission; Play restricts it). A ±10 min
    tolerance is fine for adhkar.
  - Every notification carries a route in its payload, and cold-start launch details are read
    so tapping one always lands on the right screen.
- **NTF-03** Web: scheduled notifications aren't reliable without a push server. On web the
  feature is labelled "while the app is open", and iOS web needs a Home-Screen install. This is
  documented in the UI, not hidden.

### 5.10 Qibla (QBL)
The HTML has a GPS + compass Qibla. We keep the idea and make it work everywhere.
- **QBL-01** The bearing is computed from the **selected city's coordinates** by default (no
  permission needed). "Use my precise location" is optional, asked in context.
  Great-circle bearing to the Kaaba (21.4225° N, 39.8262° E). Unit tests check known cities to
  within ±0.5° (Tehran 218.5°, Bukan 201.9°, Mashhad 234.7°, Bandar Abbas 252.5°).
- **QBL-06** **True north:** sensor headings can be *magnetic*. We correct them with the local
  magnetic declination from an offline World Magnetic Model (WMM2025) table:
  `true = magnetic + declination` (east positive). Unit tests use published declinations for
  Tehran, Bukan and Mashhad (±0.5°). The plugin's heading type is checked per platform in M7
  before trusting it.
- **QBL-07** **Web:**
  - iOS: `DeviceOrientationEvent.requestPermission()` from a tap, then read `webkitCompassHeading`.
  - Android Chrome: listen to `deviceorientationabsolute` and accept readings only when
    `absolute === true`.
  - Anything else: the static dial (QBL-03).
- **QBL-08** **Smoothing without the 359°→0° jump:** low-pass filter the sine and cosine of the
  heading, then `atan2`.
- **QBL-09** **Honest accuracy:** show "accuracy ±X°" when the sensor reports it. Below a
  threshold, ask for calibration before showing "aligned".
- **QBL-02** With a compass (iOS/Android, and mobile web after the iOS permission prompt), a dial
  rotates with the device. The Kaaba marker turns `active` with a light haptic when aligned
  within ±3°.
- **QBL-03** Without a compass (desktop, most laptops), show a static dial: north up, the Qibla
  angle in degrees (Persian digits), and the instruction "from north, turn X° clockwise". There is
  never an empty or broken state.
- **QBL-04** Calibration hint when sensor accuracy is low (figure-8 animation, reduce-motion aware).
- **QBL-05** Dial rotation uses the `sheet` spring (no jitter): sensor readings are low-pass
  filtered, and the filter is unit-tested with a recorded reading sequence.

### 5.11 Calendar (CAL)
The HTML has a calendar with a city selector, day/month/year and Hijri dates. We build a calm
month view on top of our existing prayer tables (a full year per city is already bundled).
- **CAL-01** Month grid in **Jalali** (primary), with the **Hijri** and **Gregorian** dates under
  each day. Swipe or arrows change the month, and "today" is one tap away.
- **CAL-02** Occasions are marked with a dot and listed below the grid: Ramadan start, Laylat
  al-Qadr nights (odd last ten), Eid al-Fitr, Day of Arafah, Eid al-Adha, Ashura (9–10 Muharram),
  Ayyam al-Bid (13–15), Mon/Thu sunnah fasts (lighter dot), and Fridays. The list lives in
  `assets/occasions.json`, and every entry has a source.
- **CAL-03** Tapping a day opens its detail: the six prayer times for the **selected city** (with
  the user's adjustments), its occasions, and the recommended sunnah acts for that day (from the
  Moment engine run at that date).
- **CAL-04** Hijri date correction ±2 days in Settings, because local moon-sighting (Iran,
  Saudi, Iraq) can differ from the calculation. Every Hijri display and Moment rule uses the
  corrected date.
- **CAL-05** The today card on Home links to `/calendar/<today>` with a container transform.
- **CAL-06** Unit tests: Jalali ↔ Gregorian ↔ Hijri round-trips for 3 years of dates, Esfand leap
  years, and correction offsets that cross month boundaries.

### 5.12 Azkar player: listen to a whole set (AZP)
For people who read Arabic slowly, or don't like tapping through screens: **one tap plays a
whole set** (for example all morning adhkar) with every repetition, while the text follows along.
- **AZP-01** **Two modes for the same set:**
  - **Step:** today's story counter (`azkar_story_view`). You read and tap; audio is optional
    per dhikr.
  - **Play all:** a full-screen player plays each dhikr *its required number of times*, then
    moves on by itself.
  - Switching modes keeps your position and counts.
- **AZP-02** **The big player** follows the synced-lyrics pattern:
  - **Layout:** the current dhikr is large and centred, with its translation under it. The
    previous one fades above, and "next" peeks below.
  - **Counter:** a large ring reads «۲ از ۳». It fills on each repetition with a light haptic and
    a soft tick.
  - **Controls:** play/pause, previous/next dhikr, and *repeat this one*. The speed chip offers
    0.75/1/1.25. A "pause between repetitions" control offers 0, 1 or 2 s.
  - **Sleep timer:** available for the sleep adhkar.
  - **Text and progress:** a text-size control (Aa) and a whole-set progress bar
    (dhikr 4 of 17, ~8 min left).
- **AZP-03** **Repetitions:**
  - When an item's audio is a single recitation, it is looped `count` times, and the counter
    advances on each loop end.
  - When the audio already contains the repetitions, the item carries
    `audioIncludesRepeats: true` and timestamps for each repetition, so the counter still
    advances correctly.
  - Unit tests cover both shapes.
- **AZP-04** **Hybrid counting:** tapping the counter while playing counts manually (for people
  reciting along), and the audio keeps pace or skips ahead to stay in sync.
- **AZP-05** **Accessibility first:**
  - Primary buttons are ≥ 56 dp, and there is one obvious action per screen.
  - Labels are short spoken-style Persian, and screen-reader labels exist for every control.
  - Completing a set needs **zero reading**.
- **AZP-06** **Background and lock screen:** the player uses the same `AudioEngine` as the Quran
  (QRN-13). Lock-screen metadata shows the set name and "dhikr 4 of 17".
- **AZP-07** **Offline:** "Save this set for offline" downloads its audio (a few MB), stored like
  the hadith pack (HDT-06).
- **AZP-08** **Without audio:** when an item has no audio, the player still works. It shows the
  text with a timed auto-advance (seconds per repetition, adjustable). We **never** use
  text-to-speech for Quran or dhikr.
- **AZP-09** **Results feed the rest of the app:** finishing a set marks it done for today and
  updates Moments (MOM-01/03), Muhasaba (MHS-02) and Habits (HAB-05).
- **AZP-10** Entry points: Home moment card ("▶ پخش"), the Dhikr tab ("پخش همه" on every
  category), the notification action (NTF-04), and a deep link `/dhikr/:category/play`.

Audio sources and licensing: Appendix B.

### 5.13 Habit builder: «ساخت عادت» (HAB)
The Prophet ﷺ said «أَحَبُّ الأَعْمَالِ إِلَى اللَّهِ أَدْوَمُهَا وَإِنْ قَلَّ» (Bukhari 6464, Muslim 783).
So the design rewards **consistency, not intensity**.
- **HAB-01** **Templates** (sourced, ready in one tap):
  - morning and evening adhkar, Duha, Witr, qiyam
  - Quran *N* pages a day, Surah al-Mulk at night, Kahf on Friday
  - Monday/Thursday fasting
  - istighfar 100 a day (Muslim 2702), salawat on Friday
  - sadaqah weekly, keeping ties of kinship
  - and custom habits.
- **HAB-02** **Intention sentence** (adapted from Atoms' identity sentence):
  «من **[عمل]** را **[کی]** انجام می‌دهم، به نیتِ **[نیت]**». Each blank is a chip with
  suggestions, and the sentence is shown on the habit card.
- **HAB-03** **Anchors are prayers, not clock times:** "after fajr", "between maghrib and isha",
  "before sleep", or a fixed time. This is habit stacking the Islamic way. Anchors move with the
  city's prayer times every day (tested with J7-style city changes).
- **HAB-04** **Schedule and goal:**
  - Days of the week, or "white days", or "Mon/Thu".
  - A daily goal (count, pages or minutes).
  - A reminder at the anchor or N minutes after it (NTF).
- **HAB-05** **Automatic check-off:**
  - The adhkar player and story counter complete adhkar habits.
  - Quran reading counts pages, and the tasbih counts dhikr.
  - Manual check is always available, with undo.
- **HAB-06** **Forgiving progress:**
  - We show **«استمرار»** (consistency over the last 30 days, %) and a weekly dot grid, not a
    fragile streak. Missing an unscheduled day never counts against you.
  - There is one **grace day per week** (like a streak freeze), used automatically.
  - Wording never shames.
- **HAB-07** **Start small, grow:** each template has a tiny starting version (e.g. 1 page). After
  14 days at ≥ 80% consistency the app *offers* (never forces) the next level.
- **HAB-08** **Placement:**
  - Home shows a "today's habits" strip (done / left, anchored to the next prayer).
  - Me → **عادت‌ها** holds the full list, creation and history.
  - Muhasaba's Today screen lists the habits first.

### 5.14 Share as an image (SHR)
- **SHR-01** Every ayah, dhikr, hadith, moment card, 99-Names item and calendar occasion has
  **"اشتراک‌گذاری به صورت تصویر"**. Personal data (muhasaba, habits) is never shareable by
  default.
- **SHR-02** **Formats and look:**
  - Formats: square 1080×1080, post 1080×1350, story 1080×1920.
  - Background: the current sky scene or a calm plain gradient, in light or dark.
  - Content: the Arabic, a translation in the app language, the **source and grade**, and a
    small app mark.
- **SHR-03** **Preview and sharing:**
  - A preview sheet with format chips (`sheet` motion).
  - Sharing uses the native share sheet (`share_plus`) and the Web Share API with files on web.
  - When sharing isn't available, the image **downloads** instead. That path is always tested.
- **SHR-04** **Long texts:** they auto-fit down to a minimum size. Below that, the item splits
  into a multi-image carousel post ("۱/۳"). Text is never cut without a "continued" marker.
  Golden tests cover the longest hadith and dhikr.
- **SHR-05** **Rendering:** images are rendered offscreen with bundled fonts only, after awaiting
  font load and `endOfFrame`. The render test checks that no glyph falls back to a tofu box.

### 5.15 Languages and directions (I18N)
- **I18N-01** **First languages:** fa (default), ar, **ckb** (Kurdish Sorani, important for the
  Kurdistan cities in our list), ur and en. Later: tr, id, ms.
  - Material has no `ckb`. Add delegates (e.g. `flutter_kurdish_localization`) **before** the
    global ones.
  - Use `ckb`, not `ku` (`ku` is Kurmanji).
- **I18N-02** **No hard-coded UI strings:** every string lives in ARB files (`gen_l10n`). A test
  scans `lib/` for Persian or Arabic string literals outside data and l10n, and fails.
- **I18N-03** **Directional APIs only:** `EdgeInsetsDirectional` and `AlignmentDirectional`, with
  `Icon(matchTextDirection: true)` for arrows and chevrons. Every widget test runs once in `fa`
  (RTL) and once in `en` (LTR).
- **I18N-04** **Digits, dates and calendars per locale:**
  - Digits: Persian digits for fa, Arabic-Indic for ar, and Latin for en.
  - Calendars: Jalali first for fa, Hijri first for ar, Gregorian first for en.
  - Digit style for ckb and ur is a setting.
  - Bidi: mixed runs are wrapped with Unicode isolates (e.g. `UTC+3:30` inside Persian).
- **I18N-05** **Content translations:** dhikr, hadith and Quran translations are per-language
  resources. When a language has no translation for an item, show the Arabic plus the best
  available translation, **labelled** with its language. Never machine-translate religious text.
  The current machine Persian in `hisnulmuslim_enriched.json` needs review (D-9).

### 5.16 Backlog: landing page (LND, not scheduled)
A marketing page for the app (features, screenshots, install as PWA, store links, privacy) at
the root of the GitHub Pages site, with the app staying at `/prayer-app/`. It reuses the design
tokens and the share-image renderer for its visuals. Not started; listed so routes and URLs stay
compatible.

---

## 6. Motion system (one language everywhere)

Extend `Motion` in `lib/ui/design/tokens.dart`. Every animation in the app uses one of these
named patterns. **No ad-hoc durations or curves**, and a lint test checks this (MOT-09).

| Pattern | Use | Spec |
|---|---|---|
| `fadeThrough` | switching tabs or rail destinations | out 90 ms, in 210 ms + scale 0.92→1, `standard` |
| `sharedAxisX` | push/pop inside a tab (mirrored for RTL) | 300 ms, 30 dp slide + fade, `emphasized` |
| `containerTransform` | card → detail (hadith card → hadith, moment card → counter) | 400 ms, `emphasized` |
| `hero` | ayah text Home → reader (HOME-02) | 400 ms, `emphasized`, plus 1.2 s highlight pulse |
| `sheet` | bottom sheets, Aa, player | spring (stiffness 400, damping 38), drag-to-dismiss with velocity |
| `carousel` | Moment carousel paging | `PageView` physics; card scale 0.94 ↔ 1, opacity 0.6 ↔ 1 |
| `listInsert` | carousel and bookmark add/remove | size + fade 200 ms |
| `press` | every tappable card | existing `LiquidGlassCard` press: 140 ms, scale 0.98 |
| `count` | dhikr tap, stepper | number roll 140 ms + light haptic; completion uses the existing confetti |
| `toggle` | bookmark, play/pause | icon cross-fade + scale 0.8→1, 200 ms |

- **MOT-01** Reduce motion (OS setting or in-app) replaces every pattern with a 120 ms cross-fade
  and turns off the parallax, confetti and highlight pulse.
- **MOT-02** Durations and curves come only from `Motion.*` (checked by a test that greps `lib/`
  for `Duration(milliseconds:` outside `design/`).
- **MOT-04** Each pattern in the table exists as a `MotionPattern` in `lib/ui/design/motion.dart`,
  with its duration and curve, and a `reduced` variant used when reduce-motion is on.
- **MOT-03** Every animation can be interrupted (a tap mid-transition reverses from the current
  value, with no jump).

### 6.4 Keyboard and desktop
- **KEY-01** `1–5` switch tabs, `/` focuses search, `Space` plays or pauses, `←/→` (mirrored in
  RTL) go to the next or previous ayah or page, `B` bookmarks, `Esc` closes sheets.
- **KEY-02** Hover states on desktop and web for every tappable element. Focus rings are visible
  for keyboard users.

---

## 7. Typography and design-system additions

### 7.1 Rules
- Only `AppText.*` styles, `AppColors` roles, and `Space`, `Radii` and `Motion` tokens. A new need
  becomes a **new token in `lib/ui/design/` and in `DESIGN.md`**, never an inline value.
- Every screen is checked at text scale **1.0 and 1.3** with no overflow.

### 7.2 New tokens
| Token | Value | Use |
|---|---|---|
| `AppText.quran` | Quran font, 22 base × user scale (0.8–1.6), height 2.1 | Quran Arabic |
| `AppText.arabic` | 18, w500, height 2.1 | Arabic outside the Quran on every reading page (dhikr, hadith, moment) |
| `AppText.arabicCompact` | 16, w600, height 1.9 | Arabic previews on Home cards |
| `AppText.reading` | 15, w400, height 1.9, `textPrimary` | all Persian/Kurdish reading text: translations, explanation, benefits, virtue, tafsir; split on line breaks into paragraphs 16 apart. No `letterSpacing` on Arabic or Persian (joined scripts) |
| `c.ayahHighlight` | `accent` @ 14% | playing or targeted ayah |
| `Space.navBar` | 64 + safe area | bottom bar height, mini-player offset |

- **TYPE-01** The new styles (`quran`, `arabic`, `reading`) exist in `AppText` with the line
  heights above. `quran` scales with the user's setting (0.8–1.6, clamped).
- **TYPE-02** `c.ayahHighlight` exists in both themes, and `Space.navBar` exists.

### 7.3 Brand typeface (Latin)
The English brand face is **Google Sans Flex** (SIL OFL, no Reserved Font Name). "Google Sans" is a
Google trademark, so the app calls the bundled families `AppSans` and `AppSansRounded` and never
names the font in its UI or marketing.

- **TYPE-03** **Font follows the script:** Latin locales (en, later tr, id, ms) use `AppSans` (static
  instances at roundness 15, optical size 14, w400–w800). RTL locales (fa, ar, ckb, ur) keep
  Estedad. Each lists the other as fallback, then Amiri Quran. `AppTheme.build(locale:)` sets it.
- **TYPE-04** **Brand moments** (app name, hero lines, share cards) use `AppText.brandHero` /
  `brandTitle` / `brandLine` through `.brand(context)`: `AppSansRounded` (roundness 60, optical
  size 36, w600/w700) in Latin, Estedad in RTL. Everything else stays on the UI face.
- **TYPE-05** **Bundled, Latin only:** the brand fonts are subsets bundled under `assets/fonts`
  (no network), regenerated with `tool/make_brand_fonts.py`; the OFL travels with them.

Quran font: **Amiri Quran** (SIL OFL, freely bundleable) as the default Unicode Uthmani font.
*KFGQPC Uthmanic Script Hafs* looks better, but its licence is unclear (Appendix A). Use it only
with written permission. Per-page QPC glyph fonts (true mushaf layout) are out of scope until
licensed. The font is lazy-loaded so it doesn't slow first paint, and preloaded on web when the
Quran tab is opened.

---

## 8. Architecture

```
lib/
  core/            pure logic: moments/, quran/models, hadith/, muhasaba/, bookmarks/  (no Flutter imports where possible)
  data/            repositories (+ fakes): quran_repository, hadith_repository, kv_store, audio
  features/        home/, quran/, dhikr/, hadith/, me/ (screens + widgets per feature)
  ui/design/       tokens, colors, typography, glass, motion patterns
  app_router.dart  go_router config (routes in §3.1)
```
- **State:** keep the current lightweight style (`ChangeNotifier` controllers like
  `SettingsController`), injected with `InheritedNotifier` or a small `AppScope`. No
  heavy framework unless §11 D-3 decides otherwise.
- **Storage:** a `KeyValueStore` interface over `shared_preferences` for settings, bookmarks and
  muhasaba (small JSON). Quran and hadith caches use a larger store behind the same interface
  (decision D-2).
- **KV-01** `KeyValueStore` has `getJson`, `setJson`, `remove` and `keys(prefix)`. The
  `shared_preferences` implementation and the in-memory fake pass the same contract test.
- **KV-02** Stored values are versioned (`{"v": n, "data": …}`). Reading an unknown version
  returns `null` instead of throwing.
- **KV-03** A corrupt value is reported as a failure and removed, never crashing the app.
- **Audio:** `just_audio` + `audio_service` behind an `AudioEngine` interface, with a fake in tests.
- **Time:** everything reads `AppClock.now()`, and tests inject a fixed clock.
- New packages need a reason in the PR: `go_router`, `just_audio`, `audio_service`,
  `flutter_local_notifications`, `share_plus`.

---

## 9. Quality: spec-driven tests and browser verification

### 9.1 The loop for every requirement
1. **Spec:** the requirement has an ID in this document (or a feature spec `docs/specs/NNN-*.md`).
2. **Red:** write the test first, named `'<ID> <behaviour>'`, e.g. `'MOM-05 Friday window opens at Thursday maghrib'`.
3. **Green:** implement the minimum.
4. **Refactor**, keeping everything green.
5. **Verify in the browser** (§9.4) and attach a 375 px and a 1280 px screenshot to the PR.

`tool/spec_coverage.dart` lists every ID in `docs/specs/*.md` and fails CI if an ID has no test
whose name starts with it.

### 9.2 Test pyramid
| Layer | What | Tools | Speed |
|---|---|---|---|
| **Data** | assets parse; counts (2,453 hadiths, 20+7 deeds, 114 surahs); required fields; Arabic non-empty; sources present | `flutter_test` | ms |
| **Unit** | Moment engine (fixed clock × city × weather × Hijri table), muhasaba totals, day boundary, bookmark store, search normalisation, cache keys | `flutter_test` | ms |
| **Contract** | Quran API adapters against recorded fixtures | fixtures + fake HTTP client | ms |
| **Widget** | each screen at **340/375/900/1280** px × dark/light × text scale 1.0/1.3; no overflow; key interactions | `flutter_test`, `tester.view` | s |
| **Golden** | key screens and components (moment card, ayah card, mini-player, muhasaba row), run on Linux CI only | `matchesGoldenFile` with bundled fonts | s |
| **Integration** | user journeys (below) on Chrome and one mobile target | `integration_test`, `flutter drive` | min |
| **Browser check** | release build in the in-app browser, screenshots at 375 and 1280, console clean | `node tool/serve_web.mjs` | manual + scripted |

### 9.3 Golden journeys (integration)
1. **J1** Cold start → Home shows the Friday salawat card on a Thursday after maghrib (fixed clock).
2. **J2** Tap the daily ayah on Home → reader opens at that ayah → scroll to the next surah.
3. **J3** Play Al-Fatiha → switch to the Hadith tab → the mini-player keeps playing → pause from the mini-player.
4. **J4** Bookmark an ayah, a dhikr and a hadith → all three appear in Me → Bookmarks → remove one → undo.
5. **J5** Rainy weather (fake) → the rain du'a appears first in the carousel → tap → counter opens.
6. **J6** Muhasaba: complete the morning adhkar → it is ticked in today's review → add 3 istighfar → the history chart shows today.
7. **J7** Change city in Settings → Moment windows move (e.g. Duha starts at the new sunrise+20).
8. **J8** Offline (fake repository errors) → a read surah still opens; an unread one shows retry.
9. **J9** Qibla on desktop (no sensor) shows the static dial with the correct angle for the city; change city → the angle updates.
11. **J11** Notification "پخش اذکار" (simulated) → the player opens already playing the morning set → it plays each dhikr its full count → the set is marked done and the morning moment card disappears.
12. **J12** Create the habit "Quran 2 pages after fajr" → read 2 pages → the habit checks itself off → change city → its reminder moves with the new fajr.
13. **J13** Switch the language to English → the layout mirrors to LTR → share a hadith as a story image → the Web Share fallback downloads a 1080×1920 PNG.
10. **J10** Home today card → calendar → tap the next Friday → the day detail shows that day's times and Surah al-Kahf.

### 9.4 Browser verification checklist (every PR touching UI)
- [ ] `flutter analyze` clean and `flutter test` green (inside `prayer_app/`).
- [ ] Release web build (CI flags) served with `node tool/serve_web.mjs`.
- [ ] 375×812: the new screen, its sheet open, dark and light, no overflow, RTL correct.
- [ ] 1280×800: rail and list–detail layout, hover and focus, keyboard shortcuts.
- [ ] Console has no errors; network shows no unexpected calls (cache hits on revisit).
- [ ] Reduce-motion on: transitions become cross-fades.
- [ ] Screenshots attached to the PR.

### 9.5 Definition of done (per feature)
All IDs covered and green, CI coverage script passing, the browser checklist done, `DESIGN.md`
updated for any new token, no new analyzer warnings, and a short entry in `docs/session-log.md`.

---

## 10. Roadmap

Each milestone is shippable and deployable on its own. Do them in order: later ones depend on the
earlier foundation.

| M | Scope | Key IDs | Exit criteria |
|---|---|---|---|
| **M0 Foundation** | engineering guidelines (§12) wired into CI, `go_router` shell (5 tabs, adaptive bar/rail), `KeyValueStore`, Motion patterns, new type tokens, spec-coverage script, `extract_alamal.py` + data tests | NAV-*, MOT-*, DATA-* | existing 218 tests green, empty tabs navigable on all widths |
| **M1 Moment engine** | `moments.json`, engine, Home carousel, Friday/Duha/weather/after-prayer rules | MOM-* , HOME-01 | J1, J5, J7 |
| **M2 Quran reading** | repository + fixtures, index, verses mode, translation, position resume, Home ayah deep link | QRN-01…07, QDATA-*, HOME-02 | J2, J8 |
| **M3 Quran audio** | audio engine, 5 reciters, ayah highlight sync, mini-player, background audio | QRN-10…15 | J3 |
| **M4 Hadith + Bookmarks** | starter set, downloadable pack, storage, deferred import, search, daily hadith, unified bookmarks | HDT-*, BMK-*, HOME-03 | J4 |
| **M5 Dhikr tab** | category merge, situation tiles, free tasbih | DHK-* | — |
| **M6 Me + Muhasaba + Notifications** | review flow, history chart, settings move, local notifications | MHS-*, ME-*, SET-*, NTF-* | J6 |
| **M7 Qibla + Calendar** | Qibla (city bearing, compass, static fallback), month calendar, occasions, day detail, Hijri correction | QBL-*, CAL-* | J9, J10 |
| **M8 Azkar player + reminders** | play-all player, repetition engine, offline sets, notification actions | AZP-*, NTF-04…06 | J11 |
| **M9 Habit builder** | templates, intention sentence, prayer anchors, auto check-off, consistency view | HAB-* | J12 |
| **M10 Share + i18n** | share-as-image for every content type; ARB migration; fa/ar/ckb/ur/en | SHR-*, I18N-* | J13 |
| **M11 Mushaf + Library** | page-by-page mushaf mode, 99 Names, major sins | QRN-02 (mushaf), LIB-* | — |
| *Backlog* | landing page | LND | — |

---

## 11. Decisions

**Accepted on 2026-12-10:** every recommendation below, as written.

| # | Question | Options | My recommendation |
|---|---|---|---|
| **D-1** | Muhasaba scoring. The HTML assigns numeric "points" (e.g. backbiting −500, a Quran page ≈ 5,348) that aren't from a textual source. | (a) keep the points (b) counts only, no score (c) points hidden, optional | **(b) counts only.** Show what was done and when, without numbers implying divine accounting. The HTML itself says the tool is "not a substitute for divine reckoning". |
| **D-2** | Quran text source. | (a) Quran Foundation API (needs OAuth + a proxy server for web, 7-day cache limit) (b) bundle Tanzil text (CC BY 3.0, attribution, unmodified) | **(b) bundle Tanzil**, Arabic only (1.36 MB JSON, ~280 KB gzipped on the wire, loaded when the Quran is first opened), stream only the audio. This gives offline reading, no server and no secret. Translations are downloaded (D-13). |
| **D-3** | State management. | keep ChangeNotifier / adopt Riverpod | **Keep ChangeNotifier** until a real pain appears. Less to learn and test. |
| **D-4** | Snow. There is no specific sunnah dhikr for snow. | (a) show the rain du'a when snow brings precipitation (b) show a general dhikr with a note (c) nothing | **(b)** with an honest note. Don't attribute text that isn't narrated for snow. |
| **D-5** | Persian translation for the Quran. | Fooladvand / Ansarian / Makarem / Taji Kal Dari (Tanzil: non-commercial only) / QUL (licence unconfirmed) / QuranEnc | **QuranEnc `persian_ih`** (Rowwad Translation Center, v1.1.3), offered as the default download. QuranEnc allows re-publishing unmodified with the publisher and version credited. Kurdish Sorani `kurdish_bamoki` is offered too. |
| **D-6** | Tafsir. The HTML uses Arabic *al-Muyassar*. Must follow Ahl al-Sunnah wal-Jama'ah (owner's decision, 2026-12-10); Kurdish is welcome. | Muyassar (Arabic) / QuranEnc al-Mukhtasar (Persian, Kurdish) / As-Saadi (Persian) | **al-Mukhtasar** (Tafsir Center for Quranic Studies) in Persian (default) and Kurdish Sorani, and **As-Saadi** in Persian as the detailed option, all from QuranEnc. QuranEnc reports no version for tafsirs, so the download date is shown. As-Saadi explains some ayahs together; the reader says so on those ayahs. |
| **D-8** | Hadith storage engine. | (a) Cache API / files + in-memory index (b) drift + SQLite FTS5 (adds ~1 MB wasm; FTS5 in the prebuilt wasm unverified) | **(a)** for 2,453 items. Revisit (b) past ~20k items. |
| **D-9** | Persian translations of adhkar. The current file looks machine-translated (e.g. «ما را نجات داد… بعد از اینکه او ما را کشت» for «أحيانا بعد ما أماتنا»). | (a) reviewed source (b) keep until replaced | **(a)** Replace with a reviewed Persian Hisn al-Muslim before M8. Until then, hide translations that fail review. |
| **D-10** | Habit "streaks". | classic streaks / consistency % + grace day | **Consistency + grace day** (HAB-06), in the spirit of «أدومها وإن قلّ». |
| **D-11** | Adhkar audio. No licensed per-item source exists (Appendix B). | permission for an existing set / our own recording / text-only first | **Text-only play-all first** (AZP-08), and seek permission for the Al-Duraihim set in parallel. |
| **D-12** | Weak (da'if) adhkar and du'as. | hide / show labelled / show | **Hidden by default, labelled when shown** (MOM-27). |
| **D-14** | Recitation audio. | stream per ayah (EveryAyah) / whole surahs (mp3quran) / bundle | **Stream**, per ayah where available (highlight, repeat). The children's teaching mushaf exists only as whole surahs without ayah timings, so it plays by surah (owner's choice, 2026-12-10). Surahs can be downloaded per reciter for offline listening (QRN-15). |
| **D-13** | What ships with the app. | bundle text + translation + tafsir / bundle Arabic only, download the rest | **Arabic only** (owner's decision, 2026-12-10). Translations and tafsirs are optional downloads from QuranEnc (QDATA-05), which keeps the install small and the packs current. |
| **D-7** | Muhasaba day boundary. | midnight / maghrib | Midnight by default, maghrib as an option (MHS-06). |

---

## 12. Engineering guidelines (rules we keep for the life of the app)

These are binding for every PR. Each rule that can be checked by a machine is checked in CI
(`tool/check_rules.dart`); the rest are on the PR checklist.

### 12.1 Architecture
- **Layers** (following Flutter's app-architecture guide):
  - **UI**: widgets plus a view-model per screen (`ChangeNotifier`, exposing state and
    *commands*).
  - **Data**: repositories (the source of truth, with caching) and services (HTTP, storage,
    audio, sensors, notifications).
  - **Core**: pure Dart logic (Moments, Hijri, Qibla, search, habit math).
  - Dependencies point **inward only**. Core imports no Flutter, and UI never touches a service
    directly. (CI greps imports.)
- **Interfaces at every boundary** with a fake for tests: `QuranRepository`, `HadithRepository`,
  `AudioEngine`, `KeyValueStore`, `Clock`, `Compass`, `Notifier`, `ShareService`.
- **Feature folders:** `lib/features/<feature>/{ui,view_model,data}`. A feature may import
  `core/`, `data/` and `ui/design/`, **never another feature**. Cross-feature navigation goes
  through routes.
- **Errors are values:**
  - Repositories return `Result<T>` (ok / failure with a reason), and the UI renders every
    failure state.
  - No empty `catch (_) {}`: catch, log through `AppLog`, and return a failure. Existing
    instances get fixed when touched.
- **Content integrity:**
  - Every religious text has `source`, and `grade` where it applies.
  - Content is data (JSON plus a schema test), never hard-coded in widgets.
  - No machine translation of religious text without human review.

### 12.2 Performance budgets (measured in CI or before each release)
| Metric | Budget | How we check |
|---|---|---|
| Web first paint (4G, mid phone) | ≤ 2.0 s; **initial transfer ≤ 2.5 MB** (wasm + fonts + data) | Lighthouse on the release build; size report in CI fails on > 5% growth |
| Startup data | nothing > 100 KB parsed before first frame | startup trace test |
| Frames | build + raster ≤ 16 ms (p90) on mid Android; no jank on scroll in Quran/hadith lists | DevTools profile-mode check per milestone |
| Search | first results < 100 ms after index is ready | unit benchmark |
| Memory | Quran reader < 150 MB on a 3 GB phone | DevTools snapshot |

Rules that keep us inside them:
- **Lists and rebuilds:**
  - Use `ListView.builder` / `SliverList` for long content, and `const` constructors everywhere
    possible.
  - No work in `build()`. Parse and compute in view-models.
  - Use `select`-style listening (`ListenableBuilder` around the smallest subtree).
- **Glass is expensive:**
  - At most **3 `BackdropFilter`s on screen**. Clip each with `ClipRRect`, and never blur
    full-screen behind scrolling content.
  - Lists of cards use the cheaper "frosted look" (`LiquidGlassCard(blur: false)`, a
    translucent fill plus rim).
- **Layers and fading:**
  - Avoid `Opacity` and `saveLayer` on large subtrees: fade leaves or use `FadeTransition`.
  - Use `RepaintBoundary` only where profiling shows a win (e.g. the animated sky, the qibla
    dial, the player ring).
- **Web bundle:**
  - Quran, Hadith, Calendar and Share are `deferred as` imports
    (`--enable-wasm-deferred-loading`).
  - Fonts: the Quran font loads only with the Quran feature, and the Persian UI fonts are
    subset.
  - Data packs are downloaded and cached by the service worker (HDT-05/06, AZP-07).
- **Background work:**
  - Native: anything over ~10 ms runs in `Isolate.run`.
  - Web (no isolates): chunk the work into ≤ 8 ms slices with `await Future.delayed(Duration.zero)`
    between them, or use a Web Worker for indexing.
- **Images and SVG:** images are sized to display size and cached. SVG scenes are pre-compiled
  with `vector_graphics` (already the case).

### 12.3 Code quality
- **Lints:** `flutter_lints` → **`very_good_analysis`** (adopted gradually: new code strict,
  old code fixed when touched). Run `dart format` **on changed files only**; never repo-wide in
  a feature PR.
- **CI gates** (all required):
  - `flutter analyze`
  - `flutter test`, with coverage ≥ 80% on `core/` and `data/`
  - golden tests on Linux
  - spec-coverage (every requirement ID has a test)
  - `check_rules` (imports, no hard-coded strings, no raw durations or colours)
  - web size report
- **PRs:** one milestone slice per PR (small), with a description that lists the IDs covered,
  screenshots at 375 and 1280, and the browser checklist (§9.4). Conventional commits.
- **Dependencies:** each new package needs a reason (maintenance, platform support, size).
  Prefer the Flutter-favourite / plus_plugins family. Pin versions, and upgrade monthly in one PR.
- **Logging and privacy:** no analytics or crash reporting that sends personal data. Muhasaba,
  habits and bookmarks never leave the device unless the user exports them.

### 12.4 UX, accessibility and micro-interactions
- **Accessibility:**
  - Every tappable target is ≥ 48 dp (≥ 56 dp for the player).
  - Every icon-only button has a tooltip and a semantics label.
  - Contrast is AA on both themes over every scene (tested against the brightest sky frame).
  - Text scale up to **2.0** stays usable (1.3 is tested on every screen).
  - Screen-reader order follows reading order in RTL and LTR.
- **Haptics map:**
  - light: count tick, toggle
  - medium: set complete, aligned to Qibla
  - success pattern: habit or adhkar set complete
  - Never haptics on scroll.
- **Feedback for every action within 100 ms:** pressed state, then result. For long actions
  (downloads), show progress. Undo is preferred over confirmation dialogs (except destructive
  data deletion).
- **Empty, loading and error states** are designed for every screen. Skeletons match the final
  layout (no layout shift).
- **Motion** comes only from §6 patterns, and every animation honours reduce-motion.
- **Writing:** short and kind, in the user's language. No shame language in Muhasaba or Habits,
  and no exclamation-heavy gamification.

---

## Appendix A: Quran sources, API and licensing

Researched 2026-12-10. Items marked ⚠ are unverified and must be confirmed in M2 before shipping.

### A.1 Quran Foundation / Quran.com API
- **Legacy** `https://api.quran.com/api/v4/…`: no auth and still live. No sunset date announced,
  but it is superseded. It has the same routes and response shapes as the new API.
- **New Content API** `https://apis.quran.foundation/content/api/v4/…` (prelive:
  `apis-prelive…`, surahs 1–2 only):
  - **Auth:** OAuth2 *client_credentials* at `https://oauth2.quran.foundation/oauth2/token`.
  - **Headers:** every request sends `x-auth-token` and `x-client-id`.
  - **Scope:** `content` or `content.quran.read`.
  - **Rate limits:** no fixed limits. Back off on 429 using `Retry-After`.
  - **Docs:** [migration](https://api-docs.quran.foundation/docs/quickstart/migration/), [FAQ](https://api-docs.quran.foundation/docs/tutorials/faq/).
- **Why not as the primary source:**
  - **Secret exposure:** a client secret inside a Flutter **web** build is public, so a proxy
    backend would be required (⚠ verify CORS).
  - **Caching limit:** the terms forbid caching beyond **1 week**, except through *Content Sync*
    (re-sync every 7 days). That conflicts with offline reading.
  - **Attribution:** the terms also require crediting Quran Foundation and ban ML training.
- **Useful extras (optional adapter):**
  - **Chapter timings:** `GET /chapter_recitations/{id}/{chapter}?segments=true` returns
    `audio_file.audio_url` and `audio_file.timestamps[]`, each with `verse_key`,
    `timestamp_from` and `timestamp_to`.
  - **Word segments:** `segments` holds `[word_index(1-based), start_ms, end_ms]`. Some entries
    are shorter than a triplet, so guard against that. This enables word-level highlighting in a
    later phase.
  - **Persian translation id:** ⚠ uncertain (29 = Taji Kal Dari? 24 = Fooladvand?). Always
    resolve it from `/resources/translations` by `language_name`, never hard-code it.

### A.2 Bundled text (chosen default, D-2)
- **Tanzil Uthmani 1.1** text: CC BY 3.0 (credit + link to tanzil.net, text unmodified, keep
  the copyright block), per [tanzil.net/docs/text_license](https://tanzil.net/docs/text_license).
  Tanzil's *translations* are non-commercial only, so none is used.
- **Asset format:** `assets/quran/quran.json` (`suras`: ayah texts; `bismillah`: each surah's
  own line, since 95 and 97 carry a shadda variant; `copyright`) and `assets/quran/meta.json`
  (surah names in Arabic, Persian and transliteration, ayah counts, Makki/Madani, juz and page
  starts, sajdas), generated by `tool/build_quran_assets.py` from the Tanzil XML. Plain JSON,
  not gzip: the web server compresses it, and Dart on web has no gzip decoder.
- **Data tests:** 114 surahs, 6,236 ayahs, 604 pages, 30 juz, 15 sajdas, the bismillah handled
  for surahs 1 and 9, and the text equal to the Tanzil source.
- **Downloadable packs (D-13):** QuranEnc.com (King Fahd Complex / Rowwad). Terms: no
  modification, credit the publisher and QuranEnc, mention the version, keep updating to the
  latest version, no inappropriate ads. Packs: `persian_ih`, `kurdish_bamoki`,
  `persian_mokhtasar`, `kurdish_mokhtasar`, `persian_saadi`.

### A.3 Audio
- **Per-ayah audio:** everyayah.com `data/{folder}/{SSS}{AAA}.mp3` for five reciters (QRN-10).
  No auth; CORS open and byte ranges served (checked 2026-12-10). EveryAyah's
  `Husary_Muallim_128kbps` per-ayah files hold Husary alone (no repetition), so it isn't listed.
- **Whole-surah audio:** mp3quran `cdn.mp3quran.net/audio/muhammad-minshawi/r3/{SSS}.mp3`, the
  teaching mushaf with children repeating. mp3quran publishes ayah timings only for Minshawi's
  plain murattal (`/api/v3/ayat_timing`), not this edition.
- **Highlighting:** per-ayah files make ayah highlighting exact without timing data.

### A.4 Fonts
- **Amiri Quran:** SIL OFL. Bundled as `assets/fonts/AmiriQuran.ttf` (1.003, 137 KB) with its licence. This is the default.
- **KFGQPC Uthmanic Script Hafs:** licence conflicting across sources, so treat it as
  restrictive.
- **QPC V1/V2 per-page glyph fonts:** licence "not yet confirmed"
  ([QUL](https://qul.tarteel.ai/resources/font/249)). Out of scope until licensed.

### A.5 Attribution screen
Me → About lists Tanzil (text), each pack's publisher and QuranEnc.com (M2: listed on the Quran packs page), everyayah and mp3quran (audio), Quran Foundation
(if its adapter is used), and HadeethEnc.com (the source of 2,275 of the 2,453 hadiths, per their `link` field; ⚠ check
HadeethEnc's reuse terms before shipping M4).

## Appendix B: Adhkar audio sources (for AZP)

Researched 2026-12-10. **No source found has per-item audio, repeat counts *and* a clear licence.**

| Source | Audio | Counts | Licence | Notes |
|---|---|---|---|---|
| hisnmuslim.com API (`/api/ar/husn_ar.json`, then `/api/ar/{ID}.json`) | **per chapter** (`AUDIO_URL`); per item ⚠ unconfirmed | ⚠ `REPEAT` per item, unconfirmed | ⚠ unknown | 132 chapters; links are **http**, so they are mixed content on our https web app (needs a proxy or re-hosting with permission); some IDs inconsistent (86/87, 90/91 share audio) |
| [rn0x/Adhkar-json](https://github.com/rn0x/Adhkar-json) | **per item** + per category (397 MP3s, Hamad Al-Duraihim) | `count` per item | README: **"no usage licence"**, archived 2023 | best shape for AZP; not usable without permission |
| [adhkar-audio-data](https://github.com/Younes12345698/adhkar-audio-data) | copy of the above, with hashes | — | ⚠ unverified | — |
| sunnah.com, islamic.network | none found | — | — | — |

**Plan (D-11):** build AZP against an `AdhkarAudioSource` interface with fixture audio. Before
M8, choose one:
- (a) get written permission from the reciter or publisher (e.g. for the rn0x / Al-Duraihim set)
  and host the files ourselves;
- (b) commission a recording of our own set;
- (c) ship text-only play-all (AZP-08) and add audio later.

Without a licence the player still works (AZP-08).
