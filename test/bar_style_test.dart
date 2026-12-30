import 'package:fl_device_charts/fl_device_charts.dart';
import 'package:fl_device_charts/src/render/bar_geometry.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _RecordingCanvas implements Canvas {
  final List<Invocation> calls = <Invocation>[];

  @override
  dynamic noSuchMethod(Invocation invocation) {
    calls.add(invocation);
    return null;
  }

  int count(Symbol member) => calls.where((Invocation call) => call.memberName == member).length;
}

Future<_RecordingCanvas> _paintBars(WidgetTester tester, ChartOption option) async {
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
  return canvas;
}

void main() {
  test('bar path helper defaults to square corners and respects requested radius', () {
    const Rect rect = Rect.fromLTWH(0, 0, 10, 20);
    expect(effectiveBarCornerRadius(rect: rect, requestedRadius: 0), 0);

    final Path square = Path();
    addBarToPath(square, rect: rect, radius: effectiveBarCornerRadius(rect: rect, requestedRadius: 0), positive: true);
    expect(square.getBounds(), rect);
    expect(square.contains(const Offset(0.5, 0.5)), isTrue);
    expect(square.contains(const Offset(9.5, 0.5)), isTrue);
    expect(square.contains(const Offset(0.5, 19.5)), isTrue);

    final double roundedRadius = effectiveBarCornerRadius(rect: rect, requestedRadius: 4);
    expect(roundedRadius, 4);
    final Path positiveRounded = Path();
    addBarToPath(positiveRounded, rect: rect, radius: roundedRadius, positive: true);
    expect(positiveRounded.getBounds(), rect);
    expect(positiveRounded.contains(const Offset(0.5, 0.5)), isFalse);
    expect(positiveRounded.contains(const Offset(9.5, 0.5)), isFalse);
    expect(positiveRounded.contains(const Offset(0.5, 19.5)), isTrue);
    expect(positiveRounded.contains(const Offset(5, 10)), isTrue);

    final Path negativeRounded = Path();
    addBarToPath(negativeRounded, rect: rect, radius: roundedRadius, positive: false);
    expect(negativeRounded.contains(const Offset(0.5, 0.5)), isTrue);
    expect(negativeRounded.contains(const Offset(0.5, 19.5)), isFalse);
    expect(negativeRounded.contains(const Offset(9.5, 19.5)), isFalse);
  });

  test('bars narrower than 2 logical pixels force square corners even with barRadius', () {
    const Rect thin = Rect.fromLTWH(0, 0, 1.5, 40);
    expect(effectiveBarCornerRadius(rect: thin, requestedRadius: 4), 0);
    final Path path = Path();
    addBarToPath(path, rect: thin, radius: effectiveBarCornerRadius(rect: thin, requestedRadius: 4), positive: true);
    expect(path.contains(const Offset(0.2, 0.2)), isTrue);
    expect(path.contains(const Offset(1.3, 0.2)), isTrue);
  });

  testWidgets('a bar series is drawn as one batched Path instead of per-bar draw calls',
      (WidgetTester tester) async {
    const ChartOption option = ChartOption(
      xAxes: <CategoryAxisOption>[CategoryAxisOption(data: <String>['A', 'B', 'C'])],
      series: <SeriesOption>[
        BarSeriesOption(name: '柱', data: <num>[10, 20, 30], barRadius: 4),
      ],
    );
    final _RecordingCanvas canvas = await _paintBars(tester, option);
    expect(canvas.count(#drawRRect), 0);
    expect(canvas.count(#drawRect), 0);
    expect(canvas.count(#drawPath), 1);
  });
}
