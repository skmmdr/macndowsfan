import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme.dart';

/// Compact sparkline used inside monitoring cards. Shows only the most recent
/// [window] samples so the card layout stays stable.
class ActivitySparkline extends StatelessWidget {
  const ActivitySparkline({
    super.key,
    required this.history,
    required this.color,
    this.height = 38,
    this.window = 72,
    this.showRange = false,
  });

  final List<double> history;
  final Color color;
  final double height;
  final int window;
  final bool showRange;

  @override
  Widget build(BuildContext context) {
    final data = history.length > window
        ? history.sublist(history.length - window)
        : history;
    if (data.isEmpty) {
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
    var lo = data.reduce(math.min);
    var hi = data.reduce(math.max);
    final range = hi - lo;
    return SizedBox(
      height: height,
      width: double.infinity,
      child: Stack(
        fit: StackFit.expand,
        children: [
          CustomPaint(
            painter: _ActivityPainter(data: data, color: color),
          ),
          if (showRange && range >= 0.5)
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
                  '±${(range / 2).toStringAsFixed(1)}',
                  style: const TextStyle(fontSize: 7.5, color: AppColors.muted),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Large chart for the full-history dialog, with min/avg/max summary.
class HistoryChart extends StatelessWidget {
  const HistoryChart({
    super.key,
    required this.history,
    required this.color,
    this.height = 260,
    this.unit = '',
  });

  final List<double> history;
  final Color color;
  final double height;
  final String unit;

  @override
  Widget build(BuildContext context) {
    if (history.isEmpty) {
      return SizedBox(
        height: height,
        child: const Center(
          child: Text(
            'No samples recorded yet.',
            style: TextStyle(color: AppColors.muted),
          ),
        ),
      );
    }
    final lo = history.reduce(math.min);
    final hi = history.reduce(math.max);
    final avg = history.reduce((a, b) => a + b) / history.length;
    return SizedBox(
      height: height,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _Stat('MIN', lo, unit, AppColors.cyan),
              _Stat('AVG', avg, unit, color),
              _Stat('MAX', hi, unit, AppColors.orange),
            ],
          ),
          const SizedBox(height: 8),
          Expanded(
            child: CustomPaint(
              painter: _ActivityPainter(
                data: history,
                color: color,
                grid: true,
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '${history.length} samples · 1 s interval',
            style: const TextStyle(fontSize: 9.5, color: AppColors.muted),
          ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat(this.label, this.value, this.unit, this.color);

  final String label;
  final double value;
  final String unit;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 8,
            letterSpacing: 1,
            color: AppColors.muted,
          ),
        ),
        Text(
          '${value.toStringAsFixed(unit == 'MHz' ? 0 : 1)}$unit',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w800,
            color: color,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}

class _ActivityPainter extends CustomPainter {
  _ActivityPainter({
    required this.data,
    required this.color,
    this.grid = false,
  });

  final List<double> data;
  final Color color;
  final bool grid;

  @override
  void paint(Canvas canvas, Size size) {
    if (data.isEmpty) return;
    var lo = data.reduce(math.min);
    var hi = data.reduce(math.max);
    if (hi - lo < 1.0) {
      lo -= 0.5;
      hi += 0.5;
    }
    const padX = 2.0;
    const padY = 4.0;
    final h = math.max(1.0, size.height - padY * 2);
    final w = math.max(1.0, size.width - padX * 2);

    double yFor(double v) => padY + (1 - ((v - lo) / (hi - lo))) * h;
    double xFor(int i) =>
        data.length == 1 ? padX + w : padX + i / (data.length - 1) * w;

    final guide = Paint()
      ..color = Colors.white.withValues(alpha: grid ? 0.08 : 0.05)
      ..strokeWidth = 1;
    final rows = grid ? 4 : 2;
    for (var i = 0; i < rows; i++) {
      final y = padY + h * i / (rows - 1);
      canvas.drawLine(Offset(padX, y), Offset(padX + w, y), guide);
    }

    final points = [
      for (var i = 0; i < data.length; i++) Offset(xFor(i), yFor(data[i])),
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
        ..strokeWidth = grid ? 4.5 : 3.5
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round
        ..color = color.withValues(alpha: 0.10),
    );
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = grid ? 2.2 : 1.8
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round
        ..color = color.withValues(alpha: 0.95),
    );

    if (grid) {
      final last = points.last;
      canvas.drawCircle(
        last,
        5,
        Paint()..color = color.withValues(alpha: 0.18),
      );
      canvas.drawCircle(last, 3, Paint()..color = Colors.white);
      canvas.drawCircle(last, 1.8, Paint()..color = color);
    } else {
      final last = points.last;
      canvas.drawCircle(
        last,
        4,
        Paint()..color = color.withValues(alpha: 0.18),
      );
      canvas.drawCircle(last, 2.2, Paint()..color = Colors.white);
      canvas.drawCircle(last, 1.4, Paint()..color = color);
    }
  }

  @override
  bool shouldRepaint(covariant _ActivityPainter old) =>
      old.data != data || old.color != color || old.grid != grid;
}
