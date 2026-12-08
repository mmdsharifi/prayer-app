import 'package:flutter/cupertino.dart';

IconData weatherSfIcon(int code) {
  if (code == 0) return CupertinoIcons.sun_max_fill;
  if (code <= 3) return CupertinoIcons.cloud_sun_fill;
  if (code <= 48) return CupertinoIcons.cloud_fog_fill;
  if (code <= 57) return CupertinoIcons.cloud_drizzle_fill;
  if (code <= 67) return CupertinoIcons.cloud_rain_fill;
  if (code <= 77) return CupertinoIcons.snow;
  if (code <= 82) return CupertinoIcons.cloud_heavyrain_fill;
  if (code <= 86) return CupertinoIcons.snow;
  return CupertinoIcons.cloud_bolt_rain_fill;
}

String weatherDesc(int code) {
  if (code == 0) return 'صاف و آفتابی';
  if (code <= 3) return 'نیمه‌ابری';
  if (code <= 48) return 'مه‌آلود';
  if (code <= 57) return 'باران ملایم';
  if (code <= 67) return 'بارانی';
  if (code <= 77) return 'برف خفیف';
  if (code <= 82) return 'رگبار باران';
  if (code <= 86) return 'بارش برف';
  return 'رعد و برق';
}
