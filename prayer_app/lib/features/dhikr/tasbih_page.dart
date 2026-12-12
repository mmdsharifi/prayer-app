import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app/app_session.dart';
import '../../app/dhikr_session.dart';
import '../../core/prayer_schedule.dart' show faDigits;
import '../../ui/azkar/widgets/smooth_count_text.dart';
import '../../ui/design/design_system.dart';
import '../../ui/shell/pushed_page_frame.dart';

/// `/dhikr/tasbih` (DHK-04): a free counter. Tap anywhere on the ring (or
/// press space) to count; a light tick per tap, a stronger one per round.
class TasbihPage extends StatefulWidget {
  const TasbihPage({super.key});

  @override
  State<TasbihPage> createState() => _TasbihPageState();
}

class _TasbihPageState extends State<TasbihPage> {
  /// Space or Enter counts while this page is on top. A keyboard handler,
  /// not a Focus, because a click on the web takes focus away.
  bool _onKey(KeyEvent e) {
    if (e is! KeyDownEvent || !(ModalRoute.of(context)?.isCurrent ?? false)) {
      return false;
    }
    if (e.logicalKey != LogicalKeyboardKey.space &&
        e.logicalKey != LogicalKeyboardKey.enter) {
      return false;
    }
    final t = AppScope.read(context).dhikr.tasbih;
    if (!t.isLoaded) return false;
    _tap(t);
    return true;
  }

  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_onKey);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final session = AppScope.read(context);
    final data = session.data;
    if (data != null) session.dhikr.load(data);
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_onKey);
    super.dispose();
  }

  void _tap(TasbihCounter t) {
    final round = t.increment();
    round ? HapticFeedback.mediumImpact() : HapticFeedback.selectionClick();
  }

  Future<String?> _ask(String title, {bool number = false}) {
    final controller = TextEditingController();
    return showCupertinoDialog<String>(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => CupertinoAlertDialog(
        title: Text(title),
        content: Padding(
          padding: const EdgeInsets.only(top: Space.sm),
          child: CupertinoTextField(
            key: const ValueKey('tasbihInput'),
            controller: controller,
            autofocus: true,
            keyboardType: number ? TextInputType.number : TextInputType.text,
            textAlign: TextAlign.center,
            onSubmitted: (v) => Navigator.of(ctx).pop(v),
          ),
        ),
        actions: [
          CupertinoDialogAction(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('انصراف'),
          ),
          CupertinoDialogAction(
            isDefaultAction: true,
            onPressed: () => Navigator.of(ctx).pop(controller.text),
            child: const Text('تأیید'),
          ),
        ],
      ),
    ).whenComplete(controller.dispose);
  }

  /// Accepts Persian and Arabic-Indic digits as well as ASCII.
  static int? _parseInt(String s) {
    final ascii = s.trim().split('').map((ch) {
      final u = ch.codeUnitAt(0);
      if (u >= 0x06F0 && u <= 0x06F9) {
        return String.fromCharCode(u - 0x06F0 + 48);
      }
      if (u >= 0x0660 && u <= 0x0669) {
        return String.fromCharCode(u - 0x0660 + 48);
      }
      return ch;
    }).join();
    return int.tryParse(ascii);
  }

  @override
  Widget build(BuildContext context) {
    final session = AppScope.of(context);
    final isDark = session.isDark(context);
    final c = AppColors.of(isDark);
    final t = session.dhikr.tasbih;
    return PushedPageFrame(
      title: 'شمارنده ذکر',
      isDark: isDark,
      actions: [
        IconButton(
          key: const ValueKey('tasbihReset'),
          tooltip: 'صفر کردن',
          icon: Icon(
            CupertinoIcons.arrow_counterclockwise,
            size: IconSizes.appBar,
            color: c.textSecondary,
          ),
          onPressed: () {
            t.reset();
            HapticFeedback.lightImpact();
          },
        ),
      ],
      child: ListenableBuilder(
        listenable: t,
        builder: (context, _) {
          if (!t.isLoaded) {
            return const Center(child: CircularProgressIndicator());
          }
          final virtue = session.dhikr.library?.tasbihVirtues[t.phrase];
          return Column(
            children: [
              Expanded(
                child: LayoutBuilder(
                  builder: (context, box) {
                    final ring = math.min(
                      280.0,
                      math.min(
                        box.maxWidth - Space.pageGutter * 2,
                        box.maxHeight * 0.5,
                      ),
                    );
                    return SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(
                        Space.pageGutter,
                        Space.lg,
                        Space.pageGutter,
                        Space.lg,
                      ),
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 560),
                          child: Column(
                            children: [
                              // The chosen dhikr is the page's title.
                              Text(
                                t.phrase,
                                key: const ValueKey('tasbihPhrase'),
                                textAlign: TextAlign.center,
                                style: AppText.arabic
                                    .copyWith(
                                      fontSize: 24,
                                      fontWeight: FontWeight.w800,
                                      height: 1.8,
                                    )
                                    .c(c.textPrimary),
                              ),
                              if (virtue != null) ...[
                                const SizedBox(height: Space.xs),
                                Text(
                                  virtue.virtue,
                                  key: const ValueKey('tasbihVirtue'),
                                  textAlign: TextAlign.center,
                                  style: AppText.caption.c(c.textSecondary),
                                ),
                                Text(
                                  virtue.source,
                                  textAlign: TextAlign.center,
                                  style: AppText.caption.c(c.textMuted),
                                ),
                              ],
                              const SizedBox(height: Space.xxl),
                              _Ring(
                                size: ring,
                                tasbih: t,
                                isDark: isDark,
                                onTap: () => _tap(t),
                              ),
                              const SizedBox(height: Space.lg),
                              _targets(t, c),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
              // Phrases at the bottom, within reach of the thumb.
              SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.only(
                    top: Space.sm,
                    bottom: Space.md,
                  ),
                  child: _phrases(t, c),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _chip({
    required Key key,
    required String label,
    required bool selected,
    required AppColors c,
    required VoidCallback onTap,
    TextStyle? style,
  }) {
    return Semantics(
      button: true,
      selected: selected,
      child: GestureDetector(
        key: key,
        onTap: onTap,
        child: AnimatedContainer(
          duration: Motion.of(context, Motion.press).duration,
          // At least a 44pt tap target, sized to the label otherwise.
          constraints: const BoxConstraints(minHeight: 44, minWidth: 56),
          padding: const EdgeInsets.symmetric(horizontal: Space.md),
          decoration: BoxDecoration(
            color: selected ? c.accentSoft : c.subtleFill,
            borderRadius: BorderRadius.circular(Radii.pill),
            border: Border.all(color: selected ? c.accent : c.divider),
          ),
          // Factors of 1: hug the label, centred in the minimum box (and in
          // the phrase row, which stretches chips to its height).
          child: Center(
            widthFactor: 1,
            heightFactor: 1,
            child: Text(
              label,
              style: (style ?? AppText.label).c(
                selected ? c.accent : c.textSecondary,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _phrases(TasbihCounter t, AppColors c) {
    final custom = !t.phrases.contains(t.phrase);
    return SizedBox(
      height: 48,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: Space.pageGutter),
        children: [
          for (final (i, p) in t.phrases.indexed) ...[
            _chip(
              key: ValueKey('tasbihPhrase-$i'),
              label: p,
              selected: p == t.phrase,
              c: c,
              onTap: () => t.select(p),
            ),
            const SizedBox(width: Space.sm),
          ],
          _chip(
            key: const ValueKey('tasbihCustomPhrase'),
            label: custom ? t.phrase : 'ذکر دلخواه',
            selected: custom,
            c: c,
            onTap: () async {
              final v = await _ask('ذکر دلخواه');
              if (v != null) t.select(v);
            },
          ),
        ],
      ),
    );
  }

  Widget _targets(TasbihCounter t, AppColors c) {
    final custom = !TasbihCounter.targets.contains(t.target);
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: Space.sm,
      runSpacing: Space.sm,
      children: [
        for (final n in TasbihCounter.targets)
          _chip(
            key: ValueKey('tasbihTarget-$n'),
            label: faDigits('$n'),
            selected: n == t.target,
            c: c,
            onTap: () => t.setTarget(n),
          ),
        _chip(
          key: const ValueKey('tasbihCustomTarget'),
          label: custom ? faDigits('${t.target}') : 'هدف دلخواه',
          selected: custom,
          c: c,
          onTap: () async {
            final v = await _ask('تعداد هدف', number: true);
            final n = v == null ? null : _parseInt(v);
            if (n != null && n > 0 && n <= 100000) t.setTarget(n);
          },
        ),
      ],
    );
  }
}

class _Ring extends StatelessWidget {
  final double size;
  final TasbihCounter tasbih;
  final bool isDark;
  final VoidCallback onTap;
  const _Ring({
    required this.size,
    required this.tasbih,
    required this.isDark,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(isDark);
    final t = tasbih;
    final inRound = t.target > 0 ? t.count % t.target : 0;
    final progress = t.target > 0 ? inRound / t.target : 0.0;
    return Semantics(
      button: true,
      label: 'شمردن، ${faDigits('${t.count}')}',
      child: GestureDetector(
        key: const ValueKey('tasbihTap'),
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox.square(
          dimension: size,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Positioned.fill(
                child: TweenAnimationBuilder<double>(
                  tween: Tween(end: progress),
                  duration: Motion.of(context, Motion.count).duration,
                  curve: Motion.standard,
                  builder: (_, v, _) => CircularProgressIndicator(
                    value: v,
                    strokeWidth: 10,
                    strokeCap: StrokeCap.round,
                    backgroundColor: c.subtleFill,
                    color: c.accent,
                  ),
                ),
              ),
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SmoothAnimatedCountText(
                    key: const ValueKey('tasbihCount'),
                    text: faDigits('${t.count}'),
                    style: AppText.display
                        .copyWith(fontSize: size * 0.22, letterSpacing: 0)
                        .c(c.textPrimary),
                  ),
                  const SizedBox(height: Space.xs),
                  Text(
                    '${faDigits('$inRound')} از ${faDigits('${t.target}')}'
                    '${t.rounds > 0 ? ' · ${faDigits('${t.rounds}')} دور' : ''}',
                    key: const ValueKey('tasbihRound'),
                    style: AppText.label.c(c.textMuted),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
