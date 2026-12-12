import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app/app_session.dart';
import '../../app/dhikr_session.dart';
import '../../core/app_settings.dart' show AppClock;
import '../../core/azkar_controller.dart';
import '../../core/dhikr/dhikr_library.dart';
import '../../core/moments/moment_engine.dart';
import '../../core/prayer_data.dart';
import '../../core/prayer_schedule.dart' show faDigits;
import '../../ui/azkar/azkar_view.dart';
import '../../ui/design/design_system.dart';
import '../../ui/moments/moment_carousel.dart';
import '../../ui/moments/moment_page.dart';
import '../../ui/shell/pushed_page_frame.dart';
import '../../ui/shell/tab_scaffold.dart';
import '../../ui/widgets/glass_card.dart';

/// Icon for a group's `CupertinoIcons` name from the mapping file.
IconData dhikrGroupIcon(String name) => switch (name) {
  'moon_stars_fill' => CupertinoIcons.moon_stars_fill,
  'building_2_fill' => CupertinoIcons.building_2_fill,
  'map_fill' => CupertinoIcons.map_fill,
  'heart_fill' => CupertinoIcons.heart_fill,
  'person_2_fill' => CupertinoIcons.person_2_fill,
  _ => CupertinoIcons.sparkles,
};

/// Icon for a situation tile.
IconData dhikrSituationIcon(String id) => switch (id) {
  'morning' => CupertinoIcons.sun_max_fill,
  'evening' => CupertinoIcons.sun_haze_fill,
  'night' => CupertinoIcons.moon_stars_fill,
  'home' => CupertinoIcons.house_fill,
  'deceased' => CupertinoIcons.leaf_arrow_circlepath,
  'mosque' => CupertinoIcons.building_2_fill,
  'travel' => CupertinoIcons.airplane,
  'garments' => CupertinoIcons.bag_fill,
  'toilet' => CupertinoIcons.drop_fill,
  'food' => CupertinoIcons.cart_fill,
  'rain' => CupertinoIcons.cloud_rain_fill,
  'marriage' => CupertinoIcons.heart_circle_fill,
  'sleep' => CupertinoIcons.bed_double_fill,
  'ablutions' => CupertinoIcons.drop,
  'animals' => CupertinoIcons.car_fill,
  'sickness' => CupertinoIcons.bandage_fill,
  _ => CupertinoIcons.sparkles,
};

/// `/dhikr` (DHK-01): "Now" from the Moment engine, today's morning and
/// evening progress, the free counter, the 16 situations, then the six
/// Hisn al-Muslim groups.
class DhikrTab extends StatefulWidget {
  const DhikrTab({super.key});

  @override
  State<DhikrTab> createState() => _DhikrTabState();
}

class _DhikrTabState extends State<DhikrTab> {
  static const _hiddenKey = 'moments.hidden';
  Set<String> _hidden = const {};
  String _hiddenDay = '';

  static String _dayKey(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final session = AppScope.read(context);
    final data = session.data;
    if (data != null) session.dhikr.load(data);
    _loadHidden(session);
  }

  Future<void> _loadHidden(AppSession session) async {
    final v = (await session.store?.getJson(_hiddenKey))?.valueOrNull;
    if (!mounted || v is! Map) return;
    setState(() {
      _hiddenDay = v['day'] as String? ?? '';
      _hidden = {for (final id in (v['ids'] as List? ?? const [])) '$id'};
    });
  }

  Set<String> _hiddenFor(DateTime now) =>
      _hiddenDay == _dayKey(now) ? _hidden : const {};

  void _hide(AppSession session, Recommendation r) {
    final now = AppClock.now();
    setState(() {
      _hidden = {..._hiddenFor(now), r.id};
      _hiddenDay = _dayKey(now);
    });
    session.store?.setJson(_hiddenKey, {
      'day': _hiddenDay,
      'ids': _hidden.toList(),
    });
  }

  void _open(Recommendation r, bool isDark) {
    final path = r.rule.link.path;
    if (path.startsWith('/dhikr') || path.startsWith('/quran')) {
      context.push(path);
      return;
    }
    Navigator.of(
      context,
      rootNavigator: true,
    ).push(MomentPage.route(r.rule, isDark: isDark));
  }

  @override
  Widget build(BuildContext context) {
    final session = AppScope.of(context);
    final isDark = session.isDark(context);
    final c = AppColors.of(isDark);
    final data = session.data;
    return TabScaffold(
      title: 'اذکار',
      child: data == null
          ? const Center(child: CircularProgressIndicator())
          : ListenableBuilder(
              listenable: Listenable.merge([
                session.dhikr,
                session.dhikr.azkar(data),
                session.dhikr.tasbih,
              ]),
              builder: (context, _) {
                final dhikr = session.dhikr;
                final lib = dhikr.library;
                final moments = _moments(session, data, dhikr.azkar(data));
                return CustomScrollView(
                  key: const ValueKey('dhikrTab'),
                  slivers: [
                    if (moments.isNotEmpty) ...[
                      _header('الان', c),
                      _padded(
                        MomentCarousel(
                          key: const ValueKey('dhikrNow'),
                          items: moments,
                          isDark: isDark,
                          onOpen: (r) => _open(r, isDark),
                          onHide: (r) => _hide(session, r),
                        ),
                      ),
                    ],
                    _header('اذکار روزانه', c),
                    _padded(
                      _DailyRow(
                        azkar: dhikr.azkar(data),
                        data: data,
                        isDark: isDark,
                      ),
                    ),
                    const SliverToBoxAdapter(
                      child: SizedBox(height: Space.itemGap),
                    ),
                    _padded(_TasbihCard(tasbih: dhikr.tasbih, isDark: isDark)),
                    if (lib == null)
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.all(Space.xxl),
                          child: Center(
                            child: dhikr.loadError == null
                                ? const CircularProgressIndicator()
                                : Text(
                                    'بارگذاری اذکار ممکن نشد.',
                                    style: AppText.body.c(c.textSecondary),
                                  ),
                          ),
                        ),
                      )
                    else ...[
                      _header('در موقعیت‌ها', c),
                      SliverPadding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: Space.pageGutter,
                        ),
                        // 16 tiles: 4 or 8 columns, so rows are always full.
                        sliver: SliverLayoutBuilder(
                          builder: (context, box) {
                            final wide = box.crossAxisExtent >= 640;
                            return SliverGrid.builder(
                              gridDelegate:
                                  SliverGridDelegateWithFixedCrossAxisCount(
                                    // Phones: two roomy rows of icon + title.
                                    crossAxisCount: wide ? 8 : 2,
                                    mainAxisSpacing: Space.itemGap,
                                    crossAxisSpacing: Space.itemGap,
                                    // Fixed heights: room for an icon and a
                                    // two-line title (wide), or one row.
                                    mainAxisExtent: wide ? 112 : 60,
                                  ),
                              itemCount: lib.situations.length,
                              itemBuilder: (context, i) => _SituationTile(
                                situation: lib.situations[i],
                                isDark: isDark,
                                row: !wide,
                              ),
                            );
                          },
                        ),
                      ),
                      _header('حصن المسلم', c),
                      SliverPadding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: Space.pageGutter,
                        ),
                        sliver: SliverList.separated(
                          itemCount: lib.groups.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: Space.itemGap),
                          itemBuilder: (context, i) =>
                              _GroupRow(group: lib.groups[i], isDark: isDark),
                        ),
                      ),
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(
                            Space.pageGutter,
                            Space.lg,
                            Space.pageGutter,
                            Space.xxxl,
                          ),
                          child: Text(
                            'متن عربی و ترجمهٔ فارسی حصن المسلم از hisnmuslim.com',
                            key: const ValueKey('dhikrCredit'),
                            textAlign: TextAlign.center,
                            style: AppText.caption.c(c.textMuted),
                          ),
                        ),
                      ),
                    ],
                  ],
                );
              },
            ),
    );
  }

  List<Recommendation> _moments(
    AppSession session,
    PrayerData data,
    AzkarController azkar,
  ) {
    final schedule = session.schedule();
    if (schedule == null || data.moments.isEmpty) return const [];
    final now = AppClock.now();
    bool done(String cat) => azkar
        .getProgressInfo(
          category: cat,
          now: now,
          prayerTimes: schedule.prayerTimes,
        )
        .isCompleted;
    return recommend(
      data.moments,
      MomentContext(
        now: now,
        times: MomentContext.timesFromData(data, now),
        morningDone: done('morning'),
        eveningDone: done('evening'),
        includeWeak: session.settings.value.showWeakNarrations,
        hidden: _hiddenFor(now),
      ),
    );
  }

  Widget _header(String text, AppColors c) => SliverPadding(
    padding: const EdgeInsets.fromLTRB(
      Space.pageGutter,
      Space.lg,
      Space.pageGutter,
      Space.sm,
    ),
    sliver: SliverToBoxAdapter(
      child: Text(text, style: AppText.cardTitle.c(c.textPrimary)),
    ),
  );

  Widget _padded(Widget child) => SliverPadding(
    padding: const EdgeInsets.symmetric(horizontal: Space.pageGutter),
    sliver: SliverToBoxAdapter(child: child),
  );
}

/// Morning and evening side by side, with today's progress.
class _DailyRow extends StatelessWidget {
  final AzkarController azkar;
  final PrayerData data;
  final bool isDark;
  const _DailyRow({
    required this.azkar,
    required this.data,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    Widget card(String id, String title, IconData icon) {
      final c = AppColors.of(isDark);
      final p = azkar.getProgressCounts(id);
      final done = p.total > 0 && p.completed >= p.total;
      return Expanded(
        child: LiquidGlassCard(
          key: ValueKey('dhikrDaily-$id'),
          isDark: isDark,
          padding: Space.cardPaddingCompact,
          onTap: () => context.push('/dhikr/$id'),
          child: Row(
            children: [
              Icon(icon, size: 20, color: done ? c.active : c.accent),
              const SizedBox(width: Space.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: AppText.itemTitle.c(c.textPrimary)),
                    const SizedBox(height: Space.xxs),
                    Text(
                      done
                          ? 'خوانده شد'
                          : '${faDigits('${p.completed}')} از ${faDigits('${p.total}')}',
                      style: AppText.caption.c(done ? c.active : c.textMuted),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Row(
      children: [
        card('morning', 'اذکار صبح', CupertinoIcons.sun_max_fill),
        const SizedBox(width: Space.itemGap),
        card('evening', 'اذکار شام', CupertinoIcons.sun_haze_fill),
      ],
    );
  }
}

class _TasbihCard extends StatelessWidget {
  final TasbihCounter tasbih;
  final bool isDark;
  const _TasbihCard({required this.tasbih, required this.isDark});

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(isDark);
    return LiquidGlassCard(
      key: const ValueKey('dhikrTasbihCard'),
      isDark: isDark,
      padding: Space.cardPaddingCompact,
      onTap: () => context.push('/dhikr/tasbih'),
      child: Row(
        children: [
          Icon(CupertinoIcons.hand_draw_fill, size: 20, color: c.accent),
          const SizedBox(width: Space.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('شمارنده ذکر', style: AppText.itemTitle.c(c.textPrimary)),
                if (tasbih.isLoaded && tasbih.phrase.isNotEmpty) ...[
                  const SizedBox(height: Space.xxs),
                  Text(
                    tasbih.phrase,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.caption.c(c.textMuted),
                  ),
                ],
              ],
            ),
          ),
          if (tasbih.isLoaded)
            Text(
              faDigits('${tasbih.count}'),
              style: AppText.metric.c(c.textPrimary),
            ),
          const SizedBox(width: Space.xs),
          Icon(CupertinoIcons.chevron_left, size: 14, color: c.textMuted),
        ],
      ),
    );
  }
}

class _SituationTile extends StatelessWidget {
  final DhikrSituation situation;
  final bool isDark;

  /// Icon beside the title (phones) rather than above it.
  final bool row;
  const _SituationTile({
    required this.situation,
    required this.isDark,
    this.row = false,
  });

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(isDark);
    return LiquidGlassCard(
      key: ValueKey('dhikrSituation-${situation.id}'),
      isDark: isDark,
      padding: row
          ? const EdgeInsets.symmetric(horizontal: Space.md)
          : const EdgeInsets.all(Space.sm),
      onTap: () => context.push('/dhikr/${situation.setId}'),
      child: row
          ? Row(
              children: [
                Icon(
                  dhikrSituationIcon(situation.id),
                  size: 22,
                  color: c.accent,
                ),
                const SizedBox(width: Space.sm),
                Expanded(
                  child: Text(
                    situation.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.label.c(c.textPrimary),
                  ),
                ),
              ],
            )
          : Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  dhikrSituationIcon(situation.id),
                  size: 24,
                  color: c.accent,
                ),
                const SizedBox(height: Space.sm),
                Text(
                  situation.title,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.label.copyWith(height: 1.4).c(c.textPrimary),
                ),
              ],
            ),
    );
  }
}

class _GroupRow extends StatelessWidget {
  final DhikrGroup group;
  final bool isDark;
  const _GroupRow({required this.group, required this.isDark});

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(isDark);
    return LiquidGlassCard(
      key: ValueKey('dhikrGroup-${group.id}'),
      isDark: isDark,
      padding: Space.cardPaddingCompact,
      onTap: () => context.push('/dhikr/c/${group.id}'),
      child: Row(
        children: [
          Icon(dhikrGroupIcon(group.icon), size: 20, color: c.accent),
          const SizedBox(width: Space.md),
          Expanded(
            child: Text(group.title, style: AppText.cardTitle.c(c.textPrimary)),
          ),
          Text(
            '${faDigits('${group.setIds.length}')} باب',
            style: AppText.caption.c(c.textMuted),
          ),
          const SizedBox(width: Space.xs),
          Icon(CupertinoIcons.chevron_left, size: 14, color: c.textMuted),
        ],
      ),
    );
  }
}

/// Waits for the session data and the dhikr library, then builds.
class _LibraryGate extends StatelessWidget {
  final Widget Function(PrayerData data, DhikrLibrary lib) builder;
  const _LibraryGate({required this.builder});

  @override
  Widget build(BuildContext context) {
    final session = AppScope.of(context);
    final data = session.data;
    if (data != null) session.dhikr.load(data);
    return ListenableBuilder(
      listenable: session.dhikr,
      builder: (context, _) {
        final lib = session.dhikr.library;
        if (data == null || lib == null) {
          return ColoredBox(
            color: session.isDark(context) ? Palette.slate950 : Palette.slate50,
            child: const Center(child: CircularProgressIndicator()),
          );
        }
        return builder(data, lib);
      },
    );
  }
}

/// `/dhikr/c/:group`: the Hisn al-Muslim chapters of one group.
class DhikrGroupPage extends StatelessWidget {
  final String groupId;
  const DhikrGroupPage({super.key, required this.groupId});

  @override
  Widget build(BuildContext context) => _LibraryGate(
    builder: (data, lib) {
      final session = AppScope.of(context);
      final isDark = session.isDark(context);
      final c = AppColors.of(isDark);
      final group = lib.groups.where((g) => g.id == groupId).firstOrNull;
      final azkar = session.dhikr.azkar(data);
      return PushedPageFrame(
        title: group?.title ?? 'اذکار',
        isDark: isDark,
        child: group == null
            ? Center(
                child: Text(
                  'این دسته پیدا نشد.',
                  style: AppText.body.c(c.textSecondary),
                ),
              )
            : ListenableBuilder(
                listenable: azkar,
                builder: (context, _) => ListView.separated(
                  key: ValueKey('dhikrGroupList-$groupId'),
                  padding: const EdgeInsets.fromLTRB(
                    Space.pageGutter,
                    Space.sm,
                    Space.pageGutter,
                    Space.xxxl,
                  ),
                  itemCount: group.setIds.length,
                  separatorBuilder: (_, _) =>
                      const SizedBox(height: Space.itemGap),
                  itemBuilder: (context, i) {
                    final set = lib.sets[group.setIds[i]]!;
                    final p = azkar.getProgressCounts(set.id);
                    final done = p.total > 0 && p.completed >= p.total;
                    return LiquidGlassCard(
                      key: ValueKey('dhikrSet-${set.id}'),
                      isDark: isDark,
                      padding: Space.cardPaddingCompact,
                      onTap: () => context.push('/dhikr/${set.id}'),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              set.title,
                              style: AppText.itemTitle.c(c.textPrimary),
                            ),
                          ),
                          const SizedBox(width: Space.sm),
                          if (done)
                            Icon(
                              CupertinoIcons.checkmark_circle_fill,
                              size: 16,
                              color: c.active,
                            )
                          else
                            Text(
                              '${faDigits('${set.items.length}')} ذکر',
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
      );
    },
  );
}

/// `/dhikr/:set` (DHK-02): one set in the existing story counter, sharing
/// today's progress with Home. Morning and evening open before the
/// library has loaded.
class DhikrSetPage extends StatelessWidget {
  final String setId;
  final int? index;
  const DhikrSetPage({super.key, required this.setId, this.index});

  static bool _isDaily(String id) => id == 'morning' || id == 'evening';

  @override
  Widget build(BuildContext context) {
    final session = AppScope.of(context);
    final data = session.data;
    if (data != null && _isDaily(setId)) return _view(context, data, null);
    return _LibraryGate(builder: (data, lib) => _view(context, data, lib));
  }

  Widget _view(BuildContext context, PrayerData data, DhikrLibrary? lib) {
    final session = AppScope.of(context);
    final isDark = session.isDark(context);
    final set = lib?.sets[setId];
    if (!_isDaily(setId) && set == null) {
      final c = AppColors.of(isDark);
      return PushedPageFrame(
        title: 'اذکار',
        isDark: isDark,
        child: Center(
          child: Text(
            'این مجموعه پیدا نشد.',
            style: AppText.body.c(c.textSecondary),
          ),
        ),
      );
    }
    final situation = lib?.situations
        .where((s) => s.setId == setId)
        .firstOrNull;
    return AzkarView(
      key: ValueKey('dhikrSetView-$setId'),
      data: data,
      controller: session.dhikr.azkar(data),
      initialCategory: setId,
      initialStoryMode: true,
      initialIndex: index,
      isDark: isDark,
      title: _isDaily(setId) ? null : set!.title,
      icon: situation == null ? null : dhikrSituationIcon(situation.id),
    );
  }
}
