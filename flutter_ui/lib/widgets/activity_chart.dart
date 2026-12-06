import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../history_stats.dart';
import '../theme.dart';

const double _chartLeft = 46;
const double _chartRight = 10;
const double _chartTop = 10;
const double _chartBottom = 22;

/// One line in a [HistoryChart].
class HistorySeries {
  const HistorySeries({
    required this.label,
    required this.data,
    required this.color,
    this.dashed = false,
    this.fill = true,
  });

  final String label;
  final List<double> data;
  final Color color;
  final bool dashed;
  final bool fill;

  HistorySeries windowed(int samples) {
    if (samples <= 0 || data.length <= samples) return this;
    return HistorySeries(
      label: label,
      data: data.sublist(data.length - samples),
      color: color,
      dashed: dashed,
      fill: fill,
    );
  }
}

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

/// Interactive full-history chart with a time axis and hover readout.
///
/// Multiple series share one y scale; set [HistorySeries.dashed] for a target
/// or reference line. The first non-dashed series is treated as the primary
/// line for fills and last-point emphasis.
class HistoryChart extends StatefulWidget {
  const HistoryChart({
    super.key,
    required this.series,
    required this.unit,
    this.height = 280,
    this.sampleSeconds = 1,
  });

  final List<HistorySeries> series;
  final String unit;
  final double height;
  final double sampleSeconds;

  @override
  State<HistoryChart> createState() => _HistoryChartState();
}

class _HistoryChartState extends State<HistoryChart> {
  double? _hoverFraction;

  int get _maxSamples => widget.series.fold(
    0,
    (value, series) => math.max(value, series.data.length),
  );

  @override
  Widget build(BuildContext context) {
    final maxSamples = _maxSamples;
    if (maxSamples == 0) {
      return SizedBox(
        height: widget.height,
        child: const Center(
          child: Text(
            'No samples recorded yet.',
            style: TextStyle(color: AppColors.muted),
          ),
        ),
      );
    }
    final hover = _hoverFraction;
    return SizedBox(
      height: widget.height,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(height: 18, child: _readout(hover, maxSamples)),
          const SizedBox(height: 4),
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final plotWidth = math.max(
                  1.0,
                  constraints.maxWidth - _chartLeft - _chartRight,
                );
                void updateHover(double x) {
                  final fraction = ((x - _chartLeft) / plotWidth)
                      .clamp(0.0, 1.0)
                      .toDouble();
                  if (_hoverFraction != fraction) {
                    setState(() => _hoverFraction = fraction);
                  }
                }

                return MouseRegion(
                  cursor: SystemMouseCursors.precise,
                  onHover: (event) => updateHover(event.localPosition.dx),
                  onExit: (_) {
                    if (_hoverFraction != null) {
                      setState(() => _hoverFraction = null);
                    }
                  },
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onPanDown: (details) =>
                        updateHover(details.localPosition.dx),
                    onPanUpdate: (details) =>
                        updateHover(details.localPosition.dx),
                    onPanEnd: (_) {},
                    child: CustomPaint(
                      painter: _HistoryPainter(
                        series: widget.series,
                        unit: widget.unit,
                        sampleSeconds: widget.sampleSeconds,
                        hoverFraction: hover,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _readout(double? hover, int maxSamples) {
    if (hover == null) {
      final span = math.max(0, maxSamples - 1) * widget.sampleSeconds;
      return Text(
        '${formatSampleCount(maxSamples)} samples · ${formatSpanSeconds(span)} · hover to inspect',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontSize: 9.5, color: AppColors.muted),
      );
    }

    final age = (1 - hover) * (maxSamples - 1) * widget.sampleSeconds;
    final spans = <InlineSpan>[
      TextSpan(
        text: '${formatAge(age)}  ',
        style: const TextStyle(
          fontSize: 9.5,
          color: AppColors.muted,
          fontWeight: FontWeight.w600,
        ),
      ),
    ];
    final multiple = widget.series.where((s) => s.data.isNotEmpty).length > 1;
    for (final series in widget.series) {
      if (series.data.isEmpty) continue;
      final global = (hover * (maxSamples - 1)).round();
      final index = global - (maxSamples - series.data.length);
      if (index < 0 || index >= series.data.length) continue;
      final value = series.data[index];
      if (!value.isFinite) continue;
      if (spans.length > 1) {
        spans.add(
          const TextSpan(
            text: '  ·  ',
            style: TextStyle(fontSize: 9.5, color: AppColors.muted),
          ),
        );
      }
      spans.add(
        TextSpan(
          text: multiple ? '${series.label} ' : '',
          style: TextStyle(
            fontSize: 9.5,
            color: series.color.withValues(alpha: 0.9),
          ),
        ),
      );
      spans.add(
        TextSpan(
          text: formatValue(value, widget.unit),
          style: TextStyle(
            fontSize: 9.5,
            color: series.color,
            fontWeight: FontWeight.w700,
          ),
        ),
      );
    }
    return Text.rich(
      TextSpan(children: spans),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );
  }
}

class _HistoryPainter extends CustomPainter {
  _HistoryPainter({
    required this.series,
    required this.unit,
    required this.sampleSeconds,
    required this.hoverFraction,
  });

  final List<HistorySeries> series;
  final String unit;
  final double sampleSeconds;
  final double? hoverFraction;

  @override
  void paint(Canvas canvas, Size size) {
    final plot = Rect.fromLTRB(
      _chartLeft,
      _chartTop,
      size.width - _chartRight,
      size.height - _chartBottom,
    );
    if (plot.width <= 2 || plot.height <= 2) return;

    var lo = double.infinity;
    var hi = double.negativeInfinity;
    var maxSamples = 0;
    for (final line in series) {
      maxSamples = math.max(maxSamples, line.data.length);
      for (final value in line.data) {
        if (!value.isFinite) continue;
        if (value < lo) lo = value;
        if (value > hi) hi = value;
      }
    }
    if (!lo.isFinite || !hi.isFinite) return;
    if (hi - lo < 1.0) {
      final middle = (hi + lo) / 2;
      lo = middle - 0.5;
      hi = middle + 0.5;
    }
    final padding = (hi - lo) * 0.08;
    lo -= padding;
    hi += padding;
    if (unit == '%') {
      lo = lo.clamp(0.0, 100.0).toDouble();
      hi = hi.clamp(0.0, 100.0).toDouble();
      if (hi - lo < 1.0) {
        hi = math.min(100.0, lo + 1.0);
        if (hi - lo < 1.0) lo = math.max(0.0, hi - 1.0);
      }
    }

    double xFor(int index, int length) {
      if (maxSamples <= 1) return plot.center.dx;
      final offset = maxSamples - length;
      return plot.left + (offset + index) / (maxSamples - 1) * plot.width;
    }
    double yFor(double value) =>
        plot.bottom - (value - lo) / (hi - lo) * plot.height;

    final background = RRect.fromRectAndRadius(
      plot.inflate(1),
      const Radius.circular(9),
    );
    canvas.drawRRect(
      background,
      Paint()..color = AppColors.bg2.withValues(alpha: 0.42),
    );

    final grid = Paint()
      ..color = Colors.white.withValues(alpha: 0.055)
      ..strokeWidth = 1;
    for (var i = 0; i <= 4; i++) {
      final value = hi - (hi - lo) * i / 4;
      final y = yFor(value);
      canvas.drawLine(Offset(plot.left, y), Offset(plot.right, y), grid);
      _text(
        canvas,
        value.toStringAsFixed(decimalsForUnit(unit)),
        Offset(plot.left - 7, y - 5),
        align: TextAlign.right,
        color: AppColors.muted,
      );
    }

    final span = math.max(0, maxSamples - 1) * sampleSeconds;
    for (var i = 0; i <= 2; i++) {
      final x = plot.left + plot.width * i / 2;
      if (i > 0) {
        canvas.drawLine(
          Offset(x, plot.top),
          Offset(x, plot.bottom),
          Paint()
            ..color = Colors.white.withValues(alpha: 0.035)
            ..strokeWidth = 1,
        );
      }
      final label = switch (i) {
        0 => '-${formatSpanSeconds(span)}',
        1 => '-${formatSpanSeconds(span / 2)}',
        _ => 'now',
      };
      _text(
        canvas,
        label,
        Offset(x, plot.bottom + 5),
        align: i == 0
            ? TextAlign.left
            : i == 1
            ? TextAlign.center
            : TextAlign.right,
        color: AppColors.muted,
      );
    }

    HistorySeries? primary;
    for (final line in series) {
      if (line.data.isNotEmpty && !line.dashed) {
        primary = line;
        break;
      }
    }
    for (final line in series) {
      if (line.data.isEmpty || !line.fill || line.dashed) continue;
      final path = _pathFor(line, xFor, yFor);
      final fill = Path.from(path)
        ..lineTo(xFor(line.data.length - 1, line.data.length), plot.bottom)
        ..lineTo(xFor(0, line.data.length), plot.bottom)
        ..close();
      canvas.drawPath(
        fill,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              line.color.withValues(alpha: line == primary ? 0.18 : 0.08),
              line.color.withValues(alpha: 0.0),
            ],
          ).createShader(plot),
      );
    }

    for (final line in series) {
      if (line.data.isEmpty) continue;
      final path = _pathFor(line, xFor, yFor);
      final isPrimary = line == primary;
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = isPrimary ? 2.2 : 1.5
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round
        ..color = line.color.withValues(alpha: isPrimary ? 0.92 : 0.52);
      _drawLine(canvas, path, paint, dashed: line.dashed);
      final last = Offset(
        xFor(line.data.length - 1, line.data.length),
        yFor(line.data.last),
      );
      if (isPrimary) {
        canvas.drawCircle(
          last,
          4.5,
          Paint()..color = line.color.withValues(alpha: 0.20),
        );
        canvas.drawCircle(last, 2.4, Paint()..color = Colors.white);
        canvas.drawCircle(last, 1.6, Paint()..color = line.color);
      } else {
        canvas.drawCircle(last, 2.0, Paint()..color = line.color);
      }
    }

    final hover = hoverFraction;
    if (hover != null) {
      final x = plot.left + hover * plot.width;
      canvas.drawLine(
        Offset(x, plot.top),
        Offset(x, plot.bottom),
        Paint()
          ..color = Colors.white.withValues(alpha: 0.22)
          ..strokeWidth = 1,
      );
      for (final line in series) {
        if (line.data.isEmpty) continue;
        final global = (hover * (maxSamples - 1)).round();
        final index = global - (maxSamples - line.data.length);
        if (index < 0 || index >= line.data.length) continue;
        final point = Offset(
          xFor(index, line.data.length),
          yFor(line.data[index]),
        );
        canvas.drawCircle(
          point,
          4.5,
          Paint()..color = line.color.withValues(alpha: 0.25),
        );
        canvas.drawCircle(point, 2.1, Paint()..color = Colors.white);
        canvas.drawCircle(point, 1.3, Paint()..color = line.color);
      }
    }
  }

  Path _pathFor(
    HistorySeries line,
    double Function(int index, int length) xFor,
    double Function(double value) yFor,
  ) {
    final path = Path();
    for (var i = 0; i < line.data.length; i++) {
      final point = Offset(
        xFor(i, line.data.length),
        yFor(line.data[i]),
      );
      if (i == 0) {
        path.moveTo(point.dx, point.dy);
      } else {
        path.lineTo(point.dx, point.dy);
      }
    }
    return path;
  }

  void _drawLine(
    Canvas canvas,
    Path path,
    Paint paint, {
    required bool dashed,
  }) {
    if (!dashed) {
      canvas.drawPath(path, paint);
      return;
    }
    const dash = 5.0;
    const gap = 4.0;
    for (final metric in path.computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        final next = math.min(distance + dash, metric.length);
        canvas.drawPath(metric.extractPath(distance, next), paint);
        distance = next + gap;
      }
    }
  }

  void _text(
    Canvas canvas,
    String text,
    Offset offset, {
    TextAlign align = TextAlign.left,
    Color color = AppColors.muted,
  }) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(fontSize: 8.5, color: color),
      ),
      textDirection: TextDirection.ltr,
      textAlign: align,
    )..layout();
    var dx = offset.dx;
    if (align == TextAlign.right) {
      dx -= painter.width;
    } else if (align == TextAlign.center) {
      dx -= painter.width / 2;
    }
    painter.paint(canvas, Offset(dx, offset.dy));
  }

  @override
  bool shouldRepaint(covariant _HistoryPainter old) =>
      old.series != series ||
      old.unit != unit ||
      old.sampleSeconds != sampleSeconds ||
      old.hoverFraction != hoverFraction;
}

class _ActivityPainter extends CustomPainter {
  _ActivityPainter({required this.data, required this.color});

  final List<double> data;
  final Color color;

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
      ..color = Colors.white.withValues(alpha: 0.05)
      ..strokeWidth = 1;
    const rows = 2;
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
    canvas.drawCircle(
      last,
      4,
      Paint()..color = color.withValues(alpha: 0.18),
    );
    canvas.drawCircle(last, 2.2, Paint()..color = Colors.white);
    canvas.drawCircle(last, 1.4, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _ActivityPainter old) =>
      old.data != data || old.color != color;
}
