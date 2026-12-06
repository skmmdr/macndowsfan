import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../history_stats.dart';
import '../theme.dart';
import 'activity_chart.dart';

class _RangeOption {
  const _RangeOption(this.label, this.samples);

  final String label;
  final int samples;
}

const _ranges = <_RangeOption>[
  _RangeOption('1m', 60),
  _RangeOption('5m', 300),
  _RangeOption('15m', 900),
  _RangeOption('1h', 3600),
  _RangeOption('All', 0),
];

/// Opens the interactive full-history view for one or more graph series.
Future<void> showHistoryDialog(
  BuildContext context, {
  required String title,
  String? subtitle,
  required List<HistorySeries> series,
  required String unit,
  double sampleSeconds = 1,
}) {
  return showDialog<void>(
    context: context,
    barrierColor: Colors.black.withValues(alpha: 0.62),
    builder: (_) => _HistoryDialog(
      title: title,
      subtitle: subtitle,
      series: series,
      unit: unit,
      sampleSeconds: sampleSeconds,
    ),
  );
}

class _HistoryDialog extends StatefulWidget {
  const _HistoryDialog({
    required this.title,
    required this.subtitle,
    required this.series,
    required this.unit,
    required this.sampleSeconds,
  });

  final String title;
  final String? subtitle;
  final List<HistorySeries> series;
  final String unit;
  final double sampleSeconds;

  @override
  State<_HistoryDialog> createState() => _HistoryDialogState();
}

class _HistoryDialogState extends State<_HistoryDialog> {
  _RangeOption _range = _ranges.last;

  int get _maxSamples => widget.series.fold(
    0,
    (value, series) => math.max(value, series.data.length),
  );

  List<HistorySeries> _visibleSeries() {
    final limit = _range.samples == 0
        ? _maxSamples
        : math.min(_range.samples, _maxSamples);
    return [for (final series in widget.series) series.windowed(limit)];
  }

  HistorySeries? _primarySeries(List<HistorySeries> visible) {
    for (final series in visible) {
      if (series.data.isNotEmpty && !series.dashed) return series;
    }
    for (final series in visible) {
      if (series.data.isNotEmpty) return series;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.sizeOf(context);
    final visible = _visibleSeries();
    final primary = _primarySeries(visible);
    final stats = primary == null
        ? null
        : SeriesStats.of(primary.data, sampleSeconds: widget.sampleSeconds);
    final accent = primary?.color ?? AppColors.accent;

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.all(20),
      child: SizedBox(
        width: math.min(800, screen.width - 40),
        height: math.min(640, screen.height - 40),
        child: Container(
          decoration: BoxDecoration(
            color: AppColors.card,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AppColors.border),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.4),
                blurRadius: 32,
                offset: const Offset(0, 14),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _header(accent),
              const Divider(height: 1, color: AppColors.border),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _rangeRow(),
                      const SizedBox(height: 12),
                      if (widget.series.length > 1 && _maxSamples > 0) ...[
                        _legend(),
                        const SizedBox(height: 8),
                      ],
                      HistoryChart(
                        series: visible,
                        unit: widget.unit,
                        height: 292,
                        sampleSeconds: widget.sampleSeconds,
                      ),
                      const SizedBox(height: 14),
                      if (stats == null)
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 18,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.03),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: AppColors.border),
                          ),
                          child: const Text(
                            'No history recorded yet. Leave the dashboard open for a few seconds and try again.',
                            style: TextStyle(
                              fontSize: 11.5,
                              color: AppColors.muted,
                              height: 1.4,
                            ),
                          ),
                        )
                      else ...[
                        _statsRow(stats, accent),
                        const SizedBox(height: 10),
                        _detailsRow(stats),
                      ],
                    ],
                  ),
                ),
              ),
              const Divider(height: 1, color: AppColors.border),
              _footer(context, visible, stats),
            ],
          ),
        ),
      ),
    );
  }

  Widget _header(Color accent) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 10, 14),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: accent.withValues(alpha: 0.25)),
            ),
            child: Icon(Icons.show_chart_rounded, size: 21, color: accent),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 16.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.2,
                  ),
                ),
                if (widget.subtitle != null)
                  Text(
                    widget.subtitle!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 10.5,
                      color: AppColors.muted,
                    ),
                  ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Close',
            onPressed: () => Navigator.of(context).pop(),
            icon: const Icon(Icons.close_rounded, size: 18),
            visualDensity: VisualDensity.compact,
          ),
        ],
      ),
    );
  }

  Widget _rangeRow() {
    final span = _maxSamples * widget.sampleSeconds;
    return Row(
      children: [
        const Text(
          'RANGE',
          style: TextStyle(
            fontSize: 8.5,
            letterSpacing: 1.4,
            fontWeight: FontWeight.w800,
            color: AppColors.muted,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Wrap(
            spacing: 5,
            runSpacing: 5,
            children: [
              for (final range in _ranges)
                _RangeChip(
                  label: range.label,
                  selected: range == _range,
                  enabled:
                      range.samples == 0 ||
                      range.samples <= _maxSamples ||
                      range == _range,
                  onTap: () => setState(() => _range = range),
                ),
            ],
          ),
        ),
        const SizedBox(width: 10),
        Text(
          'retained ${formatSpanSeconds(span)}',
          style: const TextStyle(fontSize: 9.5, color: AppColors.muted),
        ),
      ],
    );
  }

  Widget _legend() {
    return Wrap(
      spacing: 14,
      runSpacing: 4,
      children: [
        for (final series in widget.series)
          if (series.data.isNotEmpty)
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 14,
                  height: series.dashed ? 2 : 3,
                  decoration: BoxDecoration(
                    color: series.color.withValues(
                      alpha: series.dashed ? 0.55 : 0.95,
                    ),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(width: 5),
                Text(
                  series.label,
                  style: TextStyle(
                    fontSize: 9.5,
                    color: series.color.withValues(alpha: 0.9),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
      ],
    );
  }

  Widget _statsRow(SeriesStats stats, Color accent) {
    return Row(
      children: [
        Expanded(
          child: _StatBox(
            label: 'LAST',
            value: formatValue(stats.last, widget.unit),
            color: accent,
          ),
        ),
        const SizedBox(width: 7),
        Expanded(
          child: _StatBox(
            label: 'MIN',
            value: formatValue(stats.min, widget.unit),
            color: AppColors.cyan,
          ),
        ),
        const SizedBox(width: 7),
        Expanded(
          child: _StatBox(
            label: 'AVG',
            value: formatValue(stats.avg, widget.unit),
            color: accent,
          ),
        ),
        const SizedBox(width: 7),
        Expanded(
          child: _StatBox(
            label: 'MAX',
            value: formatValue(stats.max, widget.unit),
            color: AppColors.orange,
          ),
        ),
        const SizedBox(width: 7),
        Expanded(
          child: _StatBox(
            label: 'σ',
            value: formatValue(stats.stdDev, widget.unit),
            color: AppColors.muted,
          ),
        ),
      ],
    );
  }

  Widget _detailsRow(SeriesStats stats) {
    final rising = stats.perMinute > 0.05;
    final falling = stats.perMinute < -0.05;
    final trendColor = rising
        ? AppColors.amber
        : falling
        ? AppColors.green
        : AppColors.muted;
    final trendIcon = rising
        ? Icons.trending_up_rounded
        : falling
        ? Icons.trending_down_rounded
        : Icons.trending_flat_rounded;
    return Wrap(
      spacing: 16,
      runSpacing: 5,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        _Detail(
          icon: Icons.timeline_rounded,
          text:
              '${formatSampleCount(stats.count)} samples · ${formatSpanSeconds(stats.spanSeconds)}',
        ),
        _Detail(
          icon: Icons.flag_outlined,
          text:
              'peak ${formatValue(stats.max, widget.unit)} at ${formatAge(stats.peakAgeSeconds)}',
        ),
        _Detail(
          icon: trendIcon,
          text: formatSignedValue(stats.perMinute, '${widget.unit}/min'),
          color: trendColor,
        ),
        _Detail(
          icon: Icons.straighten_rounded,
          text: 'range ${formatValue(stats.range, widget.unit)}',
        ),
      ],
    );
  }

  Widget _footer(
    BuildContext context,
    List<HistorySeries> visible,
    SeriesStats? stats,
  ) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 14),
      child: Row(
        children: [
          TextButton.icon(
            onPressed: stats == null ? null : () => _export(context, visible),
            icon: const Icon(Icons.download_rounded, size: 16),
            label: const Text('Export CSV'),
          ),
          const SizedBox(width: 6),
          const Text(
            'CSV keeps the selected range',
            style: TextStyle(fontSize: 9.5, color: AppColors.muted),
          ),
          const Spacer(),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  void _export(BuildContext context, List<HistorySeries> visible) {
    try {
      final appData = Platform.environment['APPDATA'];
      if (appData == null || appData.isEmpty) {
        throw const FileSystemException('APPDATA is not available');
      }
      final directory = Directory('$appData\\MacndowsFan\\exports')
        ..createSync(recursive: true);
      final now = DateTime.now();
      final stamp =
          '${now.year}${now.month.toString().padLeft(2, '0')}'
          '${now.day.toString().padLeft(2, '0')}-'
          '${now.hour.toString().padLeft(2, '0')}'
          '${now.minute.toString().padLeft(2, '0')}'
          '${now.second.toString().padLeft(2, '0')}';
      final safeTitle = widget.title
          .replaceAll(RegExp(r'[^A-Za-z0-9 _-]+'), '')
          .trim()
          .replaceAll(RegExp(r'\s+'), '_');
      final file = File(
        '${directory.path}\\${safeTitle.isEmpty ? 'history' : safeTitle}_$stamp.csv',
      );
      final buffer = StringBuffer('seconds_ago,series,value,unit\r\n');
      for (final series in visible) {
        for (var i = 0; i < series.data.length; i++) {
          final age = (series.data.length - 1 - i) * widget.sampleSeconds;
          final label = series.label.replaceAll('"', '""');
          buffer.write(
            '${age.toStringAsFixed(1)},"$label",${series.data[i]},'
            '${widget.unit}\r\n',
          );
        }
      }
      file.writeAsStringSync(buffer.toString(), flush: true);
      Process.run('explorer.exe', ['/select,${file.path}']);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Exported ${file.path}'),
            duration: const Duration(seconds: 4),
          ),
        );
      }
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Could not export CSV: $error'),
            backgroundColor: AppColors.red.withValues(alpha: 0.2),
          ),
        );
      }
    }
  }
}

class _RangeChip extends StatelessWidget {
  const _RangeChip({
    required this.label,
    required this.selected,
    required this.enabled,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected
        ? AppColors.accent
        : enabled
        ? AppColors.muted
        : AppColors.muted.withValues(alpha: 0.38);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: enabled ? onTap : null,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
          decoration: BoxDecoration(
            color: selected
                ? AppColors.accent.withValues(alpha: 0.14)
                : Colors.white.withValues(alpha: 0.035),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: selected
                  ? AppColors.accent.withValues(alpha: 0.5)
                  : AppColors.border,
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 9.5,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              color: color,
            ),
          ),
        ),
      ),
    );
  }
}

class _StatBox extends StatelessWidget {
  const _StatBox({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.03),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 8,
              letterSpacing: 1.2,
              fontWeight: FontWeight.w800,
              color: AppColors.muted,
            ),
          ),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: TextStyle(
                fontSize: 15.5,
                fontWeight: FontWeight.w800,
                color: color,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Detail extends StatelessWidget {
  const _Detail({
    required this.icon,
    required this.text,
    this.color = AppColors.muted,
  });

  final IconData icon;
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 12, color: color),
        const SizedBox(width: 4),
        Text(text, style: TextStyle(fontSize: 9.5, color: color)),
      ],
    );
  }
}
