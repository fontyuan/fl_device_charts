import 'dart:math' as math;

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

Future<void> _pump(WidgetTester tester, ChartOption option) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: Center(
          child: SizedBox(
            width: 360,
            child: ChartView(option: option, height: 280, animationDuration: Duration.zero),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

List<num> _lineValues(int count) {
  return List<num>.generate(
    count,
    (int i) => 50 + 30 * math.sin(i / 20) + 10 * math.cos(i / 3.3),
  );
}

List<String> _categories(int count) => List<String>.generate(count, (int i) => '$i');

void main() {
  testWidgets('high-density lines skip symbols and labels even with sampling none, and restore after zoom',
      (WidgetTester tester) async {
    final List<num> values = _lineValues(1200);
    int formatCalls = 0;
    ChartOption option({LineSampling sampling = LineSampling.none, double zoomEnd = 1}) {
      return ChartOption(
        xAxes: <CategoryAxisOption>[CategoryAxisOption(data: _categories(1200))],
        dataZoom: DataZoomOption(start: 0, end: zoomEnd),
        series: <SeriesOption>[
          LineSeriesOption(
            name: 'L',
            data: values,
            sampling: sampling,
            showSymbol: true,
            label: LabelOption(
              show: true,
              formatter: (ChartLabelData data) {
                formatCalls++;
                return '${data.value}';
              },
            ),
          ),
        ],
      );
    }

    await _pump(tester, option());
    final ChartPainter dense = _painterOf(tester);
    expect(dense.layout.xAxes.single.visibleCount, 1200);
    _RecordingCanvas canvas = _paint(dense);
    expect(canvas.count(#drawPath), 1);
    expect(canvas.count(#drawCircle), 0);
    expect(formatCalls, 0);

    formatCalls = 0;
    await _pump(tester, option(zoomEnd: 0.01));
    final ChartPainter sparse = _painterOf(tester);
    expect(sparse.layout.xAxes.single.visibleCount, 12);
    formatCalls = 0;
    canvas = _paint(sparse);
    expect(canvas.count(#drawCircle), greaterThan(0));
    expect(formatCalls, 12);
  });

  testWidgets('widget data labels are not built at high density and return when zoomed into a sparse window',
      (WidgetTester tester) async {
    int builderCalls = 0;
    ChartOption option({double zoomEnd = 1}) {
      return ChartOption(
        xAxes: <CategoryAxisOption>[CategoryAxisOption(data: _categories(1200))],
        dataZoom: DataZoomOption(start: 0, end: zoomEnd),
        series: <SeriesOption>[
          LineSeriesOption(
            name: 'L',
            data: _lineValues(1200),
            label: LabelOption(
              show: true,
              builder: (BuildContext context, ChartLabelData data) {
                builderCalls++;
                return Text('W${data.dataIndex}');
              },
            ),
          ),
        ],
      );
    }

    await _pump(tester, option());
    expect(builderCalls, 0);
    expect(find.byKey(const ValueKey<String>('fl_device_charts_widget_label_0_0')), findsNothing);

    builderCalls = 0;
    await _pump(tester, option(zoomEnd: 0.01));
    expect(builderCalls, greaterThan(0));
    expect(find.byKey(const ValueKey<String>('fl_device_charts_widget_label_0_0')), findsOneWidget);
  });

  testWidgets('a dense bar series uses one batched Path and skips labels until the window is sparse',
      (WidgetTester tester) async {
    int formatCalls = 0;
    final List<num> values = List<num>.generate(500, (int i) => (i % 17) + 1);
    ChartOption option({double zoomEnd = 1}) {
      return ChartOption(
        xAxes: <CategoryAxisOption>[CategoryAxisOption(data: _categories(500))],
        dataZoom: DataZoomOption(start: 0, end: zoomEnd),
        series: <SeriesOption>[
          BarSeriesOption(
            name: 'B',
            data: values,
            barRadius: 4,
            label: LabelOption(
              show: true,
              formatter: (ChartLabelData data) {
                formatCalls++;
                return '${data.value}';
              },
            ),
          ),
        ],
      );
    }

    await _pump(tester, option());
    _RecordingCanvas canvas = _paint(_painterOf(tester));
    expect(canvas.count(#drawRRect), 0);
    // 500 类目时柱宽 < 2px：自动直角并批量 drawRawPoints（不走 Path 栅格化）。
    expect(canvas.count(#drawRawPoints), 1);
    expect(canvas.count(#drawPath), 0);
    expect(formatCalls, 0);

    formatCalls = 0;
    await _pump(tester, option(zoomEnd: 0.1));
    formatCalls = 0;
    canvas = _paint(_painterOf(tester));
    // 放大到 50 类目后柱宽 > 2px，保留 barRadius 并走圆角 Path。
    expect(canvas.count(#drawRawPoints), 0);
    expect(canvas.count(#drawPath), 1);
    expect(formatCalls, 50);
  });

  testWidgets('tooltip selection keeps the original category index in a high-density line chart',
      (WidgetTester tester) async {
    final List<num> values = _lineValues(1200);
    final ChartOption option = ChartOption(
      xAxes: <CategoryAxisOption>[CategoryAxisOption(data: _categories(1200))],
      tooltip: TooltipOption(
        dismissMode: TooltipDismissMode.alwaysShow,
        builder: (BuildContext context, ChartTooltipData data) {
          final ChartTooltipGroup group = data.groups.single;
          return Text('idx=${group.index}');
        },
      ),
      series: <SeriesOption>[
        LineSeriesOption(name: 'L', data: values, sampling: LineSampling.lttb),
      ],
    );
    await _pump(tester, option);
    final ChartPainter painter = _painterOf(tester);
    final Offset origin = tester.getTopLeft(_canvasFinder);
    const int targetIndex = 777;
    await tester.tapAt(
      origin + Offset(painter.layout.xAxes.single.xOf(targetIndex), painter.layout.plotRect.center.dy),
    );
    await tester.pump();
    expect(_painterOf(tester).activeIndices, <int?>[targetIndex]);
    expect(find.text('idx=777'), findsOneWidget);
  });

  test('large X axis label layout thins labels without measuring every category', () {
    const int count = 20000;
    final ChartLayout layout = computeChartLayout(
      size: const Size(360, 280),
      option: ChartOption(
        xAxes: <CategoryAxisOption>[CategoryAxisOption(data: _categories(count))],
        series: const <SeriesOption>[
          LineSeriesOption(name: 'L', data: <num>[1, 2, 3]),
        ],
      ),
      labelStyle: const TextStyle(fontSize: 11),
      textScaler: TextScaler.noScaling,
      textDirection: TextDirection.ltr,
    );
    final XAxisLayout axis = layout.xAxes.single;
    expect(axis.visibleCount, count);
    expect(axis.labels, isNotEmpty);
    expect(axis.labels.length, lessThan(100));
    for (final XAxisLabelLayout label in axis.labels) {
      expect(label.x, inInclusiveRange(axis.plotRect.left, axis.plotRect.right));
      expect(label.width, greaterThan(0));
    }
    // 抽样估算抽稀间隔后，标签索引应保持递增。
    for (int i = 1; i < axis.labels.length; i++) {
      expect(axis.labels[i].index, greaterThan(axis.labels[i - 1].index));
    }
  });
}
