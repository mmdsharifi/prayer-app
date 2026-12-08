import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../../core/scene_phase.dart';
import 'ambient_particles.dart';
import 'celestial_sky.dart';

class LandscapeSvg extends StatelessWidget {
  final ScenePhase phase;
  final DateTime? now;
  final Map<String, dynamic>? prayerTimes;
  final int? hijriDay;

  const LandscapeSvg({
    super.key,
    required this.phase,
    this.now,
    this.prayerTimes,
    this.hijriDay,
  });

  static const sceneMap = {
    ScenePhase.dawn: 'assets/scenes/dawn.svg',
    ScenePhase.morning: 'assets/scenes/morning.svg',
    ScenePhase.noon: 'assets/scenes/noon.svg',
    ScenePhase.afternoon: 'assets/scenes/afternoon.svg',
    ScenePhase.sunset: 'assets/scenes/sunset.svg',
    ScenePhase.evening: 'assets/scenes/evening.svg',
    ScenePhase.night: 'assets/scenes/night.svg',
    ScenePhase.midnight: 'assets/scenes/midnight.svg',
  };

  static const skySceneMap = {
    ScenePhase.dawn: 'assets/scenes/sky_dawn.svg',
    ScenePhase.morning: 'assets/scenes/sky_morning.svg',
    ScenePhase.noon: 'assets/scenes/sky_noon.svg',
    ScenePhase.afternoon: 'assets/scenes/sky_afternoon.svg',
    ScenePhase.sunset: 'assets/scenes/sky_sunset.svg',
    ScenePhase.evening: 'assets/scenes/sky_evening.svg',
    ScenePhase.night: 'assets/scenes/sky_night.svg',
    ScenePhase.midnight: 'assets/scenes/sky_midnight.svg',
  };

  static const landscapeSceneMap = {
    ScenePhase.dawn: 'assets/scenes/landscape_dawn.svg',
    ScenePhase.morning: 'assets/scenes/landscape_morning.svg',
    ScenePhase.noon: 'assets/scenes/landscape_noon.svg',
    ScenePhase.afternoon: 'assets/scenes/landscape_afternoon.svg',
    ScenePhase.sunset: 'assets/scenes/landscape_sunset.svg',
    ScenePhase.evening: 'assets/scenes/landscape_evening.svg',
    ScenePhase.night: 'assets/scenes/landscape_night.svg',
    ScenePhase.midnight: 'assets/scenes/landscape_midnight.svg',
  };

  @override
  Widget build(BuildContext context) {
    final effectiveNow = now ?? DateTime.now();
    final effectivePrayerTimes = prayerTimes ?? {
      'fajr': '04:30',
      'sunrise': '06:00',
      'dhuhr': '12:30',
      'asr': '16:00',
      'maghrib': '19:30',
      'isha': '21:00',
    };
    final effectiveHijriDay = hijriDay ?? 14;

    return Stack(
      fit: StackFit.expand,
      children: [
        // 1. Sky Layer (Rearmost background)
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 1400),
          switchInCurve: Curves.easeInOutCubic,
          switchOutCurve: Curves.easeInOutCubic,
          child: SvgPicture.asset(
            skySceneMap[phase]!,
            key: ValueKey<String>('sky_${phase.name}'),
            fit: BoxFit.cover,
            width: double.infinity,
            height: double.infinity,
          ),
        ),

        // 2. Dynamic Celestial Sky (Sun / Moon in the sky, behind mountains and horizon)
        DynamicCelestialSky(
          phase: phase,
          now: effectiveNow,
          prayerTimes: effectivePrayerTimes,
          hijriDay: effectiveHijriDay,
        ),

        // 3. Foreground Landscape Layer (Mountains, Lake, Ridge Trees, Meadow Hills, Flora)
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 1400),
          switchInCurve: Curves.easeInOutCubic,
          switchOutCurve: Curves.easeInOutCubic,
          child: SvgPicture.asset(
            landscapeSceneMap[phase]!,
            key: ValueKey<String>('landscape_${phase.name}'),
            fit: BoxFit.cover,
            width: double.infinity,
            height: double.infinity,
          ),
        ),

        // 4. Ambient Particles
        AmbientParticles(phase: phase),
      ],
    );
  }
}
