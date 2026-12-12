import 'dart:async';

import 'package:flutter/foundation.dart';
import 'app_settings.dart' show AppClock;
import 'dhikr_model.dart';
import 'prayer_schedule.dart' show faDigits;

class AzkarController extends ChangeNotifier {
  final List<DhikrItem> morningList;
  final List<DhikrItem> eveningList;

  String _activeCategory;
  bool _isStoryMode = false;
  int _storyIndex = 0;
  bool _isDetailsExpanded = false;
  String _activeDateKey = '';

  final Map<String, int> _counts = {};
  final Map<String, bool> _completed = {};

  /// Other dhikr sets by id (DHK-02): Hisn al-Muslim chapters, situations.
  /// Morning and evening keep their own lists.
  final Map<String, List<DhikrItem>> _sets = {};

  /// Pending auto-advance after a dhikr completes in story mode.
  Timer? _advanceTimer;

  /// Source of the current time; injectable so tests can simulate a new day.
  final DateTime Function() clock;

  AzkarController({
    required this.morningList,
    required this.eveningList,
    String defaultCategory = 'morning',
    this.clock = AppClock.now,
  }) : _activeCategory = defaultCategory {
    _syncDateKey();
  }

  /// تعیین هوشمند دسته اذکار: از اذان صبح تا عصر اذکار صبح، از عصر تا اذان صبح بعد اذکار شام
  /// Morning azkar run from Fajr until Asr; evening azkar from Asr through
  /// the night until the next Fajr.
  static String resolveCategoryForTime({
    required DateTime now,
    required Map<String, dynamic> prayerTimes,
  }) {
    int toMin(Object? raw, int fallback) {
      final parts = raw?.toString().split(':');
      if (parts == null || parts.length < 2) return fallback;
      final h = int.tryParse(parts[0]);
      final m = int.tryParse(parts[1]);
      return (h == null || m == null) ? fallback : h * 60 + m;
    }

    final fajrMin = toMin(prayerTimes['fajr'], 4 * 60 + 30);
    final asrMin = toMin(prayerTimes['asr'], 16 * 60);
    final nowMin = now.hour * 60 + now.minute;

    return (nowMin >= fajrMin && nowMin < asrMin) ? 'morning' : 'evening';
  }

  void _syncDateKey() {
    final now = clock();
    final key = '${now.year}-${now.month}-${now.day}';
    if (_activeDateKey != key) {
      _activeDateKey = key;
      _counts.clear();
      _completed.clear();
    }
  }

  /// Adds or replaces the dhikr set [id] (any id but morning/evening).
  void registerSet(String id, List<DhikrItem> items) => _sets[id] = items;

  /// The items of set [id] (morning, evening or a registered set).
  List<DhikrItem> itemsOf(String id) => _listFor(id);

  /// Today's progress, for saving (DHK-02). Story position isn't saved.
  Map<String, Object?> toJson() {
    _syncDateKey();
    return {
      'date': _activeDateKey,
      'counts': Map<String, int>.of(_counts),
      'done': [
        for (final e in _completed.entries)
          if (e.value) e.key,
      ],
    };
  }

  /// Restores progress saved by [toJson] if it is from today.
  void restore(Object? json) {
    _syncDateKey();
    _restored = true;
    if (json is! Map || json['date'] != _activeDateKey) {
      notifyListeners();
      return;
    }
    final counts = json['counts'];
    if (counts is Map) {
      for (final e in counts.entries) {
        final v = e.value;
        if (v is int) _counts['${e.key}'] = v;
      }
    }
    final done = json['done'];
    if (done is List) {
      for (final id in done) {
        _completed['$id'] = true;
      }
    }
    notifyListeners();
  }

  bool _restored = false;

  /// Saved progress has been read back ([restore]), so the counts are real.
  bool get isRestored => _restored;

  String get activeCategory => _activeCategory;
  bool get isStoryMode => _isStoryMode;
  int get storyIndex => _storyIndex;
  bool get isDetailsExpanded => _isDetailsExpanded;

  List<DhikrItem> get currentList => _listFor(_activeCategory);

  DhikrItem? get currentStoryDhikr {
    final list = currentList;
    if (list.isEmpty) return null;
    final idx = _storyIndex.clamp(0, list.length - 1);
    return list[idx];
  }

  int getCount(String id) {
    _syncDateKey();
    return _counts[id] ?? 0;
  }

  /// Number of recitations needed to count [item] as done. The two tahlil
  /// items are counted as complete after 10 even though their target is 100.
  static int requiredCountFor(DhikrItem item) =>
      _requiredFor(item.id, item.count);

  static int _requiredFor(String id, int count) =>
      (id == 'm_tahlil_100' || id == 'e_tahlil_100') ? 10 : count;

  List<DhikrItem> _listFor(String? category) =>
      switch (category ?? _activeCategory) {
        'morning' => morningList,
        'evening' => eveningList,
        final id => _sets[id] ?? const [],
      };

  int _completedCount(List<DhikrItem> list) =>
      list.where((i) => isDhikrCompleted(i.id, i.count)).length;

  bool isDhikrCompleted(String id, int targetCount) {
    _syncDateKey();
    if (_completed[id] == true) return true;
    final cur = _counts[id] ?? 0;
    return cur >= _requiredFor(id, targetCount);
  }

  double getProgress([String? category]) {
    _syncDateKey();
    final list = _listFor(category);
    if (list.isEmpty) return 0.0;

    final completedCount = _completedCount(list);
    return completedCount / list.length;
  }

  ({int completed, int total}) getProgressCounts([String? category]) {
    _syncDateKey();
    final list = _listFor(category);
    final completedCount = _completedCount(list);
    return (completed: completedCount, total: list.length);
  }

  /// Returns the index of the first uncompleted dhikr in the specified (or active) category.
  /// If all items are completed, returns 0.
  int getResumeIndex([String? category]) {
    _syncDateKey();
    final list = _listFor(category);
    if (list.isEmpty) return 0;

    for (int i = 0; i < list.length; i++) {
      if (!isDhikrCompleted(list[i].id, list[i].count)) {
        return i;
      }
    }
    return 0;
  }

  void setCategory(String category) {
    if (_activeCategory != category) {
      _activeCategory = category;
      _storyIndex = getResumeIndex(category);
      _isDetailsExpanded = false;
      notifyListeners();
    }
  }

  void setStoryMode(bool enabled, {int? initialIndex}) {
    _isStoryMode = enabled;
    if (enabled) {
      final list = currentList;
      final targetIdx = initialIndex ?? getResumeIndex();
      _storyIndex = targetIdx.clamp(0, list.isNotEmpty ? list.length - 1 : 0);
      _isDetailsExpanded = false;
    }
    notifyListeners();
  }

  void toggleDetails() {
    _isDetailsExpanded = !_isDetailsExpanded;
    notifyListeners();
  }

  void setDetailsExpanded(bool expanded) {
    if (_isDetailsExpanded != expanded) {
      _isDetailsExpanded = expanded;
      notifyListeners();
    }
  }

  void setStoryIndex(int index) {
    final list = currentList;
    if (list.isEmpty) return;
    _storyIndex = index.clamp(0, list.length - 1);
    _isDetailsExpanded = false;
    notifyListeners();
  }

  bool nextStory() {
    final list = currentList;
    if (list.isEmpty) return false;
    if (_storyIndex < list.length - 1) {
      _storyIndex++;
      _isDetailsExpanded = false;
      notifyListeners();
      return true;
    }
    return false;
  }

  bool prevStory() {
    final list = currentList;
    if (list.isEmpty) return false;
    if (_storyIndex > 0) {
      _storyIndex--;
      _isDetailsExpanded = false;
      notifyListeners();
      return true;
    }
    return false;
  }

  bool previousStory() => prevStory();

  bool directSetCount(DhikrItem item, int count) {
    _syncDateKey();
    final minReq = requiredCountFor(item);
    if (count >= 0 && count <= item.count) {
      _counts[item.id] = count;
      _completed[item.id] = count >= minReq;
      notifyListeners();
      return true;
    }
    return false;
  }

  /// Increments counter by 1. Returns true if the dhikr reached its target.
  bool incrementCount(DhikrItem item) {
    _syncDateKey();
    final cur = _counts[item.id] ?? 0;
    final minReq = requiredCountFor(item);
    if (cur < item.count) {
      final next = cur + 1;
      _counts[item.id] = next;
      if (next >= minReq) {
        _completed[item.id] = true;
      }
      notifyListeners();
      return next >= minReq;
    } else {
      _completed[item.id] = true;
      notifyListeners();
      return true;
    }
  }

  /// Handles space key or button tap in story mode:
  /// - Increments count
  /// - If newly completed, transitions smoothly to the next dhikr
  /// - If already completed, directly advances to the next dhikr
  void handleStoryAction(DhikrItem item) {
    _syncDateKey();
    final alreadyDone = isDhikrCompleted(item.id, item.count);
    if (alreadyDone) {
      if (_storyIndex < currentList.length - 1) {
        nextStory();
      }
      return;
    }

    final newlyCompleted = incrementCount(item);
    if (newlyCompleted && _storyIndex < currentList.length - 1) {
      final curIdx = _storyIndex;
      _advanceTimer?.cancel();
      _advanceTimer = Timer(const Duration(milliseconds: 320), () {
        if (_isStoryMode &&
            _storyIndex == curIdx &&
            isDhikrCompleted(item.id, item.count)) {
          nextStory();
        }
      });
    }
  }

  @override
  void dispose() {
    _advanceTimer?.cancel();
    super.dispose();
  }

  void toggleCompletedDirect(DhikrItem item) {
    _syncDateKey();
    final wasDone = isDhikrCompleted(item.id, item.count);
    if (wasDone) {
      _counts[item.id] = 0;
      _completed[item.id] = false;
    } else {
      _counts[item.id] = item.count;
      _completed[item.id] = true;
    }
    notifyListeners();
  }

  void resetItem(DhikrItem item) {
    _syncDateKey();
    _counts[item.id] = 0;
    _completed[item.id] = false;
    notifyListeners();
  }

  void resetCategory(String category) {
    _syncDateKey();
    for (final item in _listFor(category)) {
      _counts[item.id] = 0;
      _completed[item.id] = false;
    }
    _storyIndex = 0;
    _isDetailsExpanded = false;
    notifyListeners();
  }

  AzkarProgressInfo getProgressInfo({
    required String category,
    required DateTime now,
    required Map<String, dynamic> prayerTimes,
  }) {
    _syncDateKey();
    final counts = getProgressCounts(category);
    final isMorning = category == 'morning';
    final isDone = counts.total > 0 && counts.completed >= counts.total;
    final pct = counts.total > 0 ? (counts.completed / counts.total) : 0.0;
    final pctInt = (pct * 100).round();

    // Calculate time remaining to target (sunrise for morning, maghrib/midnight for evening)
    final targetTimeKey = isMorning ? 'sunrise' : 'maghrib';
    final targetTimeString = prayerTimes[targetTimeKey]?.toString();
    Duration? remainingDuration;
    bool isPastTarget = false;

    if (targetTimeString != null && targetTimeString.contains(':')) {
      final parts = targetTimeString.split(':');
      final targetHour = int.tryParse(parts[0]) ?? 0;
      final targetMin = int.tryParse(parts[1]) ?? 0;
      final nowMinutes = now.hour * 60 + now.minute;
      final targetMinutes = targetHour * 60 + targetMin;
      final diffMinutes = targetMinutes - nowMinutes;

      if (diffMinutes > 0) {
        remainingDuration = Duration(minutes: diffMinutes);
      } else {
        isPastTarget = true;
      }
    }

    String timeRemainingText = '';
    if (remainingDuration != null) {
      final hrs = remainingDuration.inHours;
      final mins = remainingDuration.inMinutes % 60;
      if (hrs > 0 && mins > 0) {
        timeRemainingText =
            '${faDigits('$hrs')} ساعت و ${faDigits('$mins')} دقیقه';
      } else if (hrs > 0) {
        timeRemainingText = '${faDigits('$hrs')} ساعت';
      } else {
        timeRemainingText = '${faDigits('$mins')} دقیقه';
      }
    }

    final catLabel = isMorning ? 'اذکار صبح' : 'اذکار شام';
    final targetName = isMorning ? 'طلوع آفتاب' : 'غروب آفتاب';

    String statusTitle;
    String? countSummary;
    String statusSubtitle;

    if (isDone) {
      statusTitle = 'الحمدلله تمام $catLabel را خوانده‌اید 🌟';
      countSummary =
          '(${faDigits('${counts.completed}')} از ${faDigits('${counts.total}')} ذکر)';
      statusSubtitle =
          'تمام ${faDigits('${counts.total}')} ذکر با موفقیت قرائت شد';
    } else if (counts.completed == 0) {
      statusTitle = 'هنوز $catLabel را نخوانده‌اید';
      countSummary = null;
      if (remainingDuration != null) {
        statusSubtitle = '$timeRemainingText تا $targetName فرصت باقی است';
      } else if (isPastTarget) {
        statusSubtitle =
            'وقت بافضیلت $targetName سپری شده، اما هنوز فرصت خواندن $catLabel باقی است';
      } else {
        statusSubtitle =
            'فرصت قرائت ${faDigits('${counts.total}')} ذکر پرفضیلت';
      }
    } else {
      statusTitle = '${faDigits('$pctInt')}٪ از $catLabel را خوانده‌اید';
      countSummary =
          '(${faDigits('${counts.completed}')} از ${faDigits('${counts.total}')} ذکر)';
      if (remainingDuration != null) {
        statusSubtitle = '$timeRemainingText تا $targetName فرصت باقی است';
      } else if (isPastTarget) {
        statusSubtitle =
            'وقت بافضیلت $targetName سپری شده، اما هنوز فرصت خواندن $catLabel باقی است';
      } else {
        statusSubtitle =
            'فرصت قرائت ${faDigits('${counts.total}')} ذکر پرفضیلت';
      }
    }

    return AzkarProgressInfo(
      percentage: pct,
      completedCount: counts.completed,
      totalCount: counts.total,
      statusTitle: statusTitle,
      countSummary: countSummary,
      statusSubtitle: statusSubtitle,
      timeRemainingText: timeRemainingText,
      isCompleted: isDone,
    );
  }
}

class AzkarProgressInfo {
  final double percentage;
  final int completedCount;
  final int totalCount;
  final String statusTitle;
  final String? countSummary;
  final String statusSubtitle;
  final String timeRemainingText;
  final bool isCompleted;

  const AzkarProgressInfo({
    required this.percentage,
    required this.completedCount,
    required this.totalCount,
    required this.statusTitle,
    this.countSummary,
    required this.statusSubtitle,
    required this.timeRemainingText,
    required this.isCompleted,
  });
}
