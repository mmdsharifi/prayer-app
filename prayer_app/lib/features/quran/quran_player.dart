import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../app/recitation_session.dart';
import '../../core/prayer_schedule.dart' show faDigits;
import '../../core/quran/quran.dart';
import '../../core/quran/recitation.dart';
import '../../ui/design/design_system.dart';

String speedLabel(double s) =>
    '${faDigits(s.toString().replaceFirst(RegExp(r'\.0$'), '').replaceAll('.', '٫'))}×';

/// The player docked under the reader while a recitation runs (QRN-05).
class QuranPlayerBar extends StatelessWidget {
  final RecitationSession player;
  final QuranMeta meta;
  final bool isDark;

  const QuranPlayerBar({
    super.key,
    required this.player,
    required this.meta,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(isDark);
    final clip = player.clip;
    final r = player.reciter;
    final where = player.label ?? '';
    final status =
        player.error ??
        (player.state == PlayerState.waiting
            ? 'نوبت شما: آیه را تکرار کنید'
            : [
                r.name,
                if (player.prefs.speed != 1.0) speedLabel(player.prefs.speed),
                if (player.prefs.repeat > 1 && !(clip?.wholeSurah ?? false))
                  'تکرار ${faDigits('${player.prefs.repeat}')}×',
              ].join(' · '));
    return Material(
      key: const ValueKey('quranPlayer'),
      color: c.stickySurface,
      elevation: 8,
      shadowColor: c.shadow,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            Space.md,
            Space.sm,
            Space.md,
            Space.sm,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Where we are, on its own full-width row (readable on phones).
              Row(
                children: [
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          where,
                          key: const ValueKey('playerWhere'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppText.itemTitle.c(c.textPrimary),
                        ),
                        Text(
                          status,
                          key: const ValueKey('playerStatus'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppText.caption.c(
                            player.error != null
                                ? c.danger
                                : player.state == PlayerState.waiting
                                ? c.accent
                                : c.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    key: const ValueKey('playerSettings'),
                    tooltip: 'قاری، سرعت و تکرار',
                    onPressed: () => showRecitationSheet(
                      context,
                      player: player,
                      isDark: isDark,
                    ),
                    icon: Icon(
                      CupertinoIcons.ellipsis_circle,
                      size: 22,
                      color: c.textPrimary,
                    ),
                  ),
                  IconButton(
                    key: const ValueKey('playerStop'),
                    tooltip: 'بستن',
                    onPressed: player.stop,
                    icon: Icon(
                      CupertinoIcons.xmark,
                      size: 18,
                      color: c.textMuted,
                    ),
                  ),
                ],
              ),
              // Transport controls keep their usual left-to-right order.
              Directionality(
                textDirection: TextDirection.ltr,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    IconButton(
                      key: const ValueKey('playerPrev'),
                      tooltip: 'آیهٔ قبل',
                      onPressed: () => player.skip(-1),
                      icon: Icon(
                        CupertinoIcons.backward_end_fill,
                        size: 22,
                        color: c.textPrimary,
                      ),
                    ),
                    const SizedBox(width: Space.lg),
                    _toggle(c),
                    const SizedBox(width: Space.lg),
                    IconButton(
                      key: const ValueKey('playerNext'),
                      tooltip: 'آیهٔ بعد',
                      onPressed: () => player.skip(1),
                      icon: Icon(
                        CupertinoIcons.forward_end_fill,
                        size: 22,
                        color: c.textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _toggle(AppColors c) {
    final loading = player.state == PlayerState.loading;
    final playing = player.isPlaying;
    return SizedBox(
      width: 44,
      height: 44,
      child: Material(
        color: c.accent,
        shape: const CircleBorder(),
        child: InkWell(
          key: const ValueKey('playerToggle'),
          customBorder: const CircleBorder(),
          onTap: player.togglePause,
          child: Center(
            child: loading
                ? SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: c.textOnAccent,
                    ),
                  )
                : Icon(
                    playing
                        ? CupertinoIcons.pause_fill
                        : CupertinoIcons.play_fill,
                    size: 20,
                    color: c.textOnAccent,
                    semanticLabel: playing ? 'توقف' : 'پخش',
                  ),
          ),
        ),
      ),
    );
  }
}

/// Reciter, speed, repeat and pause-to-repeat (QRN-05).
Future<void> showRecitationSheet(
  BuildContext context, {
  required RecitationSession player,
  required bool isDark,
}) {
  player.loadDownloads();
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: isDark ? Palette.slate900 : Palette.slate50,
    builder: (sheet) => ListenableBuilder(
      listenable: player,
      builder: (context, _) {
        final c = AppColors.of(isDark);
        final p = player.prefs;
        Widget chips<T>(
          String prefix,
          List<T> values,
          T selected,
          String Function(T) label,
          void Function(T) onSelect,
        ) => Wrap(
          spacing: Space.sm,
          children: [
            for (final v in values)
              ChoiceChip(
                key: ValueKey('$prefix-$v'),
                label: Text(label(v)),
                selected: v == selected,
                onSelected: (_) => onSelect(v),
              ),
          ],
        );
        return SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(context).height * 0.85,
            ),
            child: ListView(
              key: const ValueKey('recitationSheet'),
              shrinkWrap: true,
              padding: const EdgeInsets.all(Space.lg),
              children: [
                Text('قاری', style: AppText.title.c(c.textPrimary)),
                const SizedBox(height: Space.sm),
                for (final r in Reciter.all)
                  ListTile(
                    key: ValueKey('reciter-${r.key}'),
                    contentPadding: EdgeInsets.zero,
                    onTap: () => player.setPrefs(p.copyWith(reciter: r.key)),
                    leading: Icon(
                      r.key == p.reciter
                          ? CupertinoIcons.check_mark_circled_solid
                          : CupertinoIcons.circle,
                      color: r.key == p.reciter ? c.accent : c.textMuted,
                    ),
                    title: Row(
                      children: [
                        Flexible(
                          child: Text(
                            r.name,
                            style: AppText.body.c(c.textPrimary),
                          ),
                        ),
                        if (r.forLearning) ...[
                          const SizedBox(width: Space.xs),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: Space.xs,
                            ),
                            decoration: BoxDecoration(
                              color: c.accentSoft,
                              borderRadius: Radii.smBr,
                            ),
                            child: Text(
                              'آموزشی',
                              style: AppText.micro.c(c.accent),
                            ),
                          ),
                        ],
                      ],
                    ),
                    subtitle: Text(
                      r.style,
                      style: AppText.caption.c(c.textMuted),
                    ),
                  ),
                const SizedBox(height: Space.md),
                Text('سرعت', style: AppText.title.c(c.textPrimary)),
                const SizedBox(height: Space.sm),
                chips(
                  'speed',
                  RecitationPrefs.speeds,
                  p.speed,
                  speedLabel,
                  (v) => player.setPrefs(p.copyWith(speed: v)),
                ),
                const SizedBox(height: Space.md),
                Text('تکرار هر آیه', style: AppText.title.c(c.textPrimary)),
                const SizedBox(height: Space.sm),
                chips(
                  'repeat',
                  RecitationPrefs.repeats,
                  p.repeat,
                  (v) => '${faDigits('$v')} بار',
                  (v) => player.setPrefs(p.copyWith(repeat: v)),
                ),
                const SizedBox(height: Space.sm),
                SwitchListTile.adaptive(
                  key: const ValueKey('pauseToRepeat'),
                  contentPadding: EdgeInsets.zero,
                  value: p.pauseToRepeat,
                  onChanged: (v) =>
                      player.setPrefs(p.copyWith(pauseToRepeat: v)),
                  title: Text(
                    'مکث برای تکرار',
                    style: AppText.body.c(c.textPrimary),
                  ),
                  subtitle: Text(
                    'بعد از هر آیه به اندازهٔ خود آیه صبر می‌کند تا آن را بخوانید.',
                    style: AppText.caption.c(c.textMuted),
                  ),
                ),
                if (!player.reciter.followsAyahs)
                  Text(
                    'این قاری کل سوره را پخش می‌کند؛ آیهٔ در حال خواندن تقریبی است و تکرار و مکث برای هر آیه در دسترس نیست.',
                    style: AppText.caption.c(c.textMuted),
                  ),
                if (player.canDownload &&
                    player.meta != null &&
                    player.clip != null)
                  _OfflineSurah(
                    player: player,
                    meta: player.meta!,
                    surah: player.clip!.ref.surah,
                    c: c,
                  ),
                const SizedBox(height: Space.md),
                Text(
                  'صوت تلاوت‌ها از EveryAyah.com و mp3quran.net پخش می‌شود.',
                  style: AppText.micro.c(c.textMuted),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}

/// Download or delete the surah playing, for the chosen reciter (QRN-15).
class _OfflineSurah extends StatelessWidget {
  final RecitationSession player;
  final QuranMeta meta;
  final int surah;
  final AppColors c;

  const _OfflineSurah({
    required this.player,
    required this.meta,
    required this.surah,
    required this.c,
  });

  @override
  Widget build(BuildContext context) {
    final progress = player.progressOf(surah);
    final saved = player.isDownloaded(surah);
    final name = 'سورهٔ ${meta.surah(surah).persian}';
    final Widget trailing;
    if (progress != null) {
      trailing = Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 22,
            height: 22,
            child: CircularProgressIndicator(
              key: const ValueKey('audioProgress'),
              value: progress,
              strokeWidth: 2.5,
              color: c.accent,
              backgroundColor: c.accentSoft,
            ),
          ),
          IconButton(
            key: const ValueKey('audioCancel'),
            tooltip: 'لغو دانلود',
            onPressed: () => player.cancelDownload(surah),
            icon: Icon(CupertinoIcons.xmark, size: 16, color: c.textMuted),
          ),
        ],
      );
    } else if (saved) {
      trailing = TextButton(
        key: const ValueKey('audioDelete'),
        onPressed: () => player.deleteDownload(meta, surah),
        child: Text('حذف', style: AppText.body.c(c.danger)),
      );
    } else {
      trailing = TextButton.icon(
        key: const ValueKey('audioDownload'),
        onPressed: () => player.download(meta, surah),
        icon: Icon(CupertinoIcons.arrow_down_circle, size: 18, color: c.accent),
        label: Text('دانلود', style: AppText.body.c(c.accent)),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(top: Space.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('پخش آفلاین', style: AppText.title.c(c.textPrimary)),
          ListTile(
            key: const ValueKey('audioOffline'),
            contentPadding: EdgeInsets.zero,
            title: Text(name, style: AppText.body.c(c.textPrimary)),
            subtitle: Text(
              player.downloadError ??
                  (progress != null
                      ? 'در حال دانلود · ${faDigits('${(progress * 100).round()}')}٪'
                      : saved
                      ? 'ذخیره شده؛ بدون اینترنت پخش می‌شود.'
                      : 'با ${player.reciter.name}، برای پخش بدون اینترنت'),
              style: AppText.caption.c(
                player.downloadError != null ? c.danger : c.textMuted,
              ),
            ),
            trailing: trailing,
          ),
        ],
      ),
    );
  }
}
