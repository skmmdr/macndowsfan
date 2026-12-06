import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../controller.dart';
import '../history_stats.dart';
import '../models.dart';
import '../theme.dart';
import 'activity_chart.dart';

/// Opens the live session statistics overview.
Future<void> showSessionStatsDialog(
  BuildContext context,
  MonitorController controller,
) {
  return showDialog<void>(
    context: context,
    barrierColor: Colors.black.withValues(alpha: 0.62),
    builder: (_) => _SessionStatsDialog(controller: controller),
  );
}

class _SessionStatsDialog extends StatelessWidget {
  const _SessionStatsDialog({required this.controller});

  final MonitorController controller;

  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.sizeOf(context);
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.all(20),
      child: SizedBox(
        width: math.min(860, screen.width - 40),
        height: math.min(670, screen.height - 40),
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
          child: DefaultTabController(
            length: 3,
            child: AnimatedBuilder(
              animation: controller,
              builder: (context, _) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _header(context),
                    _summary(),
                    const Divider(height: 1, color: AppColors.border),
                    const TabBar(
                      labelColor: AppColors.accent,
                      unselectedLabelColor: AppColors.muted,
                      indicatorColor: AppColors.accent,
                      dividerColor: AppColors.border,
                      labelStyle: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                      ),
                      tabs: [
                        Tab(text: 'Temperatures'),
                        Tab(text: 'Fans'),
                        Tab(text: 'System'),
                      ],
                    ),
                    Expanded(
                      child: TabBarView(
                        children: [_temperatures(), _fans(), _system()],
                      ),
                    ),
                    const Divider(height: 1, color: AppColors.border),
                    _footer(context),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _header(BuildContext context) {
    final started = controller.startedAt;
    final start =
        '${started.hour.toString().padLeft(2, '0')}:'
        '${started.minute.toString().padLeft(2, '0')}';
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 10, 14),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: AppColors.accent.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: AppColors.accent.withValues(alpha: 0.25),
              ),
            ),
            child: const Icon(
              Icons.query_stats_rounded,
              size: 21,
              color: AppColors.accent,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Session statistics',
                  style: TextStyle(
                    fontSize: 16.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.2,
                  ),
                ),
                Text(
                  'Started $start · up ${formatUptime(controller.uptime)} · '
                  '${formatSpanSeconds(controller.retainedSeconds)} retained',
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

  Widget _summary() {
    final peak = controller.peakTemperature;
    final fanIndex = controller.selectedFan
        .clamp(0, math.max(0, controller.snapshot.fans.length - 1))
        .toInt();
    final fan = controller.snapshot.fans.isEmpty
        ? null
        : controller.snapshot.fans[fanIndex];
    final fanStats = fan == null
        ? null
        : SeriesStats.of(
            controller.fanRpmHistory[fan.index] ?? const [],
            window: 600,
            sampleSeconds: controller.sampleSeconds,
          );
    final cpuStats = SeriesStats.of(
      controller.cpuLoadHistory,
      window: 600,
      sampleSeconds: controller.sampleSeconds,
    );
    final peakColor = tempColor(peak?.value);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
      child: Row(
        children: [
          Expanded(
            child: _SummaryTile(
              icon: Icons.local_fire_department_rounded,
              label: 'PEAK TEMP',
              value: peak?.value?.toStringAsFixed(1) ?? '—',
              unit: '°C',
              caption: peak?.label ?? 'no sensors',
              color: peakColor,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _SummaryTile(
              icon: Icons.air_rounded,
              label: 'AVG FAN',
              value: fanStats == null ? '—' : fanStats.avg.round().toString(),
              unit: 'RPM',
              caption: fan == null
                  ? 'no fan'
                  : '${fan.name} · ${formatSpanSeconds(fanStats?.spanSeconds ?? 0)}',
              color: AppColors.accent,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _SummaryTile(
              icon: Icons.memory_rounded,
              label: 'AVG CPU',
              value: cpuStats == null ? '—' : cpuStats.avg.round().toString(),
              unit: '%',
              caption: cpuStats == null
                  ? 'no samples'
                  : 'load · ${formatSpanSeconds(cpuStats.spanSeconds)}',
              color: AppColors.cyan,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _SummaryTile(
              icon: Icons.storage_rounded,
              label: 'HISTORY',
              value: formatSampleCount(controller.retainedSamples),
              unit: 'samples',
              caption: 'up ${formatUptimeShort(controller.uptime)}',
              color: AppColors.accent2,
            ),
          ),
        ],
      ),
    );
  }

  Widget _temperatures() {
    final rows = <({TempReading reading, SeriesStats? stats})>[];
    for (final reading in controller.snapshot.temps) {
      final stats = SeriesStats.of(
        controller.history[reading.key] ?? const [],
        sampleSeconds: controller.sampleSeconds,
      );
      if (stats == null && reading.value == null) continue;
      rows.add((reading: reading, stats: stats));
    }
    rows.sort((a, b) {
      final aMax = a.stats?.max ?? a.reading.value ?? -1;
      final bMax = b.stats?.max ?? b.reading.value ?? -1;
      return bMax.compareTo(aMax);
    });

    if (rows.isEmpty) {
      return const _EmptyTab(
        icon: Icons.thermostat_rounded,
        text: 'No temperature readings recorded yet.',
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 12),
      itemCount: rows.length + 1,
      itemBuilder: (context, index) {
        if (index == 0) {
          return const _StatsHeader();
        }
        final row = rows[index - 1];
        final stats = row.stats;
        final trend = SeriesStats.of(
          controller.history[row.reading.key] ?? const [],
          window: 120,
          sampleSeconds: controller.sampleSeconds,
        );
        return Container(
          height: 36,
          decoration: BoxDecoration(
            border: Border(
              top: BorderSide(color: AppColors.border.withValues(alpha: 0.55)),
            ),
          ),
          child: Row(
            children: [
              Expanded(
                flex: 4,
                child: Row(
                  children: [
                    Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: tempColor(row.reading.value),
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 7),
                    Flexible(
                      child: Text(
                        row.reading.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      row.reading.key,
                      style: monoStyle(size: 8, color: AppColors.muted),
                    ),
                  ],
                ),
              ),
              _NumberCell(
                row.reading.value?.toStringAsFixed(1) ?? '—',
                color: tempColor(row.reading.value),
              ),
              _NumberCell(_fmt(stats?.min)),
              _NumberCell(_fmt(stats?.avg)),
              _NumberCell(_fmt(stats?.max)),
              Expanded(
                flex: 2,
                child: _TrendCell(stats: trend, unit: '°C', risingIsHot: true),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _fans() {
    final fans = controller.snapshot.fans;
    if (fans.isEmpty) {
      return const _EmptyTab(
        icon: Icons.air_rounded,
        text: 'No fans detected.',
      );
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
      children: [
        for (final fan in fans) ...[_fanCard(fan), const SizedBox(height: 10)],
      ],
    );
  }

  Widget _fanCard(FanReading fan) {
    final rpmStats = SeriesStats.of(
      controller.fanRpmHistory[fan.index] ?? const [],
      sampleSeconds: controller.sampleSeconds,
    );
    final targetStats = SeriesStats.of(
      controller.fanTargetHistory[fan.index] ?? const [],
      sampleSeconds: controller.sampleSeconds,
    );
    final trend = SeriesStats.of(
      controller.fanRpmHistory[fan.index] ?? const [],
      window: 120,
      sampleSeconds: controller.sampleSeconds,
    );
    final accent = switch (fan.forced) {
      true => AppColors.accent,
      false => AppColors.green,
      null => AppColors.amber,
    };
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.025),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(9),
                  border: Border.all(color: accent.withValues(alpha: 0.22)),
                ),
                child: Icon(Icons.air_rounded, size: 15, color: accent),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      fan.name,
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      '${fan.minRpm.round()}–${fan.maxRpm.round()} RPM · '
                      '${switch (fan.forced) {
                        true => 'forced',
                        false => 'automatic',
                        null => 'mode unknown',
                      }}',
                      style: const TextStyle(
                        fontSize: 9.5,
                        color: AppColors.muted,
                      ),
                    ),
                  ],
                ),
              ),
              _TrendCell(
                stats: trend,
                unit: 'RPM',
                risingIsHot: false,
                fixedWidth: 52,
              ),
              const SizedBox(width: 10),
              Text(
                fan.actual.isFinite ? fan.actual.round().toString() : '—',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.5,
                  color: accent,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(width: 3),
              const Text(
                'RPM',
                style: TextStyle(fontSize: 8.5, color: AppColors.muted),
              ),
            ],
          ),
          const SizedBox(height: 9),
          Row(
            children: [
              _FanStat(label: 'MIN', value: _fmt(rpmStats?.min)),
              _FanStat(label: 'AVG', value: _fmt(rpmStats?.avg)),
              _FanStat(label: 'MAX', value: _fmt(rpmStats?.max)),
              _FanStat(
                label: 'TARGET',
                value: _fmt(targetStats?.avg),
                color: AppColors.accent2,
              ),
              _FanStat(
                label: 'SPAN',
                value: rpmStats == null
                    ? '—'
                    : formatSpanSeconds(rpmStats.spanSeconds),
              ),
            ],
          ),
          const SizedBox(height: 7),
          ActivitySparkline(
            history: controller.fanRpmHistory[fan.index] ?? const [],
            color: accent,
            height: 38,
          ),
        ],
      ),
    );
  }

  Widget _system() {
    final m = controller.sysMetrics;
    final cpuLoad = SeriesStats.of(
      controller.cpuLoadHistory,
      sampleSeconds: controller.sampleSeconds,
    );
    final clock = SeriesStats.of(
      controller.cpuMhzHistory,
      sampleSeconds: controller.sampleSeconds,
    );
    final memory = SeriesStats.of(
      controller.memHistory,
      sampleSeconds: controller.sampleSeconds,
    );
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
      children: [
        _SystemCard(
          icon: Icons.speed_rounded,
          title: 'CPU load',
          value: m.cpuCount > 0 ? m.cpuLoad.toStringAsFixed(0) : '—',
          unit: '%',
          caption: m.cpuCount > 0
              ? '${m.cpuCount} logical cores'
              : 'unavailable',
          history: controller.cpuLoadHistory,
          stats: cpuLoad,
          color: AppColors.cyan,
        ),
        const SizedBox(height: 10),
        _SystemCard(
          icon: Icons.bolt_rounded,
          title: 'CPU clock',
          value: m.cpuMhz > 0 ? m.cpuMhz.toStringAsFixed(0) : '—',
          unit: 'MHz',
          caption: m.cpuMhz > 0 ? 'current frequency' : 'unavailable',
          history: controller.cpuMhzHistory,
          stats: clock,
          color: AppColors.accent2,
        ),
        const SizedBox(height: 10),
        _SystemCard(
          icon: Icons.developer_board_rounded,
          title: 'Memory',
          value: m.memTotalMb > 0 ? m.memUsedMb.toStringAsFixed(0) : '—',
          unit: 'MB',
          caption: m.memTotalMb > 0
              ? 'of ${(m.memTotalMb / 1024).toStringAsFixed(1)} GB · '
                    '${m.memPercent.toStringAsFixed(0)}% used'
              : 'unavailable',
          history: controller.memHistory,
          stats: memory,
          color: AppColors.green,
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.025),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            children: [
              _InfoRow(
                label: 'Sample interval',
                value: '${controller.sampleSeconds.toStringAsFixed(2)} s',
              ),
              _InfoRow(
                label: 'Retained history',
                value:
                    '${formatSampleCount(controller.retainedSamples)} samples · '
                    '${formatSpanSeconds(controller.retainedSeconds)}',
              ),
              _InfoRow(
                label: 'History cap',
                value:
                    '${formatSpanSeconds(MonitorController.historyCap * controller.sampleSeconds)} per series',
              ),
              _InfoRow(
                label: 'Session uptime',
                value: formatUptime(controller.uptime),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _footer(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 12),
      child: Row(
        children: [
          TextButton.icon(
            style: TextButton.styleFrom(foregroundColor: AppColors.red),
            onPressed: () => _confirmClear(context),
            icon: const Icon(Icons.delete_outline_rounded, size: 16),
            label: const Text('Clear history'),
          ),
          const SizedBox(width: 8),
          const Text(
            'Graph data stays on this PC',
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

  Future<void> _confirmClear(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Clear activity history?'),
        content: const Text(
          'This removes every recorded temperature, fan and system graph '
          'sample. Statistics restart from now; your fan settings are kept.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.red.withValues(alpha: 0.15),
              foregroundColor: AppColors.red,
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Clear history'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    controller.clearHistory();
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Activity history cleared.')),
      );
    }
  }

  String _fmt(double? value) => value == null ? '—' : value.toStringAsFixed(1);
}

class _SummaryTile extends StatelessWidget {
  const _SummaryTile({
    required this.icon,
    required this.label,
    required this.value,
    required this.unit,
    required this.caption,
    required this.color,
  });

  final IconData icon;
  final String label;
  final String value;
  final String unit;
  final String caption;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(11, 9, 11, 9),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.03),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 12, color: color),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 8,
                    letterSpacing: 0.9,
                    fontWeight: FontWeight.w800,
                    color: AppColors.muted,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 3),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: RichText(
              text: TextSpan(
                children: [
                  TextSpan(
                    text: value,
                    style: TextStyle(
                      fontSize: 17,
                      height: 1,
                      fontWeight: FontWeight.w800,
                      color: color,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  TextSpan(
                    text: ' $unit',
                    style: const TextStyle(
                      fontSize: 8.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.muted,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            caption,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 8.5, color: AppColors.muted),
          ),
        ],
      ),
    );
  }
}

class _StatsHeader extends StatelessWidget {
  const _StatsHeader();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 26,
      padding: const EdgeInsets.only(bottom: 5),
      child: const Row(
        children: [
          Expanded(
            flex: 4,
            child: _HeaderText('SENSOR', align: TextAlign.left),
          ),
          Expanded(flex: 2, child: _HeaderText('NOW')),
          Expanded(flex: 2, child: _HeaderText('MIN')),
          Expanded(flex: 2, child: _HeaderText('AVG')),
          Expanded(flex: 2, child: _HeaderText('MAX')),
          Expanded(flex: 2, child: _HeaderText('TREND')),
        ],
      ),
    );
  }
}

class _HeaderText extends StatelessWidget {
  const _HeaderText(this.text, {this.align = TextAlign.right});

  final String text;
  final TextAlign align;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      textAlign: align,
      style: const TextStyle(
        fontSize: 8,
        letterSpacing: 1,
        fontWeight: FontWeight.w800,
        color: AppColors.muted,
      ),
    );
  }
}

class _NumberCell extends StatelessWidget {
  const _NumberCell(this.text, {this.color = AppColors.text});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      flex: 2,
      child: Text(
        text,
        textAlign: TextAlign.right,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 10,
          color: color,
          fontWeight: FontWeight.w600,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}

class _TrendCell extends StatelessWidget {
  const _TrendCell({
    required this.stats,
    required this.unit,
    required this.risingIsHot,
    this.fixedWidth = 0,
  });

  final SeriesStats? stats;
  final String unit;
  final bool risingIsHot;
  final double fixedWidth;

  @override
  Widget build(BuildContext context) {
    final stats = this.stats;
    if (stats == null || stats.count < 2) {
      return _frame(
        const Text(
          '—',
          textAlign: TextAlign.right,
          style: TextStyle(fontSize: 10, color: AppColors.muted),
        ),
      );
    }
    final trend = stats.perMinute;
    final rising = trend > 0.05;
    final falling = trend < -0.05;
    final color = rising
        ? (risingIsHot ? AppColors.amber : AppColors.accent2)
        : falling
        ? (risingIsHot ? AppColors.green : AppColors.accent2)
        : AppColors.muted;
    final icon = rising
        ? Icons.arrow_upward_rounded
        : falling
        ? Icons.arrow_downward_rounded
        : Icons.remove_rounded;
    final value = trend.abs().toStringAsFixed(
      unit == '°C' || unit == 'RPM' ? 1 : 0,
    );
    return _frame(
      Tooltip(
        message:
            '${formatSignedValue(trend, '$unit/min')} over the last '
            '${formatSpanSeconds(stats.spanSeconds)}',
        child: Row(
          mainAxisAlignment: MainAxisAlignment.end,
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 11, color: color),
            const SizedBox(width: 2),
            Text(
              value,
              style: TextStyle(
                fontSize: 9.5,
                color: color,
                fontWeight: FontWeight.w600,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _frame(Widget child) {
    return SizedBox(
      width: fixedWidth > 0 ? fixedWidth : null,
      child: Align(alignment: Alignment.centerRight, child: child),
    );
  }
}

class _FanStat extends StatelessWidget {
  const _FanStat({
    required this.label,
    required this.value,
    this.color = AppColors.text,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 7.5,
              letterSpacing: 0.8,
              fontWeight: FontWeight.w700,
              color: AppColors.muted,
            ),
          ),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
              color: color,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

class _SystemCard extends StatelessWidget {
  const _SystemCard({
    required this.icon,
    required this.title,
    required this.value,
    required this.unit,
    required this.caption,
    required this.history,
    required this.stats,
    required this.color,
  });

  final IconData icon;
  final String title;
  final String value;
  final String unit;
  final String caption;
  final List<double> history;
  final SeriesStats? stats;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final stats = this.stats;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.025),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 14, color: color),
              const SizedBox(width: 6),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const Spacer(),
              Text(
                value,
                style: TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.3,
                  color: color,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(width: 3),
              Text(
                unit,
                style: const TextStyle(fontSize: 8.5, color: AppColors.muted),
              ),
            ],
          ),
          Text(
            caption,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 9, color: AppColors.muted),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              _FanStat(label: 'MIN', value: _fmt(stats?.min)),
              _FanStat(label: 'AVG', value: _fmt(stats?.avg)),
              _FanStat(label: 'MAX', value: _fmt(stats?.max)),
              _FanStat(
                label: 'SPAN',
                value: stats == null
                    ? '—'
                    : formatSpanSeconds(stats.spanSeconds),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ActivitySparkline(history: history, color: color, height: 38),
        ],
      ),
    );
  }

  String _fmt(double? value) => value == null ? '—' : value.toStringAsFixed(1);
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Text(
            label,
            style: const TextStyle(fontSize: 9.5, color: AppColors.muted),
          ),
          const Spacer(),
          Text(
            value,
            style: const TextStyle(
              fontSize: 9.5,
              fontWeight: FontWeight.w600,
              color: AppColors.text,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyTab extends StatelessWidget {
  const _EmptyTab({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 28, color: AppColors.muted.withValues(alpha: 0.5)),
          const SizedBox(height: 8),
          Text(
            text,
            style: const TextStyle(fontSize: 11, color: AppColors.muted),
          ),
        ],
      ),
    );
  }
}
