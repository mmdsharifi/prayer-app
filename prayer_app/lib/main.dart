import 'package:flutter/material.dart';

import 'app.dart';

export 'app.dart';
export 'core/prayer_schedule.dart';
export 'core/prayer_data.dart';
export 'core/app_settings.dart';
export 'core/prayer_cities.dart';
export 'core/smart_zikr.dart';
export 'core/scene_phase.dart';
export 'core/celestial_math.dart';
export 'core/weather_codes.dart';
export 'core/theme_resolution.dart';
export 'core/dhikr_model.dart';
export 'core/azkar_controller.dart';
export 'data/islamic_data_repository.dart';
export 'platform/desktop_integration.dart';
export 'ui/azkar/azkar_view.dart';
export 'ui/background/ambient_particles.dart';
export 'ui/background/celestial_sky.dart';
export 'ui/background/landscape_svg.dart';
export 'ui/dashboard/dashboard.dart';
export 'ui/settings/settings_page.dart';
export 'ui/widgets/glass_card.dart';
export 'ui/dashboard/widgets/live_clock_widget.dart';
export 'ui/dashboard/widgets/today_card.dart';
export 'ui/dashboard/widgets/quran_juz_card.dart';
export 'ui/dashboard/widgets/hadith_card.dart';
export 'ui/dashboard/widgets/sunan_card.dart';

void main() => runApp(const PrayerApp());
