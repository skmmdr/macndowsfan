import 'dart:math' as math;

/// Summary statistics for one recorded graph series.
///
/// The values are ordered oldest to newest. [window] keeps the calculation to
/// the most recent samples so dashboard cards can show a responsive trend
/// without scanning an hour of history on every tick.
class SeriesStats {
  const SeriesStats({
    required this.count,
    required this.first,
    required this.last,
    required this.min,
    required this.max,
    required this.avg,
    required this.stdDev,
    required this.slopePerSample,
    required this.peakIndex,
    required this.sampleSeconds,
  });

  final int count;
  final double first;
  final double last;
  final double min;
  final double max;
  final double avg;
  final double stdDev;
  final double slopePerSample;
  final int peakIndex;
  final double sampleSeconds;

  bool get isEmpty => count == 0;
  double get range => max - min;

  /// Least-squares slope converted to change per minute.
  double get perMinute {
    if (sampleSeconds <= 0) return slopePerSample;
    return slopePerSample * (60 / sampleSeconds);
  }

  double get spanSeconds => count > 1 ? (count - 1) * sampleSeconds : 0;
  double get peakAgeSeconds => (count - 1 - peakIndex) * sampleSeconds;

  /// Statistics for the last [window] finite values of [values].
  static SeriesStats? of(
    List<double> values, {
    int window = 0,
    double sampleSeconds = 1,
  }) {
    if (values.isEmpty) return null;
    final start = window > 0 && values.length > window
        ? values.length - window
        : 0;
    final data = <double>[];
    for (var i = start; i < values.length; i++) {
      final value = values[i];
      if (value.isFinite) data.add(value);
    }
    if (data.isEmpty) return null;

    var sum = 0.0;
    var minValue = double.infinity;
    var maxValue = double.negativeInfinity;
    var peakIndex = 0;
    for (var i = 0; i < data.length; i++) {
      final value = data[i];
      sum += value;
      if (value < minValue) minValue = value;
      if (value > maxValue) {
        maxValue = value;
        peakIndex = i;
      }
    }
    final avg = sum / data.length;

    var variance = 0.0;
    for (final value in data) {
      final delta = value - avg;
      variance += delta * delta;
    }
    variance /= data.length;

    final meanX = (data.length - 1) / 2;
    var covariance = 0.0;
    var xVariance = 0.0;
    for (var i = 0; i < data.length; i++) {
      final dx = i - meanX;
      covariance += dx * (data[i] - avg);
      xVariance += dx * dx;
    }
    final slope = xVariance <= 0 ? 0.0 : covariance / xVariance;

    return SeriesStats(
      count: data.length,
      first: data.first,
      last: data.last,
      min: minValue,
      max: maxValue,
      avg: avg,
      stdDev: math.sqrt(variance),
      slopePerSample: slope,
      peakIndex: peakIndex,
      sampleSeconds: sampleSeconds > 0 ? sampleSeconds : 1,
    );
  }
}

int decimalsForUnit(String unit) => switch (unit) {
  'MHz' || 'RPM' || '%' => 0,
  '°C' => 1,
  _ => 1,
};

String formatValue(double value, String unit) {
  if (!value.isFinite) return '—';
  return '${value.toStringAsFixed(decimalsForUnit(unit))}$unit';
}

String formatSignedValue(double value, String unit, {bool compact = false}) {
  if (!value.isFinite) return '—';
  final sign = value > 0 ? '+' : '';
  if (compact) {
    return '$sign${value.toStringAsFixed(decimalsForUnit(unit))}°';
  }
  return '$sign${value.toStringAsFixed(decimalsForUnit(unit))} $unit';
}

/// Short human duration for ranges such as `-5m 20s` or `1h 04m`.
String formatSpanSeconds(double seconds) {
  if (!seconds.isFinite || seconds <= 0) return '0s';
  final total = seconds.round();
  if (total >= 3600) {
    final hours = total ~/ 3600;
    final minutes = (total % 3600) ~/ 60;
    return minutes == 0
        ? '${hours}h'
        : '${hours}h ${minutes.toString().padLeft(2, '0')}m';
  }
  if (total >= 60) {
    final minutes = total ~/ 60;
    final rest = total % 60;
    return rest == 0
        ? '${minutes}m'
        : '${minutes}m ${rest.toString().padLeft(2, '0')}s';
  }
  return '${total}s';
}

/// Clock style `HH:MM:SS` for the session uptime.
String formatUptime(Duration duration) {
  final seconds = math.max(0, duration.inSeconds);
  final hours = seconds ~/ 3600;
  final minutes = (seconds % 3600) ~/ 60;
  final rest = seconds % 60;
  return '${hours.toString().padLeft(2, '0')}:'
      '${minutes.toString().padLeft(2, '0')}:'
      '${rest.toString().padLeft(2, '0')}';
}

/// Compact `1h 04m` / `12m 08s` for tightly spaced labels.
String formatUptimeShort(Duration duration) {
  final seconds = math.max(0, duration.inSeconds);
  final hours = seconds ~/ 3600;
  final minutes = (seconds % 3600) ~/ 60;
  final rest = seconds % 60;
  if (hours > 0) {
    return '$hours:${minutes.toString().padLeft(2, '0')}';
  }
  return '${minutes.toString().padLeft(2, '0')}:'
      '${rest.toString().padLeft(2, '0')}';
}

/// `-02:12` style age used by the interactive chart readout.
String formatAge(double seconds) {
  final total = math.max(0, seconds.round());
  final minutes = total ~/ 60;
  final rest = total % 60;
  if (minutes >= 60) {
    final hours = minutes ~/ 60;
    return '-${hours}h ${(minutes % 60).toString().padLeft(2, '0')}m';
  }
  return '-${minutes.toString().padLeft(2, '0')}:'
      '${rest.toString().padLeft(2, '0')}';
}

String formatSampleCount(int samples) {
  if (samples >= 10000) return '${(samples / 1000).toStringAsFixed(1)}k';
  return '$samples';
}
