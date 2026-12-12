part of 'settings_page.dart';

/// SET-02: reminders, Muhasaba, Quran and data. Shown only inside the app
/// (they need the session); the settings tests of SET-01 render without it.
extension _MoreSettings on _SettingsBody {
  List<Widget> _moreSections(BuildContext context) {
    final session = AppScope.maybeRead(context);
    if (session == null) return const [];
    return [
      const SizedBox(height: Space.cardGap),
      _remindersSection(context, session),
      const SizedBox(height: Space.cardGap),
      _muhasabaSection(context),
      const SizedBox(height: Space.cardGap),
      _QuranSettings(body: this, session: session),
      const SizedBox(height: Space.cardGap),
      _dataSection(context, session),
    ];
  }

  Widget _remindersSection(
    BuildContext context,
    AppSession session,
  ) => _section(
    title: 'یادآورها',
    subtitle: 'همه خاموش‌اند تا خودتان روشن کنید',
    icon: CupertinoIcons.bell_fill,
    children: [
      if (!session.reminders.notifier.isSupported)
        _hint('یادآورها در این دستگاه هنوز در دسترس نیست.')
      else
        for (final r in ReminderKind.values)
          _row(
            context,
            label: '${r.labelFa} · ${r.whenFa}',
            stackOnNarrow: false,
            child: Switch.adaptive(
              key: ValueKey('reminder-${r.name}'),
              value: s.reminders.contains(r),
              onChanged: (v) async {
                if (!v) return session.reminders.disable(r);
                final ok = await session.reminders.enable(r);
                if (!ok && context.mounted) {
                  ScaffoldMessenger.maybeOf(context)?.showSnackBar(
                    const SnackBar(
                      content: Text('اجازهٔ نمایش اعلان داده نشد'),
                    ),
                  );
                }
              },
            ),
          ),
      // NTF-03: said in the UI, not hidden.
      if (kIsWeb || session.reminders.onlyWhileOpen)
        _hint(
          'در مرورگر، یادآورها فقط تا وقتی برنامه باز است می‌رسند. در آیفون '
          'باید برنامه را به صفحهٔ اصلی (Add to Home Screen) اضافه کنید.',
        ),
    ],
  );

  Widget _muhasabaSection(BuildContext context) => _section(
    title: 'محاسبهٔ اعمال',
    icon: CupertinoIcons.moon_stars_fill,
    children: [
      _row(
        context,
        label: 'پایان روز',
        child: SegmentedButton<DayBoundary>(
          key: const ValueKey('dayBoundary'),
          showSelectedIcon: false,
          segments: [
            for (final b in DayBoundary.values)
              ButtonSegment(
                value: b,
                label: Text(b.labelFa, style: AppText.label),
              ),
          ],
          selected: {s.dayBoundary},
          onSelectionChanged: (v) => _update(s.copyWith(dayBoundary: v.first)),
        ),
      ),
      _row(
        context,
        label: 'یادآور مرور شبانه (پس از عشا)',
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              key: const ValueKey('reviewTimeMinus'),
              onPressed: s.reviewMinutesAfterIsha <= 0
                  ? null
                  : () => _update(
                      s.copyWith(
                        reviewMinutesAfterIsha: s.reviewMinutesAfterIsha - 15,
                      ),
                    ),
              icon: const Icon(CupertinoIcons.minus_circle),
            ),
            Text(
              '${faDigits('${s.reviewMinutesAfterIsha}')} دقیقه',
              key: const ValueKey('reviewTime'),
              style: AppText.label.c(c.textPrimary),
            ),
            IconButton(
              key: const ValueKey('reviewTimePlus'),
              onPressed: s.reviewMinutesAfterIsha >= 240
                  ? null
                  : () => _update(
                      s.copyWith(
                        reviewMinutesAfterIsha: s.reviewMinutesAfterIsha + 15,
                      ),
                    ),
              icon: const Icon(CupertinoIcons.plus_circle),
            ),
          ],
        ),
      ),
    ],
  );

  Widget _dataSection(BuildContext context, AppSession session) {
    final muhasaba = session.muhasaba;
    final journal = muhasaba.journal;
    void say(String text) => ScaffoldMessenger.maybeOf(
      context,
    )?.showSnackBar(SnackBar(content: Text(text)));
    return _section(
      title: 'داده‌های محاسبه',
      subtitle: 'فقط روی همین دستگاه نگه داشته می‌شود',
      icon: CupertinoIcons.tray_full_fill,
      children: [
        Wrap(
          spacing: Space.sm,
          runSpacing: Space.xs,
          children: [
            OutlinedButton.icon(
              key: const ValueKey('muhasabaExport'),
              icon: const Icon(CupertinoIcons.doc_on_clipboard, size: 16),
              label: Text('کپی پشتیبان', style: AppText.label),
              onPressed: () async {
                await journal.load();
                await Clipboard.setData(
                  ClipboardData(text: jsonEncode(journal.toJson())),
                );
                say('پشتیبان در حافظهٔ موقت کپی شد');
              },
            ),
            OutlinedButton.icon(
              key: const ValueKey('muhasabaImport'),
              icon: const Icon(CupertinoIcons.arrow_down_doc, size: 16),
              label: Text('بازگردانی', style: AppText.label),
              onPressed: () => _importDialog(context, muhasaba, say),
            ),
            TextButton.icon(
              key: const ValueKey('muhasabaDeleteAll'),
              icon: Icon(CupertinoIcons.trash, size: 16, color: c.danger),
              label: Text('حذف همه', style: AppText.label.c(c.danger)),
              onPressed: () async {
                final ok = await showDialog<bool>(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    title: const Text('حذف همهٔ محاسبه‌ها؟'),
                    content: const Text(
                      'همهٔ روزهای ثبت‌شده و صفحه‌های خوانده‌شدهٔ قرآن از این '
                      'دستگاه پاک می‌شود و برنمی‌گردد.',
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(ctx, false),
                        child: const Text('انصراف'),
                      ),
                      TextButton(
                        key: const ValueKey('muhasabaDeleteConfirm'),
                        onPressed: () => Navigator.pop(ctx, true),
                        child: Text('حذف', style: TextStyle(color: c.danger)),
                      ),
                    ],
                  ),
                );
                if (ok != true) return;
                await muhasaba.clearAll();
                say('محاسبه‌ها پاک شد');
              },
            ),
          ],
        ),
      ],
    );
  }

  Future<void> _importDialog(
    BuildContext context,
    MuhasabaSession muhasaba,
    void Function(String) say,
  ) async {
    final journal = muhasaba.journal;
    final raw = await showDialog<String>(
      context: context,
      builder: (_) => const _ImportDialog(),
    );
    if (raw == null || raw.trim().isEmpty) return;
    final Object? json;
    try {
      json = jsonDecode(raw);
    } on FormatException {
      say('متن پشتیبان خوانا نیست؛ همهٔ آن را کپی کنید');
      return;
    }
    await journal.load();
    final catalog = muhasaba.catalog;
    if (catalog == null) {
      say('محاسبه هنوز آماده نیست؛ دوباره امتحان کنید');
      return;
    }
    // Restoring replaces what is here; ask first when there is something.
    if (!journal.isEmpty && context.mounted) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('جایگزینی محاسبه‌ها؟'),
          content: const Text(
            'روزهای ثبت‌شده روی این دستگاه با پشتیبان جایگزین می‌شود.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('انصراف'),
            ),
            TextButton(
              key: const ValueKey('muhasabaImportReplace'),
              onPressed: () => Navigator.pop(ctx, true),
              child: Text('جایگزین کن', style: TextStyle(color: c.danger)),
            ),
          ],
        ),
      );
      if (ok != true) return;
    }
    final days = journal.importJson(json, catalog);
    say(
      days == null
          ? 'این متن پشتیبان محاسبه نیست'
          : 'پشتیبان بازگردانده شد (${faDigits('$days')} روز)',
    );
  }
}

/// Paste box for a backup. Owns its controller, so the text field can
/// still build while the dialog animates away.
class _ImportDialog extends StatefulWidget {
  const _ImportDialog();

  @override
  State<_ImportDialog> createState() => _ImportDialogState();
}

class _ImportDialogState extends State<_ImportDialog> {
  final _text = TextEditingController();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('بازگردانی پشتیبان'),
    content: TextField(
      key: const ValueKey('muhasabaImportField'),
      controller: _text,
      maxLines: 5,
      textDirection: TextDirection.ltr,
      decoration: const InputDecoration(
        hintText: 'متن پشتیبان را اینجا بچسبانید',
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('انصراف'),
      ),
      TextButton(
        key: const ValueKey('muhasabaImportConfirm'),
        onPressed: () => Navigator.pop(context, _text.text),
        child: const Text('بازگردانی'),
      ),
    ],
  );
}

/// SET-02 Quran: reciter, text size, translation and tafsir (the same
/// preferences as the reader's Aa sheet).
class _QuranSettings extends StatelessWidget {
  final _SettingsBody body;
  final AppSession session;
  const _QuranSettings({required this.body, required this.session});

  @override
  Widget build(BuildContext context) {
    final quran = session.quran..loadLight();
    final recitation = session.recitation..loadPrefs();
    return ListenableBuilder(
      listenable: Listenable.merge([quran, recitation]),
      builder: (context, _) {
        final p = quran.prefs;
        List<DropdownMenuItem<String?>> packs(PackKind kind) => [
          const DropdownMenuItem(value: null, child: Text('هیچ')),
          for (final k in quran.catalog)
            if (k.kind == kind && quran.installed.contains(k.key))
              DropdownMenuItem(value: k.key, child: Text(k.title)),
        ];
        String? pick(String? key, PackKind kind) =>
            quran.installed.contains(key) ? key : null;
        return body._section(
          title: 'قرآن',
          subtitle: 'ترجمه و تفسیر را از صفحهٔ قرآن دانلود کنید',
          icon: CupertinoIcons.book_fill,
          children: [
            body._row(
              context,
              label: 'قاری',
              child: DropdownButton<String>(
                key: const ValueKey('settingsReciter'),
                isExpanded: true,
                value: recitation.prefs.reciter,
                items: [
                  for (final r in Reciter.all)
                    DropdownMenuItem(value: r.key, child: Text(r.name)),
                ],
                onChanged: (v) => v == null
                    ? null
                    : recitation.setPrefs(
                        recitation.prefs.copyWith(reciter: v),
                      ),
              ),
            ),
            body._row(
              context,
              label: 'اندازهٔ متن',
              child: SegmentedButton<int>(
                key: const ValueKey('settingsQuranSize'),
                showSelectedIcon: false,
                segments: [
                  for (var i = 0; i < QuranPrefs.sizeSteps.length; i++)
                    ButtonSegment(
                      value: i,
                      label: Text(faDigits('${i + 1}'), style: AppText.label),
                    ),
                ],
                selected: {p.sizeStep},
                onSelectionChanged: (v) =>
                    quran.setPrefs(p.copyWith(sizeStep: v.first)),
              ),
            ),
            body._row(
              context,
              label: 'ترجمه',
              child: DropdownButton<String?>(
                key: const ValueKey('settingsTranslation'),
                isExpanded: true,
                value: pick(p.translation, PackKind.translation),
                items: packs(PackKind.translation),
                onChanged: (v) => quran.setPrefs(
                  p.copyWith(translation: () => v, showTranslation: v != null),
                ),
              ),
            ),
            body._row(
              context,
              label: 'تفسیر',
              child: DropdownButton<String?>(
                key: const ValueKey('settingsTafsir'),
                isExpanded: true,
                value: pick(p.tafsir, PackKind.tafsir),
                items: packs(PackKind.tafsir),
                onChanged: (v) => quran.setPrefs(
                  p.copyWith(tafsir: () => v, showTafsir: v != null),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
