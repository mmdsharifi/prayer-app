import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app/app_session.dart';
import '../../core/quran/quran.dart';
import '../../ui/design/design_system.dart';

/// The Aa sheet (QRN-03): Arabic size, translation and tafsir. Changes apply
/// live and are remembered.
Future<void> showQuranSettingsSheet(
  BuildContext context, {
  required bool isDark,
}) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  backgroundColor: isDark ? Palette.slate900 : Palette.slate50,
  builder: (sheet) => _QuranSettingsSheet(isDark: isDark, host: context),
);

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
                  textAlign: TextAlign.center,
                  style: AppText.quran(p.scale).c(c.textPrimary),
                ),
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
        );
      },
    );
  }
}
