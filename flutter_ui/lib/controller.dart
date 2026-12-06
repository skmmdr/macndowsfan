import 'dart:async';
import 'dart:ffi';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import 'activity_store.dart';
import 'core_ffi.dart';
import 'models.dart';

class MonitorController extends ChangeNotifier {
  MonitorController(this.api, this.handle);

  final CoreApi api;
  final Pointer<Void> handle;
  final DateTime startedAt = DateTime.now();

  Snapshot snapshot = Snapshot.empty;
  Settings settings = Settings.empty();
  SystemMetrics sysMetrics = SystemMetrics.empty;
  final Map<String, List<double>> history = {};
  final Map<int, List<double>> fanRpmHistory = {};
  final Map<int, List<double>> fanTargetHistory = {};
  final List<double> cpuLoadHistory = [];
  final List<double> cpuMhzHistory = [];
  final List<double> memHistory = [];

  bool applying = false;
  String? actionError;
  DateTime? savedAt;
  int selectedFan = 0;

  Timer? _timer;
  Timer? _debounce;
  int _ticks = 0;
  bool _exiting = false;
  bool _historyDirty = false;
  DateTime? _lastTickAt;
  double _sampleSeconds = 1;

  /// Retained samples per series (about one hour at the 1 s sample interval).
  /// Sparklines show the last [sparkWindow]; full-history views show the whole
  /// buffer with selectable time ranges.
  static const int historyCap = ActivityStore.maxSamples;
  static const int sparkWindow = 72;

  Duration get uptime => DateTime.now().difference(startedAt);

  /// Measured sample cadence, smoothed so the UI can label ranges honestly.
  double get sampleSeconds => _sampleSeconds;

  int get retainedSamples {
    var samples = math.max(cpuLoadHistory.length, cpuMhzHistory.length);
    samples = math.max(samples, memHistory.length);
    for (final values in history.values) {
      samples = math.max(samples, values.length);
    }
    for (final values in fanRpmHistory.values) {
      samples = math.max(samples, values.length);
    }
    for (final values in fanTargetHistory.values) {
      samples = math.max(samples, values.length);
    }
    return samples;
  }

  double get retainedSeconds => retainedSamples * _sampleSeconds;

  /// Hottest temperature ever retained for a sensor that is still present.
  ///
  /// Current readings are included so the value is meaningful during the first
  /// seconds before history has accumulated.
  TempReading? get peakTemperature {
    TempReading? best;
    for (final reading in snapshot.temps) {
      var peak = reading.value;
      final values = history[reading.key];
      if (values != null) {
        for (final value in values) {
          if (value.isFinite && (peak == null || value > peak)) peak = value;
        }
      }
      if (peak == null || !peak.isFinite) continue;
      if (best == null || peak > best.value!) {
        best = TempReading(
          key: reading.key,
          label: reading.label,
          value: peak,
        );
      }
    }
    return best;
  }

  void start() {
    final raw = api.getSettings(handle);
    settings = Settings.fromJson(raw);
    _loadHistory();
    _tick();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
  }

  void _loadHistory() {
    final saved = ActivityStore.load();
    for (final e in saved.history.entries) {
      history[e.key] = e.value;
    }
    for (final e in saved.fanRpmHistory.entries) {
      fanRpmHistory[e.key] = e.value;
    }
    for (final e in saved.fanTargetHistory.entries) {
      fanTargetHistory[e.key] = e.value;
    }
    cpuLoadHistory.addAll(saved.cpuLoadHistory);
    cpuMhzHistory.addAll(saved.cpuMhzHistory);
    memHistory.addAll(saved.memHistory);
  }

  void _saveHistory() {
    ActivityStore(
      history: history,
      fanRpmHistory: fanRpmHistory,
      fanTargetHistory: fanTargetHistory,
      cpuLoadHistory: cpuLoadHistory,
      cpuMhzHistory: cpuMhzHistory,
      memHistory: memHistory,
    ).save();
    _historyDirty = false;
  }

  void _tick() {
    try {
      _ticks++;
      final now = DateTime.now();
      final previous = _lastTickAt;
      if (previous != null) {
        final delta = now.difference(previous).inMilliseconds / 1000;
        if (delta >= 0.2 && delta <= 10) {
          _sampleSeconds = _sampleSeconds * 0.9 + delta * 0.1;
        }
      }
      _lastTickAt = now;
      // Retry the SMC every 5 s while it is unavailable, so the app recovers by
      // itself once the AppleSMC driver is installed or Macs Fan Control quits.
      if (!snapshot.ok && _ticks % 5 == 0) {
        snapshot = Snapshot.fromJson(api.reconnect(handle));
      }
      // mf_tick samples and reapplies the stored profile, so sensor curves keep
      // tracking the temperature every second.
      final j = api.tick(handle);
      snapshot = Snapshot.fromJson(j);
      _ensureSettings();
      _recordHistory();
      _recordSysMetrics();
      // One hour of history is about 1 MB of JSON; writing it every 30 s keeps
      // disk churn low while still surviving a crash or logoff.
      if (_historyDirty && _ticks % 30 == 0) _saveHistory();
    } catch (error, stack) {
      snapshot = snapshot.copyWith(
        ok: false,
        error: 'Core communication error: $error',
      );
      debugPrint('controller tick failed: $error\n$stack');
    }
    notifyListeners();
  }

  void _recordHistory() {
    for (final t in snapshot.temps) {
      final v = t.value;
      if (v == null || !v.isFinite) continue;
      final list = history.putIfAbsent(t.key, () => <double>[]);
      list.add(v);
      if (list.length > historyCap) list.removeAt(0);
      _historyDirty = true;
    }
    for (final f in snapshot.fans) {
      final rpm = fanRpmHistory.putIfAbsent(f.index, () => <double>[]);
      if (f.actual.isFinite) {
        rpm.add(f.actual);
        if (rpm.length > historyCap) rpm.removeAt(0);
        _historyDirty = true;
      }
      final target = fanTargetHistory.putIfAbsent(f.index, () => <double>[]);
      final t = f.target;
      if (t != null && t.isFinite) {
        target.add(t);
        if (target.length > historyCap) target.removeAt(0);
        _historyDirty = true;
      }
    }
  }

  void _recordSysMetrics() {
    try {
      sysMetrics = SystemMetrics.fromJson(api.sysMetrics(handle));
      _append(cpuLoadHistory, sysMetrics.cpuLoad);
      _append(cpuMhzHistory, sysMetrics.cpuMhz);
      _append(memHistory, sysMetrics.memPercent);
    } catch (error) {
      debugPrint('controller sys metrics failed: $error');
    }
  }

  void _append(List<double> list, double value) {
    if (!value.isFinite) return;
    list.add(value);
    if (list.length > historyCap) list.removeAt(0);
    _historyDirty = true;
  }

  /// Drops every retained graph sample and persists the empty history.
  void clearHistory() {
    history.clear();
    fanRpmHistory.clear();
    fanTargetHistory.clear();
    cpuLoadHistory.clear();
    cpuMhzHistory.clear();
    memHistory.clear();
    _historyDirty = false;
    _saveHistory();
    notifyListeners();
  }

  void _ensureSettings() {
    if (snapshot.fans.isEmpty) return;
    selectedFan = selectedFan.clamp(0, snapshot.fans.length - 1);
    for (final f in snapshot.fans) {
      while (settings.fans.length <= f.index) {
        settings.fans.add(FanSetting());
      }
      final s = settings.fans[f.index];
      if (f.controllable) s.rpm = _clamp(s.rpm, f);
      if (s.maxTemp <= s.startTemp) s.maxTemp = s.startTemp + 1;
    }
  }

  double _clamp(double rpm, FanReading f) {
    final lo = f.minRpm > 0 ? f.minRpm : 800.0;
    final hi = f.maxRpm > lo ? f.maxRpm : lo;
    return rpm.clamp(lo, hi).toDouble();
  }

  FanSetting? fanSetting(int index) {
    if (index < 0 || index >= snapshot.fans.length) return null;
    final hardwareIndex = snapshot.fans[index].index;
    if (hardwareIndex >= settings.fans.length) return null;
    return settings.fans[hardwareIndex];
  }

  FanReading? fanReading(int index) {
    if (index < 0 || index >= snapshot.fans.length) return null;
    return snapshot.fans[index];
  }

  double? tempValue(String key) {
    for (final t in snapshot.temps) {
      if (t.key == key) return t.value;
    }
    return null;
  }

  void selectFan(int index) {
    selectedFan = index;
    notifyListeners();
  }

  void updateFan(int index, void Function(FanSetting setting) mutate) {
    if (_exiting) return;
    final setting = fanSetting(index);
    if (setting == null) return;
    mutate(setting);
    setting.profile = FanProfile.custom.id;
    final reading = fanReading(index);
    if (reading != null && reading.controllable) {
      setting.rpm = _clamp(setting.rpm, reading);
    }
    _scheduleApply();
    notifyListeners();
  }

  String? profileUnavailableReason(int index, FanProfile profile) {
    if (profile != FanProfile.automatic &&
        profile != FanProfile.custom &&
        fanReading(index)?.controllable != true) {
      return 'Manual control is unavailable: the fan or its SMC speed limits could not be verified.';
    }
    final sensor = profile.requiredSensor;
    if (sensor != null) {
      final value = tempValue(sensor);
      if (value == null || !value.isFinite || value < 0 || value > 110) {
        return '${profile.label} is unavailable: required sensor $sensor has no valid reading. Try again when the sensor is available.';
      }
    }
    return null;
  }

  void applyProfile(int index, FanProfile profile) {
    if (_exiting) return;
    final setting = fanSetting(index);
    if (setting == null) return;
    final reason = profileUnavailableReason(index, profile);
    if (reason != null) {
      actionError = reason;
      notifyListeners();
      return;
    }
    final reading = fanReading(index);

    switch (profile) {
      case FanProfile.automatic:
        setting.mode = ControlMode.automatic;
      case FanProfile.quiet:
        setting.mode = ControlMode.sensor;
        setting.sensor = profile.requiredSensor!;
        setting.startTemp = 65;
        setting.maxTemp = 90;
      case FanProfile.balanced:
        setting.mode = ControlMode.sensor;
        setting.sensor = profile.requiredSensor!;
        setting.startTemp = 55;
        setting.maxTemp = 85;
      case FanProfile.gaming:
        setting.mode = ControlMode.sensor;
        setting.sensor = profile.requiredSensor!;
        setting.startTemp = 65;
        setting.maxTemp = 85;
      case FanProfile.max:
        setting.mode = ControlMode.constant;
        if (reading != null) setting.rpm = reading.maxRpm;
      case FanProfile.custom:
        break;
    }

    setting.profile = profile.id;
    if (reading != null && reading.controllable) {
      setting.rpm = _clamp(setting.rpm, reading);
    }
    _scheduleApply();
    notifyListeners();
  }

  void setRpm(int index, double rpm) {
    updateFan(index, (s) => s.rpm = rpm);
  }

  void setMode(int index, ControlMode mode) {
    if (mode != ControlMode.automatic &&
        fanReading(index)?.controllable != true) {
      actionError = 'Manual control is unavailable: the fan or its SMC speed limits could not be verified.';
      notifyListeners();
      return;
    }
    updateFan(index, (s) => s.mode = mode);
  }

  void setSensor(int index, String key) {
    updateFan(index, (s) => s.sensor = key);
  }

  void setTemperatures(int index, {double? start, double? max}) {
    updateFan(index, (s) {
      if (start != null) s.startTemp = start;
      if (max != null) s.maxTemp = max;
      if (s.maxTemp <= s.startTemp) s.maxTemp = s.startTemp + 1;
    });
  }

  void _scheduleApply() {
    applying = true;
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 220), _apply);
  }

  void _apply() {
    try {
      final result = api.apply(handle, settings.toJson());
      if (result['ok'] == true) {
        actionError = null;
        savedAt = DateTime.now();
        snapshot = Snapshot.fromJson(api.sample(handle));
      } else {
        actionError = result['error']?.toString() ?? 'failed to apply settings';
      }
    } catch (error, stack) {
      actionError = 'Core communication error: $error';
      debugPrint('controller apply failed: $error\n$stack');
    } finally {
      applying = false;
      notifyListeners();
    }
  }

  void restoreAutomatic() {
    if (_exiting) return;
    _debounce?.cancel();
    applying = false;
    for (final f in settings.fans) {
      f.mode = ControlMode.automatic;
      f.profile = FanProfile.automatic.id;
    }
    try {
      final result = api.restoreAuto(handle);
      if (result['ok'] == true) {
        actionError = null;
        savedAt = DateTime.now();
        snapshot = Snapshot.fromJson(api.sample(handle));
      } else {
        actionError =
            result['error']?.toString() ??
            'Failed to restore automatic fan control';
      }
    } catch (error, stack) {
      actionError = 'Core communication error: $error';
      debugPrint('controller restore automatic failed: $error\n$stack');
    }
    notifyListeners();
  }

  void reconnect() {
    if (_exiting) return;
    try {
      snapshot = Snapshot.fromJson(api.reconnect(handle));
      _ensureSettings();
    } catch (error, stack) {
      actionError = 'Core communication error: $error';
      debugPrint('controller reconnect failed: $error\n$stack');
    }
    notifyListeners();
  }

  bool prepareExit() {
    if (_exiting) return true;
    // Keep the saved profile, but do not quit until restoration is confirmed.
    try {
      final result = api.suspend(handle);
      if (result['ok'] != true) {
        actionError =
            result['error']?.toString() ??
            'Failed to restore automatic fan control';
        notifyListeners();
        return false;
      }
    } catch (e) {
      actionError = 'Failed to restore automatic fan control: $e';
      notifyListeners();
      return false;
    }
    _timer?.cancel();
    _debounce?.cancel();
    _exiting = true;
    if (_historyDirty) _saveHistory();
    return true;
  }

  @override
  void dispose() {
    _timer?.cancel();
    _debounce?.cancel();
    if (_historyDirty) _saveHistory();
    try {
      api.destroy(handle);
    } catch (_) {}
    super.dispose();
  }
}
