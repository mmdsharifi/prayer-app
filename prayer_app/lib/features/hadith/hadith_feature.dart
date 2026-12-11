/// The Hadith feature (spec 000 §5.5). Loaded with `deferred as` from the
/// router so its code isn't in the first web bundle (HDT-07).
library;

import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../../app/app_session.dart';
import '../../app/hadith_session.dart';
import '../../core/bookmarks.dart';
import '../../core/hadith/hadith.dart';
import '../../core/prayer_schedule.dart' show faDigits;
import '../../data/hadith_repository.dart' show HadithPackState;
import '../../ui/design/design_system.dart';
import '../../ui/hadith/hadith_widgets.dart';
import '../../ui/moments/moment_carousel.dart' show MomentTag;
import '../../ui/shell/pushed_page_frame.dart';
import '../../ui/shell/tab_scaffold.dart';
import '../../ui/widgets/bookmark_toggle.dart';
import '../../ui/widgets/glass_card.dart';

// ─────────────────────────────── Tab ───────────────────────────────

/// `/hadith`: search, the pack card and the seven categories (HDT-02/05).
class HadithTab extends StatefulWidget {
  const HadithTab({super.key});

  @override
  State<HadithTab> createState() => _HadithTabState();
}

class _HadithTabState extends State<HadithTab> {
  final _query = TextEditingController();
  final _focus = FocusNode();
  String _q = '';
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final h = AppScope.read(context).hadith;
      h.loadLight();
      h.loadManifest();
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _query.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _onChanged(String v) {
    _debounce?.cancel();
    _debounce = Timer(Motion.base, () {
      if (!mounted) return;
      setState(() => _q = v.trim());
      if (_q.isNotEmpty) AppScope.read(context).hadith.index();
    });
  }

  @override
  Widget build(BuildContext context) {
    final session = AppScope.of(context);
    final isDark = session.isDark(context);
    final c = AppColors.of(isDark);
    final h = session.hadith;
    return TabScaffold(
      title: 'حدیث',
      child: ListenableBuilder(
        listenable: h,
        builder: (context, _) => CustomScrollView(
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: Space.pageGutter),
              sliver: SliverToBoxAdapter(
                child: TextField(
                  key: const ValueKey('hadithSearch'),
                  controller: _query,
                  focusNode: _focus,
                  onChanged: _onChanged,
                  textInputAction: TextInputAction.search,
                  style: AppText.body.c(c.textPrimary),
                  // Same field as the Quran index search.
                  decoration: InputDecoration(
                    isDense: true,
                    hintText: 'جست‌وجو در احادیث (فارسی یا عربی)',
                    hintStyle: AppText.body.c(c.textMuted),
                    prefixIcon: Icon(
                      CupertinoIcons.search,
                      size: 18,
                      color: c.textMuted,
                    ),
                    suffixIcon: _q.isEmpty
                        ? null
                        : IconButton(
                            key: const ValueKey('hadithSearchClear'),
                            tooltip: 'پاک کردن',
                            icon: Icon(
                              CupertinoIcons.xmark_circle_fill,
                              size: 18,
                              color: c.textMuted,
                            ),
                            onPressed: () {
                              _query.clear();
                              _onChanged('');
                            },
                          ),
                    filled: true,
                    fillColor: c.listSurface,
                    border: OutlineInputBorder(
                      borderRadius: Radii.mdBr,
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ),
            ),
            const SliverToBoxAdapter(child: SizedBox(height: Space.md)),
            if (_q.isNotEmpty)
              _SearchResults(query: _q, session: h, isDark: isDark)
            else ...[
              SliverPadding(
                padding: const EdgeInsets.symmetric(
                  horizontal: Space.pageGutter,
                ),
                sliver: SliverToBoxAdapter(
                  child: HadithPackCard(session: h, isDark: isDark),
                ),
              ),
              const SliverToBoxAdapter(child: SizedBox(height: Space.md)),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(
                  Space.pageGutter,
                  0,
                  Space.pageGutter,
                  Space.xxxl,
                ),
                sliver: SliverList.separated(
                  itemCount: HadithCategory.values.length,
                  separatorBuilder: (_, _) =>
                      const SizedBox(height: Space.itemGap),
                  itemBuilder: (context, i) {
                    final cat = HadithCategory.values[i];
                    final full = h.packState == HadithPackState.complete;
                    final n = full
                        ? cat.count
                        : h.starter.where((x) => x.category == cat.name).length;
                    return LiquidGlassCard(
                      key: ValueKey('hadithCat-${cat.name}'),
                      isDark: isDark,
                      padding: Space.cardPaddingCompact,
                      onTap: () => context.push('/hadith/c/${cat.name}'),
                      child: Row(
                        children: [
                          Icon(CupertinoIcons.book, size: 20, color: c.accent),
                          const SizedBox(width: Space.md),
                          Expanded(
                            child: Text(
                              cat.title,
                              style: AppText.cardTitle.c(c.textPrimary),
                            ),
                          ),
                          Text(
                            full
                                ? '${faDigits('$n')} حدیث'
                                : '${faDigits('$n')} از ${faDigits('${cat.count}')}',
                            style: AppText.caption.c(c.textMuted),
                          ),
                          const SizedBox(width: Space.xs),
                          Icon(
                            CupertinoIcons.chevron_left,
                            size: 14,
                            color: c.textMuted,
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _SearchResults extends StatelessWidget {
  final String query;
  final HadithSession session;
  final bool isDark;
  const _SearchResults({
    required this.query,
    required this.session,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(isDark);
    final building = session.indexing;
    Widget note(String text, {Key? key}) => SliverPadding(
      padding: const EdgeInsets.all(Space.pageGutter),
      sliver: SliverToBoxAdapter(
        child: Text(
          text,
          key: key,
          textAlign: TextAlign.center,
          style: AppText.body.c(c.textMuted),
        ),
      ),
    );
    return FutureBuilder(
      future: session.index(),
      builder: (context, snap) {
        final ix = snap.data;
        if (ix == null) {
          final pct = building == null || building.total == 0
              ? null
              : building.done / building.total;
          return SliverPadding(
            padding: const EdgeInsets.all(Space.pageGutter),
            sliver: SliverToBoxAdapter(
              child: Column(
                children: [
                  LinearProgressIndicator(
                    value: pct,
                    color: c.accent,
                    backgroundColor: c.divider,
                    borderRadius: Radii.xsBr,
                  ),
                  const SizedBox(height: Space.sm),
                  Text(
                    'در حال آماده‌سازی جست‌وجو…',
                    style: AppText.caption.c(c.textMuted),
                  ),
                ],
              ),
            ),
          );
        }
        final r = ix.search(query);
        final partial = session.packState != HadithPackState.complete;
        return SliverPadding(
          padding: const EdgeInsets.fromLTRB(
            Space.pageGutter,
            0,
            Space.pageGutter,
            Space.xxxl,
          ),
          sliver: SliverMainAxisGroup(
            slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: Space.sm),
                  child: Text(
                    [
                      r.total == 0
                          ? 'نتیجه‌ای پیدا نشد'
                          : '${faDigits('${r.total}')} نتیجه',
                      if (partial) 'فقط در احادیث نمونه؛ برای همه، دانلود کنید',
                    ].join(' · '),
                    key: const ValueKey('hadithSearchCount'),
                    style: AppText.caption.c(c.textMuted),
                  ),
                ),
              ),
              if (r.total == 0 && !partial)
                note('عبارت دیگری را امتحان کنید.')
              else
                SliverList.separated(
                  itemCount: r.hits.length,
                  separatorBuilder: (_, _) =>
                      const SizedBox(height: Space.itemGap),
                  itemBuilder: (context, i) =>
                      HadithListTile(hadith: r.hits[i], isDark: isDark),
                ),
            ],
          ),
        );
      },
    );
  }
}

/// The "Download all hadiths" card: size, progress, cancel/resume, and
/// "download again" after eviction (HDT-05/06).
class HadithPackCard extends StatelessWidget {
  final HadithSession session;
  final bool isDark;
  const HadithPackCard({
    super.key,
    required this.session,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(isDark);
    final s = session;
    final mb = s.packBytes == null
        ? '۱٫۹'
        : faDigits(
            (s.packBytes! / (1024 * 1024)).toStringAsFixed(1),
          ).replaceAll('.', '٫');
    final String title, note;
    Widget? action;
    switch (s.packState) {
      case HadithPackState.complete:
        title = 'همهٔ ${faDigits('${HadithCategory.total}')} حدیث دانلود شده';
        note = 'بدون اینترنت در دسترس است.';
        action = IconButton(
          key: const ValueKey('hadithPackDelete'),
          tooltip: 'حذف',
          onPressed: () => _confirmDelete(context),
          icon: Icon(CupertinoIcons.trash, color: c.danger),
        );
      case HadithPackState.evicted:
        title = 'فایل‌های حدیث پاک شده‌اند';
        note = 'مرورگر پس از مدتی استفاده نکردن آن‌ها را حذف کرده است.';
        action = FilledButton.tonal(
          key: const ValueKey('hadithPackDownload'),
          onPressed: s.download,
          child: const Text('دانلود دوباره'),
        );
      case HadithPackState.partial:
      case HadithPackState.none:
        title = 'دانلود همهٔ احادیث (حدود $mb مگابایت)';
        note = s.packState == HadithPackState.partial
            ? 'بخشی دانلود شده؛ ادامه دهید.'
            : 'الان ${faDigits('${s.starter.length}')} حدیث نمونه در دسترس است.';
        action = FilledButton.tonal(
          key: const ValueKey('hadithPackDownload'),
          onPressed: s.download,
          child: Text(
            s.packState == HadithPackState.partial ? 'ادامه' : 'دانلود',
          ),
        );
    }
    if (s.isDownloading) {
      action = IconButton(
        key: const ValueKey('hadithPackCancel'),
        tooltip: 'لغو',
        onPressed: s.cancelDownload,
        icon: Icon(CupertinoIcons.xmark_circle, color: c.textMuted),
      );
    }
    return LiquidGlassCard(
      key: const ValueKey('hadithPack'),
      isDark: isDark,
      padding: Space.cardPaddingCompact,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: AppText.itemTitle.c(c.textPrimary)),
                    const SizedBox(height: Space.xxs),
                    Text(
                      note,
                      style: AppText.caption.c(
                        s.packState == HadithPackState.complete
                            ? c.active
                            : c.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: Space.sm),
              action,
            ],
          ),
          if (s.isDownloading) ...[
            const SizedBox(height: Space.sm),
            LinearProgressIndicator(
              key: const ValueKey('hadithPackProgress'),
              value: s.progress == 0 ? null : s.progress,
              color: c.accent,
              backgroundColor: c.divider,
              borderRadius: Radii.xsBr,
            ),
          ],
          if (s.downloadError != null) ...[
            const SizedBox(height: Space.xs),
            Text(s.downloadError!, style: AppText.caption.c(c.danger)),
          ],
        ],
      ),
    );
  }

  Future<void> _confirmDelete(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('حذف احادیث دانلودشده؟'),
        content: const Text(
          'احادیث نمونه می‌مانند و هر وقت خواستید می‌توانید '
          'دوباره دانلود کنید.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(d, false),
            child: const Text('انصراف'),
          ),
          TextButton(
            key: const ValueKey('hadithPackDeleteConfirm'),
            onPressed: () => Navigator.pop(d, true),
            child: const Text('حذف'),
          ),
        ],
      ),
    );
    if (ok ?? false) await session.deleteDownload();
  }
}

// ─────────────────────────── Category page ───────────────────────────

/// `/hadith/c/:cat`: one category with sub-topic chips (HDT-02). The list
/// is parsed when the page opens, never at startup (HDT-06).
class HadithCategoryPage extends StatefulWidget {
  final HadithCategory category;
  const HadithCategoryPage({super.key, required this.category});

  @override
  State<HadithCategoryPage> createState() => _HadithCategoryPageState();
}

class _HadithCategoryPageState extends State<HadithCategoryPage> {
  late Future<List<Hadith>> _items;
  String? _sub;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _items = AppScope.read(context).hadith.items(widget.category);
  }

  @override
  Widget build(BuildContext context) {
    final session = AppScope.of(context);
    final isDark = session.isDark(context);
    final c = AppColors.of(isDark);
    return PushedPageFrame(
      title: widget.category.title,
      isDark: isDark,
      child: FutureBuilder(
        future: _items,
        builder: (context, snap) {
          final all = snap.data;
          if (all == null) {
            return const Center(child: CircularProgressIndicator());
          }
          final subs = [
            for (final k in hadithSubTopics.keys)
              if (all.any((h) => h.sub == k)) k,
          ];
          final shown = _sub == null
              ? all
              : [
                  for (final h in all)
                    if (h.sub == _sub) h,
                ];
          return CustomScrollView(
            slivers: [
              if (subs.isNotEmpty)
                SliverToBoxAdapter(
                  child: SizedBox(
                    height: 48,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: Space.lg),
                      children: [
                        for (final k in [null, ...subs])
                          Padding(
                            padding: const EdgeInsetsDirectional.only(
                              end: Space.xs,
                            ),
                            child: ChoiceChip(
                              key: ValueKey('hadithSub-${k ?? 'all'}'),
                              label: Text(
                                k == null ? 'همه' : hadithSubTopics[k]!,
                                style: AppText.label,
                              ),
                              selected: _sub == k,
                              onSelected: (_) => setState(() => _sub = k),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(
                  Space.lg,
                  Space.sm,
                  Space.lg,
                  Space.xxxl,
                ),
                sliver: SliverList.separated(
                  itemCount: shown.length,
                  separatorBuilder: (_, _) =>
                      const SizedBox(height: Space.itemGap),
                  itemBuilder: (context, i) =>
                      HadithListTile(hadith: shown[i], isDark: isDark),
                ),
              ),
              if (session.hadith.packState != HadithPackState.complete)
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(
                    Space.lg,
                    0,
                    Space.lg,
                    Space.xxxl,
                  ),
                  sliver: SliverToBoxAdapter(
                    child: Text(
                      'این‌ها احادیث نمونه‌اند. برای دیدن همهٔ '
                      '${faDigits('${widget.category.count}')} حدیث این بخش، '
                      'از صفحهٔ حدیث دانلود کنید.',
                      textAlign: TextAlign.center,
                      style: AppText.caption.c(c.textMuted),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

// ─────────────────────────── Detail page ───────────────────────────

/// `/hadith/:id`: Arabic, Persian, explanation and benefits (collapsible),
/// grade, source, bookmark and copy (HDT-03).
class HadithDetailPage extends StatefulWidget {
  final String id;
  const HadithDetailPage({super.key, required this.id});

  @override
  State<HadithDetailPage> createState() => _HadithDetailPageState();
}

class _HadithDetailPageState extends State<HadithDetailPage> {
  late Future<Hadith?> _hadith;
  bool _explanation = false, _benefits = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final h = AppScope.read(context).hadith;
    // The starter copy is ready at once (the Home card flies in); the
    // pack's richer copy replaces it when stored.
    _hadith = h.byId(widget.id);
  }

  @override
  Widget build(BuildContext context) {
    final session = AppScope.of(context);
    final isDark = session.isDark(context);
    final c = AppColors.of(isDark);
    final starter = session.hadith.starter
        .where((h) => h.id == widget.id)
        .firstOrNull;
    return FutureBuilder(
      future: _hadith,
      initialData: starter,
      builder: (context, snap) {
        final h = snap.data;
        return PushedPageFrame(
          title: 'حدیث',
          isDark: isDark,
          actions: [
            if (h != null) ...[
              BookmarkToggle(
                type: BookmarkType.hadith,
                id: h.id,
                label: h.label,
                detail: h.persian,
                color: c.textPrimary,
              ),
              IconButton(
                key: const ValueKey('hadithCopy'),
                tooltip: 'کپی',
                icon: Icon(
                  CupertinoIcons.doc_on_doc,
                  size: IconSizes.appBar,
                  color: c.textPrimary,
                ),
                onPressed: () {
                  Clipboard.setData(
                    ClipboardData(
                      text: [
                        h.arabic,
                        h.persian,
                        if (h.reference.isNotEmpty) '(${h.reference})',
                      ].where((s) => s.isNotEmpty).join('\n'),
                    ),
                  );
                  ScaffoldMessenger.maybeOf(
                    context,
                  )?.showSnackBar(const SnackBar(content: Text('کپی شد')));
                },
              ),
            ],
          ],
          child: h == null
              ? (snap.connectionState == ConnectionState.done
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(Space.xl),
                          child: Text(
                            'این حدیث هنوز دانلود نشده است. از صفحهٔ حدیث، '
                            'همهٔ احادیث را دانلود کنید.',
                            key: const ValueKey('hadithMissing'),
                            textAlign: TextAlign.center,
                            style: AppText.body.c(c.textSecondary),
                          ),
                        ),
                      )
                    : const Center(child: CircularProgressIndicator()))
              : ListView(
                  key: ValueKey('hadithDetail-${h.id}'),
                  padding: const EdgeInsets.fromLTRB(
                    Space.xl,
                    Space.sm,
                    Space.xl,
                    Space.xxxl,
                  ),
                  children: [
                    // Most titles are the opening of the translation; show
                    // only a real heading, never the same words twice.
                    if (_isHeading(h)) ...[
                      Text(
                        h.title,
                        style: AppText.headline.copyWith(
                          color: c.textPrimary,
                          height: 1.6,
                        ),
                      ),
                      const SizedBox(height: Space.lg),
                    ],
                    if (h.arabic.isNotEmpty)
                      HadithArabicHero(hadith: h, isDark: isDark),
                    const SizedBox(height: Space.lg),
                    Text(h.persian, style: AppText.reading.c(c.textPrimary)),
                    const SizedBox(height: Space.lg),
                    Wrap(
                      spacing: Space.xs,
                      runSpacing: Space.xs,
                      children: [
                        if (h.grade.isNotEmpty)
                          MomentTag(
                            text: h.grade,
                            color: c.active,
                            isDark: isDark,
                          ),
                        if (h.takhrij.isNotEmpty)
                          MomentTag(
                            text: h.takhrij,
                            color: c.textMuted,
                            isDark: isDark,
                          ),
                        if (h.sub.isNotEmpty && hadithSubTopics[h.sub] != null)
                          MomentTag(
                            text: hadithSubTopics[h.sub]!,
                            color: c.accent,
                            isDark: isDark,
                          ),
                      ],
                    ),
                    if (h.explanation.isNotEmpty) ...[
                      const SizedBox(height: Space.xl),
                      _Section(
                        key: const ValueKey('hadithExplanation'),
                        title: 'شرح',
                        text: h.explanation,
                        open: _explanation,
                        isDark: isDark,
                        onToggle: () =>
                            setState(() => _explanation = !_explanation),
                      ),
                    ],
                    if (h.benefits.isNotEmpty) ...[
                      const SizedBox(height: Space.sm),
                      _Section(
                        key: const ValueKey('hadithBenefits'),
                        title: 'فواید',
                        text: h.benefits,
                        open: _benefits,
                        isDark: isDark,
                        onToggle: () => setState(() => _benefits = !_benefits),
                      ),
                    ],
                    if (h.link.isNotEmpty) ...[
                      const SizedBox(height: Space.xl),
                      Text(
                        'منبع: HadeethEnc.com',
                        style: AppText.caption.c(c.textMuted),
                      ),
                    ],
                  ],
                ),
        );
      },
    );
  }
}

/// A collapsible block (explanation, benefits) using the `listInsert`
/// size + fade motion.
class _Section extends StatelessWidget {
  final String title, text;
  final bool open, isDark;
  final VoidCallback onToggle;
  const _Section({
    super.key,
    required this.title,
    required this.text,
    required this.open,
    required this.isDark,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(isDark);
    final p = Motion.of(context, Motion.listInsert);
    return Container(
      decoration: BoxDecoration(color: c.subtleFill, borderRadius: Radii.mdBr),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            borderRadius: Radii.mdBr,
            onTap: onToggle,
            child: Padding(
              padding: Space.rowPadding,
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      title,
                      style: AppText.itemTitle.c(c.textPrimary),
                    ),
                  ),
                  AnimatedRotation(
                    turns: open ? 0.5 : 0,
                    duration: p.duration,
                    curve: p.curve,
                    child: Icon(
                      CupertinoIcons.chevron_down,
                      size: 16,
                      color: c.textMuted,
                    ),
                  ),
                ],
              ),
            ),
          ),
          AnimatedSize(
            duration: p.duration,
            curve: p.curve,
            alignment: AlignmentDirectional.topStart,
            child: open
                ? Padding(
                    padding: const EdgeInsets.fromLTRB(
                      Space.lg,
                      0,
                      Space.lg,
                      Space.lg,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final (i, para) in _paragraphs(text).indexed)
                          Padding(
                            padding: EdgeInsets.only(
                              top: i == 0 ? 0 : Space.lg,
                            ),
                            child: Text(
                              para,
                              style: AppText.reading.c(c.textPrimary),
                            ),
                          ),
                      ],
                    ),
                  )
                : const SizedBox(width: double.infinity),
          ),
        ],
      ),
    );
  }
}

/// Splits long text on line breaks into trimmed, non-empty paragraphs.
List<String> _paragraphs(String text) => [
  for (final p in text.split(RegExp(r'\n+')))
    if (p.trim().isNotEmpty) p.trim(),
];

/// True when [Hadith.title] is a heading of its own, not just the first
/// words of the translation.
bool _isHeading(Hadith h) {
  final t = h.title.trim();
  if (t.isEmpty || t == h.persian.trim()) return false;
  final head = t.length > 40 ? t.substring(0, 40) : t;
  return !h.persian.contains(head);
}
