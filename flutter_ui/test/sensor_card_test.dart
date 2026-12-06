import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:macndowsfan/models.dart';
import 'package:macndowsfan/theme.dart';
import 'package:macndowsfan/widgets/sensor_card.dart';

void main() {
  testWidgets('hero sparkline lays out with bounded height in a scroll view', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(),
        home: Scaffold(
          body: SingleChildScrollView(
            child: SensorCard(
              reading: const TempReading(
                key: 'TCXc',
                label: 'CPU package',
                value: 71.7,
              ),
              history: const [55, 60, 63, 70, 71.7, 72, 69],
              hero: true,
              badge: 'HOTTEST',
              onTap: () {},
            ),
          ),
        ),
      ),
    );

    expect(tester.takeException(), isNull);
    final graph = tester.getSize(
      find.descendant(
        of: find.byType(SensorCard),
        matching: find.byType(CustomPaint),
      ),
    );
    expect(graph.height, 64);
    expect(graph.height.isFinite, isTrue);
  });

  testWidgets('compact card shows min, average and max in its fixed slot', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(),
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 260,
              height: 150,
              child: SensorCard(
                reading: const TempReading(
                  key: 'TC0P',
                  label: 'CPU area',
                  value: 50,
                ),
                history: const [50, 53, 56, 58, 61, 60],
                onTap: () {},
              ),
            ),
          ),
        ),
      ),
    );

    expect(find.textContaining('min 50.0'), findsOneWidget);
    expect(find.textContaining('avg 56.3'), findsOneWidget);
    expect(find.textContaining('max 61.0'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('following sensor shows the curve badge instead of a trend', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(),
        home: const Scaffold(
          body: Center(
            child: SizedBox(
              width: 260,
              height: 150,
              child: SensorCard(
                reading: TempReading(
                  key: 'TC0P',
                  label: 'CPU area',
                  value: 50,
                ),
                history: [50, 53, 56, 58, 61, 60],
                selected: true,
                onTap: null,
              ),
            ),
          ),
        ),
      ),
    );

    expect(find.text('CURVE'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
