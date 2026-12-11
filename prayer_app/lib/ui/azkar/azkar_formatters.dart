import '../../core/dhikr_model.dart';
import '../../core/prayer_schedule.dart' show faDigits;

String formatDhikrHeaderTitle(DhikrItem dhikr) {
  if (dhikr.title.contains('بار') || dhikr.title.contains('مرتبه')) {
    return dhikr.title;
  }
  final countStr = dhikr.count == 1
      ? '۱ مرتبه'
      : '${faDigits('${dhikr.count}')} مرتبه';
  return '${dhikr.title}، $countStr';
}
