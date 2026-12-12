import 'package:flutter/material.dart';

import '../../ui/design/design_system.dart';

/// Brand type sheet (`/specimen`, not linked): the English faces next to
/// Persian on the same mock hero, prayer times, share card and type scale
/// (spec 000 §7.3). Used to check pairing and to take promo screenshots.
class TypeSpecimenPage extends StatefulWidget {
  const TypeSpecimenPage({super.key});

  @override
  State<TypeSpecimenPage> createState() => _TypeSpecimenPageState();
}

class _TypeSpecimenPageState extends State<TypeSpecimenPage> {
  static const _locales = [Locale('en'), Locale('fa')];
  bool _dark = false;
  Locale _single = _locales.first;

  @override
  Widget build(BuildContext context) => Theme(
    data: AppTheme.build(isDark: _dark, locale: const Locale('en')),
    child: Builder(
      builder: (context) {
        final c = context.colors;
        return Directionality(
          textDirection: TextDirection.ltr,
          child: Scaffold(
            backgroundColor: _dark ? Palette.slate950 : Palette.slate100,
            body: SafeArea(
              child: LayoutBuilder(
                builder: (context, box) {
                  final wide = box.maxWidth >= 760;
                  return Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 880),
                      child: ListView(
                        padding: const EdgeInsets.all(Space.lg),
                        children: [
                          Wrap(
                            spacing: Space.lg,
                            runSpacing: Space.sm,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text('Type sheet', style: AppText.headline.c(c.textPrimary)),
                              if (!wide)
                                SegmentedButton<Locale>(
                                  showSelectedIcon: false,
                                  segments: const [
                                    ButtonSegment(value: Locale('en'), label: Text('English')),
                                    ButtonSegment(value: Locale('fa'), label: Text('فارسی')),
                                  ],
                                  selected: {_single},
                                  onSelectionChanged: (s) => setState(() => _single = s.first),
                                ),
                              FilterChip(
                                label: const Text('Dark'),
                                selected: _dark,
                                onSelected: (v) => setState(() => _dark = v),
                              ),
                            ],
                          ),
                          const SizedBox(height: Space.lg),
                          if (wide)
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(child: _column(_locales[0])),
                                const SizedBox(width: Space.lg),
                                Expanded(child: _column(_locales[1])),
                              ],
                            )
                          else
                            _column(_single),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        );
      },
    ),
  );

  Widget _column(Locale locale) {
    final rtl = AppFonts.isRtl(locale);
    final s = _Samples(locale, rtl ? _Copy.fa : _Copy.en);
    return Directionality(
      key: ValueKey('specimen-${locale.languageCode}'),
      textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          s.hero(context),
          const SizedBox(height: Space.md),
          s.prayers(context),
          const SizedBox(height: Space.md),
          s.share(context),
          const SizedBox(height: Space.md),
          s.scale(context),
        ],
      ),
    );
  }
}

/// The mock screens in one locale's faces.
class _Samples {
  final Locale locale;
  final _Copy t;

  const _Samples(this.locale, this.t);

  TextStyle brand(TextStyle s) =>
      s.copyWith(fontFamily: AppFonts.brand(locale), fontFamilyFallback: AppFonts.fallback(locale));
  TextStyle ui(TextStyle s) =>
      s.copyWith(fontFamily: AppFonts.ui(locale), fontFamilyFallback: AppFonts.fallback(locale));
  Widget _card(BuildContext context, Widget child, {Color? color}) => Container(
    padding: const EdgeInsets.all(Space.lg),
    decoration: BoxDecoration(
      color: color ?? context.colors.glassTop,
      borderRadius: BorderRadius.circular(Radii.card),
      border: Border.all(color: context.colors.glassRim),
    ),
    child: child,
  );

  Widget hero(BuildContext context) {
    final c = context.colors;
    return _card(
      context,
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(t.eyebrow, style: ui(AppText.caption).c(c.accent)),
          const SizedBox(height: Space.xs),
          Text(
            t.appName,
            style: brand(AppText.brandHero).c(c.textPrimary),
          ),
          const SizedBox(height: Space.sm),
          Text(t.tagline, style: ui(AppText.body).c(c.textSecondary)),
        ],
      ),
    );
  }

  Widget prayers(BuildContext context) {
    final c = context.colors;
    return _card(
      context,
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(t.date, style: ui(AppText.label).c(c.textMuted)),
          const SizedBox(height: Space.sm),
          Text(t.nextLabel, style: ui(AppText.caption).c(c.textSecondary)),
          Wrap(
            spacing: Space.sm,
            crossAxisAlignment: WrapCrossAlignment.end,
            children: [
              Text(t.nextName, style: brand(AppText.brandTitle).c(c.textPrimary)),
              Text(t.countdown, style: ui(AppText.metric).tabular.c(c.active)),
            ],
          ),
          const SizedBox(height: Space.md),
          for (final (i, (name, time)) in t.times.indexed)
            Container(
              margin: const EdgeInsets.only(bottom: Space.xxs),
              padding: const EdgeInsets.symmetric(horizontal: Space.sm, vertical: Space.xs + 2),
              decoration: BoxDecoration(
                color: i == 3 ? c.accentSoft : null,
                borderRadius: BorderRadius.circular(Radii.sm),
              ),
              child: Row(
                children: [
                  Expanded(child: Text(name, style: ui(AppText.itemTitle).c(c.textPrimary))),
                  Text(time, style: ui(AppText.itemTitle).tabular.c(i == 3 ? c.accent : c.textSecondary)),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget share(BuildContext context) {
    final c = context.colors;
    return _card(
      context,
      color: c.accentSoft,
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'أَلَا بِذِكْرِ اللَّهِ تَطْمَئِنُّ الْقُلُوبُ',
            textAlign: TextAlign.center,
            textDirection: TextDirection.rtl,
            style: AppText.quran(1).c(c.textPrimary),
          ),
          const SizedBox(height: Space.sm),
          Text(
            t.verse,
            textAlign: TextAlign.center,
            style: brand(AppText.brandLine).c(c.textPrimary),
          ),
          const SizedBox(height: Space.xs),
          Text(t.verseRef, textAlign: TextAlign.center, style: ui(AppText.caption).c(c.textSecondary)),
          const SizedBox(height: Space.lg),
          Text(t.appName, textAlign: TextAlign.center, style: brand(AppText.cardTitle.copyWith(fontWeight: FontWeight.w700)).c(c.accent)),
        ],
      ),
    );
  }

  Widget scale(BuildContext context) {
    final c = context.colors;
    const styles = [
      ('display', AppText.display),
      ('headline', AppText.headline),
      ('title', AppText.title),
      ('cardTitle', AppText.cardTitle),
      ('body', AppText.body),
      ('label', AppText.label),
      ('caption', AppText.caption),
    ];
    return _card(
      context,
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final (name, s) in styles)
            Padding(
              padding: const EdgeInsets.only(bottom: Space.xs),
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(text: '$name  ', style: AppText.micro.c(c.textMuted)),
                    TextSpan(text: t.pangram, style: ui(s).c(c.textPrimary)),
                  ],
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
        ],
      ),
    );
  }
}

class _Copy {
  final String eyebrow, appName, tagline, date, nextLabel, nextName, countdown;
  final String verse, verseRef, pangram;
  final List<(String, String)> times;

  const _Copy({
    required this.eyebrow,
    required this.appName,
    required this.tagline,
    required this.date,
    required this.nextLabel,
    required this.nextName,
    required this.countdown,
    required this.times,
    required this.verse,
    required this.verseRef,
    required this.pangram,
  });

  static const en = _Copy(
    eyebrow: 'PRAYER · QURAN · DHIKR',
    appName: 'My Adhkar',
    tagline: 'Prayer times, the Quran and daily remembrance. Calm, offline and private.',
    date: 'Thursday, 12 December · Tehran',
    nextLabel: 'Next prayer',
    nextName: 'Asr',
    countdown: 'in 1:24:36',
    times: [
      ('Fajr', '05:12'),
      ('Sunrise', '06:41'),
      ('Dhuhr', '12:08'),
      ('Asr', '15:02'),
      ('Maghrib', '17:24'),
      ('Isha', '18:43'),
    ],
    verse: 'Surely in the remembrance of Allah do hearts find rest.',
    verseRef: "Ar-Ra'd 13:28",
    pangram: 'Hamburgefonstiv 0123456789',
  );

  static const fa = _Copy(
    eyebrow: 'نماز · قرآن · ذکر',
    appName: 'اذکار من',
    tagline: 'اوقات شرعی، قرآن و ذکر روزانه؛ آرام، آفلاین و خصوصی.',
    date: 'پنجشنبه ۲۲ آذر · تهران',
    nextLabel: 'نماز بعدی',
    nextName: 'عصر',
    countdown: '۱:۲۴:۳۶ مانده',
    times: [
      ('صبح', '۰۵:۱۲'),
      ('طلوع آفتاب', '۰۶:۴۱'),
      ('ظهر', '۱۲:۰۸'),
      ('عصر', '۱۵:۰۲'),
      ('مغرب', '۱۷:۲۴'),
      ('عشا', '۱۸:۴۳'),
    ],
    verse: 'آگاه باشید که تنها با یاد خدا دل‌ها آرام می‌گیرد.',
    verseRef: 'رعد ۲۸',
    pangram: 'نماز اول وقت ۰۱۲۳۴۵۶۷۸۹',
  );
}
