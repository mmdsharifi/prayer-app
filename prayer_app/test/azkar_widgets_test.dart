import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prayer_app/core/azkar_controller.dart';
import 'package:prayer_app/core/dhikr_model.dart';
import 'package:prayer_app/ui/azkar/azkar_completion_dialog.dart';
import 'package:prayer_app/ui/azkar/azkar_formatters.dart';
import 'package:prayer_app/ui/azkar/azkar_list_view.dart';
import 'package:prayer_app/ui/azkar/widgets/story_counter_button.dart';
import 'package:prayer_app/ui/azkar/widgets/story_segmented_bar.dart';
import 'package:prayer_app/ui/widgets/pressable_scale.dart';

DhikrItem item(String id, int count, {String category = 'morning', String? title}) =>
    DhikrItem(
      id: id,
      category: category,
      order: 1,
      count: count,
      title: title ?? 'title-$id',
      arabic: 'ar',
      translationFa: 'fa',
      translationKu: 'ku',
      virtue: '',
      source: '',
    );

Widget host(Widget child) => MaterialApp(
      home: Scaffold(body: SizedBox(width: 600, height: 800, child: child)),
    );

void main() {
  group('AzkarController helpers', () {
    test('requiredCountFor: tahlil ids need 10, others use item.count', () {
      expect(AzkarController.requiredCountFor(item('m_tahlil_100', 100)), 10);
      expect(AzkarController.requiredCountFor(item('e_tahlil_100', 100)), 10);
      expect(AzkarController.requiredCountFor(item('x', 33)), 33);
    });

    test('tahlil completes at 10 recitations', () {
      final t = item('m_tahlil_100', 100);
      final c = AzkarController(morningList: [t], eveningList: const []);
      for (var i = 0; i < 9; i++) {
        expect(c.incrementCount(t), isFalse);
      }
      expect(c.incrementCount(t), isTrue);
      expect(c.isDhikrCompleted(t.id, t.count), isTrue);
    });

    test('progress, counts and resume index stay consistent', () {
      final a = item('a', 1), b = item('b', 2), d = item('d', 1);
      final c = AzkarController(morningList: [a, b, d], eveningList: const []);

      expect(c.getProgressCounts(), (completed: 0, total: 3));
      expect(c.getProgress(), 0.0);
      expect(c.getResumeIndex(), 0);

      c.incrementCount(a);
      c.incrementCount(b); // 1/2, not done
      expect(c.getProgressCounts(), (completed: 1, total: 3));
      expect(c.getProgress(), closeTo(1 / 3, 1e-9));
      expect(c.getResumeIndex(), 1);

      c.incrementCount(b);
      expect(c.getResumeIndex(), 2);

      c.incrementCount(d);
      expect(c.getProgressCounts(), (completed: 3, total: 3));
      expect(c.getProgress(), 1.0);
      expect(c.getResumeIndex(), 0);
    });

    test('empty list yields zero progress and index 0', () {
      final c = AzkarController(morningList: const [], eveningList: const []);
      expect(c.getProgress(), 0.0);
      expect(c.getProgressCounts(), (completed: 0, total: 0));
      expect(c.getResumeIndex(), 0);
      expect(c.getProgress('evening'), 0.0);
    });
  });

  test('formatDhikrHeaderTitle appends the count unless already present', () {
    expect(formatDhikrHeaderTitle(item('a', 1, title: 'ذکر')), 'ذکر • ۱ مرتبه');
    expect(formatDhikrHeaderTitle(item('a', 10, title: 'ذکر')), 'ذکر • ۱۰ مرتبه');
    expect(formatDhikrHeaderTitle(item('a', 10, title: '۱۰ بار')), '۱۰ بار');
  });

  group('Split widgets', () {
    testWidgets('AzkarListView renders items and tap increments', (tester) async {
      final a = item('a', 3, title: 'first');
      final b = item('b', 2, title: 'second');
      final c = AzkarController(morningList: [a, b], eveningList: const []);
      await tester.pumpWidget(host(
        ListenableBuilder(
          listenable: c,
          builder: (context, child) => AzkarListView(controller: c, isDark: true),
        ),
      ));
      expect(find.textContaining('first'), findsWidgets);
      expect(find.textContaining('second'), findsWidgets);

      await tester.tap(find.textContaining('first').first);
      await tester.pump(const Duration(milliseconds: 200));
      expect(c.getCount('a'), 1);
      expect(c.getCount('b'), 0);
    });

    testWidgets('StoryCounterButton fires onTap', (tester) async {
      var taps = 0;
      final a = item('a', 3);
      await tester.pumpWidget(host(Center(
        child: StoryCounterButton(
          dhikr: a,
          currentCount: 1,
          isDone: false,
          isDark: true,
          onTap: () => taps++,
        ),
      )));
      await tester.tap(find.byType(StoryCounterButton));
      await tester.pump(const Duration(milliseconds: 200));
      expect(taps, 1);
    });

    testWidgets('segmented bar item renders and taps', (tester) async {
      var tapped = -1;
      final items = [item('a', 1), item('b', 1), item('c', 1)];
      await tester.pumpWidget(host(Row(children: [
        for (var i = 0; i < items.length; i++)
          SegmentedBarItem(
            item: items[i],
            index: i,
            isCurrent: i == 1,
            isPast: i == 0,
            isDone: false,
            isDark: true,
            onTap: () => tapped = i,
          ),
      ])));
      expect(find.byType(SegmentedBarItem), findsNWidgets(3));
      await tester.tap(find.byType(SegmentedBarItem).at(2));
      expect(tapped, 2);
    });

    testWidgets('completion dialog shows title and return button calls back', (tester) async {
      var returned = 0;
      await tester.pumpWidget(MaterialApp(
        home: Builder(
          builder: (ctx) => Scaffold(
            body: TextButton(
              onPressed: () => AzkarCompletionDialog.show(
                ctx,
                categoryTitle: 'اذکار صبح',
                isDark: true,
                onReturnToDashboard: () => returned++,
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ));
      await tester.tap(find.text('open'));
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('اذکار امروز خوانده شده'), findsOneWidget);
      expect(find.textContaining('اذکار صبح'), findsOneWidget);

      await tester.tap(find.text('بازگشت به صفحه اصلی'));
      await tester.pump(const Duration(milliseconds: 500));
      expect(returned, 1);
      expect(find.text('اذکار امروز خوانده شده'), findsNothing);
    });

    testWidgets('PressableScale scales on tap down and restores on up/cancel', (tester) async {
      var taps = 0;
      await tester.pumpWidget(host(Center(
        child: PressableScale(
          onTap: () => taps++,
          pressedScale: 0.9,
          child: const SizedBox(width: 100, height: 100),
        ),
      )));
      double scale() => tester.widget<AnimatedScale>(find.byType(AnimatedScale)).scale;
      expect(scale(), 1.0);

      final g = await tester.startGesture(tester.getCenter(find.byType(PressableScale)));
      await tester.pump();
      expect(scale(), 0.9);
      await g.up();
      await tester.pump();
      expect(scale(), 1.0);
      expect(taps, 1);

      final g2 = await tester.startGesture(tester.getCenter(find.byType(PressableScale)));
      await tester.pump();
      expect(scale(), 0.9);
      await g2.cancel();
      await tester.pump();
      expect(scale(), 1.0);
      expect(taps, 1);
    });
  });
}
