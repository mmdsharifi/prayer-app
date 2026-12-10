import 'dart:ui' show ImageFilter;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app/recitation_session.dart';
import '../design/design_system.dart';
import 'quran_widgets.dart';

/// The recitation on every tab, above the tab bar (QRN-12, J3). Tapping it
/// opens the reader at the ayah being recited.
class MiniPlayer extends StatelessWidget {
  final RecitationSession player;
  final bool isDark;

  const MiniPlayer({super.key, required this.player, required this.isDark});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: player,
      builder: (context, _) {
        final clip = player.clip, meta = player.meta;
        if (!player.active || clip == null || meta == null) {
          return const SizedBox.shrink();
        }
        final c = AppColors.of(isDark);
        final loading = player.state == PlayerState.loading;
        final playing = player.isPlaying;
        return ClipRect(
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: Glass.blur, sigmaY: Glass.blur),
            child: Material(
              key: const ValueKey('miniPlayer'),
              color: c.glassMid,
              child: InkWell(
                key: const ValueKey('miniPlayerOpen'),
                onTap: () => GoRouter.of(context).push(ayahLocation(clip.ref)),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    border: Border(top: BorderSide(color: c.glassRim)),
                  ),
                  child: Padding(
                    padding: const EdgeInsetsDirectional.fromSTEB(
                      Space.md,
                      Space.xs,
                      Space.xs,
                      Space.xs,
                    ),
                    child: Row(
                      children: [
                        Icon(
                          CupertinoIcons.waveform,
                          size: 20,
                          color: c.accent,
                        ),
                        const SizedBox(width: Space.sm),
                        Expanded(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                player.label ?? '',
                                key: const ValueKey('miniPlayerWhere'),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppText.itemTitle.c(c.textPrimary),
                              ),
                              Text(
                                player.error ?? player.reciter.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppText.caption.c(
                                  player.error != null ? c.danger : c.textMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                        // Play and next keep their usual left-to-right order.
                        Directionality(
                          textDirection: TextDirection.ltr,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              SizedBox(
                                width: 44,
                                height: 44,
                                child: loading
                                    ? Center(
                                        child: SizedBox(
                                          width: 18,
                                          height: 18,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: c.accent,
                                          ),
                                        ),
                                      )
                                    : IconButton(
                                        key: const ValueKey('miniPlayerToggle'),
                                        tooltip: playing ? 'توقف' : 'پخش',
                                        onPressed: player.togglePause,
                                        icon: Icon(
                                          playing
                                              ? CupertinoIcons.pause_fill
                                              : CupertinoIcons.play_fill,
                                          size: 22,
                                          color: c.textPrimary,
                                        ),
                                      ),
                              ),
                              IconButton(
                                key: const ValueKey('miniPlayerNext'),
                                tooltip: 'آیهٔ بعد',
                                onPressed: () => player.skip(1),
                                icon: Icon(
                                  // Reads left-to-right like the full player.
                                  CupertinoIcons.forward_end_fill,
                                  size: 20,
                                  color: c.textPrimary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          key: const ValueKey('miniPlayerClose'),
                          tooltip: 'بستن',
                          onPressed: player.stop,
                          icon: Icon(
                            CupertinoIcons.xmark,
                            size: 16,
                            color: c.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
