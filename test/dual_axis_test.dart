import 'dart:ui' show Paragraph;

import 'package:fl_device_charts/fl_device_charts.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const TextStyle _labelStyle = TextStyle(fontSize: 11);
const Size _canvasSize = Size(400, 300);

ChartLayout _layoutOf(
  ChartOption option, {
  Size size = _canvasSize,
  double zoomStart = 0,
  double zoomEnd = 1,
  Set<int> hiddenSeries = const <int>{},
}) {
  return computeChartLayout(
    size: size,
    option: option,
    labelStyle: _labelStyle,
    textScaler: TextScaler.noScaling,
    textDirection: TextDirection.ltr,
    zoomStart: zoomStart,
    zoomEnd: zoomEnd,
    hiddenSeries: hiddenSeries,
  );
}

ChartOption _singleAxisOption() {
  return const ChartOption(
    xAxes: <CategoryAxisOption>[
      CategoryAxisOption(data: <String>['一', '二', '三', '四']),
    ],
    series: <SeriesOption>[
      LineSeriesOption(name: 'A', data: <num>[10, 20, 30, 40]),
    ],
  );
}

ChartOption _dualAxisOption({SplitLineOption rightSplitLine = const SplitLineOption()}) {
  return ChartOption(
    xAxes: const <CategoryAxisOption>[
      CategoryAxisOption(data: <String>['一', '二', '三', '四']),
      CategoryAxisOption(data: <String>['A', 'B', 'C']),
    ],
    yAxes: <ValueAxisOption>[
      const ValueAxisOption(name: '左轴'),
      ValueAxisOption(name: '右轴', formatter: (num v) => '$v%', splitLine: rightSplitLine),
    ],
    series: const <SeriesOption>[
      LineSeriesOption(name: '左线', data: <num>[100, 200, 150, 180]),
      BarSeriesOption(name: '右柱', data: <num>[0.2, 0.5, 0.4], xAxisIndex: 1, yAxisIndex: 1),
    ],
  );
}

Widget _wrap(
  ChartOption option, {
  double width = 360,
  double height = 280,
  Duration legendAnimationDuration = const Duration(milliseconds: 250),
}) {
  return MaterialApp(
    home: Scaffold(
      body: Center(
        child: SizedBox(
          width: width,
          child: ChartView(option: option, height: height, legendAnimationDuration: legendAnimationDuration),
        ),
      ),
    ),
  );
}

Finder get _canvasFinder => find.byWidgetPredicate(
      (Widget widget) => widget is CustomPaint && widget.painter is ChartPainter,
    );

ChartPainter _painterOf(WidgetTester tester) {
  return tester.widget<CustomPaint>(_canvasFinder).painter! as ChartPainter;
}

class _RecordedGridLine {
  const _RecordedGridLine(this.y, this.alpha);

  final double y;
  final double alpha;
}

class _LabelRecordingCanvas implements Canvas {
  final List<Offset> paragraphOffsets = <Offset>[];
  final List<_RecordedGridLine> gridLines = <_RecordedGridLine>[];

  @override
  void drawParagraph(Paragraph paragraph, Offset offset) {
    paragraphOffsets.add(offset);
  }

  @override
  void drawLine(Offset p1, Offset p2, Paint paint) {
    if ((p1.dy - p2.dy).abs() < 1e-6 && (p1.dx - p2.dx).abs() > 1e-6) {
      gridLines.add(_RecordedGridLine(p1.dy, paint.color.a));
    }
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

List<_RecordedGridLine> _gridLinesOf(ChartPainter painter) {
  final _LabelRecordingCanvas canvas = _LabelRecordingCanvas();
  painter.paint(canvas, painter.layout.size);
  return canvas.gridLines;
}

Future<void> _pump(
  WidgetTester tester,
  ChartOption option, {
  Duration legendAnimationDuration = const Duration(milliseconds: 250),
}) async {
  await tester.pumpWidget(_wrap(option, legendAnimationDuration: legendAnimationDuration));
  await tester.pumpAndSettle();
}

void main() {
  group('validateChartOption', () {
    test('accepts single and dual axis configurations', () {
      expect(() => validateChartOption(_singleAxisOption()), returnsNormally);
      expect(() => validateChartOption(_dualAxisOption()), returnsNormally);
      const ChartOption reversed = ChartOption(
        xAxes: <CategoryAxisOption>[
          CategoryAxisOption(data: <String>['a'], position: XAxisPosition.top),
          CategoryAxisOption(data: <String>['b']),
        ],
        yAxes: <ValueAxisOption>[
          ValueAxisOption(position: YAxisPosition.right),
          ValueAxisOption(),
        ],
        series: <SeriesOption>[
          LineSeriesOption(name: 's', data: <num>[1, 2], xAxisIndex: 1, yAxisIndex: 1),
        ],
      );
      expect(() => validateChartOption(reversed), returnsNormally);
    });

    test('rejects invalid axis counts', () {
      const ChartOption noX = ChartOption(xAxes: <CategoryAxisOption>[], series: <SeriesOption>[]);
      const ChartOption noY = ChartOption(
        xAxes: <CategoryAxisOption>[CategoryAxisOption(data: <String>['a'])],
        yAxes: <ValueAxisOption>[],
        series: <SeriesOption>[],
      );
      const ChartOption threeX = ChartOption(
        xAxes: <CategoryAxisOption>[
          CategoryAxisOption(data: <String>['a']),
          CategoryAxisOption(data: <String>['b']),
          CategoryAxisOption(data: <String>['c']),
        ],
        series: <SeriesOption>[],
      );
      const ChartOption threeY = ChartOption(
        xAxes: <CategoryAxisOption>[CategoryAxisOption(data: <String>['a'])],
        yAxes: <ValueAxisOption>[ValueAxisOption(), ValueAxisOption(), ValueAxisOption()],
        series: <SeriesOption>[],
      );
      expect(() => validateChartOption(noX), throwsArgumentError);
      expect(() => validateChartOption(noY), throwsArgumentError);
      expect(() => validateChartOption(threeX), throwsArgumentError);
      expect(() => validateChartOption(threeY), throwsArgumentError);
    });

    test('rejects conflicting axis positions', () {
      const ChartOption bothBottom = ChartOption(
        xAxes: <CategoryAxisOption>[
          CategoryAxisOption(data: <String>['a'], position: XAxisPosition.bottom),
          CategoryAxisOption(data: <String>['b'], position: XAxisPosition.bottom),
        ],
        series: <SeriesOption>[],
      );
      const ChartOption bothLeft = ChartOption(
        xAxes: <CategoryAxisOption>[CategoryAxisOption(data: <String>['a'])],
        yAxes: <ValueAxisOption>[
          ValueAxisOption(position: YAxisPosition.left),
          ValueAxisOption(position: YAxisPosition.left),
        ],
        series: <SeriesOption>[],
      );
      // 索引 0 显式 top 时，索引 1 默认取相反侧 bottom，并不冲突。
      const ChartOption topAndDefault = ChartOption(
        xAxes: <CategoryAxisOption>[
          CategoryAxisOption(data: <String>['a'], position: XAxisPosition.top),
          CategoryAxisOption(data: <String>['b']),
        ],
        series: <SeriesOption>[],
      );
      expect(() => validateChartOption(bothBottom), throwsArgumentError);
      expect(() => validateChartOption(bothLeft), throwsArgumentError);
      expect(() => validateChartOption(topAndDefault), returnsNormally);
    });

    test('rejects out-of-range series axis indices', () {
      const ChartOption badX = ChartOption(
        xAxes: <CategoryAxisOption>[CategoryAxisOption(data: <String>['a'])],
        series: <SeriesOption>[
          LineSeriesOption(name: 's', data: <num>[1], xAxisIndex: 1),
        ],
      );
      const ChartOption negativeY = ChartOption(
        xAxes: <CategoryAxisOption>[CategoryAxisOption(data: <String>['a'])],
        series: <SeriesOption>[
          LineSeriesOption(name: 's', data: <num>[1], yAxisIndex: -1),
        ],
      );
      expect(() => validateChartOption(badX), throwsArgumentError);
      expect(() => validateChartOption(negativeY), throwsArgumentError);
    });

    test('computeChartLayout throws even when data is empty', () {
      const ChartOption noX = ChartOption(xAxes: <CategoryAxisOption>[], series: <SeriesOption>[]);
      expect(() => _layoutOf(noX), throwsArgumentError);
    });

    testWidgets('ChartView validates before showing the empty placeholder', (WidgetTester tester) async {
      const ChartOption invalid = ChartOption(
        xAxes: <CategoryAxisOption>[],
        series: <SeriesOption>[],
      );
      await tester.pumpWidget(_wrap(invalid));
      expect(tester.takeException(), isA<ArgumentError>());
      expect(find.text('暂无数据'), findsNothing);
    });
  });

  group('ChartLayout dual axes', () {
    test('resolves default positions and keeps independent per-axis windows', () {
      final ChartLayout layout = _layoutOf(_dualAxisOption());
      expect(layout.isDrawable, isTrue);
      expect(layout.xAxes.length, 2);
      expect(layout.yAxes.length, 2);
      expect(layout.xAxes[0].position, XAxisPosition.bottom);
      expect(layout.xAxes[1].position, XAxisPosition.top);
      expect(layout.yAxes[0].position, YAxisPosition.left);
      expect(layout.yAxes[1].position, YAxisPosition.right);

      final XAxisLayout bottom = layout.xAxes[0];
      final XAxisLayout top = layout.xAxes[1];
      expect(bottom.totalCount, 4);
      expect(top.totalCount, 3);
      expect(bottom.bandStep, closeTo(layout.plotRect.width / 4, 1e-9));
      expect(top.bandStep, closeTo(layout.plotRect.width / 3, 1e-9));
      expect(bottom.xOf(0), closeTo(layout.plotRect.left + bottom.bandStep * 0.5, 1e-9));
      expect(top.xOf(0), closeTo(layout.plotRect.left + top.bandStep * 0.5, 1e-9));
      expect(layout.xOf(0, 1), bottom.xOf(1));
      expect(layout.xOf(1, 1), top.xOf(1));
      expect(layout.xOf(2, 0), isNaN);
      expect(layout.indexAtX(2, layout.plotRect.center.dx), isNull);
      expect(layout.indexAtX(0, bottom.xOf(2)), 2);
      expect(layout.indexAtX(1, top.xOf(1)), 1);
      expect(layout.indexAtX(0, layout.plotRect.left - 100), bottom.firstIndex);
      expect(layout.indexAtX(0, layout.plotRect.right + 100), bottom.lastIndex);
    });

    test('keeps the single-axis right inset and adds right inset only when a right axis exists', () {
      final ChartLayout single = _layoutOf(_singleAxisOption());
      expect(single.plotRect.right, closeTo(_canvasSize.width - 12, 1e-9));
      expect(single.plotRect.left, greaterThan(8));

      final ChartLayout dual = _layoutOf(_dualAxisOption());
      expect(dual.yAxes[1].position, YAxisPosition.right);
      expect(dual.plotRect.right, lessThan(_canvasSize.width - 12));
      expect(dual.plotRect.right, greaterThan(_canvasSize.width - 12 - 120));
    });

    test('computes each Y axis ticks from its bound series and honors splitLine', () {
      final ChartLayout layout = _layoutOf(_dualAxisOption(rightSplitLine: const SplitLineOption(show: false)));
      final YAxisLayout left = layout.yAxes[0];
      final YAxisLayout right = layout.yAxes[1];
      expect(left.ticks.min, 0);
      expect(right.ticks.min, 0);
      expect(right.ticks.max, greaterThanOrEqualTo(0.5));
      expect(left.showSplitLine, isTrue);
      expect(right.showSplitLine, isFalse);
      expect(layout.yOf(0, left.ticks.min), closeTo(layout.plotRect.bottom, 1e-9));
      expect(layout.yOf(0, left.ticks.max), closeTo(layout.plotRect.top, 1e-9));
      expect(layout.yOf(1, right.ticks.max), closeTo(layout.plotRect.top, 1e-9));
      expect(layout.yOf(-1, 0), isNaN);
      expect(layout.yAxes[1].yOf(0), closeTo(layout.plotRect.bottom, 1e-9));
    });

    test('uses empty-axis sentinels without dividing by zero', () {
      const ChartOption option = ChartOption(
        xAxes: <CategoryAxisOption>[
          CategoryAxisOption(data: <String>['一', '二']),
          CategoryAxisOption(data: <String>[]),
        ],
        series: <SeriesOption>[
          LineSeriesOption(name: 'A', data: <num>[1, 2]),
        ],
      );
      final ChartLayout layout = _layoutOf(option);
      expect(layout.isDrawable, isTrue);
      expect(layout.xAxes.length, 2);
      final XAxisLayout empty = layout.xAxes[1];
      expect(empty.totalCount, 0);
      expect(empty.firstIndex, 0);
      expect(empty.lastIndex, -1);
      expect(empty.bandStep, 0);
      expect(empty.windowStart, 0);
      expect(empty.windowSpan, 0);
      expect(empty.labels, isEmpty);
      expect(empty.visibleCount, 0);
      expect(empty.isVisible(0), isFalse);
      expect(empty.xOf(0).isNaN, isTrue);
      expect(empty.indexAtX(layout.plotRect.center.dx), isNull);
      expect(layout.xAxes[0].visibleCount, 2);
      expect(layout.xAxes[0].xOf(1).isFinite, isTrue);
    });

    test('returns non-drawable sentinels when plotRect has no positive area', () {
      final ChartLayout layout = _layoutOf(_singleAxisOption(), size: const Size(4, 4));
      expect(layout.isDrawable, isFalse);
      expect(layout.plotRect, Rect.zero);
      expect(layout.xAxes, isEmpty);
      expect(layout.yAxes, isEmpty);
      expect(layout.xOf(0, 0).isNaN, isTrue);
      expect(layout.indexAtX(0, 1), isNull);
      expect(layout.yOf(0, 1).isNaN, isTrue);
    });

    test('normalizes zoom before applying to each axis', () {
      final ChartOption option = _dualAxisOption();
      final ChartLayout full = _layoutOf(option);
      final List<List<double>> fallbackInputs = <List<double>>[
        <double>[-0.5, 1.5],
        <double>[0.8, 0.2],
        <double>[0.5, 0.5],
        <double>[0.5, double.infinity],
        <double>[double.negativeInfinity, 0.8],
        <double>[double.nan, 0.8],
        <double>[0.2, double.nan],
      ];
      for (final List<double> input in fallbackInputs) {
        final ChartLayout layout = _layoutOf(option, zoomStart: input[0], zoomEnd: input[1]);
        expect(layout.xAxes[0].firstIndex, full.xAxes[0].firstIndex, reason: 'zoom $input');
        expect(layout.xAxes[0].lastIndex, full.xAxes[0].lastIndex, reason: 'zoom $input');
        expect(layout.xAxes[1].firstIndex, full.xAxes[1].firstIndex, reason: 'zoom $input');
        expect(layout.xAxes[1].lastIndex, full.xAxes[1].lastIndex, reason: 'zoom $input');
      }

      final ChartLayout half = _layoutOf(option, zoomStart: 0, zoomEnd: 0.5);
      expect(half.xAxes[0].firstIndex, 0);
      expect(half.xAxes[0].lastIndex, 1);
      expect(half.xAxes[0].visibleCount, 2);
      expect(half.xAxes[1].firstIndex, 0);
      expect(half.xAxes[1].lastIndex, 0);
      expect(half.yAxes[0].ticks.min, full.yAxes[0].ticks.min);
      expect(half.yAxes[0].ticks.max, full.yAxes[0].ticks.max);
    });

    test('hiddenSeries rescales from visible data and falls back to all data when none remain', () {
      const ChartOption option = ChartOption(
        xAxes: <CategoryAxisOption>[
          CategoryAxisOption(data: <String>['一', '二']),
        ],
        series: <SeriesOption>[
          LineSeriesOption(name: 'A', data: <num>[100, 200]),
          LineSeriesOption(name: 'B', data: <num>[1000, 1200]),
        ],
      );
      final ValueAxisTicks full = _layoutOf(option).yAxes.single.ticks;
      final ValueAxisTicks onlyA = _layoutOf(option, hiddenSeries: <int>{1}).yAxes.single.ticks;
      final ValueAxisTicks onlyB = _layoutOf(option, hiddenSeries: <int>{0}).yAxes.single.ticks;
      final ValueAxisTicks none = _layoutOf(option, hiddenSeries: <int>{0, 1}).yAxes.single.ticks;
      expect(full.min, 0);
      expect(onlyA.min, 0);
      expect(onlyA.max, 250);
      expect(onlyA.max, lessThan(full.max));
      // 隐藏低值系列后剩余高值系列的最大值不变，而 0 基线固定，刻度也保持不变。
      expect(onlyB.max, full.max);
      expect(none.min, full.min);
      expect(none.max, full.max);
      expect(none.interval, full.interval);
      expect(none.values, full.values);
    });

    test('single axis only falls back to all bound series when every bound series is hidden', () {
      const ChartOption option = ChartOption(
        xAxes: <CategoryAxisOption>[
          CategoryAxisOption(data: <String>['一', '二']),
        ],
        series: <SeriesOption>[
          LineSeriesOption(name: '可见但无值', data: <num?>[null, null]),
          LineSeriesOption(name: '隐藏有值', data: <num>[1000, 1200]),
        ],
      );
      // 可见系列存在但没有有限值：保持空轴 0..1，不借用隐藏系列的范围。
      final ValueAxisTicks visibleWithoutFinite =
          _layoutOf(option, hiddenSeries: <int>{1}).yAxes.single.ticks;
      expect(visibleWithoutFinite.min, 0);
      expect(visibleWithoutFinite.max, 1);
      // 所有绑定系列都被隐藏时才回退到全部绑定系列的完整范围。
      final ValueAxisTicks everyBoundHidden =
          _layoutOf(option, hiddenSeries: <int>{0, 1}).yAxes.single.ticks;
      expect(everyBoundHidden.max, greaterThanOrEqualTo(1200));
    });

    test('places top axis labels within canvas and deduplicates overlapping positions safely', () {
      final ChartLayout layout = _layoutOf(_dualAxisOption());
      final XAxisLayout top = layout.xAxes[1];
      expect(top.labels, isNotEmpty);
      for (final XAxisLabelLayout label in top.labels) {
        expect(label.x, greaterThanOrEqualTo(layout.plotRect.left));
        expect(label.x, lessThanOrEqualTo(layout.plotRect.right));
      }
      final XAxisLayout bottom = layout.xAxes[0];
      expect(bottom.labels, isNotEmpty);
      expect(layout.plotRect.top, greaterThan(8 + _labelStyle.fontSize!));
    });
  });

  group('ChartView dual axes', () {
    testWidgets('renders dual axes with empty secondary categories without exceptions',
        (WidgetTester tester) async {
      const ChartOption option = ChartOption(
        xAxes: <CategoryAxisOption>[
          CategoryAxisOption(data: <String>['一', '二']),
          CategoryAxisOption(data: <String>[], position: XAxisPosition.top),
        ],
        series: <SeriesOption>[
          LineSeriesOption(name: 'A', data: <num>[1, 2]),
        ],
      );
      await _pump(tester, option);
      expect(tester.takeException(), isNull);
      final ChartPainter painter = _painterOf(tester);
      expect(painter.layout.xAxes.length, 2);
      expect(painter.layout.xAxes[1].totalCount, 0);
    });

    testWidgets('dual Y axes keep their ticks fixed when legend toggles series', (WidgetTester tester) async {
      const ChartOption option = ChartOption(
        xAxes: <CategoryAxisOption>[
          CategoryAxisOption(data: <String>['一', '二']),
        ],
        yAxes: <ValueAxisOption>[
          ValueAxisOption(name: '左轴'),
          ValueAxisOption(name: '右轴'),
        ],
        series: <SeriesOption>[
          LineSeriesOption(name: '左线1', data: <num>[10, 30]),
          LineSeriesOption(name: '左线2', data: <num>[100, 120]),
          LineSeriesOption(name: '右线1', data: <num>[100, 300], yAxisIndex: 1),
          LineSeriesOption(name: '右线2', data: <num>[500, 700], yAxisIndex: 1),
        ],
      );
      await _pump(tester, option);
      final ValueAxisTicks initialLeft = _painterOf(tester).layout.yAxes[0].ticks;
      final ValueAxisTicks initialRight = _painterOf(tester).layout.yAxes[1].ticks;
      void expectTicks(ValueAxisTicks actual, ValueAxisTicks expected) {
        expect(actual.min, expected.min);
        expect(actual.max, expected.max);
        expect(actual.interval, expected.interval);
        expect(actual.values, expected.values);
      }
      // 双 Y 轴时两条轴都按全部绑定系列计算并保持固定，逐个隐藏/恢复图例都不改变刻度。
      for (final int index in <int>[0, 1, 2, 3]) {
        await tester.tap(find.byKey(ValueKey<String>('fl_device_charts_legend_$index')));
        await tester.pumpAndSettle();
        expectTicks(_painterOf(tester).layout.yAxes[0].ticks, initialLeft);
        expectTicks(_painterOf(tester).layout.yAxes[1].ticks, initialRight);
        expect(_painterOf(tester).axisTransition, isNull);
      }
      // 全部系列隐藏后依然保持初始完整范围，而不是 0..1。
      expectTicks(_painterOf(tester).layout.yAxes[0].ticks, initialLeft);
      expectTicks(_painterOf(tester).layout.yAxes[1].ticks, initialRight);
    });

    testWidgets('series data labels on both Y axes follow legend visibility', (WidgetTester tester) async {
      final ChartOption option = ChartOption(
        xAxes: const <CategoryAxisOption>[
          CategoryAxisOption(data: <String>['一', '二']),
        ],
        yAxes: const <ValueAxisOption>[ValueAxisOption(), ValueAxisOption()],
        series: <SeriesOption>[
          LineSeriesOption(
            name: 'L',
            data: const <num>[10, 30],
            label: LabelOption(
              show: true,
              builder: (BuildContext context, ChartLabelData data) => Text('L${data.value}'),
            ),
          ),
          LineSeriesOption(
            name: 'R',
            data: const <num>[100, 300],
            yAxisIndex: 1,
            label: LabelOption(
              show: true,
              builder: (BuildContext context, ChartLabelData data) => Text('R${data.value}'),
            ),
          ),
        ],
      );
      await _pump(tester, option);
      expect(find.text('L10'), findsOneWidget);
      expect(find.text('L30'), findsOneWidget);
      expect(find.text('R100'), findsOneWidget);
      expect(find.text('R300'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey<String>('fl_device_charts_legend_0')));
      await tester.pumpAndSettle();
      expect(find.text('L10'), findsNothing);
      expect(find.text('L30'), findsNothing);
      expect(find.text('R100'), findsOneWidget);
      expect(find.text('R300'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey<String>('fl_device_charts_legend_0')));
      await tester.pumpAndSettle();
      expect(find.text('L10'), findsOneWidget);
      expect(find.text('L30'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey<String>('fl_device_charts_legend_1')));
      await tester.pumpAndSettle();
      expect(find.text('R100'), findsNothing);
      expect(find.text('R300'), findsNothing);
      expect(find.text('L10'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey<String>('fl_device_charts_legend_1')));
      await tester.pumpAndSettle();
      expect(find.text('R100'), findsOneWidget);
      expect(find.text('R300'), findsOneWidget);
    });

    testWidgets('hiding a bar series keeps the zero baseline of its Y axis', (WidgetTester tester) async {
      const ChartOption option = ChartOption(
        xAxes: <CategoryAxisOption>[
          CategoryAxisOption(data: <String>['一', '二']),
        ],
        series: <SeriesOption>[
          LineSeriesOption(name: '线', data: <num>[110, 260]),
          BarSeriesOption(name: '柱', data: <num>[180, 240]),
        ],
      );
      await _pump(tester, option);
      final ValueAxisTicks before = _painterOf(tester).layout.yAxes.single.ticks;
      expect(before.min, 0);
      expect(before.max, 300);

      await tester.tap(find.byKey(const ValueKey<String>('fl_device_charts_legend_1')));
      await tester.pumpAndSettle();
      final ValueAxisTicks after = _painterOf(tester).layout.yAxes.single.ticks;
      // 隐藏柱状系列后仍保留柱状语义的 0 基线，而不是把最小值抬到 100。
      expect(after.min, 0);
      expect(after.max, before.max);
      expect(after.interval, before.interval);
      expect(after.values, before.values);
    });

    testWidgets('legend toggle interpolates the Y axis range during the visibility animation',
        (WidgetTester tester) async {
      const ChartOption option = ChartOption(
        xAxes: <CategoryAxisOption>[
          CategoryAxisOption(data: <String>['一', '二']),
        ],
        series: <SeriesOption>[
          LineSeriesOption(name: '低', data: <num>[80, 100]),
          LineSeriesOption(name: '高', data: <num>[105, 125]),
        ],
      );
      await _pump(
        tester,
        option,
        legendAnimationDuration: const Duration(milliseconds: 200),
      );
      final ValueAxisTicks oldTicks = _painterOf(tester).layout.yAxes.single.ticks;
      final double oldY = _painterOf(tester).layout.yOf(0, 95);

      await tester.tap(find.byKey(const ValueKey<String>('fl_device_charts_legend_1')));
      await tester.pump();
      // 动画起点仍使用旧刻度，避免点击瞬间剩余的线直接跳到新比例。
      expect(_painterOf(tester).layout.yAxes.single.ticks.min, oldTicks.min);
      expect(_painterOf(tester).layout.yAxes.single.ticks.max, oldTicks.max);
      expect(_painterOf(tester).axisTransition, isNotNull);
      expect(_painterOf(tester).axisTransition!.progress, 0);

      await tester.pump(const Duration(milliseconds: 50));
      final ChartPainter mid = _painterOf(tester);
      final ValueAxisTicks midTicks = mid.layout.yAxes.single.ticks;
      expect(mid.axisTransition, isNotNull);
      expect(mid.axisTransition!.progress, greaterThan(0));
      expect(mid.axisTransition!.progress, lessThan(1));
      expect(mid.axisTransition!.immediateAxisIndices, isEmpty);
      expect(mid.axisTransition!.to.yAxes.single.ticks.max, lessThan(oldTicks.max));
      expect(midTicks.max, lessThan(oldTicks.max));
      expect(mid.layout.yOf(0, 95), isNot(closeTo(oldY, 1e-6)));

      // 图例显隐（200ms）结束时，Y 轴刻度过渡（2 倍时长 = 400ms）才进行到一半，
      // 且改用 easeInOutCubic：开始与结束都更缓，不再前段冲得很快。
      await tester.pump(const Duration(milliseconds: 150));
      final ChartPainter half = _painterOf(tester);
      expect(half.axisTransition, isNotNull);
      expect(half.axisTransition!.progress, closeTo(0.5, 0.02));
      expect(half.visibility![1], 0);
      final ValueAxisTicks halfTicks = half.layout.yAxes.single.ticks;
      expect(halfTicks.max, lessThan(midTicks.max));

      await tester.pumpAndSettle();
      final ChartPainter done = _painterOf(tester);
      expect(done.axisTransition, isNull);
      expect(done.layout.yAxes.single.ticks.max, lessThan(halfTicks.max));
      expect(tester.takeException(), isNull);
    });

    testWidgets('large Y range changes switch ticks immediately while series still animate',
        (WidgetTester tester) async {
      const ChartOption option = ChartOption(
        xAxes: <CategoryAxisOption>[
          CategoryAxisOption(data: <String>['一', '二']),
        ],
        series: <SeriesOption>[
          LineSeriesOption(name: '低', data: <num>[10, 20]),
          LineSeriesOption(name: '高', data: <num>[500, 600]),
        ],
      );
      await _pump(
        tester,
        option,
        legendAnimationDuration: const Duration(milliseconds: 200),
      );
      final ValueAxisTicks oldTicks = _painterOf(tester).layout.yAxes.single.ticks;

      await tester.tap(find.byKey(const ValueKey<String>('fl_device_charts_legend_1')));
      await tester.pump();
      final ChartPainter start = _painterOf(tester);
      expect(start.axisTransition, isNotNull);
      expect(start.axisTransition!.immediateAxisIndices, contains(0));
      final ValueAxisTicks targetTicks = start.axisTransition!.to.yAxes.single.ticks;
      expect(targetTicks.max, lessThan(oldTicks.max));
      expect(start.axisTransition!.from.yAxes.single.ticks.max, oldTicks.max);
      expect(start.axisTransition!.progress, 0);

      await tester.pump(const Duration(milliseconds: 150));
      final ChartPainter mid = _painterOf(tester);
      expect(mid.axisTransition, isNotNull);
      expect(mid.axisTransition!.immediateAxisIndices, contains(0));
      expect(mid.axisTransition!.to.yAxes.single.ticks.max, targetTicks.max);
      // 系列的数据映射仍在旧/新范围之间平滑插值。
      expect(mid.layout.yAxes.single.ticks.max, lessThan(oldTicks.max));
      expect(mid.layout.yAxes.single.ticks.max, greaterThan(targetTicks.max));

      await tester.pumpAndSettle();
      final ChartPainter done = _painterOf(tester);
      expect(done.axisTransition, isNull);
      expect(done.layout.yAxes.single.ticks.max, targetTicks.max);
      expect(tester.takeException(), isNull);
    });

    testWidgets('rapid legend re-toggle continues the Y axis transition from the current frame',
        (WidgetTester tester) async {
      // 两条折线的值域变化都在 30% 以内，两次切换都走平滑刻度过渡。
      const ChartOption option = ChartOption(
        xAxes: <CategoryAxisOption>[
          CategoryAxisOption(data: <String>['一', '二']),
        ],
        series: <SeriesOption>[
          LineSeriesOption(name: '低', data: <num>[300, 350]),
          LineSeriesOption(name: '高', data: <num>[400, 450]),
        ],
      );
      await _pump(
        tester,
        option,
        legendAnimationDuration: const Duration(milliseconds: 200),
      );
      final double initialMax = _painterOf(tester).layout.yAxes.single.ticks.max;
      expect(initialMax, 500);

      await tester.tap(find.byKey(const ValueKey<String>('fl_device_charts_legend_1')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 150));
      final ChartPainter beforeSecondTap = _painterOf(tester);
      final double midMax = beforeSecondTap.layout.yAxes.single.ticks.max;
      expect(beforeSecondTap.axisTransition, isNotNull);
      expect(beforeSecondTap.axisTransition!.immediateAxisIndices, isEmpty);
      expect(midMax, greaterThan(400));
      expect(midMax, lessThan(initialMax));
      final List<_RecordedGridLine> linesBeforeInterrupt = _gridLinesOf(beforeSecondTap);
      expect(linesBeforeInterrupt, isNotEmpty);
      // 中断前已是旧/新刻度的交叉淡化状态，存在半透明网格层。
      expect(linesBeforeInterrupt.any((_RecordedGridLine line) => line.alpha < 0.999), isTrue);

      // 中途再次点击恢复高值系列：下一帧必须从当前插值值域续接，而不是跳回 500 或 400。
      await tester.tap(find.byKey(const ValueKey<String>('fl_device_charts_legend_1')));
      await tester.pump();
      final ChartPainter afterSecondTap = _painterOf(tester);
      expect(afterSecondTap.axisTransition, isNotNull);
      expect(afterSecondTap.axisTransition!.progress, 0);
      expect(afterSecondTap.axisTransition!.hasCapturedVisual, isTrue);
      expect(afterSecondTap.axisTransition!.from.yAxes.single.ticks.max, closeTo(midMax, 1e-9));
      expect(afterSecondTap.layout.yAxes.single.ticks.max, closeTo(midMax, 1e-9));
      expect(afterSecondTap.axisTransition!.to.yAxes.single.ticks.max, initialMax);
      expect(afterSecondTap.axisTransition!.immediateAxisIndices, isEmpty);
      // 绘制层同样续接：旧/新刻度集、位置与各自透明度在下一帧必须和中断前完全一致。
      final List<_RecordedGridLine> linesAfterInterrupt = _gridLinesOf(afterSecondTap);
      expect(linesAfterInterrupt.length, linesBeforeInterrupt.length);
      for (int i = 0; i < linesBeforeInterrupt.length; i++) {
        expect(linesAfterInterrupt[i].y, closeTo(linesBeforeInterrupt[i].y, 1e-6));
        expect(linesAfterInterrupt[i].alpha, closeTo(linesBeforeInterrupt[i].alpha, 1e-5));
      }

      await tester.pump(const Duration(milliseconds: 50));
      final double resumedMax = _painterOf(tester).layout.yAxes.single.ticks.max;
      expect(resumedMax, greaterThan(midMax));
      expect(resumedMax, lessThan(initialMax));

      await tester.pumpAndSettle();
      final ChartPainter done = _painterOf(tester);
      expect(done.axisTransition, isNull);
      expect(done.layout.yAxes.single.ticks.max, initialMax);
      expect(tester.takeException(), isNull);
    });

    testWidgets('interrupting an immediate tick switch crossfades from the last painted grid',
        (WidgetTester tester) async {
      // 维护者复现用例：隐藏高值系列触发大跨度即时刻度切换，150ms 后中途恢复高值系列。
      const ChartOption option = ChartOption(
        xAxes: <CategoryAxisOption>[
          CategoryAxisOption(data: <String>['一', '二']),
        ],
        series: <SeriesOption>[
          LineSeriesOption(name: '低', data: <num>[100, 120]),
          LineSeriesOption(name: '高', data: <num>[500, 550]),
        ],
      );
      await _pump(
        tester,
        option,
        legendAnimationDuration: const Duration(milliseconds: 200),
      );
      final double initialMax = _painterOf(tester).layout.yAxes.single.ticks.max;

      await tester.tap(find.byKey(const ValueKey<String>('fl_device_charts_legend_1')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 150));
      final ChartPainter beforeInterrupt = _painterOf(tester);
      expect(beforeInterrupt.axisTransition, isNotNull);
      expect(beforeInterrupt.axisTransition!.immediateAxisIndices, contains(0));
      expect(beforeInterrupt.axisTransition!.to.yAxes.single.ticks.max, lessThan(initialMax));
      final double lowTargetMax = beforeInterrupt.axisTransition!.to.yAxes.single.ticks.max;
      final List<_RecordedGridLine> fixedLines = _gridLinesOf(beforeInterrupt);
      expect(fixedLines, isNotEmpty);
      final _RecordedGridLine fixedTopLine =
          fixedLines.reduce((_RecordedGridLine a, _RecordedGridLine b) => a.y < b.y ? a : b);

      // 中途恢复高值系列：数据映射从当前插值值域续接，新过渡本身属于平滑范围变化。
      await tester.tap(find.byKey(const ValueKey<String>('fl_device_charts_legend_1')));
      await tester.pump();
      final ChartPainter afterInterrupt = _painterOf(tester);
      expect(afterInterrupt.axisTransition, isNotNull);
      expect(afterInterrupt.axisTransition!.progress, 0);
      expect(afterInterrupt.axisTransition!.immediateAxisIndices, isEmpty);
      expect(afterInterrupt.axisTransition!.hasCapturedVisual, isTrue);
      expect(
        afterInterrupt.layout.yAxes.single.ticks.max,
        closeTo(beforeInterrupt.layout.yAxes.single.ticks.max, 1e-9),
      );
      // 首帧必须保留上一帧固定在目标位置的即时刻度/网格，不能直接套用新平滑过渡的旧刻度层。
      final List<_RecordedGridLine> afterLines = _gridLinesOf(afterInterrupt);
      expect(afterLines.length, fixedLines.length);
      for (int i = 0; i < fixedLines.length; i++) {
        expect(afterLines[i].y, closeTo(fixedLines[i].y, 1e-6));
        expect(afterLines[i].alpha, closeTo(fixedLines[i].alpha, 1e-5));
      }

      // 后续帧：上一帧固定刻度原位淡出（位置不变、透明度下降），新目标刻度平滑淡入。
      await tester.pump(const Duration(milliseconds: 50));
      final ChartPainter resumed = _painterOf(tester);
      final List<_RecordedGridLine> resumedLines = _gridLinesOf(resumed);
      final List<_RecordedGridLine> fadingTop = resumedLines
          .where((_RecordedGridLine line) => (line.y - fixedTopLine.y).abs() < 1e-6)
          .toList();
      expect(fadingTop, isNotEmpty);
      expect(fadingTop.first.alpha, lessThan(fixedTopLine.alpha));
      expect(fadingTop.first.alpha, greaterThan(0));

      // 第三段：在平滑过渡尚未结束时再次隐藏高值系列，目标重新变为大跨度即时切换；
      // 新过渡仍必须从上一帧的多层可见刻度续接，首帧不跳变。
      await tester.tap(find.byKey(const ValueKey<String>('fl_device_charts_legend_1')));
      await tester.pump();
      final ChartPainter afterThirdTap = _painterOf(tester);
      expect(afterThirdTap.axisTransition, isNotNull);
      expect(afterThirdTap.axisTransition!.progress, 0);
      expect(afterThirdTap.axisTransition!.immediateAxisIndices, contains(0));
      expect(afterThirdTap.axisTransition!.hasCapturedVisual, isTrue);
      final List<_RecordedGridLine> thirdLines = _gridLinesOf(afterThirdTap);
      expect(thirdLines.length, resumedLines.length);
      for (int i = 0; i < resumedLines.length; i++) {
        expect(thirdLines[i].y, closeTo(resumedLines[i].y, 1e-6));
        expect(thirdLines[i].alpha, closeTo(resumedLines[i].alpha, 1e-5));
      }

      await tester.pumpAndSettle();
      final ChartPainter done = _painterOf(tester);
      expect(done.axisTransition, isNull);
      expect(done.layout.yAxes.single.ticks.max, lowTargetMax);
      final List<_RecordedGridLine> finalLines = _gridLinesOf(done);
      expect(finalLines, isNotEmpty);
      // 收尾后只剩最终目标的一层网格，顶部刻度回到绘图区顶边且不透明度完整。
      expect(
        finalLines
            .where((_RecordedGridLine line) => (line.y - fixedTopLine.y).abs() < 1e-6)
            .length,
        1,
      );
      expect(
        finalLines
            .firstWhere((_RecordedGridLine line) => (line.y - fixedTopLine.y).abs() < 1e-6)
            .alpha,
        closeTo(fixedTopLine.alpha, 1e-5),
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('negative minimum Y tick stays at the plot bottom while it fades in during a range expansion',
        (WidgetTester tester) async {
      const ChartOption option = ChartOption(
        xAxes: <CategoryAxisOption>[
          CategoryAxisOption(data: <String>['一', '二']),
        ],
        series: <SeriesOption>[
          LineSeriesOption(name: '低', data: <num>[-80, -70]),
          LineSeriesOption(name: '高', data: <num>[-60, -50]),
        ],
      );
      await _pump(
        tester,
        option,
        legendAnimationDuration: const Duration(milliseconds: 200),
      );
      expect(_painterOf(tester).layout.yAxes.single.ticks.min, -100);
      await tester.tap(find.byKey(const ValueKey<String>('fl_device_charts_legend_0')));
      await tester.pumpAndSettle();
      expect(_painterOf(tester).layout.yAxes.single.ticks.min, -80);

      // 恢复低值系列：最小值 -80 -> -100，属于 ≤30% 的平滑范围变化。
      await tester.tap(find.byKey(const ValueKey<String>('fl_device_charts_legend_0')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      final ChartPainter mid = _painterOf(tester);
      expect(mid.axisTransition, isNotNull);
      expect(mid.axisTransition!.immediateAxisIndices, isEmpty);
      expect(mid.layout.yAxes.single.ticks.min, lessThan(-80));
      expect(mid.layout.yAxes.single.ticks.min, greaterThan(-100));

      final _LabelRecordingCanvas canvas = _LabelRecordingCanvas();
      mid.paint(canvas, mid.layout.size);
      final Rect plot = mid.layout.plotRect;
      final List<Offset> leftLabels =
          canvas.paragraphOffsets.where((Offset offset) => offset.dx < plot.left).toList();
      expect(leftLabels, isNotEmpty);
      // 新进入的最小刻度标签被钳制在绘图区底边淡入，不会掉到 X 轴标签区域里。
      for (final Offset offset in leftLabels) {
        expect(offset.dy, lessThanOrEqualTo(plot.bottom + 1e-6));
      }
      expect(leftLabels.any((Offset offset) => offset.dy > plot.bottom - 24), isTrue);
      expect(tester.takeException(), isNull);
    });

    testWidgets('tap selects one X axis and tooltip lists only that axis group', (WidgetTester tester) async {
      const ChartOption option = ChartOption(
        xAxes: <CategoryAxisOption>[
          CategoryAxisOption(data: <String>['底一', '底二', '底三']),
          CategoryAxisOption(data: <String>['顶一', '顶二', '顶三', '顶四']),
        ],
        yAxes: <ValueAxisOption>[
          ValueAxisOption(name: '左轴'),
          ValueAxisOption(name: '右轴'),
        ],
        series: <SeriesOption>[
          LineSeriesOption(name: '底线', data: <num>[10, 20, 30]),
          LineSeriesOption(name: '顶线', data: <num>[1, 2, 3, 4], xAxisIndex: 1, yAxisIndex: 1),
          BarSeriesOption(name: '顶柱', data: <num>[4, 3, 2, 1], xAxisIndex: 1, yAxisIndex: 1),
          BarSeriesOption(name: '底柱', data: <num>[5, 6, 7], yAxisIndex: 1),
        ],
      );
      await _pump(tester, option);
      final ChartPainter painter = _painterOf(tester);
      final Offset origin = tester.getTopLeft(_canvasFinder);
      Finder tooltip() => find.byKey(const ValueKey<String>('fl_device_charts_tooltip'));
      Finder inTooltip(String text) => find.descendant(of: tooltip(), matching: find.text(text));

      // 点击底部类目 0 的柱体：只激活底部 X 轴。
      await tester.tapAt(origin + Offset(painter.layout.xOf(0, 0), painter.layout.yOf(1, 2.5)));
      await tester.pump();

      final ChartPainter bottomActive = _painterOf(tester);
      expect(bottomActive.activeIndices.length, 2);
      expect(bottomActive.activeIndices, <int?>[0, null]);
      expect(tooltip(), findsOneWidget);
      expect(inTooltip(option.xAxes[0].data[0]), findsOneWidget);
      expect(inTooltip('底线'), findsOneWidget);
      expect(inTooltip('底柱'), findsOneWidget);
      expect(inTooltip('顶线'), findsNothing);
      expect(inTooltip('顶柱'), findsNothing);
      expect(inTooltip(option.xAxes[1].data[0]), findsNothing);

      // 点击绘图区外（内边距）隐藏后，再点击顶部类目 1 的柱体：只激活顶部 X 轴。
      await tester.tapAt(origin + const Offset(5, 5));
      await tester.pump();
      expect(tooltip(), findsNothing);
      expect(_painterOf(tester).activeIndices, <int?>[null, null]);

      await tester.tapAt(
        origin +
            Offset(
              painter.layout.plotRect.left + painter.layout.plotRect.width * 0.35,
              painter.layout.yOf(1, 1.5),
            ),
      );
      await tester.pump();
      final ChartPainter topActive = _painterOf(tester);
      expect(topActive.activeIndices, <int?>[null, 1]);
      expect(tooltip(), findsOneWidget);
      expect(inTooltip(option.xAxes[1].data[1]), findsOneWidget);
      expect(inTooltip('顶线'), findsOneWidget);
      expect(inTooltip('顶柱'), findsOneWidget);
      expect(inTooltip('底线'), findsNothing);
      expect(inTooltip('底柱'), findsNothing);
    });

    testWidgets('custom tooltip builder receives grouped data', (WidgetTester tester) async {
      List<ChartTooltipGroup>? captured;
      final ChartOption option = ChartOption(
        xAxes: const <CategoryAxisOption>[
          CategoryAxisOption(data: <String>['一', '二']),
          CategoryAxisOption(data: <String>['A', 'B', 'C']),
        ],
        tooltip: TooltipOption(
          builder: (BuildContext context, ChartTooltipData data) {
            captured = data.groups;
            return Text('groups:${data.groups.length}');
          },
        ),
        series: const <SeriesOption>[
          LineSeriesOption(name: '下', data: <num>[1, 2]),
          LineSeriesOption(name: '上', data: <num>[3, 4, 5], xAxisIndex: 1),
        ],
      );
      await _pump(tester, option);
      final Offset origin = tester.getTopLeft(_canvasFinder);
      final ChartPainter painter = _painterOf(tester);
      await tester.tapAt(origin + Offset(painter.layout.xOf(0, 0), painter.layout.yOf(0, 1)));
      await tester.pumpAndSettle();

      expect(find.text('groups:1'), findsOneWidget);
      expect(captured, isNotNull);
      expect(captured!.length, 1);
      expect(captured!.every((ChartTooltipGroup group) => group.items.length == 1), isTrue);
      expect(captured![0].items.single.name, '下');
    });

    testWidgets('tooltip.show false clears active indices and re-enabling does not restore them',
        (WidgetTester tester) async {
      ChartOption optionFor(bool show) => ChartOption(
            xAxes: const <CategoryAxisOption>[
              CategoryAxisOption(data: <String>['1月', '2月', '3月']),
              CategoryAxisOption(data: <String>['A', 'B', 'C', 'D']),
            ],
            tooltip: TooltipOption(show: show),
            series: const <SeriesOption>[
              LineSeriesOption(name: 'S', data: <num>[1, 2, 3]),
            ],
          );
      await _pump(tester, optionFor(true));
      final Offset origin = tester.getTopLeft(_canvasFinder);
      final ChartPainter initial = _painterOf(tester);
      await tester.tapAt(origin + initial.layout.plotRect.center);
      await tester.pump();
      expect(_painterOf(tester).activeIndices.whereType<int>(), isNotEmpty);

      await _pump(tester, optionFor(false));
      expect(_painterOf(tester).activeIndices, isEmpty);
      expect(find.byKey(const ValueKey<String>('fl_device_charts_tooltip')), findsNothing);

      await _pump(tester, optionFor(true));
      final List<int?> restored = _painterOf(tester).activeIndices;
      expect(restored.length, 2);
      expect(restored.every((int? value) => value == null), isTrue);
      expect(find.byKey(const ValueKey<String>('fl_device_charts_tooltip')), findsNothing);
    });

    testWidgets('active indices migrate when xAxes length changes', (WidgetTester tester) async {
      ChartOption optionFor(int axisCount) => ChartOption(
            xAxes: <CategoryAxisOption>[
              const CategoryAxisOption(data: <String>['1月', '2月', '3月', '4月']),
              if (axisCount == 2) const CategoryAxisOption(data: <String>['A', 'B', 'C', 'D']),
            ],
            series: const <SeriesOption>[
              LineSeriesOption(name: '底', data: <num>[1, 2, 3, 4]),
            ],
          );
      await _pump(tester, optionFor(2));
      final Offset origin = tester.getTopLeft(_canvasFinder);
      final Rect plot = _painterOf(tester).layout.plotRect;
      await tester.tapAt(origin + plot.center);
      await tester.pump();
      final List<int?> twoAxes = _painterOf(tester).activeIndices;
      expect(twoAxes.length, 2);
      expect(twoAxes[0], isNotNull);
      expect(twoAxes[1], isNull);
      final int keptIndex = twoAxes[0]!;

      await _pump(tester, optionFor(1));
      final List<int?> oneAxis = _painterOf(tester).activeIndices;
      expect(oneAxis.length, 1);
      expect(oneAxis[0], keptIndex);

      await _pump(tester, optionFor(2));
      final List<int?> backToTwo = _painterOf(tester).activeIndices;
      expect(backToTwo.length, 2);
      expect(backToTwo[0], keptIndex);
      expect(backToTwo[1], isNull);
    });

    testWidgets('dataZoom keeps active indices and filters by visible window', (WidgetTester tester) async {
      const List<String> months = <String>['1', '2', '3', '4', '5', '6', '7', '8', '9', '10', '11', '12'];
      const ChartOption option = ChartOption(
        xAxes: <CategoryAxisOption>[CategoryAxisOption(data: months)],
        dataZoom: DataZoomOption(start: 0, end: 7 / 12),
        tooltip: TooltipOption(dismissMode: TooltipDismissMode.alwaysShow),
        series: <SeriesOption>[
          LineSeriesOption(name: 'A', data: <num>[1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12]),
        ],
      );
      await _pump(tester, option);
      final Offset origin = tester.getTopLeft(_canvasFinder);
      Rect plot = _painterOf(tester).layout.plotRect;
      await tester.tapAt(origin + Offset(_painterOf(tester).layout.xAxes[0].xOf(0), plot.center.dy));
      await tester.pump();
      expect(_painterOf(tester).activeIndices, <int?>[0]);
      expect(find.byKey(const ValueKey<String>('fl_device_charts_tooltip')), findsOneWidget);

      await tester.dragFrom(origin + plot.center, Offset(-plot.width * 3, 0));
      await tester.pumpAndSettle();
      expect(_painterOf(tester).layout.xAxes[0].firstIndex, greaterThan(0));
      // 激活索引未清除，但窗口外不显示 Tooltip。
      expect(_painterOf(tester).activeIndices, <int?>[0]);
      expect(find.byKey(const ValueKey<String>('fl_device_charts_tooltip')), findsNothing);

      plot = _painterOf(tester).layout.plotRect;
      await tester.dragFrom(origin + plot.center, Offset(plot.width * 3, 0));
      await tester.pumpAndSettle();
      expect(_painterOf(tester).layout.xAxes[0].firstIndex, 0);
      expect(_painterOf(tester).activeIndices, <int?>[0]);
      expect(find.byKey(const ValueKey<String>('fl_device_charts_tooltip')), findsOneWidget);
    });

  });
}
