import 'dart:ffi' show Pointer, Void, nullptr;
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:macndowsfan/activity_store.dart';
import 'package:macndowsfan/compact_monitor.dart';
import 'package:macndowsfan/controller.dart';
import 'package:macndowsfan/core_ffi.dart';
import 'package:macndowsfan/dashboard.dart';
import 'package:macndowsfan/models.dart';
import 'package:macndowsfan/theme.dart';
import 'package:macndowsfan/widgets/sensor_card.dart';

class FakeCore implements CoreApi {
  int applyCalls = 0;
  Map<String, dynamic> restoreResult = {'ok': true};

  @override
  Map<String, dynamic> restoreAuto(Pointer<Void> handle) => restoreResult;

  @override
  Map<String, dynamic> sysMetrics(Pointer<Void> handle) => const {
    'ok': true,
    'cpuLoad': 12.0,
    'cpuMhz': 3200.0,
    'cpuCount': 8,
    'memUsedMb': 4096.0,
    'memTotalMb': 16384.0,
    'memPercent': 25.0,
  };

  @override
  Map<String, dynamic> apply(
    Pointer<Void> handle,
    Map<String, dynamic> settings,
  ) {
    applyCalls++;
    return {'ok': true};
  }

  @override
  Map<String, dynamic> sample(Pointer<Void> handle) => {
    'ok': true,
    'fans': [],
    'temps': [],
  };

  @override
  void destroy(Pointer<Void> handle) {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

MonitorController makeController(
  FakeCore api, {
  double? gpuTemperature = 60,
  bool? forced = false,
  bool controllable = true,
}) {
  final controller = MonitorController(api, nullptr);
  controller.snapshot = Snapshot(
    ok: true,
    error: null,
    hint: null,
    modeStyle: 'FS!',
    keyCount: 632,
    updatedMs: 0,
    fans: [
      FanReading(
        index: 0,
        name: 'Main',
        actual: 1250,
        target: 1200,
        minRpm: 1200,
        maxRpm: 2640,
        forced: forced,
        controllable: controllable,
        valueType: 'fpe2',
        modeKey: 'FS!',
      ),
    ],
    temps: [
      const TempReading(key: 'TC0P', label: 'CPU area', value: 50),
      TempReading(key: 'TG0d', label: 'GPU core', value: gpuTemperature),
    ],
  );
  controller.settings = Settings(fans: [FanSetting()]);
  return controller;
}

void main() {
  testWidgets('dashboard displays readings and blocks unavailable presets', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1180, 880);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final api = FakeCore();
    final controller = makeController(api, gpuTemperature: null);
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(),
        home: Scaffold(
          body: Dashboard(
            controller: controller,
            version: '0.3.0',
            onCompact: () {},
          ),
        ),
      ),
    );
    expect(find.text('macndowsfan'), findsOneWidget);
    expect(find.text('1250'), findsOneWidget);
    expect(find.text('Temperature sensors'), findsOneWidget);
    expect(find.text('Gaming (unavailable)'), findsOneWidget);
    expect(
      find.textContaining('required sensor TG0d has no valid reading'),
      findsWidgets,
    );
    await tester.tap(find.text('Gaming (unavailable)'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(controller.settings.fans.single.mode, ControlMode.automatic);
    expect(api.applyCalls, 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets('available preset applies the right sensor and curve', (
    tester,
  ) async {
    final api = FakeCore();
    final controller = makeController(api);
    addTearDown(controller.dispose);
    controller.applyProfile(0, FanProfile.gaming);
    expect(controller.settings.fans.single.mode, ControlMode.sensor);
    expect(controller.settings.fans.single.sensor, 'TG0d');
    expect(controller.settings.fans.single.startTemp, 65);
    expect(controller.settings.fans.single.maxTemp, 85);
    await tester.pump(const Duration(milliseconds: 250));
    expect(api.applyCalls, 1);
  });

  testWidgets('dashboard fits the minimum supported window', (tester) async {
    tester.view.physicalSize = const Size(900, 620);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final controller = makeController(
      FakeCore(),
      forced: null,
      controllable: false,
    );
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(),
        home: Scaffold(
          body: Dashboard(
            controller: controller,
            version: '0.3.0',
            onCompact: () {},
          ),
        ),
      ),
    );
    expect(find.text('MODE UNKNOWN'), findsOneWidget);
    expect(find.text('AUTO'), findsNothing);
    expect(
      find.textContaining('SMC speed limits could not be verified'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('failed restore cancels a queued manual profile', (tester) async {
    final api = FakeCore()
      ..restoreResult = {
        'ok': false,
        'error': 'Could not verify firmware mode',
      };
    final controller = makeController(api);
    addTearDown(controller.dispose);

    controller.applyProfile(0, FanProfile.gaming);
    controller.restoreAutomatic();
    await tester.pump(const Duration(milliseconds: 300));

    expect(api.applyCalls, 0);
    expect(controller.applying, isFalse);
    expect(controller.actionError, 'Could not verify firmware mode');
  });

  testWidgets('right-click a graph opens the full history menu', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1180, 880);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final controller = makeController(FakeCore());
    controller.history['TC0P'] = [58.0, 60.0, 61.5];
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(),
        home: Scaffold(
          body: Dashboard(
            controller: controller,
            version: 'test',
            onCompact: () {},
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('System monitor'), findsOneWidget);
    expect(find.text('CPU LOAD'), findsOneWidget);
    expect(find.text('CPU CLOCK'), findsOneWidget);

    final card = find.byType(SensorCard).first;
    await tester.tapAt(tester.getCenter(card), buttons: kSecondaryButton);
    await tester.pumpAndSettle();
    expect(find.text('View full temperature history'), findsOneWidget);

    await tester.tap(find.text('View full temperature history'));
    await tester.pumpAndSettle();
    expect(find.text('MIN'), findsOneWidget);
    expect(find.text('AVG'), findsOneWidget);
    expect(find.text('MAX'), findsOneWidget);
    expect(find.text('RANGE'), findsOneWidget);
    expect(find.text('Export CSV'), findsOneWidget);
    expect(find.text('retained 3s'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('session statistics opens and clears recorded history', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1180, 880);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final directory = Directory.systemTemp.createTempSync(
      'macndowsfan_session_',
    );
    ActivityStore.storageDirectoryOverride = directory.path;
    addTearDown(() {
      ActivityStore.storageDirectoryOverride = null;
      if (directory.existsSync()) directory.deleteSync(recursive: true);
    });
    final controller = makeController(FakeCore());
    controller.history['TC0P'] = [50, 55, 60];
    controller.history['TG0d'] = [60, 70, 80];
    controller.fanRpmHistory[0] = [1200, 1250, 1300];
    controller.fanTargetHistory[0] = [1200, 1200, 1200];
    controller.cpuLoadHistory.addAll([10, 20, 30]);
    controller.cpuMhzHistory.addAll([3200, 3300, 3400]);
    controller.memHistory.addAll([25, 25, 25]);
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(),
        home: Scaffold(
          body: Dashboard(
            controller: controller,
            version: 'test',
            onCompact: () {},
          ),
        ),
      ),
    );
    await tester.pump();

    await tester.tap(find.byTooltip('Session statistics'));
    await tester.pumpAndSettle();

    final dialog = find.byType(Dialog);
    expect(
      find.descendant(of: dialog, matching: find.text('Temperatures')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: dialog, matching: find.text('HISTORY')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: dialog, matching: find.text('PEAK TEMP')),
      findsOneWidget,
    );

    await tester.tap(
      find.descendant(of: dialog, matching: find.text('Clear history')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Clear history'));
    await tester.pumpAndSettle();

    expect(controller.history, isEmpty);
    expect(controller.fanRpmHistory, isEmpty);
    expect(controller.cpuLoadHistory, isEmpty);
    expect(find.text('Activity history cleared.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('fan graph menu opens RPM and target history', (tester) async {
    tester.view.physicalSize = const Size(1180, 880);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final controller = makeController(FakeCore());
    controller.fanRpmHistory[0] = [1200, 1250, 1300];
    controller.fanTargetHistory[0] = [1200, 1200, 1200];
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(),
        home: Scaffold(
          body: Dashboard(
            controller: controller,
            version: 'test',
            onCompact: () {},
          ),
        ),
      ),
    );
    await tester.pump();

    final trend = find.text('RPM TREND');
    await tester.ensureVisible(trend);
    await tester.pumpAndSettle();
    await tester.tapAt(
      tester.getCenter(trend),
      buttons: kSecondaryButton,
    );
    await tester.pumpAndSettle();
    expect(find.text('View full fan history'), findsOneWidget);

    await tester.tap(find.text('View full fan history'));
    await tester.pumpAndSettle();
    expect(find.text('Main fan speed'), findsOneWidget);
    expect(find.text('Actual'), findsOneWidget);
    expect(find.text('Target'), findsOneWidget);
    expect(find.text('Export CSV'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (var index = 0; index < compactSizes.length; index++) {
    testWidgets('compact widget fits size ${compactSizes[index].label}', (
      tester,
    ) async {
      final size = compactSizes[index];
      tester.view.physicalSize = Size(size.width, size.height);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final controller = makeController(FakeCore());
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        MaterialApp(
          theme: buildTheme(),
          home: Scaffold(
            body: CompactMonitor(
              controller: controller,
              sensorKey: 'TC0P',
              onSensorChanged: (_) {},
              sizeIndex: index,
              onCycleSize: () {},
              onExpand: () {},
              onHide: () {},
              onStartDrag: () {},
            ),
          ),
        ),
      );
      expect(find.text('1250'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
