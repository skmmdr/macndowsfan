import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:macndowsfan/activity_store.dart';

void main() {
  late Directory directory;

  setUp(() {
    directory = Directory.systemTemp.createTempSync('macndowsfan_activity_');
    ActivityStore.storageDirectoryOverride = directory.path;
  });

  tearDown(() {
    ActivityStore.storageDirectoryOverride = null;
    if (directory.existsSync()) directory.deleteSync(recursive: true);
  });

  test('round-trips temperature, fan and system histories', () {
    ActivityStore(
      history: {
        'TC0P': [50, 51.5, 53],
      },
      fanRpmHistory: {
        0: [1200, 1250],
      },
      fanTargetHistory: {
        0: [1200, 1300],
      },
      cpuLoadHistory: [10, 20],
      cpuMhzHistory: [3200, 3300],
      memHistory: [25, 26],
    ).save();

    final loaded = ActivityStore.load();
    expect(loaded.history['TC0P'], [50, 51.5, 53]);
    expect(loaded.fanRpmHistory[0], [1200, 1250]);
    expect(loaded.fanTargetHistory[0], [1200, 1300]);
    expect(loaded.cpuLoadHistory, [10, 20]);
    expect(loaded.cpuMhzHistory, [3200, 3300]);
    expect(loaded.memHistory, [25, 26]);
  });

  test('caps loaded series at the retained sample limit', () {
    final values = [
      for (var i = 0; i < ActivityStore.maxSamples + 25; i++) i.toDouble(),
    ];
    ActivityStore(
      history: {'TC0P': values},
      fanRpmHistory: const {},
      fanTargetHistory: const {},
      cpuLoadHistory: values,
      cpuMhzHistory: const [],
      memHistory: const [],
    ).save();

    final loaded = ActivityStore.load();
    expect(loaded.history['TC0P']!.length, ActivityStore.maxSamples);
    expect(loaded.history['TC0P']!.first, 25);
    expect(loaded.history['TC0P']!.last, ActivityStore.maxSamples + 24);
    expect(loaded.cpuLoadHistory.length, ActivityStore.maxSamples);
  });

  test('treats a corrupt history file as empty', () {
    File('${directory.path}\\activity.json').writeAsStringSync('not json');
    final loaded = ActivityStore.load();
    expect(loaded.history, isEmpty);
    expect(loaded.fanRpmHistory, isEmpty);
    expect(loaded.cpuLoadHistory, isEmpty);
  });

  test('missing file loads an empty history', () {
    final loaded = ActivityStore.load();
    expect(loaded.history, isEmpty);
    expect(loaded.cpuLoadHistory, isEmpty);
  });
}
