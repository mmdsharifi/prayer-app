import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app/app_session.dart';
import '../../app/quran_session.dart';
import '../../core/prayer_schedule.dart' show faDigits;
import '../../core/quran/quran.dart';
import '../../core/quran/quran_search.dart';
import '../../ui/design/design_system.dart';
import '../../ui/quran/quran_widgets.dart';
import '../../ui/shell/app_shell.dart';
import '../../ui/shell/tab_scaffold.dart';

/// Quran index (QRN-01): the surahs, and one search for surah, juz, page,
/// ayah address or words, with *Continue reading* (QRN-04).
class QuranTab extends StatefulWidget {
  const QuranTab({super.key});

  @override
  State<QuranTab> createState() => _QuranTabState();
}

class _QuranTabState extends State<QuranTab> {
  final _scroll = ScrollController();
  final _search = TextEditingController();

  /// Folds every ayah once; rebuilt when the text or translation changes.
  QuranSearch? _index;
  (QuranMeta?, QuranText?, PackContent?) _indexed = (null, null, null);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => AppScope.read(context).quran.load(),
    );
    _search.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _scroll.dispose();
    _search.dispose();
    super.dispose();
  }

  QuranSearch _searchFor(QuranSession q) {
    final key = (q.meta, q.text, q.translation);
    if (_index == null || key != _indexed) {
      _indexed = key;
      _index = QuranSearch(q.meta!, text: q.text, translation: q.translation);
    }
    return _index!;
  }

  @override
  Widget build(BuildContext context) {
    final session = AppScope.of(context);
    final isDark = session.isDark(context);
    final c = AppColors.of(isDark);
    return TabScaffold(
      title: 'قرآن',
      actions: [
        TextButton.icon(
          key: const ValueKey('quranPacks'),
          onPressed: () => context.push('/quran/packs'),
          icon: const Icon(CupertinoIcons.arrow_down_circle, size: 18),
          label: const Text('ترجمه و تفسیر'),
        ),
      ],
      child: ListenableBuilder(
        listenable: session.quran,
        builder: (context, _) {
          final q = session.quran;
          final meta = q.meta;
          if (q.loadError != null) {
            return Center(
              child: TextButton(
                onPressed: q.load,
                child: Text('${q.loadError} تلاش دوباره'),
              ),
            );
          }
          if (meta == null) {
            return const Center(child: CircularProgressIndicator());
          }
          final query = _search.text.trim();
          final result = _searchFor(q).search(query);
          return TabScrollToTop(
            tab: 1,
            controller: _scroll,
            child: CustomScrollView(
              controller: _scroll,
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: Space.pageGutter,
                  ),
                  sliver: SliverList(
                    delegate: SliverChildListDelegate([
                      if (query.isEmpty && q.position != null) ...[
                        ContinueReadingCard(
                          meta: meta,
                          position: q.position!,
                          isDark: isDark,
                          onTap: () => context.push(ayahLocation(q.position!)),
                        ),
                        const SizedBox(height: Space.md),
                      ],
                      _searchField(c),
                      const SizedBox(height: Space.sm),
                    ]),
                  ),
                ),
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(
                    Space.pageGutter,
                    0,
                    Space.pageGutter,
                    Space.xxxl + Space.navBar,
                  ),
                  sliver: query.isEmpty
                      ? _byJuz(meta, c)
                      : SliverList(
                          delegate: SliverChildListDelegate(
                            _results(result, meta, q, c),
                          ),
                        ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _searchField(AppColors c) => TextField(
    key: const ValueKey('quranSearch'),
    controller: _search,
    style: AppText.body.c(c.textPrimary),
    decoration: InputDecoration(
      isDense: true,
      hintText: 'سوره، جزء، صفحه، ۲:۲۵۵ یا متن آیه',
      hintStyle: AppText.body.c(c.textMuted),
      prefixIcon: Icon(CupertinoIcons.search, size: 18, color: c.textMuted),
      suffixIcon: _search.text.isEmpty
          ? null
          : IconButton(
              key: const ValueKey('quranSearchClear'),
              tooltip: 'پاک کردن',
              onPressed: _search.clear,
              icon: Icon(
                CupertinoIcons.xmark_circle_fill,
                size: 18,
                color: c.textMuted,
              ),
            ),
      filled: true,
      fillColor: c.listSurface,
      border: OutlineInputBorder(
        borderRadius: Radii.mdBr,
        borderSide: BorderSide.none,
      ),
    ),
  );

  /// All surahs, each under the juz it starts in; every juz has a sticky
  /// header that opens the reader at the juz's first ayah.
  Widget _byJuz(QuranMeta meta, AppColors c) {
    final groups = List.generate(meta.juzStarts.length, (_) => <SurahInfo>[]);
    for (final s in meta.surahs) {
      groups[meta.juzOf(AyahRef(s.number, 1)) - 1].add(s);
    }
    _JuzHeader header(int j) => _JuzHeader(
      juz: j,
      start: meta.juzStarts[j - 1],
      meta: meta,
      c: c,
      onTap: () => context.push('/quran/juz/$j'),
    );
    return SliverMainAxisGroup(
      slivers: [
        for (var j = 1; j <= groups.length; j++)
          SliverMainAxisGroup(
            slivers: [
              SliverPersistentHeader(pinned: true, delegate: header(j)),
              SliverList(
                delegate: SliverChildListDelegate([
                  for (final s in groups[j - 1]) _surahRow(s, c),
                ]),
              ),
            ],
          ),
      ],
    );
  }

  Widget _surahRow(SurahInfo s, AppColors c) => _row(
    key: ValueKey('surah-${s.number}'),
    c: c,
    number: faDigits('${s.number}'),
    title: s.persian,
    subtitle:
        '${s.meccan ? 'مکی' : 'مدنی'} · ${faDigits('${s.ayahCount}')} آیه',
    trailing: s.arabic,
    onTap: () => context.push('/quran/surah/${s.number}'),
  );

  List<Widget> _results(
    QuranSearchResult r,
    QuranMeta meta,
    QuranSession q,
    AppColors c,
  ) {
    if (r.isEmpty) {
      return [
        Padding(
          padding: const EdgeInsets.all(Space.xl),
          child: Text(
            'چیزی پیدا نشد.',
            textAlign: TextAlign.center,
            style: AppText.body.c(c.textMuted),
          ),
        ),
      ];
    }
    final searching = _search.text.trim().isNotEmpty;
    return [
      if (r.ayah case final a?)
        _row(
          key: ValueKey('hit-ayah-${a.surah}-${a.ayah}'),
          c: c,
          number: faDigits('${a.ayah}'),
          title:
              'سورهٔ ${meta.surah(a.surah).persian}، آیهٔ ${faDigits('${a.ayah}')}',
          subtitle:
              'جزء ${faDigits('${meta.juzOf(a)}')} · صفحهٔ ${faDigits('${meta.pageOf(a)}')}',
          onTap: () => context.push(ayahLocation(a)),
        ),
      if (searching && r.surahs.isNotEmpty) _heading('سوره‌ها', c),
      for (final s in r.surahs) _surahRow(s, c),
      for (final n in r.juz)
        _row(
          key: ValueKey('juz-$n'),
          c: c,
          number: faDigits('$n'),
          title: 'جزء ${faDigits('$n')}',
          subtitle: _from(meta, meta.juzStarts[n - 1]),
          onTap: () => context.push('/quran/juz/$n'),
        ),
      for (final n in r.pages)
        _row(
          key: ValueKey('page-$n'),
          c: c,
          number: faDigits('$n'),
          title: 'صفحهٔ ${faDigits('$n')}',
          subtitle: _from(meta, meta.pageStarts[n - 1]),
          onTap: () => context.push('/quran/page/$n'),
        ),
      if (r.ayahTotal > 0)
        _heading(
          r.ayahTotal > r.ayahs.length
              ? 'آیه‌ها (${faDigits('${r.ayahs.length}')} از ${faDigits('${r.ayahTotal}')})'
              : 'آیه‌ها (${faDigits('${r.ayahTotal}')})',
          c,
        ),
      for (final h in r.ayahs) _ayahHit(h, meta, q, c),
    ];
  }

  String _from(QuranMeta meta, AyahRef start) =>
      'از سورهٔ ${meta.surah(start.surah).persian}، آیهٔ ${faDigits('${start.ayah}')}';

  Widget _heading(String text, AppColors c) => Padding(
    padding: const EdgeInsets.fromLTRB(Space.xs, Space.md, Space.xs, Space.xs),
    child: Text(text, style: AppText.label.c(c.textSecondary)),
  );

  Widget _ayahHit(AyahHit h, QuranMeta meta, QuranSession q, AppColors c) {
    final r = h.ref;
    final text = h.inTranslation ? q.translation!.text(r) : q.text!.ayah(r);
    return Padding(
      padding: const EdgeInsets.only(bottom: Space.xs),
      child: Material(
        color: c.listSurface,
        borderRadius: Radii.mdBr,
        child: InkWell(
          key: ValueKey('hit-${r.surah}-${r.ayah}'),
          borderRadius: Radii.mdBr,
          onTap: () => context.push(ayahLocation(r)),
          child: Padding(
            padding: Space.rowPadding,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  '${meta.surah(r.surah).persian} · آیهٔ ${faDigits('${r.ayah}')}',
                  style: AppText.caption.c(c.accent),
                ),
                const SizedBox(height: Space.xs),
                Text(
                  text,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  textDirection: TextDirection.rtl,
                  style: h.inTranslation
                      ? AppText.body.c(c.textPrimary)
                      : AppText.quran(
                          0.85,
                          family: q.fontFamily,
                        ).c(c.textPrimary),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _row({
    required Key key,
    required AppColors c,
    required String number,
    required String title,
    required String subtitle,
    String? trailing,
    required VoidCallback onTap,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: Space.xs),
    child: Material(
      color: c.listSurface,
      borderRadius: Radii.mdBr,
      child: InkWell(
        key: key,
        borderRadius: Radii.mdBr,
        onTap: onTap,
        child: Padding(
          padding: Space.rowPadding,
          child: Row(
            children: [
              Container(
                width: 34,
                height: 34,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: c.accentSoft,
                  borderRadius: Radii.smBr,
                ),
                child: Text(number, style: AppText.label.c(c.accent).tabular),
              ),
              const SizedBox(width: Space.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: AppText.itemTitle.c(c.textPrimary)),
                    Text(subtitle, style: AppText.caption.c(c.textMuted)),
                  ],
                ),
              ),
              if (trailing != null)
                Text(
                  trailing,
                  textDirection: TextDirection.rtl,
                  style: AppText.quran(0.8).c(c.textSecondary),
                ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _JuzHeader extends SliverPersistentHeaderDelegate {
  static const height = 44.0;

  final int juz;
  final AyahRef start;
  final QuranMeta meta;
  final AppColors c;
  final VoidCallback onTap;

  _JuzHeader({
    required this.juz,
    required this.start,
    required this.meta,
    required this.c,
    required this.onTap,
  });

  @override
  double get minExtent => height;
  @override
  double get maxExtent => height;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlaps,
  ) => Container(
    // Fill the whole extent: a shorter child breaks the pinned geometry.
    height: height,
    padding: const EdgeInsets.only(bottom: Space.xs),
    child: Material(
      color: c.stickySurface,
      borderRadius: Radii.mdBr,
      child: InkWell(
        key: ValueKey('juzHeader-$juz'),
        borderRadius: Radii.mdBr,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: Space.md),
          child: Row(
            children: [
              Text('جزء ${faDigits('$juz')}', style: AppText.label.c(c.accent)),
              const SizedBox(width: Space.sm),
              Expanded(
                child: Text(
                  'از ${meta.surah(start.surah).persian}، آیهٔ ${faDigits('${start.ayah}')}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.caption.c(c.textMuted),
                ),
              ),
              Icon(CupertinoIcons.chevron_left, size: 14, color: c.textMuted),
            ],
          ),
        ),
      ),
    ),
  );

  @override
  bool shouldRebuild(_JuzHeader old) =>
      old.juz != juz || old.c != c || old.meta != meta;
}
