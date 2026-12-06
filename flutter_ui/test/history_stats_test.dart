import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:macndowsfan/history_stats.dart';

void main() {
  group('SeriesStats', () {
    test('computes min, max, average, deviation and slope', () {
      final stats = SeriesStats.of(const [10, 12, 14])!;
      expect(stats.count, 3);
      expect(stats.first, 10);
      expect(stats.last, 14);
      expect(stats.min, 10);
      expect(stats.max, 14);
      expect(stats.avg, 12);
      expect(stats.stdDev, closeTo(math.sqrt(8 / 3), 1e-9));
      expect(stats.slopePerSample, closeTo(2, 1e-9));
      expect(stats.perMinute, closeTo(120, 1e-9));
      expect(stats.range, 4);
      expect(stats.peakIndex, 2);
      expect(stats.peakAgeSeconds, 0);
      expect(stats.spanSeconds, 2);
    });

    test('windows recent samples and converts the slope per minute', () {
      final values = [for (var i = 1; i <= 100; i++) i.toDouble()];
      final stats = SeriesStats.of(values, window: 10, sampleSeconds: 2)!;
      expect(stats.count, 10);
      expect(stats.min, 91);
      expect(stats.max, 100);
      expect(stats.avg, 95.5);
      expect(stats.slopePerSample, closeTo(1, 1e-9));
      expect(stats.perMinute, closeTo(30, 1e-9));
      expect(stats.spanSeconds, 18);
      expect(stats.peakIndex, 9);
    });

    test('ignores non-finite samples', () {
      final stats = SeriesStats.of(const [
        double.nan,
        4,
        double.infinity,
        6,
      ], sampleSeconds: 1)!;
      expect(stats.count, 2);
      expect(stats.min, 4);
      expect(stats.max, 6);
      expect(stats.avg, 5);
    });

    test('returns null when no finite samples exist', () {
      expect(SeriesStats.of(const []), isNull);
      expect(SeriesStats.of(const [double.nan, double.infinity]), isNull);
    });
  });

  group('formatting', () {
    test('formats spans for seconds, minutes and hours', () {
      expect(formatSpanSeconds(0), '0s');
      expect(formatSpanSeconds(59), '59s');
      expect(formatSpanSeconds(60), '1m');
      expect(formatSpanSeconds(65), '1m 05s');
      expect(formatSpanSeconds(3600), '1h');
      expect(formatSpanSeconds(3900), '1h 05m');
    });

    test('formats uptime clocks', () {
      const duration = Duration(hours: 1, minutes: 2, seconds: 3);
      expect(formatUptime(duration), '01:02:03');
      expect(formatUptimeShort(duration), '1:02');
      expect(
        formatUptimeShort(const Duration(minutes: 12, seconds: 8)),
        '12:08',
      );
    });

    test('formats sample ages and counts', () {
      expect(formatAge(0), '-00:00');
      expect(formatAge(65), '-01:05');
      expect(formatAge(3660), '-1h 01m');
      expect(formatSampleCount(999), '999');
      expect(formatSampleCount(12345), '12.3k');
    });

    test('formats values with unit-aware precision', () {
      expect(formatValue(61.24, '°C'), '61.2°C');
      expect(formatValue(1250.4, 'RPM'), '1250RPM');
      expect(formatValue(12.6, '%'), '13%');
      expect(formatSignedValue(1.25, '°C'), '+1.3 °C');
      expect(formatSignedValue(-1.25, '°C'), '-1.3 °C');
      expect(formatSignedValue(61.2, '°C', compact: true), '+61.2°');
    });
  });
}
