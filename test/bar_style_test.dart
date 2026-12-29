import 'package:fl_device_charts/fl_device_charts.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _RecordingCanvas implements Canvas {
  final List<Invocation> calls = <Invocation>[];

  @override
  dynamic noSuchMethod(Invocation invocation) {
    calls.add(invocation);
    return null;
  }
}

Future<List<RRect>> _drawBars(WidgetTester tester, ChartOption option) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: Center(child: SizedBox(width: 360, child: ChartView(option: option, height: 260))),
      ),
    ),
  );
  await tester.pumpAndSettle();
  final ChartPainter painter = tester
      .widget<CustomPaint>(
        find.byWidgetPredicate((Widget widget) => widget is CustomPaint && widget.painter is ChartPainter),
      )
      .painter! as ChartPainter;
  final _RecordingCanvas canvas = _RecordingCanvas();
  painter.paint(canvas, painter.layout.size);
  return <RRect>[
    for (final Invocation call in canvas.calls)
      if (call.memberName == #drawRRect) call.positionalArguments[0] as RRect,
  ];
}

void main() {
  testWidgets('bars default to square corners unless barRadius is set', (WidgetTester tester) async {
    const ChartOption square = ChartOption(
      xAxes: <CategoryAxisOption>[CategoryAxisOption(data: <String>['A', 'B'])],
      series: <SeriesOption>[
        BarSeriesOption(name: '方', data: <num>[10, 20]),
      ],
    );
    final List<RRect> squareRects = await _drawBars(tester, square);
    expect(squareRects.length, 2);
    for (final RRect rect in squareRects) {
      expect(rect.tlRadiusX, 0);
      expect(rect.trRadiusX, 0);
      expect(rect.blRadiusX, 0);
      expect(rect.brRadiusX, 0);
    }

    const ChartOption rounded = ChartOption(
      xAxes: <CategoryAxisOption>[CategoryAxisOption(data: <String>['A', 'B'])],
      series: <SeriesOption>[
        BarSeriesOption(name: '圆', data: <num>[10, 20], barRadius: 4),
      ],
    );
    final List<RRect> roundedRects = await _drawBars(tester, rounded);
    expect(roundedRects.length, 2);
    expect(roundedRects.every((RRect rect) => rect.tlRadiusX == 4 && rect.blRadiusX == 0), isTrue);
  });
}
