import 'dart:async';
import 'package:flutter/material.dart';
import 'core/prayer_data.dart';
import 'core/prayer_schedule.dart';
import 'data/islamic_data_repository.dart';
import 'platform/desktop_integration.dart';
import 'ui/dashboard/dashboard.dart';

class PrayerApp extends StatelessWidget {
  const PrayerApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'اذکار من',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          useMaterial3: true,
          fontFamily: 'Estedad',
          fontFamilyFallback: const ['Vazirmatn'],
          colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF0F3D2E)),
        ),
        home: const HomePage(),
      );
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final IslamicDataRepository _repository = HttpIslamicDataRepository();
  late Future<PrayerData> _future;
  Timer? _timer;
  PrayerData? _cachedData;

  @override
  void initState() {
    super.initState();
    _future = _repository.loadData().then((data) {
      _cachedData = data;
      final schedule = PrayerSchedule.resolve(data: data, now: DateTime.now());
      String? hadith;
      if (data.hadiths.isNotEmpty) {
        hadith = data.hadiths[schedule.jalali.day % data.hadiths.length]['fa'] as String?;
      }
      DesktopIntegration.sync(schedule: schedule, hadith: hadith);
      return data;
    });
    _timer = Timer.periodic(const Duration(seconds: 15), (_) {
      if (mounted) {
        setState(() {});
      }
      if (_cachedData != null) {
        final schedule = PrayerSchedule.resolve(data: _cachedData!, now: DateTime.now());
        String? hadith;
        if (_cachedData!.hadiths.isNotEmpty) {
          hadith = _cachedData!.hadiths[schedule.jalali.day % _cachedData!.hadiths.length]['fa'] as String?;
        }
        DesktopIntegration.sync(schedule: schedule, hadith: hadith);
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: FutureBuilder<PrayerData>(
          future: _future,
          builder: (context, snap) {
            if (!snap.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            _cachedData = snap.data;
            return Dashboard(
              data: snap.data!,
              now: DateTime.now(),
              onRefresh: () {
                if (mounted) setState(() {});
              },
            );
          },
        ),
      ),
    );
  }
}
