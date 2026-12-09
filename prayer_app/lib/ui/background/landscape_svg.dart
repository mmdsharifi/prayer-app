import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:vector_graphics/vector_graphics_compat.dart' show RenderingStrategy;
import '../../core/app_settings.dart' show AppClock;
import '../../core/scene_phase.dart';
import '../../core/weather_codes.dart';
import '../design/tokens.dart';
import 'ambient_loop.dart';
import 'ambient_particles.dart';
import 'celestial_sky.dart';
import 'season.dart';

/// The time-of-day scene, loaded progressively:
///
/// 1. **Instant sky** — a gradient drawn in code (no asset), so the very first
///    frame already shows the right sky for the time of day.
/// 2. **Details** — stars, sun/moon, landscape and particles. Their SVGs load
///    in the background; once ready (and after the dashboard has had its first
///    frames) they fade in together.
class LandscapeSvg extends StatefulWidget {
  final ScenePhase phase;
  final DateTime? now;
  final Map<String, dynamic>? prayerTimes;
  final int? hijriDay;
  final Season season;
  final SkyCondition condition;

  /// Delay after the first frame before details fade in, so start-up work and
  /// the card entrance animation get the CPU first.
  final Duration detailDelay;

  const LandscapeSvg({
    super.key,
    required this.phase,
    this.now,
    this.prayerTimes,
    this.hijriDay,
    this.season = Season.spring,
    this.condition = SkyCondition.clear,
    this.detailDelay = const Duration(milliseconds: 350),
  });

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

  /// Same gradients as the sky SVGs, available without loading anything.
  static LinearGradient skyGradient(ScenePhase phase) {
    final (stops, colors) = switch (phase) {
      ScenePhase.dawn => ([0.0, 0.35, 0.65, 0.85, 1.0], [0xFF1E1B4B, 0xFF4C1D95, 0xFFC026D3, 0xFFF472B6, 0xFFFDE68A]),
      ScenePhase.morning => ([0.0, 0.45, 0.75, 1.0], [0xFF38BDF8, 0xFF7DD3FC, 0xFFBAE6FD, 0xFFE0F2FE]),
      ScenePhase.noon => ([0.0, 0.5, 0.8, 1.0], [0xFF0284C7, 0xFF38BDF8, 0xFFBAE6FD, 0xFFE0F2FE]),
      ScenePhase.afternoon => ([0.0, 0.4, 0.75, 1.0], [0xFF0284C7, 0xFF38BDF8, 0xFFFED7AA, 0xFFFEF08A]),
      ScenePhase.sunset => ([0.0, 0.35, 0.6, 0.8, 1.0], [0xFF312E81, 0xFF7C2D12, 0xFFEA580C, 0xFFF59E0B, 0xFFFDE68A]),
      ScenePhase.evening => ([0.0, 0.4, 0.7, 1.0], [0xFF0F172A, 0xFF1E1B4B, 0xFF312E81, 0xFF4C1D95]),
      ScenePhase.night => ([0.0, 0.5, 1.0], [0xFF020617, 0xFF0F172A, 0xFF1E293B]),
      ScenePhase.midnight => ([0.0, 0.55, 1.0], [0xFF020617, 0xFF0B0F19, 0xFF0F172A]),
    };
    return LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      stops: stops,
      colors: [for (final c in colors) Color(c)],
    );
  }

  @override
  State<LandscapeSvg> createState() => _LandscapeSvgState();
}

class _LandscapeSvgState extends State<LandscapeSvg> {
  bool _showDetails = false;
  Timer? _delay;

  @override
  void initState() {
    super.initState();
    // Start fetching/parsing the SVGs right away; reveal after the first
    // frame + delay, whichever finishes last.
    final loaded = _precache(widget.phase, widget.season);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _delay = Timer(widget.detailDelay, () async {
        await loaded;
        if (mounted) setState(() => _showDetails = true);
      });
    });
  }

  @override
  void didUpdateWidget(LandscapeSvg old) {
    super.didUpdateWidget(old);
    // Later phase changes cross-fade via the AnimatedSwitchers below.
    if (old.phase != widget.phase || old.season != widget.season) {
      _precache(widget.phase, widget.season);
    }
  }

  @override
  void dispose() {
    _delay?.cancel();
    super.dispose();
  }

  /// Landscape loader: recoloured for the season while parsing. Must match
  /// the one [build] uses so the precached picture is reused.
  static SvgAssetLoader _landscapeLoader(ScenePhase phase, Season season, {bool front = false}) {
    var path = LandscapeSvg.landscapeSceneMap[phase]!;
    if (front) path = path.replaceFirst('.svg', '_front.svg');
    return SvgAssetLoader(path, colorMapper: SeasonColorMapper(season));
  }

  Future<void> _precache(ScenePhase phase, Season season) async {
    Future<void> load(SvgAssetLoader loader) async {
      try {
        await svg.cache.putIfAbsent(loader.cacheKey(null), () => loader.loadBytes(null));
      } catch (_) {
        // Missing asset: reveal anyway; SvgPicture shows nothing for it.
      }
    }

    await Future.wait([
      load(SvgAssetLoader(LandscapeSvg.skySceneMap[phase]!)),
      load(_landscapeLoader(phase, season)),
      load(_landscapeLoader(phase, season, front: true)),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final phase = widget.phase;
    final effectiveNow = widget.now ?? AppClock.now();
    final effectivePrayerTimes =
        widget.prayerTimes ??
        {'fajr': '04:30', 'sunrise': '06:00', 'dhuhr': '12:30', 'asr': '16:00', 'maghrib': '19:30', 'isha': '21:00'};
    final effectiveHijriDay = widget.hijriDay ?? 14;
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;

    // Built once per build (not per ambient tick), so the rasterized
    // landscape layers are reused while the effects between them animate.
    Widget layer({required bool front}) => RepaintBoundary(
      child: AnimatedSwitcher(
        duration: Motion.scene,
        switchInCurve: Motion.emphasized,
        switchOutCurve: Motion.emphasized,
        child: SizedBox.expand(
          key: ValueKey<String>('landscape_${phase.name}_${widget.season.name}_$front'),
          child: SvgPicture(
            _landscapeLoader(phase, widget.season, front: front),
            // ~750 paths each: rasterize once instead of replaying them on
            // every repaint. No infinite width/height: raster mode derives its
            // scale from them; SizedBox.expand sizes it instead.
            renderingStrategy: RenderingStrategy.raster,
            fit: BoxFit.cover,
          ),
        ),
      ),
    );
    final back = layer(front: false);
    final front = layer(front: true);

    return Stack(
      fit: StackFit.expand,
      children: [
        // 1. Instant sky (code-drawn, cross-fades between phases).
        AnimatedContainer(
          duration: Motion.scene,
          curve: Motion.emphasized,
          decoration: BoxDecoration(gradient: LandscapeSvg.skyGradient(phase)),
        ),

        // 2. Details, revealed together once loaded.
        AnimatedOpacity(
          opacity: _showDetails ? 1 : 0,
          duration: reduceMotion ? Duration.zero : const Duration(milliseconds: 900),
          curve: Motion.standard,
          child: AnimatedScale(
            // A gentle settle: details ease in from very slightly larger.
            scale: _showDetails || reduceMotion ? 1.0 : 1.03,
            duration: reduceMotion ? Duration.zero : const Duration(milliseconds: 1200),
            curve: Motion.standard,
            child: _showDetails
                ? Stack(
                    fit: StackFit.expand,
                    children: [
                      // Sky SVG (stars at night) over the identical gradient.
                      AnimatedSwitcher(
                        duration: Motion.scene,
                        switchInCurve: Motion.emphasized,
                        switchOutCurve: Motion.emphasized,
                        child: SvgPicture.asset(
                          LandscapeSvg.skySceneMap[phase]!,
                          key: ValueKey<String>('sky_${phase.name}'),
                          fit: BoxFit.cover,
                          width: double.infinity,
                          height: double.infinity,
                        ),
                      ),
                      // Sun / moon, behind the mountains.
                      DynamicCelestialSky(
                        phase: phase,
                        now: effectiveNow,
                        prayerTimes: effectivePrayerTimes,
                        hijriDay: effectiveHijriDay,
                      ),
                      // Back → water effects → front, so ripples sit on the
                      // lake behind the trees, clouds behind the mountains.
                      AmbientLoop.seconds(
                        builder: (context, seconds) {
                          Widget fx(AmbientLayer layer) => RepaintBoundary(
                            child: CustomPaint(
                              painter: AmbientPainter(
                                seconds: seconds,
                                layer: layer,
                                phase: phase,
                                season: widget.season,
                                condition: widget.condition,
                              ),
                            ),
                          );
                          return Stack(
                            fit: StackFit.expand,
                            children: [
                              fx(AmbientLayer.sky),
                              back,
                              fx(AmbientLayer.water),
                              front,
                              fx(AmbientLayer.front),
                            ],
                          );
                        },
                      ),
                    ],
                  )
                : const SizedBox.expand(),
          ),
        ),
      ],
    );
  }
}
