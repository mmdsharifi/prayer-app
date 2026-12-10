import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app/app_session.dart';
import '../../app/quran_session.dart';
import '../../core/quran/quran.dart';
import '../../core/quran/quran_fonts.dart';
import '../../ui/design/design_system.dart';

/// The Aa sheet (QRN-03): Arabic size, translation and tafsir. Changes apply
/// live and are remembered.
Future<void> showQuranSettingsSheet(
  BuildContext context, {
  required bool isDark,
}) {
  AppScope.read(context).quran.loadFonts();
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: isDark ? Palette.slate900 : Palette.slate50,
    builder: (sheet) => _QuranSettingsSheet(isDark: isDark, host: context),
  );
}

class _QuranSettingsSheet extends StatelessWidget {
  final bool isDark;

  /// The reader's context, for navigating after the sheet closes.
  final BuildContext host;
  const _QuranSettingsSheet({required this.isDark, required this.host});

  @override
  Widget build(BuildContext context) {
    final q = AppScope.read(host).quran;
    final c = AppColors.of(isDark);
    return ListenableBuilder(
      listenable: q,
      builder: (context, _) {
        final p = q.prefs;
        Widget section(String title) => Padding(
          padding: const EdgeInsets.only(top: Space.lg, bottom: Space.xs),
          child: Text(title, style: AppText.sectionLabel.c(c.textMuted)),
        );

        Widget packChoice(PackKind kind) {
          final installed = [
            for (final pack in q.packsOf(kind))
              if (q.installed.contains(pack.key)) pack,
          ];
          final selected = kind == PackKind.translation
              ? p.translation
              : p.tafsir;
          final on = kind == PackKind.translation
              ? p.showTranslation
              : p.showTafsir;
          final label = kind == PackKind.translation ? 'ترجمه' : 'تفسیر';
          if (installed.isEmpty) {
            return ListTile(
              key: ValueKey('aaDownload-${kind.name}'),
              contentPadding: EdgeInsets.zero,
              title: Text(
                '$label دانلود نشده است',
                style: AppText.body.c(c.textSecondary),
              ),
              trailing: TextButton(
                onPressed: () {
                  Navigator.pop(context);
                  GoRouter.of(host).push('/quran/packs');
                },
                child: const Text('دانلود'),
              ),
            );
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SwitchListTile.adaptive(
                key: ValueKey('aaShow-${kind.name}'),
                contentPadding: EdgeInsets.zero,
                value: on,
                title: Text(
                  'نمایش $label',
                  style: AppText.body.c(c.textPrimary),
                ),
                onChanged: (v) => q.setPrefs(
                  kind == PackKind.translation
                      ? p.copyWith(showTranslation: v)
                      : p.copyWith(showTafsir: v),
                ),
              ),
              if (on)
                Wrap(
                  spacing: Space.xs,
                  runSpacing: Space.xs,
                  children: [
                    for (final pack in installed)
                      ChoiceChip(
                        key: ValueKey('aaPack-${pack.key}'),
                        label: Text(pack.title, style: AppText.label),
                        selected: pack.key == selected,
                        onSelected: (_) => q.setPrefs(
                          kind == PackKind.translation
                              ? p.copyWith(translation: () => pack.key)
                              : p.copyWith(tafsir: () => pack.key),
                        ),
                      ),
                  ],
                ),
            ],
          );
        }

        return SafeArea(
          child: SingleChildScrollView(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                Space.xl,
                Space.md,
                Space.xl,
                Space.xl,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('نمایش قرآن', style: AppText.headline.c(c.textPrimary)),
                  section('اندازهٔ متن عربی'),
                  Row(
                    children: [
                      Text('ب', style: AppText.quran(0.8).c(c.textMuted)),
                      Expanded(
                        child: Slider.adaptive(
                          key: const ValueKey('aaSize'),
                          value: p.sizeStep.toDouble(),
                          min: 0,
                          max: (QuranPrefs.sizeSteps.length - 1).toDouble(),
                          divisions: QuranPrefs.sizeSteps.length - 1,
                          onChanged: (v) =>
                              q.setPrefs(p.copyWith(sizeStep: v.round())),
                        ),
                      ),
                      Text('ب', style: AppText.quran(1.6).c(c.textMuted)),
                    ],
                  ),
                  Text(
                    'بِسْمِ ٱللَّهِ ٱلرَّحْمَٰنِ ٱلرَّحِيمِ',
                    key: const ValueKey('aaPreview'),
                    textAlign: TextAlign.center,
                    style: AppText.quran(
                      p.scale,
                      family: q.fontFamily,
                    ).c(c.textPrimary),
                  ),
                  section('خط قرآن'),
                  _FontChoice(q: q, c: c),
                  section('ترجمه'),
                  packChoice(PackKind.translation),
                  section('تفسیر'),
                  packChoice(PackKind.tafsir),
                  const SizedBox(height: Space.md),
                  TextButton(
                    key: const ValueKey('aaManage'),
                    onPressed: () {
                      Navigator.pop(context);
                      GoRouter.of(host).push('/quran/packs');
                    },
                    child: const Text('مدیریت ترجمه‌ها و تفسیرها'),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// The script for the Arabic (QRN-16): the bundled default, or an
/// open-source font downloaded on first choice.
class _FontChoice extends StatelessWidget {
  final QuranSession q;
  final AppColors c;
  const _FontChoice({required this.q, required this.c});

  @override
  Widget build(BuildContext context) {
    final current = q.font;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: Space.xs,
          runSpacing: Space.xs,
          children: [
            for (final f in QuranFont.all)
              ChoiceChip(
                key: ValueKey('aaFont-${f.key}'),
                selected: f.key == current.key,
                onSelected: (_) => q.selectFont(f),
                avatar: q.fontsDownloading.contains(f.key)
                    ? SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: c.accent,
                        ),
                      )
                    : q.hasFont(f)
                    ? null
                    : Icon(
                        CupertinoIcons.arrow_down_circle,
                        size: 16,
                        color: c.accent,
                      ),
                label: Text(f.name, style: AppText.label),
              ),
          ],
        ),
        const SizedBox(height: Space.xs),
        Text(
          q.fontError ??
              [
                current.style,
                if (current.simplified)
                  'نشانه‌های قرآنی که ندارد با خط پیش‌فرض نمایش داده می‌شوند.',
              ].join(' · '),
          style: AppText.caption.c(
            q.fontError != null ? c.danger : c.textMuted,
          ),
        ),
        if (!current.bundled)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton(
              key: const ValueKey('aaFontDelete'),
              onPressed: () => q.deleteFont(current),
              child: Text('حذف این خط', style: AppText.body.c(c.danger)),
            ),
          ),
      ],
    );
  }
}
