import 'package:flutter_test/flutter_test.dart';
import 'package:prayer_app/ui/dashboard/widgets/prayer_times_bar.dart';

void main() {
  group('PrayerCell.isNearTime (±5 min shimmer window)', () {
    final at = DateTime(2026, 12, 9, 12, 29);

    test('true at the prayer time', () => expect(PrayerCell.isNearTime('12:29', at), isTrue));
    test('true exactly 5 min before and after', () {
      expect(PrayerCell.isNearTime('12:34', at), isTrue);
      expect(PrayerCell.isNearTime('12:24', at), isTrue);
    });
    test('false at 6 min away', () {
      expect(PrayerCell.isNearTime('12:35', at), isFalse);
      expect(PrayerCell.isNearTime('12:23', at), isFalse);
    });
    test('false for missing or malformed input', () {
      expect(PrayerCell.isNearTime(null, at), isFalse);
      expect(PrayerCell.isNearTime('12:29', null), isFalse);
      expect(PrayerCell.isNearTime('--:--', at), isFalse);
    });
  });
}
