import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../../app/app_session.dart';
import '../../../core/dhikr_model.dart';

/// Plays [dhikr]'s recitation from Hisn al-Muslim (DHK-05). Nothing shows
/// when the library has no recording with these words, or outside the app.
class DhikrAudioButton extends StatefulWidget {
  final DhikrItem dhikr;
  final Color color;
  final double size;

  const DhikrAudioButton({
    super.key,
    required this.dhikr,
    required this.color,
    this.size = 18,
  });

  @override
  State<DhikrAudioButton> createState() => _DhikrAudioButtonState();
}

class _DhikrAudioButtonState extends State<DhikrAudioButton> {
  AppSession? _session;

  /// Leaving the dhikr (next card, closing the page) ends its recitation.
  @override
  void dispose() {
    final s = _session;
    final url = s?.dhikr.library?.audioFor(widget.dhikr);
    if (s != null && url != null && s.dhikrAudio.isPlaying(url)) {
      // After the frame: listeners can't rebuild while the tree unmounts.
      scheduleMicrotask(s.dhikrAudio.stop);
    }
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // The daily sets open before the library; load it for the recordings.
    final session = _session = AppScope.maybeRead(context);
    final data = session?.data;
    if (session != null && data != null) session.dhikr.load(data);
  }

  @override
  Widget build(BuildContext context) {
    final session = AppScope.maybeRead(context);
    if (session == null) return const SizedBox.shrink();
    final audio = session.dhikrAudio;
    return ListenableBuilder(
      listenable: Listenable.merge([session.dhikr, audio]),
      builder: (context, _) {
        final url = session.dhikr.library?.audioFor(widget.dhikr);
        if (url == null) return const SizedBox.shrink();
        final playing = audio.isPlaying(url);
        return IconButton(
          key: ValueKey('dhikrAudio-${widget.dhikr.id}'),
          tooltip: playing ? 'توقف' : 'پخش صوت',
          visualDensity: VisualDensity.compact,
          onPressed: () async {
            await audio.toggle(url);
            final error = audio.error;
            if (error != null && context.mounted) {
              ScaffoldMessenger.maybeOf(
                context,
              )?.showSnackBar(SnackBar(content: Text(error)));
            }
          },
          icon: playing && audio.loading
              ? SizedBox.square(
                  dimension: widget.size,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: widget.color,
                  ),
                )
              : Icon(
                  playing ? CupertinoIcons.stop_fill : CupertinoIcons.play_fill,
                  size: widget.size,
                  color: widget.color,
                ),
        );
      },
    );
  }
}
