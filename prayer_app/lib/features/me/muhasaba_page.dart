import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app/app_session.dart';
import '../../app/muhasaba_session.dart';
import '../../core/app_settings.dart' show ReminderKind;
import '../../core/muhasaba/deeds.dart';
import '../../core/muhasaba/muhasaba_journal.dart';
import '../../core/prayer_schedule.dart' show faDigits, jalaliToday;
import '../../ui/design/design_system.dart';
import '../../ui/shell/overlay_page_frame.dart';
import '../../ui/widgets/glass_card.dart';

/// Short weekday letters by [DateTime.weekday] (1 = Monday).
const _weekdayLetters = {
  1: 'د',
  2: 'س',
  3: 'چ',
  4: 'پ',
  5: 'ج',
  6: 'ش',
  7: 'ی',
};

/// Loads the Muhasaba session, then builds [builder].
class _MuhasabaLoader extends StatelessWidget {
  final Widget Function(BuildContext, MuhasabaSession, DeedCatalog) builder;
  const _MuhasabaLoader({required this.builder});

  @override
  Widget build(BuildContext context) {
    final session = AppScope.of(context);
    final m = session.muhasaba;
    final data = session.data;
    if (data != null) m.load(data);
    return ListenableBuilder(
      listenable: Listenable.merge([m, m.journal]),
      builder: (context, _) {
        final catalog = m.catalog;
        if (catalog == null || !m.journal.isLoaded) {
          return const Center(child: CircularProgressIndicator());
        }
        return builder(context, m, catalog);
      },
    );
  }
}

/// `/me/muhasaba` and `/me/muhasaba/:date` (MHS-01…07): one day's review,
/// with the week strip and the history chart on today's page.
class MuhasabaPage extends StatelessWidget {
  /// `yyyy-mm-dd`; null for today.
  final String? date;
  MuhasabaPage({super.key, String? date})
    : date = date != null && isIsoDate(date) ? date : null;

  @override
  Widget build(BuildContext context) {
    final session = AppScope.of(context);
    final isDark = session.isDark(context);
    return OverlayPageFrame(
      title: date == null ? 'محاسبهٔ اعمال' : _dateLabel(date!),
      isDark: isDark,
      backKey: const ValueKey('muhasabaBack'),
      body: _MuhasabaLoader(
        builder: (context, m, catalog) {
          final day = date ?? m.today;
          final isToday = day == m.today;
          return ListView(
            key: const ValueKey('muhasabaList'),
            padding: const EdgeInsets.fromLTRB(
              Space.pageGutter,
              Space.xs,
              Space.pageGutter,
              Space.xxxl,
            ),
            children: [
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 720),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const _PrivacyLine(),
                      const SizedBox(height: Space.sm),
                      if (isToday) ...[
                        const ReminderOffer(),
                        _WeekStrip(m: m, catalog: catalog, selected: day),
                        const SizedBox(height: Space.cardGap),
                        _ReviewButton(m: m, date: day),
                        const SizedBox(height: Space.cardGap),
                      ],
                      _DeedGroup(
                        title: 'کارهای نیک',
                        icon: CupertinoIcons.sparkles,
                        deeds: catalog.good,
                        m: m,
                        date: day,
                      ),
                      const SizedBox(height: Space.cardGap),
                      _DeedGroup(
                        title: 'پرهیزها',
                        subtitle: 'اگر پیش آمد، بنویس و استغفار کن',
                        icon: CupertinoIcons.shield,
                        deeds: catalog.avoid,
                        m: m,
                        date: day,
                      ),
                      if (isToday) ...[
                        const SizedBox(height: Space.cardGap),
                        _History(m: m, catalog: catalog, end: day),
                      ],
                    ],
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

String _dateLabel(String iso) {
  final d = parseIsoDate(iso);
  final jt = jalaliToday(d);
  return 'محاسبهٔ ${faDigits('${jt.day}')} '
      '${monthNamesFa[(jt.month - 1).clamp(0, 11)]}';
}

const monthNamesFa = [
  'فروردین', 'اردیبهشت', 'خرداد', 'تیر', 'مرداد', 'شهریور', //
  'مهر', 'آبان', 'آذر', 'دی', 'بهمن', 'اسفند',
];

/// MHS-07: always visible.
class _PrivacyLine extends StatelessWidget {
  const _PrivacyLine();

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(AppScope.of(context).isDark(context));
    return Row(
      key: const ValueKey('muhasabaPrivacy'),
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(CupertinoIcons.lock_fill, size: 13, color: c.textMuted),
        const SizedBox(width: Space.xxs),
        Flexible(
          child: Text(
            'فقط روی همین دستگاه؛ برای کسی فرستاده نمی‌شود',
            textAlign: TextAlign.center,
            style: AppText.caption.c(c.textMuted),
          ),
        ),
      ],
    );
  }
}

/// MHS-05: the last seven days; tap one to correct it.
class _WeekStrip extends StatelessWidget {
  final MuhasabaSession m;
  final DeedCatalog catalog;
  final String selected;
  const _WeekStrip({
    required this.m,
    required this.catalog,
    required this.selected,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = AppScope.of(context).isDark(context);
    final c = AppColors.of(isDark);
    final days = m.journal.totals(catalog, selected, 7);
    return LiquidGlassCard(
      isDark: isDark,
      borderRadius: Radii.cardBr,
      padding: const EdgeInsets.symmetric(
        horizontal: Space.sm,
        vertical: Space.md,
      ),
      child: Row(
        children: [
          for (final d in days)
            Expanded(
              child: InkWell(
                key: ValueKey('weekDay-${d.date}'),
                borderRadius: BorderRadius.circular(Radii.md),
                onTap: d.date == selected
                    ? null
                    : () => context.push('/me/muhasaba/${d.date}'),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: Space.xs),
                  child: Column(
                    children: [
                      Text(
                        _weekdayLetters[parseIsoDate(d.date).weekday]!,
                        style: AppText.caption.c(c.textMuted),
                      ),
                      const SizedBox(height: Space.xxs),
                      Container(
                        width: 32,
                        height: 32,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: d.date == selected
                              ? c.accent
                              : d.good > 0
                              ? c.accentSoft
                              : c.subtleFill,
                        ),
                        child: Text(
                          faDigits('${jalaliToday(parseIsoDate(d.date)).day}'),
                          style: AppText.label.c(
                            d.date == selected ? c.textOnAccent : c.textPrimary,
                          ),
                        ),
                      ),
                      const SizedBox(height: Space.xxs),
                      Icon(
                        m.journal.isReviewed(d.date)
                            ? CupertinoIcons.checkmark_alt
                            : null,
                        size: 12,
                        color: c.active,
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _ReviewButton extends StatelessWidget {
  final MuhasabaSession m;
  final String date;
  const _ReviewButton({required this.m, required this.date});

  @override
  Widget build(BuildContext context) {
    final done = m.journal.isReviewed(date);
    return FilledButton.icon(
      key: const ValueKey('muhasabaReview'),
      onPressed: () => context.push('/me/muhasaba/review'),
      icon: Icon(
        done ? CupertinoIcons.checkmark_seal_fill : CupertinoIcons.moon_stars,
        size: 18,
      ),
      label: Text(
        done ? 'مرور امروز انجام شد · دوباره' : 'مرور شبانه',
        style: AppText.label,
      ),
    );
  }
}

/// MHS-01: a group of deeds, each with a stepper or a check.
/// Card content width from which deed groups use two columns.
const double _twoColumnWidth = 560;

class _DeedGroup extends StatelessWidget {
  final String title;
  final String? subtitle;
  final IconData icon;
  final List<Deed> deeds;
  final MuhasabaSession m;
  final String date;
  const _DeedGroup({
    required this.title,
    this.subtitle,
    required this.icon,
    required this.deeds,
    required this.m,
    required this.date,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = AppScope.of(context).isDark(context);
    return LiquidGlassCard(
      isDark: isDark,
      borderRadius: Radii.cardBr,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          CardTitle(title, subtitle: subtitle, icon: icon, isDark: isDark),
          const SizedBox(height: Space.xs),
          // On wide screens one long column puts each counter far from its
          // title, so the deeds split into two columns (the first half on
          // the reading side).
          LayoutBuilder(
            builder: (context, box) {
              Widget column(Iterable<Deed> ds) => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final d in ds) DeedRow(deed: d, m: m, date: date),
                ],
              );
              if (box.maxWidth < _twoColumnWidth || deeds.length < 2) {
                return column(deeds);
              }
              final half = (deeds.length + 1) ~/ 2;
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: column(deeds.take(half))),
                  const SizedBox(width: Space.xl),
                  Expanded(child: column(deeds.skip(half))),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

/// One deed: tap the title to show its ayah or hadith (MHS-03).
class DeedRow extends StatefulWidget {
  final Deed deed;
  final MuhasabaSession m;
  final String date;
  const DeedRow({
    super.key,
    required this.deed,
    required this.m,
    required this.date,
  });

  @override
  State<DeedRow> createState() => _DeedRowState();
}

class _DeedRowState extends State<DeedRow> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final isDark = AppScope.of(context).isDark(context);
    final c = AppColors.of(isDark);
    final d = widget.deed;
    final j = widget.m.journal;
    final n = j.count(widget.date, d.id);
    final tint = d.kind == DeedKind.good ? c.active : c.danger;
    return Column(
      key: ValueKey('deed-${d.id}'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: InkWell(
                key: ValueKey('deedInfo-${d.id}'),
                borderRadius: BorderRadius.circular(Radii.sm),
                onTap: () => setState(() => _open = !_open),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: Space.sm),
                  child: Row(
                    children: [
                      Flexible(
                        child: Text(
                          d.title,
                          style: AppText.body.c(c.textPrimary),
                        ),
                      ),
                      const SizedBox(width: Space.xxs),
                      Icon(
                        _open
                            ? CupertinoIcons.chevron_up
                            : CupertinoIcons.chevron_down,
                        size: 12,
                        color: c.textMuted,
                      ),
                    ],
                  ),
                ),
              ),
            ),
            if (d.isCheck)
              Checkbox(
                key: ValueKey('deedCheck-${d.id}'),
                value: n > 0,
                activeColor: tint,
                onChanged: (v) => j.setCount(widget.date, d, v == true ? 1 : 0),
              )
            else ...[
              IconButton(
                key: ValueKey('deedMinus-${d.id}'),
                tooltip: 'کم کن',
                visualDensity: VisualDensity.compact,
                onPressed: n == 0
                    ? null
                    : () => j.setCount(widget.date, d, n - 1),
                icon: Icon(CupertinoIcons.minus_circle, color: c.textMuted),
              ),
              SizedBox(
                width: 36,
                child: Text(
                  faDigits('$n'),
                  key: ValueKey('deedCount-${d.id}'),
                  textAlign: TextAlign.center,
                  style: AppText.metric.c(n > 0 ? tint : c.textMuted),
                ),
              ),
              IconButton(
                key: ValueKey('deedPlus-${d.id}'),
                tooltip: 'اضافه کن',
                visualDensity: VisualDensity.compact,
                onPressed: () => j.setCount(widget.date, d, n + 1),
                icon: Icon(CupertinoIcons.plus_circle_fill, color: tint),
              ),
            ],
          ],
        ),
        AnimatedSize(
          duration: Motion.fast,
          alignment: AlignmentDirectional.topStart,
          child: !_open
              ? const SizedBox(width: double.infinity)
              : Container(
                  key: ValueKey('deedSource-${d.id}'),
                  width: double.infinity,
                  margin: const EdgeInsets.only(bottom: Space.sm),
                  padding: const EdgeInsets.all(Space.md),
                  decoration: BoxDecoration(
                    color: c.subtleFill,
                    borderRadius: BorderRadius.circular(Radii.md),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        d.arabic,
                        textAlign: TextAlign.center,
                        style: AppText.arabic.c(c.textPrimary),
                      ),
                      const SizedBox(height: Space.xs),
                      Text(d.fa, style: AppText.body.c(c.textSecondary)),
                      if (d.harm.isNotEmpty) ...[
                        const SizedBox(height: Space.xs),
                        Text(d.harm, style: AppText.caption.c(c.textMuted)),
                      ],
                      const SizedBox(height: Space.xs),
                      Text(d.ref, style: AppText.caption.c(c.textMuted)),
                    ],
                  ),
                ),
        ),
      ],
    );
  }
}

/// MHS-05: 7/30-day bars of good deeds and things to avoid, and the most
/// consistent deed. Counts only, no score (D-1).
class _History extends StatefulWidget {
  final MuhasabaSession m;
  final DeedCatalog catalog;
  final String end;
  const _History({required this.m, required this.catalog, required this.end});

  @override
  State<_History> createState() => _HistoryState();
}

class _HistoryState extends State<_History> {
  int _range = 7;

  @override
  Widget build(BuildContext context) {
    final isDark = AppScope.of(context).isDark(context);
    final c = AppColors.of(isDark);
    final days = widget.m.journal.totals(widget.catalog, widget.end, _range);
    final top = days.fold<int>(
      1,
      (a, d) => [a, d.good, d.avoid].reduce((x, y) => x > y ? x : y),
    );
    final best = widget.m.journal.mostConsistent(
      widget.catalog,
      widget.end,
      _range,
    );
    return LiquidGlassCard(
      isDark: isDark,
      borderRadius: Radii.cardBr,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          CardTitle(
            'روند',
            icon: CupertinoIcons.chart_bar_alt_fill,
            isDark: isDark,
          ),
          const SizedBox(height: Space.sm),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: SegmentedButton<int>(
              key: const ValueKey('chartRange'),
              showSelectedIcon: false,
              segments: [
                ButtonSegment(
                  value: 7,
                  label: Text('۷ روز', style: AppText.label),
                ),
                ButtonSegment(
                  value: 30,
                  label: Text('۳۰ روز', style: AppText.label),
                ),
              ],
              selected: {_range},
              onSelectionChanged: (v) => setState(() => _range = v.first),
            ),
          ),
          const SizedBox(height: Space.md),
          SizedBox(
            key: const ValueKey('muhasabaChart'),
            height: 120,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (final d in days)
                  Expanded(
                    child: Tooltip(
                      message:
                          '${_dateLabel(d.date)}: ${faDigits('${d.good}')} نیک، '
                          '${faDigits('${d.avoid}')} پرهیز',
                      child: Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: _range == 7 ? 6 : 1,
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            _bar(c.active, d.good, top, d.date, 'good'),
                            const SizedBox(width: 1),
                            _bar(
                              c.danger.withValues(alpha: 0.7),
                              d.avoid,
                              top,
                              d.date,
                              'avoid',
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: Space.sm),
          Wrap(
            spacing: Space.md,
            children: [
              _legend(c.active, 'کارهای نیک', c),
              _legend(c.danger, 'پرهیزها', c),
            ],
          ),
          const SizedBox(height: Space.sm),
          Text(
            best == null
                ? 'هنوز چیزی ثبت نشده است.'
                : 'پیوسته‌ترین کار: ${best.deed.title} · '
                      '${faDigits('${best.days}')} روز از ${faDigits('$_range')}',
            key: const ValueKey('mostConsistent'),
            style: AppText.caption.c(c.textSecondary),
          ),
        ],
      ),
    );
  }

  Widget _bar(Color color, int v, int top, String date, String kind) =>
      Expanded(
        child: Container(
          key: ValueKey('bar-$kind-$date'),
          height: v == 0 ? 2 : 2 + 110 * v / top,
          decoration: BoxDecoration(
            color: v == 0 ? color.withValues(alpha: 0.2) : color,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(3)),
          ),
        ),
      );

  Widget _legend(Color color, String label, AppColors c) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 10,
        height: 10,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(2),
        ),
      ),
      const SizedBox(width: Space.xxs),
      Text(label, style: AppText.caption.c(c.textMuted)),
    ],
  );
}

/// The steps of the evening review (MHS-04), by deed id.
const _reviewSteps = [
  ('نمازها', ['jamaat', 'fard_home', 'rawatib', 'duha', 'witr', 'night']),
  (
    'قرآن و اذکار',
    [
      'quran', 'morning', 'evening', 'istighfar', 'hamd', //
      'tasbih', 'akbar', 'tahlil', 'hawla', 'salawat',
    ],
  ),
  ('با مردم', ['akhlaq', 'dawat', 'sokhan', 'nahy']),
];

/// `/me/muhasaba/review` (MHS-04): a short check-in, step by step, ending
/// with a calm summary and a du'a of istighfar. Never a verdict (D-1).
class MuhasabaReviewPage extends StatefulWidget {
  const MuhasabaReviewPage({super.key});

  @override
  State<MuhasabaReviewPage> createState() => _MuhasabaReviewPageState();
}

class _MuhasabaReviewPageState extends State<MuhasabaReviewPage> {
  int _step = 0;

  @override
  Widget build(BuildContext context) {
    final isDark = AppScope.of(context).isDark(context);
    final c = AppColors.of(isDark);
    return OverlayPageFrame(
      title: 'مرور شبانه',
      isDark: isDark,
      backKey: const ValueKey('reviewBack'),
      body: _MuhasabaLoader(
        builder: (context, m, catalog) {
          final date = m.today;
          final steps = [
            for (final (t, ids) in _reviewSteps)
              (t, [for (final id in ids) ?catalog.byId(id)]),
            ('پرهیزها', catalog.avoid),
          ];
          final last = steps.length;
          final summary = _step >= last;
          return ListView(
            padding: const EdgeInsets.fromLTRB(
              Space.pageGutter,
              Space.xs,
              Space.pageGutter,
              Space.xxxl,
            ),
            children: [
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 640),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const _PrivacyLine(),
                      const SizedBox(height: Space.sm),
                      LinearProgressIndicator(
                        value: (_step + (summary ? 0 : 1)) / (last + 1),
                        color: c.accent,
                        backgroundColor: c.subtleFill,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      const SizedBox(height: Space.cardGap),
                      if (!summary)
                        LiquidGlassCard(
                          key: ValueKey('reviewStep-$_step'),
                          isDark: isDark,
                          borderRadius: Radii.cardBr,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              CardTitle(
                                steps[_step].$1,
                                subtitle:
                                    'گام ${faDigits('${_step + 1}')} از ${faDigits('$last')}',
                                icon: CupertinoIcons.moon_stars,
                                isDark: isDark,
                              ),
                              const SizedBox(height: Space.xs),
                              for (final d in steps[_step].$2)
                                DeedRow(deed: d, m: m, date: date),
                            ],
                          ),
                        )
                      else
                        _ReviewSummary(m: m, catalog: catalog, date: date),
                      const SizedBox(height: Space.cardGap),
                      Row(
                        children: [
                          if (_step > 0)
                            TextButton(
                              key: const ValueKey('reviewPrev'),
                              onPressed: () => setState(() => _step--),
                              child: Text('قبلی', style: AppText.label),
                            ),
                          const Spacer(),
                          if (!summary)
                            FilledButton(
                              key: const ValueKey('reviewNext'),
                              onPressed: () {
                                setState(() => _step++);
                                if (_step == last) m.journal.markReviewed(date);
                              },
                              child: Text(
                                _step == last - 1 ? 'پایان' : 'بعدی',
                                style: AppText.label,
                              ),
                            )
                          else
                            FilledButton(
                              key: const ValueKey('reviewDone'),
                              onPressed: () => context.pop(),
                              child: Text('بستن', style: AppText.label),
                            ),
                        ],
                      ),
                    ],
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

class _ReviewSummary extends StatelessWidget {
  final MuhasabaSession m;
  final DeedCatalog catalog;
  final String date;
  const _ReviewSummary({
    required this.m,
    required this.catalog,
    required this.date,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = AppScope.of(context).isDark(context);
    final c = AppColors.of(isDark);
    final day = m.journal.day(date);
    final good = catalog.good.where((d) => (day[d.id] ?? 0) > 0).length;
    final avoid = catalog.avoid.where((d) => (day[d.id] ?? 0) > 0).length;
    return LiquidGlassCard(
      key: const ValueKey('reviewSummary'),
      isDark: isDark,
      borderRadius: Radii.cardBr,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          CardTitle('شب بخیر', icon: CupertinoIcons.moon_fill, isDark: isDark),
          const SizedBox(height: Space.sm),
          Text(
            good == 0
                ? 'امروز را مرور کردی؛ همین مرور خودش قدمی است.'
                : 'امروز ${faDigits('$good')} کار نیک ثبت شد. خدا بپذیرد.',
            style: AppText.body.c(c.textPrimary),
          ),
          if (avoid > 0) ...[
            const SizedBox(height: Space.xs),
            Text(
              'برای ${faDigits('$avoid')} لغزش، استغفار درِ بازگشت است.',
              style: AppText.body.c(c.textSecondary),
            ),
          ],
          const SizedBox(height: Space.lg),
          Text(
            'اللَّهُمَّ أَنْتَ رَبِّي لَا إِلَهَ إِلَّا أَنْتَ، خَلَقْتَنِي وَأَنَا '
            'عَبْدُكَ، وَأَنَا عَلَى عَهْدِكَ وَوَعْدِكَ مَا اسْتَطَعْتُ، أَعُوذُ بِكَ '
            'مِنْ شَرِّ مَا صَنَعْتُ، أَبُوءُ لَكَ بِنِعْمَتِكَ عَلَيَّ، وَأَبُوءُ '
            'بِذَنْبِي فَاغْفِرْ لِي، فَإِنَّهُ لَا يَغْفِرُ الذُّنُوبَ إِلَّا أَنْتَ',
            key: const ValueKey('istighfarDua'),
            textAlign: TextAlign.center,
            style: AppText.arabic.c(c.textPrimary),
          ),
          const SizedBox(height: Space.sm),
          Text(
            'خدایا، تو پروردگار منی؛ معبودی جز تو نیست. مرا آفریدی و بنده‌ات هستم '
            'و تا توان دارم بر پیمان و وعدهٔ تو می‌مانم. از شرّ آنچه کرده‌ام به تو '
            'پناه می‌برم؛ به نعمتت بر خود و به گناهم اعتراف می‌کنم؛ پس مرا ببخش، '
            'که جز تو کسی گناهان را نمی‌بخشد.',
            style: AppText.body.c(c.textSecondary),
          ),
          const SizedBox(height: Space.xs),
          Text(
            'سید الاستغفار · بخاری ۶۳۰۶',
            style: AppText.caption.c(c.textMuted),
          ),
        ],
      ),
    );
  }
}

/// NTF-01: the evening reminder is offered here, in context, the first
/// time Muhasaba opens; never at launch.
class ReminderOffer extends StatefulWidget {
  const ReminderOffer({super.key});

  @override
  State<ReminderOffer> createState() => _ReminderOfferState();
}

class _ReminderOfferState extends State<ReminderOffer> {
  Future<bool>? _offered;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _offered ??= AppScope.read(context).reminders.wasOffered();
  }

  @override
  Widget build(BuildContext context) {
    final session = AppScope.of(context);
    final reminders = session.reminders;
    final isDark = session.isDark(context);
    final c = AppColors.of(isDark);
    return ListenableBuilder(
      listenable: reminders,
      builder: (context, _) => FutureBuilder<bool>(
        future: _offered,
        builder: (context, snap) {
          if (snap.data != false ||
              session.settings.value.reminders.contains(
                ReminderKind.muhasaba,
              )) {
            return const SizedBox.shrink();
          }
          Future<void> answer(bool yes) async {
            final messenger = ScaffoldMessenger.maybeOf(context);
            var ok = true;
            if (yes) ok = await reminders.enable(ReminderKind.muhasaba);
            await reminders.markOffered();
            if (!mounted) return;
            setState(() {
              _offered = Future.value(true);
            });
            if (yes) {
              messenger?.showSnackBar(
                SnackBar(
                  content: Text(
                    ok
                        ? 'یادآور مرور شبانه روشن شد'
                        : 'اجازهٔ نمایش اعلان داده نشد',
                  ),
                ),
              );
            }
          }

          return Padding(
            padding: const EdgeInsets.only(bottom: Space.cardGap),
            child: LiquidGlassCard(
              key: const ValueKey('reminderOffer'),
              isDark: isDark,
              borderRadius: Radii.cardBr,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  CardTitle(
                    'یادآور مرور شبانه؟',
                    icon: CupertinoIcons.bell,
                    isDark: isDark,
                  ),
                  const SizedBox(height: Space.xs),
                  Text(
                    'هر شب پس از عشا یک یادآوری آرام برای مرور امروز. '
                    'هر وقت خواستید از تنظیمات خاموشش کنید.'
                    '${reminders.onlyWhileOpen ? ' در مرورگر فقط وقتی برنامه باز است می‌رسد.' : ''}',
                    style: AppText.body.c(c.textSecondary),
                  ),
                  const SizedBox(height: Space.sm),
                  Row(
                    children: [
                      FilledButton(
                        key: const ValueKey('reminderOfferYes'),
                        onPressed: () => answer(true),
                        child: Text('روشن کن', style: AppText.label),
                      ),
                      const SizedBox(width: Space.sm),
                      TextButton(
                        key: const ValueKey('reminderOfferNo'),
                        onPressed: () => answer(false),
                        child: Text('نه، ممنون', style: AppText.label),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
