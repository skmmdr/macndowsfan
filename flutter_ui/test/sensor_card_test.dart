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
}
