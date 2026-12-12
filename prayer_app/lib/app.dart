import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:go_router/go_router.dart';

import 'app/app_router.dart';
import 'app/app_session.dart';
import 'data/islamic_data_repository.dart';
import 'data/media_controls.dart';
import 'data/notify/local_notifier.dart';
import 'ui/design/design_system.dart';

class PrayerApp extends StatefulWidget {
  /// Content and weather source; defaults to the network repository.
  final IslamicDataRepository? repository;

  /// Deep link to open first (tests); the browser URL wins on the web.
  final String initialLocation;

  const PrayerApp({super.key, this.repository, this.initialLocation = '/'});

  @override
  State<PrayerApp> createState() => _PrayerAppState();
}

class _PrayerAppState extends State<PrayerApp> {
  late final AppSession _session = AppSession(
    repository: widget.repository,
    mediaControls: AudioServiceControls(),
    notifier: LocalNotifier.create(),
  )..load();
  late final GoRouter _router = buildAppRouter(
    initialLocation: widget.initialLocation,
  );

  StreamSubscription<String>? _reminderTaps;

  @override
  void initState() {
    super.initState();
    // NTF-06: a tapped reminder lands on its screen, even from a cold start.
    _reminderTaps = _session.reminders.routes.listen(_router.go);
  }

  @override
  void dispose() {
    _reminderTaps?.cancel();
    _router.dispose();
    _session.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AppScope(
    session: _session,
    child: MaterialApp.router(
      title: 'اذکار من',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.build(isDark: false),
      darkTheme: AppTheme.build(isDark: true),
      routerConfig: _router,
      // Persian for Flutter's own strings (tooltips, copy/select menus)
      // until I18N (M10) adds ar and ckb.
      locale: const Locale('fa'),
      supportedLocales: const [Locale('fa')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      builder: appDirectionBuilder,
    ),
  );
}
