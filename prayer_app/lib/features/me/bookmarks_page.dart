import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app/app_session.dart';
import '../../core/bookmarks.dart';
import '../../core/prayer_schedule.dart' show faDigits;
import '../../ui/design/design_system.dart';
import '../../ui/shell/overlay_page_frame.dart';
import '../../ui/widgets/glass_card.dart';

/// `/me/bookmarks` (BMK-02): every saved item, newest first, filtered by
/// type; swipe or "…" removes it with an undo snackbar.
class BookmarksPage extends StatefulWidget {
  const BookmarksPage({super.key});

  @override
  State<BookmarksPage> createState() => _BookmarksPageState();
}

class _BookmarksPageState extends State<BookmarksPage> {
  BookmarkType? _type;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    AppScope.read(context).bookmarks.load();
  }

  Future<void> _remove(Bookmark b) async {
    final store = AppScope.read(context).bookmarks;
    final messenger = ScaffoldMessenger.of(context);
    final removed = await store.remove(b.type, b.id);
    if (removed == null) return;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          key: const ValueKey('bookmarkRemoved'),
          content: Text('«${_short(b.label)}» حذف شد'),
          action: SnackBarAction(
            key: const ValueKey('bookmarkUndo'),
            label: 'بازگرداندن',
            onPressed: () => store.restore(removed),
          ),
        ),
      );
  }

  void _open(Bookmark b) {
    switch (b.type) {
      case BookmarkType.ayah:
        final p = b.id.split(':');
        context.push('/quran/${p[0]}/${p[1]}');
      case BookmarkType.hadith:
        context.push('/hadith/${b.id}');
      case BookmarkType.dhikr:
      case BookmarkType.moment:
        _showText(b);
    }
  }

  void _showText(Bookmark b) {
    final isDark = AppScope.read(context).isDark(context);
    final c = AppColors.of(isDark);
    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: isDark ? Palette.slate900 : Palette.slate50,
      builder: (_) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.8,
          ),
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.all(Space.xl),
            children: [
              Text(b.label, style: AppText.title.c(c.textPrimary)),
              if (b.detail != null) ...[
                const SizedBox(height: Space.lg),
                Text(
                  b.detail!,
                  textAlign: TextAlign.center,
                  style: AppText.arabic.c(c.textPrimary),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final session = AppScope.of(context);
    final isDark = session.isDark(context);
    final c = AppColors.of(isDark);
    final store = session.bookmarks;
    return OverlayPageFrame(
      title: 'نشان‌شده‌ها',
      isDark: isDark,
      backKey: const ValueKey('bookmarksBack'),
      body: ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          final items = store.items(_type);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                height: 48,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(
                    horizontal: Space.pageGutter,
                  ),
                  children: [
                    for (final t in [null, ...BookmarkType.values])
                      Padding(
                        padding: const EdgeInsetsDirectional.only(
                          end: Space.xs,
                        ),
                        child: ChoiceChip(
                          key: ValueKey('bookmarkFilter-${t?.name ?? 'all'}'),
                          label: Text(
                            t == null
                                ? 'همه (${faDigits('${store.items().length}')})'
                                : t.label,
                            style: AppText.label,
                          ),
                          selected: _type == t,
                          onSelected: (_) => setState(() => _type = t),
                        ),
                      ),
                  ],
                ),
              ),
              Expanded(
                child: !store.isLoaded
                    ? const Center(child: CircularProgressIndicator())
                    : items.isEmpty
                    ? _Empty(isDark: isDark, filtered: _type != null)
                    : ListView.separated(
                        key: const ValueKey('bookmarkList'),
                        padding: const EdgeInsets.fromLTRB(
                          Space.pageGutter,
                          Space.sm,
                          Space.pageGutter,
                          Space.xxxl,
                        ),
                        itemCount: items.length,
                        separatorBuilder: (_, _) =>
                            const SizedBox(height: Space.itemGap),
                        itemBuilder: (context, i) {
                          final b = items[i];
                          return _Insert(
                            key: ValueKey('bookmark-${b.key}'),
                            child: Dismissible(
                              key: ValueKey('dismiss-${b.key}'),
                              direction: DismissDirection.horizontal,
                              onDismissed: (_) => _remove(b),
                              background: _swipeBg(c, Alignment.centerRight),
                              secondaryBackground: _swipeBg(
                                c,
                                Alignment.centerLeft,
                              ),
                              child: _Row(
                                bookmark: b,
                                isDark: isDark,
                                onTap: () => _open(b),
                                onRemove: () => _remove(b),
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _swipeBg(AppColors c, Alignment a) => Container(
    alignment: a,
    padding: const EdgeInsets.symmetric(horizontal: Space.xl),
    decoration: BoxDecoration(
      color: c.danger.withValues(alpha: 0.15),
      borderRadius: Radii.cardBr,
    ),
    child: Icon(CupertinoIcons.trash, color: c.danger),
  );
}

String _short(String s) => s.length <= 32 ? s : '${s.substring(0, 32)}…';

IconData _icon(BookmarkType t) => switch (t) {
  BookmarkType.ayah => CupertinoIcons.book,
  BookmarkType.dhikr => CupertinoIcons.sparkles,
  BookmarkType.hadith => CupertinoIcons.quote_bubble,
  BookmarkType.moment => CupertinoIcons.sun_haze,
};

class _Row extends StatelessWidget {
  final Bookmark bookmark;
  final bool isDark;
  final VoidCallback onTap, onRemove;
  const _Row({
    required this.bookmark,
    required this.isDark,
    required this.onTap,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(isDark);
    final b = bookmark;
    return LiquidGlassCard(
      isDark: isDark,
      // RTL: the menu sits on the left, so less padding there.
      padding: const EdgeInsets.fromLTRB(
        Space.xs,
        Space.md,
        Space.lg,
        Space.md,
      ),
      onTap: onTap,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: Space.xxs),
            child: Icon(_icon(b.type), size: 18, color: c.accent),
          ),
          const SizedBox(width: Space.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  b.label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.itemTitle.c(c.textPrimary),
                ),
                if (b.detail != null && b.detail != b.label) ...[
                  const SizedBox(height: Space.xxs),
                  Text(
                    b.detail!,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.body.c(c.textSecondary),
                  ),
                ],
                const SizedBox(height: Space.xxs),
                Text(b.type.label, style: AppText.caption.c(c.textMuted)),
              ],
            ),
          ),
          PopupMenuButton<void>(
            key: ValueKey('bookmarkMenu-${b.key}'),
            tooltip: 'بیشتر',
            icon: Icon(CupertinoIcons.ellipsis, size: 18, color: c.textMuted),
            itemBuilder: (_) => [
              PopupMenuItem(
                key: const ValueKey('bookmarkRemove'),
                onTap: onRemove,
                child: const Text('حذف از نشان‌شده‌ها'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Size + fade in on first build (`listInsert`): rows put back by undo
/// grow into place.
class _Insert extends StatefulWidget {
  final Widget child;
  const _Insert({super.key, required this.child});

  @override
  State<_Insert> createState() => _InsertState();
}

class _InsertState extends State<_Insert> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_c.status == AnimationStatus.dismissed) {
      _c.duration = Motion.of(context, Motion.listInsert).duration;
      _c.forward();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final a = CurvedAnimation(parent: _c, curve: Motion.listInsert.curve);
    return SizeTransition(
      sizeFactor: a,
      axisAlignment: -1,
      child: FadeTransition(opacity: a, child: widget.child),
    );
  }
}

class _Empty extends StatelessWidget {
  final bool isDark, filtered;
  const _Empty({required this.isDark, required this.filtered});

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(isDark);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(Space.xxl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(CupertinoIcons.bookmark, size: 36, color: c.textMuted),
            const SizedBox(height: Space.md),
            Text(
              filtered
                  ? 'موردی از این نوع نشان نشده است.'
                  : 'هنوز چیزی نشان نکرده‌اید. آیه، ذکر یا حدیثی را با '
                        'نماد نشان ذخیره کنید تا اینجا بیاید.',
              key: const ValueKey('bookmarkEmpty'),
              textAlign: TextAlign.center,
              style: AppText.body.c(c.textSecondary),
            ),
          ],
        ),
      ),
    );
  }
}
