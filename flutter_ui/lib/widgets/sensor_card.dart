import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../history_stats.dart';
import '../models.dart';
import '../theme.dart';
import 'glass_card.dart';

String sensorHint(String key) => switch (key) {
  'TA0P' => 'Air entering the bottom/rear intake',
  'TC0P' => 'Board thermistor near the CPU heatsink',
  'TC0c' => 'Inside CPU core 1',
  'TC1c' => 'Inside CPU core 2',
  'TC2c' => 'Inside CPU core 3',
  'TC3c' => 'Inside CPU core 4',
  'TCXc' => 'Overall CPU package temperature',
  'TCGc' => 'Integrated Intel graphics',
  'TCSc' => 'CPU uncore: memory controller and I/O',
  'TG0P' => 'Board thermistor near the GPU heatsink',
  'TG0d' => 'NVIDIA GPU core (matches nvidia-smi)',
  'TG0D' => 'Extra GPU board sensor',
  'TG0E' => 'Extra GPU board sensor',
  'TG0F' => 'Extra GPU board sensor',
  'TM0P' => 'RAM slot 1',
  'TM1P' => 'RAM slot 2',
  'TM2P' => 'RAM slot 3',
  'TM3P' => 'RAM slot 4',
  'Tp2H' => 'Power supply',
  'TH1A' => 'Drive bay sensor 1',
  'TH1B' => 'Drive bay sensor 2',
  'TL0P' => 'LCD panel',
  'Tb0P' => 'Thunderbolt controller',
  _ => 'SMC temperature sensor $key',
};

class SensorCard extends StatelessWidget {
  const SensorCard({
    super.key,
    required this.reading,
    required this.history,
    this.selected = false,
    this.onTap,
    this.accent = AppColors.accent,
    this.hero = false,
    this.badge,
    this.sampleSeconds = 1,
  });

  final TempReading reading;
  final List<double> history;
  final bool selected;
  final VoidCallback? onTap;
  final Color accent;
  final bool hero;
  final String? badge;
  final double sampleSeconds;

  @override
  Widget build(BuildContext context) {
    final color = tempColor(reading.value);
    final value = reading.value;
    final data = history.length > 72
        ? history.sublist(history.length - 72)
        : history;
    final stats = SeriesStats.of(
      data,
      sampleSeconds: sampleSeconds,
    );
    final content = GlassCard(
      hoverable: onTap != null,
      highlight: selected,
      padding: EdgeInsets.fromLTRB(
        hero ? 18 : 14,
        hero ? 16 : 13,
        hero ? 18 : 14,
        hero ? 14 : 12,
      ),
      radius: hero ? 20 : 16,
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Color.lerp(AppColors.card2, color, hero ? 0.22 : 0.10)!,
          AppColors.card,
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Container(
                width: hero ? 36 : 30,
                height: hero ? 36 : 30,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(hero ? 11 : 9),
                  border: Border.all(color: color.withValues(alpha: 0.22)),
                ),
                child: Icon(
                  _iconFor(reading.key),
                  size: hero ? 18 : 15,
                  color: color,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            reading.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: hero ? 13.5 : 12,
                              fontWeight: FontWeight.w700,
                              color: AppColors.text,
                            ),
                          ),
                        ),
                        if (badge != null) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 5,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: color.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(5),
                            ),
                            child: Text(
                              badge!,
                              style: TextStyle(
                                fontSize: 7.5,
                                letterSpacing: 0.8,
                                fontWeight: FontWeight.w800,
                                color: color,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    Text(
                      reading.key,
                      style: monoStyle(size: 9.5, color: AppColors.muted),
                    ),
                  ],
                ),
              ),
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: RichText(
                    text: TextSpan(
                      children: [
                        TextSpan(
                          text: value == null ? '—' : value.toStringAsFixed(1),
                          style: TextStyle(
                            fontSize: hero ? 28 : 20,
                            fontWeight: FontWeight.w800,
                            letterSpacing: hero ? -0.6 : -0.2,
                            color: value == null ? AppColors.muted : color,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                        const TextSpan(
                          text: ' °C',
                          style: TextStyle(
                            fontSize: 10.5,
                            color: AppColors.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: hero ? 10 : 8),
          _SparkGraph(
            history: history,
            color: color,
            height: hero ? 64 : 38,
            showRange: hero,
          ),
          const SizedBox(height: 6),
          _SensorFooter(
            stats: stats,
            selected: selected,
            color: color,
          ),
        ],
      ),
    );

    if (onTap == null) return content;
    return Semantics(
      button: true,
      selected: selected,
      label:
          '${reading.label}, ${value == null ? 'no reading' : '${value.toStringAsFixed(1)} degrees Celsius'}',
      hint: 'Follow this sensor',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(hero ? 20 : 16),
          onTap: onTap,
          child: content,
        ),
      ),
    );
  }

  IconData _iconFor(String key) {
    if (key.startsWith('TC')) return Icons.memory_rounded;
    if (key.startsWith('TG')) return Icons.videogame_asset_rounded;
    if (key.startsWith('TA')) return Icons.wb_sunny_rounded;
    if (key.startsWith('TH') || key.startsWith('TS')) {
      return Icons.storage_rounded;
    }
    if (key.startsWith('TM') || key.startsWith('Tm')) {
      return Icons.developer_board_rounded;
    }
    if (key.startsWith('Tp')) return Icons.bolt_rounded;
    if (key.startsWith('TL')) return Icons.monitor_rounded;
    if (key.startsWith('Tb')) return Icons.bolt_rounded;
    return Icons.thermostat_rounded;
  }
}

class _SensorFooter extends StatelessWidget {
  const _SensorFooter({
    required this.stats,
    required this.selected,
    required this.color,
  });

  final SeriesStats? stats;
  final bool selected;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final stats = this.stats;
    return SizedBox(
      height: 13,
      child: Row(
        children: [
          Expanded(
            child: Text(
              stats == null
                  ? 'collecting samples…'
                  : 'min ${stats.min.toStringAsFixed(1)} · '
                        'avg ${stats.avg.toStringAsFixed(1)} · '
                        'max ${stats.max.toStringAsFixed(1)}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 8.2, color: AppColors.muted),
            ),
          ),
          if (selected)
            Tooltip(
              message:
                  'This sensor drives the fan curve.\n'
                  'Right-click for full history.',
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(color: color.withValues(alpha: 0.25)),
                ),
                child: Text(
                  'CURVE',
                  style: TextStyle(
                    fontSize: 7,
                    letterSpacing: 0.6,
                    fontWeight: FontWeight.w800,
                    color: color,
                  ),
                ),
              ),
            )
          else if (stats != null && stats.count > 2)
            Tooltip(
              message:
                  'Change over the last ${formatSpanSeconds(stats.spanSeconds)}',
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    stats.perMinute > 0
                        ? Icons.arrow_upward_rounded
                        : stats.perMinute < 0
                        ? Icons.arrow_downward_rounded
                        : Icons.remove_rounded,
                    size: 9,
                    color: _trendColor(stats.perMinute),
                  ),
                  const SizedBox(width: 1),
                  Text(
                    '${stats.perMinute.abs().toStringAsFixed(1)}°',
                    style: TextStyle(
                      fontSize: 7.5,
                      fontWeight: FontWeight.w700,
                      color: _trendColor(stats.perMinute),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Color _trendColor(double perMinute) {
    if (perMinute > 0.05) return AppColors.amber;
    if (perMinute < -0.05) return AppColors.green;
    return AppColors.muted;
  }
}

class _SparkGraph extends StatelessWidget {
  const _SparkGraph({
    required this.history,
    required this.color,
    required this.height,
    this.showRange = false,
  });

  final List<double> history;
  final Color color;
  final double height;
  final bool showRange;

  @override
  Widget build(BuildContext context) {
    if (history.isEmpty) {
      return SizedBox(
        height: height,
        child: const Align(
          alignment: Alignment.bottomLeft,
          child: Text(
            'Waiting for samples…',
            style: TextStyle(fontSize: 9.5, color: AppColors.muted),
          ),
        ),
      );
    }
    var lo = history.reduce(math.min);
    var hi = history.reduce(math.max);
    final range = hi - lo;
    if (showRange) {
      return SizedBox(
        height: height,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              width: 28,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    '${hi.toStringAsFixed(0)}°',
                    style: const TextStyle(fontSize: 8, color: AppColors.muted),
                  ),
                  Text(
                    '${lo.toStringAsFixed(0)}°',
                    style: const TextStyle(fontSize: 8, color: AppColors.muted),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 4),
            Expanded(
              child: CustomPaint(
                painter: _SparkPainter(history: history, color: color),
              ),
            ),
          ],
        ),
      );
    }
    return SizedBox(
      height: height,
      width: double.infinity,
      child: Stack(
        fit: StackFit.expand,
        children: [
          CustomPaint(
            painter: _SparkPainter(history: history, color: color),
          ),
          if (range >= 0.5)
            Positioned(
              right: 0,
              bottom: 0,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                decoration: BoxDecoration(
                  color: AppColors.card.withValues(alpha: 0.8),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  '±${(range / 2).toStringAsFixed(1)}°',
                  style: const TextStyle(fontSize: 7.5, color: AppColors.muted),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _SparkPainter extends CustomPainter {
  _SparkPainter({required this.history, required this.color});

  final List<double> history;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (history.isEmpty) return;
    var lo = history.reduce(math.min);
    var hi = history.reduce(math.max);
    if (hi - lo < 1.0) {
      lo -= 0.5;
      hi += 0.5;
    }
    const padX = 2.0;
    const padY = 3.0;
    final h = math.max(1.0, size.height - padY * 2);
    final w = math.max(1.0, size.width - padX * 2);

    double yFor(double v) => padY + (1 - ((v - lo) / (hi - lo))) * h;
    double xFor(int i) =>
        history.length == 1 ? padX + w : padX + i / (history.length - 1) * w;

    final guide = Paint()
      ..color = Colors.white.withValues(alpha: 0.05)
      ..strokeWidth = 1;
    for (var i = 0; i < 3; i++) {
      final y = padY + h * i / 2;
      canvas.drawLine(Offset(padX, y), Offset(padX + w, y), guide);
    }

    final points = [
      for (var i = 0; i < history.length; i++)
        Offset(xFor(i), yFor(history[i])),
    ];
    final path = Path()..moveTo(points.first.dx, points.first.dy);
    for (var i = 1; i < points.length; i++) {
      final previous = points[i - 1];
      final current = points[i];
      final midpoint = Offset(
        (previous.dx + current.dx) / 2,
        (previous.dy + current.dy) / 2,
      );
      path.quadraticBezierTo(
        previous.dx,
        previous.dy,
        midpoint.dx,
        midpoint.dy,
      );
    }
    if (points.length > 1) path.lineTo(points.last.dx, points.last.dy);

    final fill = Path.from(path)
      ..lineTo(points.last.dx, padY + h)
      ..lineTo(points.first.dx, padY + h)
      ..close();

    canvas.drawPath(
      fill,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [color.withValues(alpha: 0.22), color.withValues(alpha: 0.0)],
        ).createShader(Rect.fromLTWH(0, 0, size.width, size.height)),
    );

    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.5
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round
        ..color = color.withValues(alpha: 0.10),
    );
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round
        ..color = color.withValues(alpha: 0.95),
    );

    final last = points.last;
    canvas.drawCircle(last, 4, Paint()..color = color.withValues(alpha: 0.18));
    canvas.drawCircle(last, 2.2, Paint()..color = Colors.white);
    canvas.drawCircle(last, 1.4, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _SparkPainter old) => true;
}
