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

  int count(Symbol member) => calls.where((Invocation call) => call.memberName == member).length;

  Iterable<Invocation> named(Symbol member) => calls.where((Invocation call) => call.memberName == member);
}

Finder get _canvasFinder => find.byWidgetPredicate(
      (Widget widget) => widget is CustomPaint && widget.painter is ChartPainter,
    );

ChartPainter _painterOf(WidgetTester tester) {
  return tester.widget<CustomPaint>(_canvasFinder).painter! as ChartPainter;
}

_RecordingCanvas _paint(ChartPainter painter) {
  final _RecordingCanvas canvas = _RecordingCanvas();
  painter.paint(canvas, painter.layout.size);
  return canvas;
}

Widget _wrap(ChartOption option, {double width = 360}) {
  return MaterialApp(
    home: Scaffold(
      body: Center(
        child: SizedBox(width: width, child: ChartView(option: option, height: 260)),
      ),
    ),
  );
}

Future<void> _pump(WidgetTester tester, ChartOption option, {double width = 360}) async {
  await tester.pumpWidget(_wrap(option, width: width));
  await tester.pumpAndSettle();
}

ChartOption _lineOption({
  LegendIconShape? symbolShape,
  LegendOption legend = const LegendOption(),
  LegendIconShape? legendIconShape,
  bool showSymbol = true,
  LabelOption label = const LabelOption(),
  List<num?> data = const <num?>[10, 20, 30],
  List<String> categories = const <String>['一', '二', '三'],
  double symbolSize = 10,
}) {
  return ChartOption(
    xAxes: <CategoryAxisOption>[CategoryAxisOption(data: categories)],
    legend: legend,
    series: <SeriesOption>[
      LineSeriesOption(
        name: '线',
        data: data,
        symbolShape: symbolShape,
        legendIconShape: legendIconShape,
        showSymbol: showSymbol,
        symbolSize: symbolSize,
        label: label,
      ),
    ],
  );
}

Iterable<Rect> _symbolRectsOfSize(_RecordingCanvas canvas, double size) {
  return canvas.named(#drawRect).map((Invocation call) => call.positionalArguments.first as Rect).where(
        (Rect rect) => (rect.width - size).abs() < 1e-6 && (rect.height - size).abs() < 1e-6,
      );
}

Iterable<Path> _symbolPathsOfSize(_RecordingCanvas canvas, double size) {
  return canvas.named(#drawPath).map((Invocation call) => call.positionalArguments.first as Path).where((Path path) {
    final Rect bounds = path.getBounds();
    return (bounds.width - size).abs() < 1e-6 && (bounds.height - size).abs() < 1e-6;
  });
}

List<Offset> _expectedPoints(ChartPainter painter) {
  final XAxisLayout xAxis = painter.layout.xAxes.first;
  final YAxisLayout yAxis = painter.layout.yAxes.first;
  final SeriesOption series = painter.option.series.first;
  return <Offset>[
    for (int i = 0; i < series.data.length; i++) Offset(xAxis.xOf(i), yAxis.yOf((series.data[i] ?? 0).toDouble())),
  ];
}

void main() {
  testWidgets('default line symbols are circles and legend shape changes do not affect them',
      (WidgetTester tester) async {
    await _pump(tester, _lineOption());
    _RecordingCanvas canvas = _paint(_painterOf(tester));
    expect(canvas.count(#drawCircle), 3);
    expect(canvas.count(#drawRect), 0);
    expect(canvas.count(#drawPath), 1); // 仅折线路径

    // 全局图例改成方形并覆盖系列图例为三角：数据点仍是圆。
    await _pump(
      tester,
      _lineOption(
        legend: const LegendOption(iconShape: LegendIconShape.square),
        legendIconShape: LegendIconShape.triangle,
      ),
    );
    final ChartPainter painter = _painterOf(tester);
    final List<ChartLegendIcon> icons = tester.widgetList<ChartLegendIcon>(find.byType(ChartLegendIcon)).toList();
    expect(icons.single.shape, LegendIconShape.triangle);
    canvas = _paint(painter);
    expect(canvas.count(#drawCircle), 3);
    expect(canvas.count(#drawRect), 0);
    expect(canvas.count(#drawPath), 1);
  });

  testWidgets('square symbolShape draws one square per symbol and the legend follows it by default',
      (WidgetTester tester) async {
    await _pump(tester, _lineOption(symbolShape: LegendIconShape.square));
    final ChartPainter painter = _painterOf(tester);
    expect(tester.widgetList<ChartLegendIcon>(find.byType(ChartLegendIcon)).single.shape, LegendIconShape.square);
    final _RecordingCanvas canvas = _paint(painter);
    expect(canvas.count(#drawCircle), 0);
    expect(canvas.count(#drawPath), 1); // 仅折线路径
    final List<Rect> rects = _symbolRectsOfSize(canvas, 10).toList();
    expect(rects.length, 3);
    final List<Offset> points = _expectedPoints(painter);
    for (int i = 0; i < 3; i++) {
      expect(rects[i].center.dx, closeTo(points[i].dx, 1e-6));
      expect(rects[i].center.dy, closeTo(points[i].dy, 1e-6));
    }
  });

  testWidgets('explicit legend shapes override the symbolShape default', (WidgetTester tester) async {
    await _pump(
      tester,
      _lineOption(
        symbolShape: LegendIconShape.square,
        legend: const LegendOption(iconShape: LegendIconShape.triangle),
      ),
    );
    expect(tester.widgetList<ChartLegendIcon>(find.byType(ChartLegendIcon)).single.shape, LegendIconShape.triangle);

    await _pump(
      tester,
      _lineOption(
        symbolShape: LegendIconShape.square,
        legend: const LegendOption(iconShape: LegendIconShape.triangle),
        legendIconShape: LegendIconShape.diamond,
      ),
    );
    expect(tester.widgetList<ChartLegendIcon>(find.byType(ChartLegendIcon)).single.shape, LegendIconShape.diamond);
  });

  testWidgets('axis pointer highlight follows the line symbolShape and size', (WidgetTester tester) async {
    await _pump(tester, _lineOption(symbolShape: LegendIconShape.square, symbolSize: 10));
    final ChartPainter painter = _painterOf(tester);
    final Offset origin = tester.getTopLeft(_canvasFinder);
    await tester.tapAt(origin + _expectedPoints(painter)[1]);
    await tester.pump();

    final ChartPainter after = _painterOf(tester);
    expect(after.activeIndices, <int?>[1]);
    final _RecordingCanvas canvas = _paint(after);
    // 3 个原始方形数据点（10）加上高亮外圈（15）与内点（12）；不画圆。
    expect(canvas.count(#drawCircle), 0);
    expect(_symbolRectsOfSize(canvas, 10).length, 3);
    expect(_symbolRectsOfSize(canvas, 15).length, 1);
    expect(_symbolRectsOfSize(canvas, 12).length, 1);

    await _pump(tester, _lineOption(symbolShape: LegendIconShape.diamond, symbolSize: 10));
    final ChartPainter diamondPainter = _painterOf(tester);
    await tester.tapAt(origin + _expectedPoints(diamondPainter)[1]);
    await tester.pump();
    final _RecordingCanvas diamondCanvas = _paint(_painterOf(tester));
    expect(diamondCanvas.count(#drawCircle), 0);
    expect(_symbolPathsOfSize(diamondCanvas, 10).length, 3);
    expect(_symbolPathsOfSize(diamondCanvas, 15).length, 1);
    expect(_symbolPathsOfSize(diamondCanvas, 12).length, 1);
  });

  testWidgets('triangle and diamond symbolShape use filled paths within the symbol square',
      (WidgetTester tester) async {
    for (final LegendIconShape shape in <LegendIconShape>[LegendIconShape.triangle, LegendIconShape.diamond]) {
      await _pump(tester, _lineOption(symbolShape: shape));
      final ChartPainter painter = _painterOf(tester);
      final _RecordingCanvas canvas = _paint(painter);
      expect(canvas.count(#drawCircle), 0);
      expect(canvas.count(#drawRect), 0);
      expect(canvas.count(#drawPath), 4); // 折线 + 3 个数据点
      final List<Path> symbolPaths = _symbolPathsOfSize(canvas, 10).toList();
      expect(symbolPaths.length, 3, reason: '$shape');
      final List<Offset> points = _expectedPoints(painter);
      for (int i = 0; i < 3; i++) {
        final Rect bounds = symbolPaths[i].getBounds();
        expect(bounds.center.dx, closeTo(points[i].dx, 1e-6), reason: '$shape');
        expect(bounds.center.dy, closeTo(points[i].dy, 1e-6), reason: '$shape');
        expect(symbolPaths[i].contains(points[i]), isTrue, reason: '$shape');
      }
    }
  });

  testWidgets('showSymbol false hides shaped symbols and keeps the single-point dot fallback',
      (WidgetTester tester) async {
    await _pump(tester, _lineOption(showSymbol: false, symbolShape: LegendIconShape.square));
    _RecordingCanvas canvas = _paint(_painterOf(tester));
    expect(canvas.count(#drawCircle), 0);
    expect(canvas.count(#drawRect), 0);
    expect(canvas.count(#drawPath), 1);

    // 单点分段（被 null 隔开的孤立点）仍按现状画半径 = lineWidth 的兜底圆点，不受 symbolShape 影响。
    await _pump(
      tester,
      _lineOption(
        showSymbol: false,
        symbolShape: LegendIconShape.square,
        data: const <num?>[10, null, 30],
        categories: const <String>['一', '二', '三'],
      ),
    );
    canvas = _paint(_painterOf(tester));
    expect(canvas.count(#drawCircle), 2);
    expect(canvas.count(#drawRect), 0);
    expect(canvas.count(#drawPath), 0);
    for (final Invocation call in canvas.named(#drawCircle)) {
      expect(call.positionalArguments[1] as double, closeTo(2.0, 1e-9)); // 默认 lineWidth = 2
    }
  });

  testWidgets('labels still render when showSymbol is false', (WidgetTester tester) async {
    await _pump(
      tester,
      _lineOption(showSymbol: false, data: const <num?>[10, 20], categories: const <String>['一', '二']),
    );
    final int withoutLabels = _paint(_painterOf(tester)).count(#drawParagraph);
    await _pump(
      tester,
      _lineOption(
        showSymbol: false,
        data: const <num?>[10, 20],
        categories: const <String>['一', '二'],
        label: const LabelOption(show: true),
      ),
    );
    final int withLabels = _paint(_painterOf(tester)).count(#drawParagraph);
    expect(withLabels - withoutLabels, 2);
  });
}
