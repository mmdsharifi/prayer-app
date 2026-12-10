import 'dart:ui' show ImageFilter;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../core/app_settings.dart';
import '../../core/prayer_cities.dart';
import '../../core/prayer_schedule.dart'
    show AppThemeMode, faDigits, prayerLabels;
import '../design/design_system.dart';
import '../widgets/glass_card.dart';

/// User-editable settings: city (from the bundled prayer-time tables), time
/// zone, per-prayer adjustments and appearance. Every change is saved
/// immediately through [controller].
///
/// Shown as frosted glass over the live scene (see [route]), per DESIGN.md.
class SettingsPage extends StatelessWidget {
  final SettingsController controller;
  final PrayerCityCatalog catalog;
  final bool isDark;

  const SettingsPage({
    super.key,
    required this.controller,
    required this.isDark,
    this.catalog = PrayerCityCatalog.fallback,
  });

  /// A see-through route so the sky stays visible behind the page.
  static Route<void> route({
    required SettingsController controller,
    required PrayerCityCatalog catalog,
    required bool isDark,
  }) => PageRouteBuilder<void>(
    opaque: false,
    transitionDuration: Motion.base,
    reverseTransitionDuration: Motion.fast,
    pageBuilder: (_, _, _) =>
        SettingsPage(controller: controller, catalog: catalog, isDark: isDark),
    transitionsBuilder: (context, animation, _, child) {
      final curved = CurvedAnimation(parent: animation, curve: Motion.standard);
      final reduce = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
      return FadeTransition(
        opacity: curved,
        child: reduce
            ? child
            : SlideTransition(
                position: Tween(
                  begin: const Offset(0, 0.04),
                  end: Offset.zero,
                ).animate(curved),
                child: child,
              ),
      );
    },
  );

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(isDark);
    return Theme(
      data: AppTheme.build(isDark: isDark),
      child: Directionality(
        textDirection: TextDirection.rtl,
        child: Stack(
          children: [
            Positioned.fill(
              child: BackdropFilter(
                filter: ImageFilter.blur(
                  sigmaX: Glass.blur / 2,
                  sigmaY: Glass.blur / 2,
                ),
                child: ColoredBox(
                  color: c.scrim.withValues(alpha: isDark ? 0.55 : 0.35),
                ),
              ),
            ),
            Scaffold(
              backgroundColor: Colors.transparent,
              appBar: AppBar(
                backgroundColor: Colors.transparent,
                surfaceTintColor: Colors.transparent,
                elevation: 0,
                foregroundColor: c.textPrimary,
                leading: IconButton(
                  key: const ValueKey('settingsBack'),
                  tooltip: 'بازگشت',
                  icon: const Icon(CupertinoIcons.chevron_forward, size: 20),
                  onPressed: () => Navigator.of(context).maybePop(),
                ),
                title: Text('تنظیمات', style: AppText.title.c(c.textPrimary)),
              ),
              body: ListenableBuilder(
                listenable: controller,
                builder: (context, _) => _SettingsBody(
                  controller: controller,
                  catalog: catalog,
                  isDark: isDark,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SettingsBody extends StatelessWidget {
  final SettingsController controller;
  final PrayerCityCatalog catalog;
  final bool isDark;
  const _SettingsBody({
    required this.controller,
    required this.catalog,
    required this.isDark,
  });

  AppSettings get s => controller.value;
  AppColors get c => AppColors.of(isDark);
  void _update(AppSettings next) => controller.update(next);

  @override
  Widget build(BuildContext context) {
    final city = catalog.resolve(s.cityId);
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(
        horizontal: Space.pageGutter,
        vertical: Space.sm,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _section(
                title: 'موقعیت',
                subtitle: 'اوقات شرعی و آب‌وهوا بر اساس این شهر',
                icon: CupertinoIcons.location_solid,
                children: [_cityRow(context, city)],
              ),
              const SizedBox(height: Space.cardGap),
              _section(
                title: 'منطقه زمانی',
                icon: CupertinoIcons.clock_fill,
                children: [_timeZonePicker(context)],
              ),
              const SizedBox(height: Space.cardGap),
              _section(
                title: 'تنظیم دستی اوقات',
                subtitle: 'برای هماهنگی با اذان مسجد محل (دقیقه)',
                icon: CupertinoIcons.slider_horizontal_3,
                children: [
                  for (final k in prayerKeys) _adjustmentRow(context, k),
                ],
              ),
              const SizedBox(height: Space.cardGap),
              _section(
                title: 'ظاهر',
                icon: CupertinoIcons.paintbrush_fill,
                children: [
                  _row(
                    context,
                    label: 'پوسته',
                    child: SegmentedButton<AppThemeMode>(
                      key: const ValueKey('themeModeSegments'),
                      showSelectedIcon: false,
                      segments: [
                        for (final m in AppThemeMode.values)
                          ButtonSegment(
                            value: m,
                            label: Text(m.labelFa, style: AppText.label),
                            icon: Icon(m.icon, size: 14),
                          ),
                      ],
                      selected: {s.themeMode},
                      onSelectionChanged: (v) =>
                          _update(s.copyWith(themeMode: v.first)),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: Space.cardGap),
              _section(
                title: 'محتوا',
                icon: CupertinoIcons.book_fill,
                children: [
                  _row(
                    context,
                    label: 'نمایش روایت‌های ضعیف',
                    stackOnNarrow: false,
                    child: Switch.adaptive(
                      key: const ValueKey('showWeakNarrations'),
                      value: s.showWeakNarrations,
                      onChanged: (v) =>
                          _update(s.copyWith(showWeakNarrations: v)),
                    ),
                  ),
                  _hint('اذکار و دعاهایی که سندشان ضعیف است با برچسب «ضعیف» نشان داده می‌شوند.'),
                ],
              ),
              const SizedBox(height: Space.xl),
              Center(
                child: TextButton.icon(
                  key: const ValueKey('resetSettings'),
                  onPressed: s == AppSettings.defaults
                      ? null
                      : () => _confirmReset(context),
                  icon: const Icon(
                    CupertinoIcons.arrow_counterclockwise,
                    size: 16,
                  ),
                  label: Text(
                    'بازگشت به تنظیمات پیش‌فرض',
                    style: AppText.label,
                  ),
                ),
              ),
              const SizedBox(height: Space.xxxl),
            ],
          ),
        ),
      ),
    );
  }

  Widget _cityRow(BuildContext context, PrayerCity city) {
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        key: const ValueKey('cityPickerRow'),
        borderRadius: Radii.mdBr,
        onTap: () async {
          final picked = await showCityPicker(
            context,
            catalog: catalog,
            selectedId: city.id,
            isDark: isDark,
          );
          if (picked != null) _update(s.copyWith(cityId: picked.id));
        },
        child: Ink(
          padding: Space.rowPadding,
          decoration: BoxDecoration(
            color: c.subtleFill,
            borderRadius: Radii.mdBr,
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            city.name,
                            style: AppText.itemTitle.c(c.textPrimary),
                          ),
                        ),
                        if (city.hanafi) ...[
                          const SizedBox(width: Space.sm),
                          _HanafiChip(isDark: isDark),
                        ],
                      ],
                    ),
                    if (city.province.isNotEmpty) ...[
                      const SizedBox(height: Space.xxs),
                      Text(
                        'استان ${city.province}',
                        style: AppText.caption.c(c.textMuted),
                      ),
                    ],
                  ],
                ),
              ),
              Text('تغییر', style: AppText.label.c(c.accent)),
              const SizedBox(width: Space.xs),
              Icon(CupertinoIcons.chevron_left, size: 14, color: c.accent),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _confirmReset(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: Text('بازگشت به پیش‌فرض؟', style: AppText.title),
          content: Text(
            'همه تنظیمات به حالت اولیه (بوکان، وقت ایران) برمی‌گردد.',
            style: AppText.body,
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('انصراف'),
            ),
            TextButton(
              key: const ValueKey('confirmReset'),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('بازگشت'),
            ),
          ],
        ),
      ),
    );
    if (ok == true) controller.reset();
  }

  Widget _timeZonePicker(BuildContext context) {
    final offset = s.utcOffsetMinutes;
    final now = AppClock.now();
    final clock = faDigits(
      '${now.hour}:${now.minute.toString().padLeft(2, '0')}',
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _pickerRow(
          key: const ValueKey('timeZoneRow'),
          title: timeZoneTitle(offset),
          subtitle: 'ساعت فعلی: $clock',
          trailing: _OffsetTag(
            offset ?? DateTime.now().timeZoneOffset.inMinutes,
            isDark: isDark,
          ),
          onTap: () async {
            final picked = await showTimeZonePicker(
              context,
              selected: offset,
              isDark: isDark,
            );
            if (picked != null) {
              _update(s.copyWith(utcOffsetMinutes: () => picked.offset));
            }
          },
        ),
        if (offset != iranUtcOffsetMinutes)
          _hint(
            'جدول اوقات به وقت ایران منتشر شده؛ برای نمایش درست، وقت ایران را نگه دارید.',
          ),
      ],
    );
  }

  /// Tappable inset row that opens a picker sheet.
  Widget _pickerRow({
    required Key key,
    required String title,
    required String subtitle,
    Widget? trailing,
    required VoidCallback onTap,
  }) {
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        key: key,
        borderRadius: Radii.mdBr,
        onTap: onTap,
        child: Ink(
          padding: Space.rowPadding,
          decoration: BoxDecoration(
            color: c.subtleFill,
            borderRadius: Radii.mdBr,
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: AppText.itemTitle.c(c.textPrimary)),
                    const SizedBox(height: Space.xxs),
                    Text(subtitle, style: AppText.caption.c(c.textMuted)),
                  ],
                ),
              ),
              if (trailing != null) ...[
                trailing,
                const SizedBox(width: Space.sm),
              ],
              Text('تغییر', style: AppText.label.c(c.accent)),
              const SizedBox(width: Space.xs),
              Icon(CupertinoIcons.chevron_left, size: 14, color: c.accent),
            ],
          ),
        ),
      ),
    );
  }

  Widget _adjustmentRow(BuildContext context, String key) {
    final v = s.adjustments[key] ?? 0;
    void set(int next) {
      final m = Map<String, int>.from(s.adjustments);
      if (next == 0) {
        m.remove(key);
      } else {
        m[key] = next.clamp(-60, 60);
      }
      _update(s.copyWith(adjustments: m));
    }

    return _row(
      context,
      label: prayerLabels[key] ?? key,
      stackOnNarrow: false,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            key: ValueKey('adj-$key-minus'),
            tooltip: 'یک دقیقه زودتر',
            visualDensity: VisualDensity.compact,
            onPressed: v <= -60 ? null : () => set(v - 1),
            icon: Icon(CupertinoIcons.minus_circle, size: 20, color: c.accent),
          ),
          SizedBox(
            width: 40,
            child: Text(
              v == 0 ? '۰' : faDigits(v > 0 ? '+$v' : '$v'),
              key: ValueKey('adj-$key-value'),
              textAlign: TextAlign.center,
              textDirection: TextDirection.ltr,
              style: AppText.cardTitle.c(v == 0 ? c.textMuted : c.accent),
            ),
          ),
          IconButton(
            key: ValueKey('adj-$key-plus'),
            tooltip: 'یک دقیقه دیرتر',
            visualDensity: VisualDensity.compact,
            onPressed: v >= 60 ? null : () => set(v + 1),
            icon: Icon(CupertinoIcons.plus_circle, size: 20, color: c.accent),
          ),
        ],
      ),
    );
  }

  Widget _section({
    required String title,
    String? subtitle,
    required IconData icon,
    required List<Widget> children,
  }) {
    return LiquidGlassCard(
      isDark: isDark,
      borderRadius: Radii.cardBr,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          CardTitle(title, subtitle: subtitle, icon: icon, isDark: isDark),
          const SizedBox(height: Space.md),
          ...children,
        ],
      ),
    );
  }

  Widget _row(
    BuildContext context, {
    required String label,
    required Widget child,
    bool stackOnNarrow = true,
  }) {
    final text = Text(label, style: AppText.body.c(c.textPrimary));
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: Space.xxs),
      child: LayoutBuilder(
        builder: (context, constraints) {
          // Narrow screens: label above a full-width control.
          if (stackOnNarrow && constraints.maxWidth < 440) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                text,
                const SizedBox(height: Space.xs),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: child,
                ),
              ],
            );
          }
          return Row(
            children: [
              Expanded(child: text),
              const SizedBox(width: Space.sm),
              Flexible(
                flex: stackOnNarrow ? 2 : 0,
                child: Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: child,
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _hint(String text) => Padding(
    padding: const EdgeInsets.only(top: Space.xxs),
    child: Text(
      text,
      style: AppText.caption.c(c.textMuted).copyWith(height: 1.6),
    ),
  );
}

class _HanafiChip extends StatelessWidget {
  final bool isDark;
  const _HanafiChip({required this.isDark});

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(isDark);
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: Space.xs + 2,
        vertical: Space.xxs,
      ),
      decoration: BoxDecoration(
        color: c.highlight.withValues(alpha: 0.16),
        borderRadius: Radii.xsBr,
      ),
      child: Text('عصر حنفی', style: AppText.micro.c(c.highlightStrong)),
    );
  }
}

/// Bottom sheet listing the catalog's cities, grouped by province, with search.
Future<PrayerCity?> showCityPicker(
  BuildContext context, {
  required PrayerCityCatalog catalog,
  required int selectedId,
  required bool isDark,
}) => _showPickerSheet<PrayerCity>(
  context,
  isDark: isDark,
  child: _CityPickerSheet(
    catalog: catalog,
    selectedId: selectedId,
    isDark: isDark,
  ),
);

class _CityPickerSheet extends StatefulWidget {
  final PrayerCityCatalog catalog;
  final int selectedId;
  final bool isDark;
  const _CityPickerSheet({
    required this.catalog,
    required this.selectedId,
    required this.isDark,
  });

  @override
  State<_CityPickerSheet> createState() => _CityPickerSheetState();
}

class _CityPickerSheetState extends State<_CityPickerSheet> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(widget.isDark);
    final matches = widget.catalog.search(_query).toSet();
    final groups = {
      for (final e in widget.catalog.byProvince().entries)
        if (e.value.any(matches.contains))
          e.key: e.value.where(matches.contains).toList(),
    };
    return _PickerSheetFrame(
      isDark: widget.isDark,
      title: 'انتخاب شهر',
      children: [
                const SizedBox(height: Space.sm),
                TextField(
                  key: const ValueKey('citySearch'),
                  style: AppText.body.c(c.textPrimary),
                  onChanged: (v) => setState(() => _query = v),
                  decoration: InputDecoration(
                    isDense: true,
                    hintText: 'جستجوی شهر یا استان',
                    hintStyle: AppText.body.c(c.textMuted),
                    prefixIcon: Icon(
                      CupertinoIcons.search,
                      size: 16,
                      color: c.textMuted,
                    ),
                    filled: true,
                    fillColor: c.subtleFill,
                    border: OutlineInputBorder(
                      borderRadius: Radii.mdBr,
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
                const SizedBox(height: Space.sm),
                Flexible(
                  child: groups.isEmpty
                      ? Padding(
                          padding: const EdgeInsets.all(Space.xxl),
                          child: Text(
                            'شهری پیدا نشد',
                            textAlign: TextAlign.center,
                            style: AppText.body.c(c.textMuted),
                          ),
                        )
                      : ListView(
                          shrinkWrap: true,
                          padding: const EdgeInsets.only(bottom: Space.lg),
                          children: [
                            for (final g in groups.entries) ...[
                              Padding(
                                padding: const EdgeInsets.fromLTRB(
                                  Space.xs,
                                  Space.md,
                                  Space.xs,
                                  Space.xs,
                                ),
                                child: Text(
                                  g.key,
                                  style: AppText.sectionLabel.c(c.textMuted),
                                ),
                              ),
                              for (final city in g.value)
                                _cityTile(context, c, city),
                            ],
                          ],
                        ),
                ),
      ],
    );
  }

  Widget _cityTile(BuildContext context, AppColors c, PrayerCity city) {
    final selected = city.id == widget.selectedId;
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        key: ValueKey('city-${city.id}'),
        borderRadius: Radii.mdBr,
        onTap: () => Navigator.of(context).pop(city),
        child: Ink(
          padding: Space.rowPadding,
          decoration: BoxDecoration(
            color: selected
                ? c.accent.withValues(alpha: 0.12)
                : Colors.transparent,
            borderRadius: Radii.mdBr,
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  city.name,
                  style: AppText.itemTitle.c(
                    selected ? c.accent : c.textPrimary,
                  ),
                ),
              ),
              if (city.hanafi) ...[
                _HanafiChip(isDark: widget.isDark),
                const SizedBox(width: Space.sm),
              ],
              if (selected)
                Icon(CupertinoIcons.checkmark_alt, size: 16, color: c.accent),
            ],
          ),
        ),
      ),
    );
  }
}

/// Shared bottom-sheet chrome for pickers: glass card, grab handle, title.
class _PickerSheetFrame extends StatelessWidget {
  final bool isDark;
  final String title;
  final List<Widget> children;
  const _PickerSheetFrame({
    required this.isDark,
    required this.title,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(isDark);
    final height = MediaQuery.sizeOf(context).height * 0.78;
    return Align(
      alignment: Alignment.bottomCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: 640, maxHeight: height),
        child: Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: LiquidGlassCard(
            isDark: isDark,
            borderRadius: const BorderRadius.vertical(
              top: Radius.circular(Radii.xl),
            ),
            padding: const EdgeInsets.fromLTRB(Space.lg, Space.md, Space.lg, 0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: c.divider,
                      borderRadius: BorderRadius.circular(Radii.pill),
                    ),
                  ),
                ),
                const SizedBox(height: Space.md),
                Text(title, style: AppText.title.c(c.textPrimary)),
                ...children,
              ],
            ),
          ),
        ),
      ),
    );
  }
}

Future<T?> _showPickerSheet<T>(
  BuildContext context, {
  required bool isDark,
  required Widget child,
}) {
  final c = AppColors.of(isDark);
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    barrierColor: c.scrim.withValues(alpha: 0.4),
    builder: (_) => Theme(
      data: AppTheme.build(isDark: isDark),
      child: Directionality(textDirection: TextDirection.rtl, child: child),
    ),
  );
}

/// Well-known places per offset, so users can pick by name, not by number.
const timeZonePlaces = <int, String>{
  -600: 'هاوایی',
  -480: 'لس‌آنجلس',
  -420: 'دنور',
  -360: 'شیکاگو، مکزیکوسیتی',
  -300: 'نیویورک، تورنتو',
  -240: 'هالیفاکس، کاراکاس',
  -180: 'سائوپائولو، بوئنوس‌آیرس',
  0: 'لندن، لیسبون',
  60: 'برلین، پاریس، استکهلم',
  120: 'قاهره، کی‌یف',
  180: 'استانبول، ریاض، بغداد',
  210: 'تهران',
  240: 'دبی، باکو، ایروان',
  270: 'کابل',
  300: 'کراچی، تاشکند',
  330: 'دهلی',
  345: 'کاتماندو',
  360: 'داکا، آلماتی',
  420: 'بانکوک، جاکارتا',
  480: 'پکن، کوالالامپور',
  540: 'توکیو، سئول',
  600: 'سیدنی',
};

/// Name shown for a time-zone setting (null = follow the device).
String timeZoneTitle(int? offset) {
  if (offset == null) return 'مطابق دستگاه';
  if (offset == iranUtcOffsetMinutes) return 'وقت ایران';
  return timeZonePlaces[offset] ?? formatUtcOffset(offset);
}

/// Result of [showTimeZonePicker]; wraps the offset so "device" (null) is
/// distinguishable from a dismissed sheet.
typedef TimeZoneChoice = ({int? offset});

/// Bottom sheet listing the device option, Iran, and fixed UTC offsets.
Future<TimeZoneChoice?> showTimeZonePicker(
  BuildContext context, {
  required int? selected,
  required bool isDark,
}) => _showPickerSheet<TimeZoneChoice>(
  context,
  isDark: isDark,
  child: _TimeZoneSheet(selected: selected, isDark: isDark),
);

class _TimeZoneSheet extends StatelessWidget {
  final int? selected;
  final bool isDark;
  const _TimeZoneSheet({required this.selected, required this.isDark});

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(isDark);
    final deviceOffset = DateTime.now().timeZoneOffset.inMinutes;
    Widget label(String t) => Padding(
      padding: const EdgeInsets.fromLTRB(Space.xs, Space.md, Space.xs, Space.xs),
      child: Text(t, style: AppText.sectionLabel.c(c.textMuted)),
    );
    return _PickerSheetFrame(
      isDark: isDark,
      title: 'منطقه زمانی',
      children: [
        Flexible(
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.only(bottom: Space.lg),
            children: [
              label('پیشنهادی'),
              _tile(
                context,
                c,
                value: iranUtcOffsetMinutes,
                title: 'وقت ایران',
                subtitle: 'جدول اوقات شرعی به این وقت است',
                tagOffset: iranUtcOffsetMinutes,
              ),
              _tile(
                context,
                c,
                value: null,
                title: 'مطابق دستگاه',
                subtitle: 'ساعت گوشی یا رایانه شما',
                tagOffset: deviceOffset,
              ),
              label('سایر مناطق'),
              for (final o in timeZoneOffsets)
                if (o != iranUtcOffsetMinutes)
                  _tile(
                    context,
                    c,
                    value: o,
                    title: timeZonePlaces[o] ?? formatUtcOffset(o),
                    tagOffset: o,
                  ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _tile(
    BuildContext context,
    AppColors c, {
    required int? value,
    required String title,
    String? subtitle,
    required int tagOffset,
  }) {
    final isSelected = value == selected;
    final t = DateTime.now().toUtc().add(Duration(minutes: tagOffset));
    final clock = faDigits('${t.hour}:${t.minute.toString().padLeft(2, '0')}');
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        key: ValueKey('tz-${value ?? 'device'}'),
        borderRadius: Radii.mdBr,
        onTap: () => Navigator.of(context).pop<TimeZoneChoice>((offset: value)),
        child: Ink(
          padding: Space.rowPadding,
          decoration: BoxDecoration(
            color: isSelected
                ? c.accent.withValues(alpha: 0.12)
                : Colors.transparent,
            borderRadius: Radii.mdBr,
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: AppText.itemTitle.c(
                        isSelected ? c.accent : c.textPrimary,
                      ),
                    ),
                    if (subtitle != null) ...[
                      const SizedBox(height: Space.xxs),
                      Text(subtitle, style: AppText.caption.c(c.textMuted)),
                    ],
                  ],
                ),
              ),
              Text(clock, style: AppText.label.c(c.textMuted)),
              const SizedBox(width: Space.sm),
              _OffsetTag(tagOffset, isDark: isDark),
              SizedBox(
                width: 24,
                child: isSelected
                    ? Icon(
                        CupertinoIcons.checkmark_alt,
                        size: 16,
                        color: c.accent,
                      )
                    : null,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Small LTR "UTC+3:30" pill; fixed width so a list of them lines up.
class _OffsetTag extends StatelessWidget {
  final int offset;
  final bool isDark;
  const _OffsetTag(this.offset, {required this.isDark});

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(isDark);
    return Container(
      constraints: const BoxConstraints(minWidth: 72),
      padding: const EdgeInsets.symmetric(
        horizontal: Space.xs + 2,
        vertical: Space.xxs,
      ),
      decoration: BoxDecoration(color: c.subtleFill, borderRadius: Radii.xsBr),
      child: Text(
        formatUtcOffset(offset),
        textAlign: TextAlign.center,
        textDirection: TextDirection.ltr,
        style: AppText.micro.c(c.textSecondary),
      ),
    );
  }
}
