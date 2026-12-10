import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../app/app_session.dart';
import '../../app/quran_session.dart';
import '../../core/prayer_schedule.dart' show faDigits;
import '../../core/quran/quran.dart';
import '../../ui/design/design_system.dart';

const _langNames = {'fa': 'فارسی', 'ckb': 'کوردی (سۆرانی)'};

/// Translations and tafsirs to download, update or delete (D-13). Only the
/// Arabic text ships with the app; each pack comes unmodified from
/// QuranEnc.com and is credited here.
class QuranPacksPage extends StatefulWidget {
  const QuranPacksPage({super.key});

  @override
  State<QuranPacksPage> createState() => _QuranPacksPageState();
}

class _QuranPacksPageState extends State<QuranPacksPage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => AppScope.read(context).quran.load(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final session = AppScope.of(context);
    final isDark = session.isDark(context);
    final c = AppColors.of(isDark);
    final bg = isDark ? Palette.slate950 : Palette.slate50;
    return Theme(
      data: AppTheme.build(isDark: isDark),
      child: Scaffold(
        backgroundColor: bg,
        appBar: AppBar(
          backgroundColor: bg,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          iconTheme: IconThemeData(color: c.textPrimary),
          title: Text('ترجمه و تفسیر', style: AppText.title.c(c.textPrimary)),
        ),
        body: ListenableBuilder(
          listenable: session.quran,
          builder: (context, _) {
            final q = session.quran;
            return Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 640),
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(
                    Space.lg,
                    Space.sm,
                    Space.lg,
                    Space.xxxl,
                  ),
                  children: [
                    Text(
                      'متن عربی قرآن همراه برنامه است. ترجمه‌ها و تفسیرها را '
                      'هر وقت خواستید دانلود کنید؛ بعد از دانلود بدون اینترنت '
                      'هم در دسترس‌اند.',
                      style: AppText.body.c(c.textSecondary),
                    ),
                    for (final kind in PackKind.values) ...[
                      Padding(
                        padding: const EdgeInsets.only(
                          top: Space.xl,
                          bottom: Space.sm,
                        ),
                        child: Text(
                          kind == PackKind.translation ? 'ترجمه‌ها' : 'تفسیرها',
                          style: AppText.sectionLabel.c(c.textMuted),
                        ),
                      ),
                      for (final p in q.packsOf(kind))
                        _PackRow(pack: p, quran: q, isDark: isDark),
                    ],
                    const SizedBox(height: Space.xl),
                    Text('منابع', style: AppText.sectionLabel.c(c.textMuted)),
                    const SizedBox(height: Space.xs),
                    Text(
                      'متن قرآن: Tanzil Quran Text (Uthmani 1.1)، tanzil.net، '
                      'بدون تغییر (CC BY 3.0).\n'
                      'ترجمه‌ها و تفسیرها: موسوعهٔ قرآن کریم، QuranEnc.com، '
                      'بدون تغییر و با ذکر ناشر.\n'
                      'قلم قرآن: Amiri Quran (SIL OFL 1.1).',
                      style: AppText.caption.c(c.textMuted),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _PackRow extends StatelessWidget {
  final PackInfo pack;
  final QuranSession quran;
  final bool isDark;
  const _PackRow({
    required this.pack,
    required this.quran,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(isDark);
    final installed = quran.installed.contains(pack.key);
    final dl = quran.downloads[pack.key];
    final busy = dl != null && !dl.failed;
    final content = pack.kind == PackKind.translation
        ? quran.translation
        : quran.tafsir;
    final version = content?.key == pack.key ? content?.version : null;

    final Widget action;
    if (busy) {
      action = IconButton(
        key: ValueKey('packCancel-${pack.key}'),
        tooltip: 'لغو',
        onPressed: () => quran.cancel(pack.key),
        icon: Icon(CupertinoIcons.xmark_circle, color: c.textMuted),
      );
    } else if (installed) {
      action = IconButton(
        key: ValueKey('packDelete-${pack.key}'),
        tooltip: 'حذف',
        onPressed: () => _confirmDelete(context),
        icon: Icon(CupertinoIcons.trash, color: c.danger),
      );
    } else {
      action = FilledButton.tonal(
        key: ValueKey('packDownload-${pack.key}'),
        onPressed: () => quran.download(pack.key),
        child: Text(dl?.failed ?? false ? 'تلاش دوباره' : 'دانلود'),
      );
    }

    return Container(
      key: ValueKey('pack-${pack.key}'),
      margin: const EdgeInsets.only(bottom: Space.itemGap),
      padding: Space.rowPadding,
      decoration: BoxDecoration(color: c.subtleFill, borderRadius: Radii.mdBr),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(pack.title, style: AppText.itemTitle.c(c.textPrimary)),
                    const SizedBox(height: Space.xxs),
                    Text(pack.by, style: AppText.caption.c(c.textSecondary)),
                    const SizedBox(height: Space.xxs),
                    Text(
                      [
                        _langNames[pack.lang] ?? pack.lang,
                        installed
                            ? 'دانلود شده${version != null ? ' · نسخهٔ ${faDigits(version)}' : ''}'
                            : 'حدود ${faDigits(pack.approxMb.toStringAsFixed(1))} مگابایت',
                      ].join(' · '),
                      style: AppText.caption.c(
                        installed ? c.active : c.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: Space.sm),
              action,
            ],
          ),
          if (busy) ...[
            const SizedBox(height: Space.sm),
            LinearProgressIndicator(
              key: ValueKey('packProgress-${pack.key}'),
              value: dl.progress == 0 ? null : dl.progress,
              color: c.accent,
              backgroundColor: c.divider,
              borderRadius: Radii.xsBr,
            ),
          ],
          if (dl?.failed ?? false) ...[
            const SizedBox(height: Space.xs),
            Text(dl!.error!, style: AppText.caption.c(c.danger)),
          ],
        ],
      ),
    );
  }

  Future<void> _confirmDelete(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text('حذف «${pack.title}»؟'),
        content: const Text('هر وقت خواستید می‌توانید دوباره دانلودش کنید.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(d, false),
            child: const Text('انصراف'),
          ),
          TextButton(
            key: const ValueKey('packDeleteConfirm'),
            onPressed: () => Navigator.pop(d, true),
            child: const Text('حذف'),
          ),
        ],
      ),
    );
    if (ok ?? false) await quran.delete(pack.key);
  }
}
