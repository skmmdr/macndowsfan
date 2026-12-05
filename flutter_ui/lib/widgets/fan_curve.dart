import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme.dart';

class FanCurve extends StatelessWidget {
  const FanCurve({
    super.key,
    required this.start,
    required this.max,
    required this.minRpm,
    required this.maxRpm,
    required this.currentTemp,
    this.currentRpm,
    this.accent = AppColors.accent,
  });

  final double start;
  final double max;
  final double minRpm;
  final double maxRpm;
  final double? currentTemp;
  final double? currentRpm;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 132,
      width: double.infinity,
      child: CustomPaint(
        painter: _CurvePainter(
          start: start,
          max: max,
          minRpm: minRpm,
          maxRpm: maxRpm,
          currentTemp: currentTemp,
          currentRpm: currentRpm,
          accent: accent,
        ),
      ),
    );
  }
}

class _CurvePainter extends CustomPainter {
  _CurvePainter({
    required this.start,
    required this.max,
    required this.minRpm,
    required this.maxRpm,
    required this.currentTemp,
    required this.currentRpm,
    required this.accent,
  });

  final double start;
  final double max;
  final double minRpm;
  final double maxRpm;
  final double? currentTemp;
  final double? currentRpm;
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    final plot = Rect.fromLTRB(38, 10, size.width - 10, size.height - 24);
    if (plot.width <= 0 || plot.height <= 0) return;
    final rpmLo = minRpm <= 0 ? 800.0 : minRpm;
    final rpmHi = maxRpm > rpmLo ? maxRpm : rpmLo + 1;
    final lo = math.min(start - 8, (currentTemp ?? start) - 6).floorToDouble();
    final hi = math.max(max + 8, (currentTemp ?? max) + 6).ceilToDouble();
    final span = math.max(1.0, hi - lo);

    final bg = RRect.fromRectAndRadius(
      plot.inflate(4),
      const Radius.circular(10),
    );
    canvas.drawRRect(
      bg,
      Paint()..color = AppColors.bg2.withValues(alpha: 0.75),
    );

    double xFor(double temp) =>
        plot.left + ((temp - lo) / span).clamp(0.0, 1.0) * plot.width;
    double yFor(double rpm) =>
        plot.bottom -
        ((rpm - rpmLo) / (rpmHi - rpmLo)).clamp(0.0, 1.0) * plot.height;

    final grid = Paint()
      ..color = Colors.white.withValues(alpha: 0.06)
      ..strokeWidth = 1;
    for (var i = 0; i <= 2; i++) {
      final rpm = rpmLo + (rpmHi - rpmLo) * i / 2;
      final y = yFor(rpm);
      canvas.drawLine(Offset(plot.left, y), Offset(plot.right, y), grid);
      _text(
        canvas,
        '${rpm.round()}',
        Offset(2, y - 6),
        const TextStyle(color: AppColors.muted, fontSize: 8.5),
        maxWidth: 34,
        align: TextAlign.right,
      );
    }
    for (final temperature in [start, max]) {
      final x = xFor(temperature);
      canvas.drawLine(
        Offset(x, plot.top),
        Offset(x, plot.bottom),
        Paint()
          ..color = accent.withValues(alpha: 0.16)
          ..strokeWidth = 1,
      );
      _text(
        canvas,
        '${temperature.round()}°',
        Offset(x - 10, plot.bottom + 4),
        const TextStyle(color: AppColors.muted, fontSize: 8.5),
        maxWidth: 20,
        align: TextAlign.center,
      );
    }

    final points = <Offset>[
      Offset(xFor(lo), yFor(rpmLo)),
      Offset(xFor(start), yFor(rpmLo)),
      Offset(xFor(max), yFor(rpmHi)),
      Offset(xFor(hi), yFor(rpmHi)),
    ];
    final line = Path()..moveTo(points.first.dx, points.first.dy);
    for (final p in points.skip(1)) {
      line.lineTo(p.dx, p.dy);
    }

    final fill = Path.from(line)
      ..lineTo(plot.right, plot.bottom)
      ..lineTo(plot.left, plot.bottom)
      ..close();
    canvas.drawPath(
      fill,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            accent.withValues(alpha: 0.20),
            accent.withValues(alpha: 0.02),
          ],
        ).createShader(plot),
    );

    canvas.drawPath(
      line,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4.5
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = accent.withValues(alpha: 0.12),
    );
    canvas.drawPath(
      line,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..shader = LinearGradient(colors: [accent, AppColors.accent2])
            .createShader(plot),
    );

    for (final point in [points[1], points[2]]) {
      canvas.drawCircle(point, 3.2, Paint()..color = AppColors.bg2);
      canvas.drawCircle(
        point,
        2.2,
        Paint()..color = accent.withValues(alpha: 0.95),
      );
    }

    final temp = currentTemp;
    if (temp != null && temp.isFinite) {
      final cx = xFor(temp);
      final clamped = temp.clamp(start, max).toDouble();
      final curveRpm =
          rpmLo +
          (rpmHi - rpmLo) *
              ((clamped - start) / math.max(1.0, max - start)).clamp(0.0, 1.0);
      final cy = yFor(curveRpm);
      final dash = Paint()
        ..color = Colors.white.withValues(alpha: 0.16)
        ..strokeWidth = 1;
      var y = plot.top;
      while (y < plot.bottom) {
        canvas.drawLine(
          Offset(cx, y),
          Offset(cx, math.min(y + 4, plot.bottom)),
          dash,
        );
        y += 8;
      }
      canvas.drawCircle(
        Offset(cx, cy),
        9,
        Paint()
          ..color = accent.withValues(alpha: 0.20)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7),
      );
      canvas.drawCircle(Offset(cx, cy), 4.5, Paint()..color = Colors.white);
      canvas.drawCircle(Offset(cx, cy), 2.8, Paint()..color = accent);

      if (currentRpm != null && currentRpm!.isFinite) {
        final ry = yFor(currentRpm!.clamp(rpmLo, rpmHi));
        canvas.drawCircle(
          Offset(cx, ry),
          3.5,
          Paint()..color = AppColors.accent2.withValues(alpha: 0.9),
        );
        canvas.drawLine(
          Offset(plot.left, ry),
          Offset(cx, ry),
          Paint()
            ..color = AppColors.accent2.withValues(alpha: 0.18)
            ..strokeWidth = 1,
        );
      }

      final label = '${temp.toStringAsFixed(0)}° · ${curveRpm.round()} RPM';
      final tp = TextPainter(
        text: TextSpan(
          text: label,
          style: const TextStyle(
            color: AppColors.text,
            fontSize: 9,
            fontWeight: FontWeight.w600,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final lx = (cx - tp.width / 2).clamp(plot.left, plot.right - tp.width);
      final ly = (cy - 20).clamp(plot.top, plot.bottom - 14);
      final rect = RRect.fromRectAndRadius(
        Rect.fromLTWH(lx - 4, ly - 2, tp.width + 8, tp.height + 4),
        const Radius.circular(6),
      );
      canvas.drawRRect(
        rect,
        Paint()..color = AppColors.card2.withValues(alpha: 0.92),
      );
      canvas.drawRRect(
        rect,
        Paint()
          ..color = AppColors.border.withValues(alpha: 0.8)
          ..style = PaintingStyle.stroke,
      );
      tp.paint(canvas, Offset(lx, ly));
    }
  }

  void _text(
    Canvas canvas,
    String text,
    Offset offset,
    TextStyle style, {
    double maxWidth = 40,
    TextAlign align = TextAlign.left,
  }) {
    final tp = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
      textAlign: align,
    )..layout(maxWidth: maxWidth);
    var dx = offset.dx;
    if (align == TextAlign.right) dx = offset.dx + maxWidth - tp.width;
    if (align == TextAlign.center) dx = offset.dx + (maxWidth - tp.width) / 2;
    tp.paint(canvas, Offset(dx, offset.dy));
  }

  @override
  bool shouldRepaint(covariant _CurvePainter old) =>
      old.start != start ||
      old.max != max ||
      old.minRpm != minRpm ||
      old.maxRpm != maxRpm ||
      old.currentTemp != currentTemp ||
      old.currentRpm != currentRpm ||
      old.accent != accent;
}
