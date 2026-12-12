import 'local_notifier.dart';

LocalNotifier createPlatformNotifier() =>
    NoLocalNotifier(granted: false, supported: false);
