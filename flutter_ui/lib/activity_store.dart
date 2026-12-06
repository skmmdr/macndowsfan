import 'dart:convert';
import 'dart:io';

/// Persisted graph history so sparklines, statistics and full-history views
/// survive restarts.
///
/// UI-only state that lives beside the other app files in
/// `%APPDATA%\MacndowsFan\activity.json`. All IO is best-effort: a missing or
/// corrupt file simply means an empty history. Files written by older versions
/// with fewer samples load unchanged.
class ActivityStore {
  ActivityStore({
    required this.history,
    required this.fanRpmHistory,
    required this.fanTargetHistory,
    required this.cpuLoadHistory,
    required this.cpuMhzHistory,
    required this.memHistory,
  });

  /// Retained samples per series. At the normal 1 s cadence this is one hour.
  static const int maxSamples = 3600;

  /// Overrides the directory that holds `activity.json`.
  ///
  /// The app leaves this null and uses `%APPDATA%\MacndowsFan`. Tests point it
  /// at a temporary directory so they never touch real user history.
  static String? storageDirectoryOverride;

  final Map<String, List<double>> history;
  final Map<int, List<double>> fanRpmHistory;
  final Map<int, List<double>> fanTargetHistory;
  final List<double> cpuLoadHistory;
  final List<double> cpuMhzHistory;
  final List<double> memHistory;

  static File? _file() {
    final override = storageDirectoryOverride;
    if (override != null && override.isNotEmpty) {
      return File('$override\\activity.json');
    }
    final appData = Platform.environment['APPDATA'];
    if (appData == null || appData.isEmpty) return null;
    return File('$appData\\MacndowsFan\\activity.json');
  }

  static ActivityStore load() {
    try {
      final file = _file();
      if (file == null || !file.existsSync()) return ActivityStore.empty();
      final decoded = jsonDecode(file.readAsStringSync());
      if (decoded is! Map) return ActivityStore.empty();

      List<double> toList(Object? value) {
        if (value is! List) return <double>[];
        final out = <double>[];
        for (final e in value) {
          if (e is num && e.isFinite) out.add(e.toDouble());
        }
        if (out.length > maxSamples) {
          out.removeRange(0, out.length - maxSamples);
        }
        return out;
      }

      final history = <String, List<double>>{};
      final rawHistory = decoded['history'];
      if (rawHistory is Map) {
        for (final entry in rawHistory.entries) {
          final key = entry.key?.toString();
          if (key == null || key.isEmpty) continue;
          final list = toList(entry.value);
          if (list.isNotEmpty) history[key] = list;
        }
      }

      Map<int, List<double>> toIntMap(Object? value) {
        final out = <int, List<double>>{};
        if (value is! Map) return out;
        for (final entry in value.entries) {
          final index = int.tryParse(entry.key?.toString() ?? '');
          if (index == null) continue;
          final list = toList(entry.value);
          if (list.isNotEmpty) out[index] = list;
        }
        return out;
      }

      return ActivityStore(
        history: history,
        fanRpmHistory: toIntMap(decoded['fanRpmHistory']),
        fanTargetHistory: toIntMap(decoded['fanTargetHistory']),
        cpuLoadHistory: toList(decoded['cpuLoadHistory']),
        cpuMhzHistory: toList(decoded['cpuMhzHistory']),
        memHistory: toList(decoded['memHistory']),
      );
    } catch (_) {
      return ActivityStore.empty();
    }
  }

  static ActivityStore empty() => ActivityStore(
    history: <String, List<double>>{},
    fanRpmHistory: <int, List<double>>{},
    fanTargetHistory: <int, List<double>>{},
    cpuLoadHistory: <double>[],
    cpuMhzHistory: <double>[],
    memHistory: <double>[],
  );

  void save() {
    try {
      final file = _file();
      if (file == null) return;
      file.parent.createSync(recursive: true);
      final data = <String, dynamic>{
        'history': history,
        'fanRpmHistory': {
          for (final e in fanRpmHistory.entries) '${e.key}': e.value,
        },
        'fanTargetHistory': {
          for (final e in fanTargetHistory.entries) '${e.key}': e.value,
        },
        'cpuLoadHistory': cpuLoadHistory,
        'cpuMhzHistory': cpuMhzHistory,
        'memHistory': memHistory,
      };
      file.writeAsStringSync(jsonEncode(data), flush: true);
    } catch (_) {
      // Activity history must never break the app.
    }
  }
}
