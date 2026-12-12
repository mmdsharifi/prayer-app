import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show ScrollDirection;
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../../app/app_session.dart';
import '../../app/quran_session.dart';
import '../../app/recitation_session.dart';
import '../../core/bookmarks.dart';
import '../../core/prayer_schedule.dart' show faDigits;
import '../../core/quran/quran.dart';
import '../../core/quran/quran_fonts.dart';
import '../../core/quran/recitation.dart';
import '../../ui/design/design_system.dart';
import '../../ui/quran/quran_widgets.dart';
import 'quran_player.dart';
import 'quran_settings_sheet.dart';

/// One row of the continuous reader: a surah header (ayah 0) or an ayah.
class _Entry {
  final int surah;
  final int ayah;
  const _Entry(this.surah, this.ayah);
  bool get isHeader => ayah == 0;
}

/// Verses mode (QRN-02): every surah in one continuous list, opened at
/// [start]. Scrolling works in both directions from there (HOME-02, J2).
class QuranReaderPage extends StatefulWidget {
  final AyahRef start;

  /// Open at the first ayah of this mushaf page or juz instead of [start].
  final int? page;
  final int? juz;

  /// Highlight [start] for a moment and fly its text from the Home card.
  final bool focus;

  const QuranReaderPage({
    super.key,
    this.start = const AyahRef(1, 1),
    this.page,
    this.juz,
    this.focus = false,
  });

  @override
  State<QuranReaderPage> createState() => _QuranReaderPageState();
}

class _QuranReaderPageState extends State<QuranReaderPage> {
  final _centerKey = GlobalKey(debugLabel: 'readerCenter');
  final _visible = <int, BuildContext>{};
  List<_Entry>? _entries;
  int _anchor = 0;
  AyahRef _current = const AyahRef(1, 1);
  bool _highlight = false;

  /// The reader has scrolled by hand since opening; until then the page
  /// shown is where they were sent, not one they read (MHS-02).
  bool _userScrolled = false;
  Timer? _highlightTimer;
  final _scroll = ScrollController();

  /// Entry index of each surah's header, for jumping to an ayah.
  final _surahIndex = <int>[];
  AyahRef? _followed;

  /// When the user last dragged the list; following waits 3 s after it.
  DateTime? _userScrolledAt;
  late final RecitationSession _player = AppScope.read(context).recitation;

  QuranSession get _quran => AppScope.read(context).quran;

  @override
  void initState() {
    super.initState();
    _current = widget.start;
    _highlight = widget.focus;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      _player.addListener(_onPlayer);
      _player.loadPrefs();
      await _quran.load();
      if (!mounted) return;
      _prepare();
      if (widget.focus) {
        _highlightTimer = Timer(Motion.highlightPulse, () {
          if (mounted) setState(() => _highlight = false);
        });
      }
    });
  }

  void _prepare() {
    final meta = _quran.meta;
    if (meta == null || _entries != null) return;
    var start = meta.isValid(widget.start) ? widget.start : const AyahRef(1, 1);
    final page = widget.page, juz = widget.juz;
    if (page != null && page >= 1 && page <= meta.pageStarts.length) {
      start = meta.pageStarts[page - 1];
    } else if (juz != null && juz >= 1 && juz <= meta.juzStarts.length) {
      start = meta.juzStarts[juz - 1];
    }
    _current = start;
    final entries = <_Entry>[];
    for (final s in meta.surahs) {
      _surahIndex.add(entries.length);
      entries.add(_Entry(s.number, 0));
      for (var a = 1; a <= s.ayahCount; a++) {
        entries.add(_Entry(s.number, a));
      }
    }
    // A surah opened from its start shows its header first.
    final target = start.ayah == 1 && !widget.focus
        ? _Entry(start.surah, 0)
        : _Entry(start.surah, start.ayah);
    setState(() {
      _entries = entries;
      _anchor = entries.indexWhere(
        (e) => e.surah == target.surah && e.ayah == target.ayah,
      );
    });
  }

  @override
  void dispose() {
    _highlightTimer?.cancel();
    _player.removeListener(_onPlayer);
    // Playback goes on; the shell's mini-player takes over (QRN-12).
    _scroll.dispose();
    super.dispose();
  }

  int _indexOf(AyahRef r) => _surahIndex[r.surah - 1] + r.ayah;

  /// Keeps the ayah being recited in view (QRN-05).
  void _onPlayer() {
    final r = _player.playingAyah;
    if (r == null || r == _followed || _entries == null) return;
    _followed = r;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _follow(r);
    });
  }

  void _follow(AyahRef r) {
    final at = _userScrolledAt;
    if (at != null &&
        DateTime.now().difference(at) < RecitationPlan.followPause) {
      return;
    }
    final i = _indexOf(r);
    final ctx = _visible[i];
    final box = ctx?.findRenderObject() as RenderBox?;
    final viewport = context.findRenderObject() as RenderBox?;
    if (ctx == null || box == null || !box.attached || viewport == null) {
      // Far away: rebuild the list around it.
      setState(() {
        _anchor = i;
        _current = r;
      });
      if (_scroll.hasClients) _scroll.jumpTo(0);
      return;
    }
    final top = box.localToGlobal(Offset.zero, ancestor: viewport).dy;
    final bottom = top + box.size.height;
    final visibleBottom = viewport.size.height - 96; // above the player
    if (top >= kToolbarHeight && bottom <= visibleBottom) return;
    Scrollable.ensureVisible(
      ctx,
      alignment: 0.1,
      duration: Motion.of(context, Motion.hero).duration,
      curve: Motion.of(context, Motion.hero).curve,
    );
  }

  /// Plays from [r], or pauses/resumes if [r] is the ayah playing.
  void _playFrom(AyahRef r) {
    if (_player.playingAyah == r) {
      _player.togglePause();
    } else {
      _player.play(_quran.meta!, r);
    }
  }

  /// Plays surah [n] alone, or pauses/resumes it if it is playing.
  void _playSurah(int n) {
    if (_player.active && _player.onlySurah == n) {
      _player.togglePause();
    } else {
      _player.play(_quran.meta!, AyahRef(n, 1), surahOnly: true);
    }
  }

  /// The first ayah whose bottom is below the viewport's top (QRN-04).
  void _onSettled() {
    final entries = _entries;
    if (entries == null) return;
    int? best;
    double bestY = double.infinity;
    for (final MapEntry(key: i, value: ctx) in _visible.entries) {
      final box = ctx.findRenderObject() as RenderBox?;
      final viewport = context.findRenderObject() as RenderBox?;
      if (box == null || viewport == null || !box.attached) continue;
      final y = box.localToGlobal(Offset.zero, ancestor: viewport).dy;
      final bottom = y + box.size.height;
      if (bottom > kToolbarHeight + Space.lg && y < bestY) {
        bestY = y;
        best = i;
      }
    }
    if (best == null) return;
    final e = entries[best];
    final ref = AyahRef(e.surah, e.isHeader ? 1 : e.ayah);
    if (_current != ref) setState(() => _current = ref);
    _quran.savePosition(ref, countPage: _userScrolled);
  }

  void _openSettings(bool isDark) =>
      showQuranSettingsSheet(context, isDark: isDark);

  @override
  Widget build(BuildContext context) {
    final session = AppScope.of(context);
    final isDark = session.isDark(context);
    final c = AppColors.of(isDark);
    return Theme(
      data: AppTheme.build(isDark: isDark),
      child: ListenableBuilder(
        listenable: Listenable.merge([session.quran, session.recitation]),
        builder: (context, _) {
          final q = session.quran;
          final meta = q.meta;
          final player = session.recitation;
          return Scaffold(
            bottomNavigationBar: player.active && meta != null
                ? QuranPlayerBar(player: player, meta: meta, isDark: isDark)
                : null,
            backgroundColor: isDark ? Palette.slate950 : Palette.slate50,
            appBar: AppBar(
              leading: const AppBackButton(),
              backgroundColor: isDark ? Palette.slate950 : Palette.slate50,
              surfaceTintColor: Colors.transparent,
              elevation: 0,
              title: meta == null
                  ? null
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'سورهٔ ${meta.surah(_current.surah).persian}',
                          style: AppText.title.c(c.textPrimary),
                        ),
                        Text(
                          'جزء ${faDigits('${meta.juzOf(_current)}')}',
                          style: AppText.caption.c(c.textMuted),
                        ),
                      ],
                    ),
              actions: [
                if (q.isReady && _entries != null)
                  IconButton(
                    key: const ValueKey('quranPlay'),
                    tooltip: player.active ? 'توقف تلاوت' : 'پخش تلاوت',
                    onPressed: () => player.active
                        ? player.togglePause()
                        : _playFrom(_current),
                    icon: Icon(
                      player.isPlaying
                          ? CupertinoIcons.pause_circle
                          : CupertinoIcons.play_circle,
                      color: c.textPrimary,
                    ),
                  ),
                IconButton(
                  key: const ValueKey('quranAa'),
                  tooltip: 'تنظیمات نمایش',
                  onPressed: () => _openSettings(isDark),
                  icon: const Icon(CupertinoIcons.slider_horizontal_3),
                ),
                const SizedBox(width: Space.sm),
              ],
            ),
            body: _body(q, isDark),
          );
        },
      ),
    );
  }

  Widget _body(QuranSession q, bool isDark) {
    final c = AppColors.of(isDark);
    if (q.loadError != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(q.loadError!, style: AppText.body.c(c.textSecondary)),
            TextButton(onPressed: q.load, child: const Text('تلاش دوباره')),
          ],
        ),
      );
    }
    final entries = _entries;
    if (entries == null || !q.isReady) {
      return const Center(child: CircularProgressIndicator());
    }
    final targetIsAyah = !entries[_anchor].isHeader;
    return NotificationListener<UserScrollNotification>(
      onNotification: (n) {
        if (n.direction != ScrollDirection.idle) {
          _userScrolledAt = DateTime.now();
          _userScrolled = true;
        }
        return false;
      },
      child: NotificationListener<ScrollEndNotification>(
        onNotification: (_) {
          // Measure after the next layout: the end can arrive before the
          // last scroll delta is laid out.
          WidgetsBinding.instance
            ..addPostFrameCallback((_) {
              if (mounted) _onSettled();
            })
            ..scheduleFrame();
          return false;
        },
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: CustomScrollView(
              key: const ValueKey('quranReader'),
              controller: _scroll,
              center: _centerKey,
              // A focused ayah sits a third down; a surah, juz or page start
              // opens at the top.
              anchor: targetIsAyah && widget.focus ? 0.3 : 0,
              slivers: [
                SliverList(
                  delegate: SliverChildBuilderDelegate(
                    (context, i) => _item(entries, _anchor - 1 - i, q, isDark),
                    childCount: _anchor,
                  ),
                ),
                SliverList(
                  key: _centerKey,
                  delegate: SliverChildBuilderDelegate(
                    (context, i) => _item(entries, _anchor + i, q, isDark),
                    childCount: entries.length - _anchor,
                  ),
                ),
                const SliverPadding(
                  padding: EdgeInsets.only(bottom: Space.xxxl),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _item(List<_Entry> entries, int i, QuranSession q, bool isDark) {
    final e = entries[i];
    final player = AppScope.read(context).recitation;
    final child = e.isHeader
        ? _SurahHeader(
            playing: player.isPlaying && player.onlySurah == e.surah,
            onPlay: () => _playSurah(e.surah),
            info: q.meta!.surah(e.surah),
            bismillah: q.text!.bismillah[e.surah - 1],
            scale: q.prefs.scale,
            isDark: isDark,
          )
        : _AyahTile(
            ref: AyahRef(e.surah, e.ayah),
            quran: q,
            isDark: isDark,
            highlighted:
                (_highlight && i == _anchor) ||
                player.playingAyah == AyahRef(e.surah, e.ayah),
            playing:
                player.isPlaying &&
                player.playingAyah == AyahRef(e.surah, e.ayah),
            onPlay: _playFrom,
            heroTag: widget.focus && i == _anchor
                ? ayahHeroTag(AyahRef(e.surah, e.ayah))
                : null,
          );
    return _Tracked(index: i, registry: _visible, child: child);
  }
}

/// Registers its context while built, for finding the top visible row.
class _Tracked extends StatefulWidget {
  final int index;
  final Map<int, BuildContext> registry;
  final Widget child;
  const _Tracked({
    required this.index,
    required this.registry,
    required this.child,
  });

  @override
  State<_Tracked> createState() => _TrackedState();
}

class _TrackedState extends State<_Tracked> {
  @override
  void initState() {
    super.initState();
    widget.registry[widget.index] = context;
  }

  @override
  void didUpdateWidget(_Tracked old) {
    super.didUpdateWidget(old);
    if (old.index != widget.index) {
      if (identical(widget.registry[old.index], context)) {
        widget.registry.remove(old.index);
      }
      widget.registry[widget.index] = context;
    }
  }

  @override
  void dispose() {
    if (identical(widget.registry[widget.index], context)) {
      widget.registry.remove(widget.index);
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class _SurahHeader extends StatelessWidget {
  final bool playing;
  final VoidCallback onPlay;
  final SurahInfo info;
  final String? bismillah;
  final double scale;
  final bool isDark;
  const _SurahHeader({
    required this.playing,
    required this.onPlay,
    required this.info,
    required this.bismillah,
    required this.scale,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(isDark);
    return Padding(
      key: ValueKey('surahHeader-${info.number}'),
      padding: const EdgeInsets.fromLTRB(
        Space.lg,
        Space.xxl,
        Space.lg,
        Space.sm,
      ),
      child: Column(
        children: [
          // Tapping the card plays the surah (QRN-11).
          Material(
            color: c.accentSoft,
            borderRadius: Radii.cardBr,
            child: InkWell(
              key: ValueKey('surahPlay-${info.number}'),
              borderRadius: Radii.cardBr,
              onTap: onPlay,
              child: Padding(
                padding: Space.cardPaddingCompact,
                child: Row(
                  children: [
                    const SizedBox(width: 32),
                    Expanded(
                      child: Column(
                        children: [
                          Text(
                            'سورهٔ ${info.persian}',
                            style: AppText.headline.c(c.textPrimary),
                          ),
                          const SizedBox(height: Space.xxs),
                          Text(
                            '${info.meccan ? 'مکی' : 'مدنی'} · ${faDigits('${info.ayahCount}')} آیه',
                            style: AppText.caption.c(c.textMuted),
                          ),
                        ],
                      ),
                    ),
                    Icon(
                      playing
                          ? CupertinoIcons.pause_circle_fill
                          : CupertinoIcons.play_circle_fill,
                      size: 32,
                      color: c.accent,
                      semanticLabel: playing ? 'توقف سوره' : 'پخش سوره',
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (bismillah != null) ...[
            const SizedBox(height: Space.md),
            Text(
              bismillah!,
              textAlign: TextAlign.center,
              textDirection: TextDirection.rtl,
              style: AppText.quran(
                scale,
                family: AppScope.read(context).quran.fontFamily,
              ).c(c.textPrimary),
            ),
          ],
        ],
      ),
    );
  }
}

class _AyahTile extends StatefulWidget {
  final AyahRef ref;
  final QuranSession quran;
  final bool isDark;
  final bool highlighted;
  final String? heroTag;
  final void Function(AyahRef) onPlay;
  final bool playing;

  const _AyahTile({
    required this.onPlay,
    required this.playing,
    required this.ref,
    required this.quran,
    required this.isDark,
    required this.highlighted,
    this.heroTag,
  });

  @override
  State<_AyahTile> createState() => _AyahTileState();
}

class _AyahTileState extends State<_AyahTile> {
  bool _tafsirOpen = false;

  @override
  Widget build(BuildContext context) {
    final q = widget.quran;
    final r = widget.ref;
    final c = AppColors.of(widget.isDark);
    final prefs = q.prefs;
    final m = Motion.of(context, Motion.hero);
    final translation = prefs.showTranslation
        ? q.translation?.text(r).trim()
        : null;
    final note = prefs.showTranslation
        ? q.translation?.footnote(r).trim()
        : null;
    final tafsir = prefs.showTafsir ? q.tafsir?.text(r).trim() : null;

    final style = AppText.quran(
      prefs.scale,
      family: q.fontFamily,
    ).c(c.textPrimary);
    // Only Amiri Quran joins ۝ with the number, so the marker keeps it
    // whatever the chosen script (QRN-16).
    Widget arabic = Text.rich(
      TextSpan(
        text: '${q.text!.ayah(r)} ',
        children: [
          TextSpan(
            text: ayahMarker(r.ayah),
            style: style.copyWith(fontFamily: QuranFont.standard.family),
          ),
        ],
      ),
      textAlign: TextAlign.start,
      textDirection: TextDirection.rtl,
      style: style,
    );
    if (widget.heroTag != null) {
      arabic = Hero(
        tag: widget.heroTag!,
        child: Material(type: MaterialType.transparency, child: arabic),
      );
    }

    return Semantics(
      label: 'آیهٔ ${faDigits('${r.ayah}')}',
      child: GestureDetector(
        key: ValueKey('ayah-${r.surah}-${r.ayah}'),
        behavior: HitTestBehavior.opaque,
        onLongPress: () => _actions(context),
        onSecondaryTap: () => _actions(context),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AnimatedContainer(
              duration: m.duration,
              curve: m.curve,
              margin: const EdgeInsets.symmetric(
                horizontal: Space.sm,
                vertical: Space.xxs,
              ),
              padding: const EdgeInsets.symmetric(
                horizontal: Space.md,
                vertical: Space.sm,
              ),
              decoration: BoxDecoration(
                color: widget.highlighted
                    ? c.ayahHighlight
                    : Colors.transparent,
                borderRadius: Radii.mdBr,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (q.meta!.sajdas.contains(r))
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: Text(
                        'سجده',
                        style: AppText.micro.c(c.highlightStrong),
                      ),
                    ),
                  // The ayah's own play button opens its first line (QRN-11).
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      IconButton(
                        key: ValueKey('ayahPlay-${r.surah}-${r.ayah}'),
                        tooltip: widget.playing ? 'توقف' : 'پخش این آیه',
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints.tightFor(
                          width: 36,
                          height: 36,
                        ),
                        onPressed: () => widget.onPlay(r),
                        icon: Icon(
                          widget.playing
                              ? CupertinoIcons.pause_circle
                              : CupertinoIcons.play_circle,
                          size: 22,
                          color: widget.playing ? c.accent : c.textMuted,
                        ),
                      ),
                      const SizedBox(width: Space.xs),
                      Expanded(child: arabic),
                    ],
                  ),
                  // Room between the Arabic and what explains it.
                  if (translation != null && translation.isNotEmpty) ...[
                    const SizedBox(height: Space.md),
                    Text(
                      translation,
                      key: ValueKey('translation-${r.surah}-${r.ayah}'),
                      style: AppText.reading.c(c.textPrimary),
                    ),
                  ],
                  if (note != null && note.isNotEmpty)
                    Text(note, style: AppText.caption.c(c.textMuted)),
                  if (tafsir != null) ...[
                    const SizedBox(height: Space.md),
                    _tafsirBlock(tafsir, c),
                  ],
                ],
              ),
            ),
            // The divider sits outside the highlight, between ayahs.
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: Space.sm + Space.md,
              ),
              child: Divider(height: 1, color: c.divider),
            ),
          ],
        ),
      ),
    );
  }

  Widget _tafsirBlock(String tafsir, AppColors c) {
    final text = tafsir.isEmpty
        ? 'تفسیر این آیه همراه آیه‌های پیش از آن آمده است.'
        : tafsir;
    return GestureDetector(
      key: ValueKey('tafsir-${widget.ref.surah}-${widget.ref.ayah}'),
      onTap: () => setState(() => _tafsirOpen = !_tafsirOpen),
      child: Container(
        padding: Space.rowPadding,
        decoration: BoxDecoration(
          color: c.subtleFill,
          borderRadius: Radii.smBr,
        ),
        child: AnimatedSize(
          duration: Motion.of(context, Motion.listInsert).duration,
          alignment: AlignmentDirectional.topStart,
          child: Text(
            text,
            maxLines: _tafsirOpen ? null : 3,
            overflow: _tafsirOpen
                ? TextOverflow.visible
                : TextOverflow.ellipsis,
            style: AppText.reading.c(c.textPrimary),
          ),
        ),
      ),
    );
  }

  /// QRN-05: play from here, bookmark (BMK-01), copy and tafsir.
  Future<void> _actions(BuildContext context) async {
    await AppScope.read(context).bookmarks.load();
    if (!context.mounted) return;
    final q = widget.quran;
    final r = widget.ref;
    final c = AppColors.of(widget.isDark);
    final name = q.meta!.surah(r.surah).persian;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: widget.isDark ? Palette.slate900 : Palette.slate50,
      builder: (sheet) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              key: const ValueKey('ayahPlay'),
              leading: Icon(CupertinoIcons.play_circle, color: c.textPrimary),
              title: Text(
                'پخش از این آیه',
                style: AppText.body.c(c.textPrimary),
              ),
              onTap: () {
                Navigator.pop(sheet);
                widget.onPlay(r);
              },
            ),
            Builder(
              builder: (_) {
                final marks = AppScope.read(context).bookmarks;
                final id = '${r.surah}:${r.ayah}';
                final on = marks.contains(BookmarkType.ayah, id);
                return ListTile(
                  key: const ValueKey('ayahBookmark'),
                  leading: Icon(
                    on ? CupertinoIcons.bookmark_fill : CupertinoIcons.bookmark,
                    color: c.textPrimary,
                  ),
                  title: Text(
                    on ? 'حذف نشان' : 'نشان کردن آیه',
                    style: AppText.body.c(c.textPrimary),
                  ),
                  onTap: () {
                    HapticFeedback.lightImpact();
                    marks.toggle(
                      BookmarkType.ayah,
                      id,
                      label: 'سورهٔ $name · آیهٔ ${faDigits('${r.ayah}')}',
                      detail: q.text!.ayah(r),
                    );
                    Navigator.pop(sheet);
                  },
                );
              },
            ),
            ListTile(
              key: const ValueKey('ayahCopy'),
              leading: Icon(CupertinoIcons.doc_on_doc, color: c.textPrimary),
              title: Text('کپی آیه', style: AppText.body.c(c.textPrimary)),
              onTap: () {
                final t = q.translation?.text(r);
                Clipboard.setData(
                  ClipboardData(
                    text: [
                      q.text!.ayah(r),
                      if (t != null && t.isNotEmpty) t,
                      '(${q.meta!.surah(r.surah).arabic}: ${r.ayah})',
                    ].join('\n'),
                  ),
                );
                Navigator.pop(sheet);
                ScaffoldMessenger.maybeOf(
                  context,
                )?.showSnackBar(const SnackBar(content: Text('کپی شد')));
              },
            ),
            ListTile(
              key: const ValueKey('ayahTafsir'),
              leading: Icon(CupertinoIcons.book, color: c.textPrimary),
              title: Text('تفسیر', style: AppText.body.c(c.textPrimary)),
              subtitle: Text(
                'سورهٔ $name · آیهٔ ${faDigits('${r.ayah}')}',
                style: AppText.caption.c(c.textMuted),
              ),
              onTap: () {
                Navigator.pop(sheet);
                if (q.tafsir == null) {
                  GoRouter.of(context).push('/quran/packs');
                } else {
                  q.setPrefs(q.prefs.copyWith(showTafsir: true));
                  setState(() => _tafsirOpen = true);
                }
              },
            ),
          ],
        ),
      ),
    );
  }
}
