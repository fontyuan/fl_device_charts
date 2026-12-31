import 'package:fl_device_charts/fl_device_charts.dart';
import 'package:fl_device_charts/src/render/label_assembly.dart';
import 'package:fl_device_charts/src/render/label_geometry.dart';
import 'package:fl_device_charts/src/render/series_order.dart';
import 'package:fl_device_charts/src/render/series_stack.dart';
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

ChartLayout _layoutOf(ChartOption option) {
  return computeChartLayout(
    size: const Size(400, 300),
    option: option,
    labelStyle: const TextStyle(fontSize: 11),
    textScaler: TextScaler.noScaling,
    textDirection: TextDirection.ltr,
  );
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

Widget _wrap(
  ChartOption option, {
  Duration legendAnimationDuration = const Duration(milliseconds: 250),
}) {
  return MaterialApp(
    home: Scaffold(
      body: Center(
        child: SizedBox(
          width: 360,
          child: ChartView(
            option: option,
            height: 280,
            legendAnimationDuration: legendAnimationDuration,
          ),
        ),
      ),
    ),
  );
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
  group('SeriesStackResolver', () {
    const List<CategoryAxisOption> axes = <CategoryAxisOption>[
      CategoryAxisOption(data: <String>['一', '二', '三']),
    ];

    test('empty or null stack is not stacked', () {
      const ChartOption option = ChartOption(
        xAxes: axes,
        series: <SeriesOption>[
          LineSeriesOption(name: '无', data: <num>[10, 20, 30]),
          LineSeriesOption(name: '空串', data: <num>[10, 20, 30], stack: ''),
        ],
      );
      final SeriesStackResolver resolver = SeriesStackResolver(
        option: option,
        fromData: const <List<num?>>[],
        progress: 1,
        visibility: null,
      );
      expect(isStackedSeries(option.series[0]), isFalse);
      expect(isStackedSeries(option.series[1]), isFalse);
      expect(resolver.resolve(0, 1).base, 0);
      expect(resolver.resolve(0, 1).top, 20);
      expect(resolver.resolve(1, 1).top, 20);
    });

    test('positive and negative chains stack separately in declaration order', () {
      const ChartOption option = ChartOption(
        xAxes: axes,
        series: <SeriesOption>[
          BarSeriesOption(name: 'A', data: <num?>[10, 20, null], stack: 'sales'),
          BarSeriesOption(name: 'B', data: <num>[30, 40, 50], stack: 'sales'),
          BarSeriesOption(name: 'C', data: <num?>[-5, -10, null], stack: 'sales'),
          BarSeriesOption(name: 'D', data: <num>[-15, -20, 5], stack: 'sales'),
        ],
      );
      final SeriesStackResolver resolver = SeriesStackResolver(
        option: option,
        fromData: const <List<num?>>[],
        progress: 1,
        visibility: null,
      );
      expect(isStackedSeries(option.series[0]), isTrue);

      final StackedValue a0 = resolver.resolve(0, 0);
      expect(a0.base, 0);
      expect(a0.top, 10);
      expect(a0.isOuterPositive, isFalse);
      expect(a0.isOuterNegative, isFalse);

      final StackedValue b0 = resolver.resolve(1, 0);
      expect(b0.base, 10);
      expect(b0.top, 40);
      expect(b0.isOuterPositive, isTrue);

      final StackedValue c0 = resolver.resolve(2, 0);
      expect(c0.base, 0);
      expect(c0.top, -5);
      expect(c0.isOuterNegative, isFalse);

      final StackedValue d0 = resolver.resolve(3, 0);
      expect(d0.base, -5);
      expect(d0.top, -20);
      expect(d0.isOuterNegative, isTrue);

      // 第二个类目同样正负分离；A 为 null 对外层判定无贡献。
      expect(resolver.resolve(1, 1).top, 60);
      expect(resolver.resolve(1, 1).isOuterPositive, isTrue);
      expect(resolver.resolve(3, 1).top, -30);
      // 第三个类目：A、C 为 null 不参与；B 正值 50，D 正值叠到 55。
      final StackedValue b2 = resolver.resolve(1, 2);
      expect(b2.base, 0);
      expect(b2.top, 50);
      expect(b2.isOuterPositive, isFalse);
      final StackedValue d2 = resolver.resolve(3, 2);
      expect(d2.base, 50);
      expect(d2.top, 55);
      expect(d2.isOuterPositive, isTrue);
    });

    test('line and bar with the same stack id stay in separate groups; axes indices separate groups', () {
      const ChartOption option = ChartOption(
        xAxes: axes,
        yAxes: <ValueAxisOption>[ValueAxisOption(), ValueAxisOption()],
        series: <SeriesOption>[
          LineSeriesOption(name: 'L1', data: <num>[10, 20, 30], stack: 's'),
          BarSeriesOption(name: 'B1', data: <num>[10, 20, 30], stack: 's'),
          BarSeriesOption(name: 'B2', data: <num>[10, 20, 30], stack: 's'),
          BarSeriesOption(name: 'B3', data: <num>[10, 20, 30], stack: 's', yAxisIndex: 1),
        ],
      );
      final SeriesStackResolver resolver = SeriesStackResolver(
        option: option,
        fromData: const <List<num?>>[],
        progress: 1,
        visibility: null,
      );
      expect(resolver.resolve(0, 0).top, 10);
      expect(resolver.resolve(1, 0).top, 10);
      expect(resolver.resolve(2, 0).top, 20);
      // B3 绑定右轴，与 B1/B2 不同组，从 0 开始。
      expect(resolver.resolve(3, 0).base, 0);
      expect(resolver.resolve(3, 0).top, 10);
    });

    test('animation progress, fromData and visibility factor affect cumulative values', () {
      const ChartOption option = ChartOption(
        xAxes: axes,
        series: <SeriesOption>[
          LineSeriesOption(name: 'A', data: <num>[10, 10, 10], stack: 's'),
          LineSeriesOption(name: 'B', data: <num>[10, 10, 10], stack: 's'),
        ],
      );
      SeriesStackResolver resolver = SeriesStackResolver(
        option: option,
        fromData: const <List<num?>>[
          <num?>[0, 0, 0],
          <num?>[0, 0, 0],
        ],
        progress: 0.5,
        visibility: null,
      );
      expect(resolver.resolve(0, 0).top, 5);
      expect(resolver.resolve(1, 0).base, 5);
      expect(resolver.resolve(1, 0).top, 10);

      resolver = SeriesStackResolver(
        option: option,
        fromData: const <List<num?>>[],
        progress: 1,
        visibility: <double>[0.5, 1],
      );
      expect(resolver.resolve(0, 0).top, 5);
      expect(resolver.resolve(1, 0).base, 5);
      expect(resolver.resolve(1, 0).top, 15);
    });

    test('positive to negative animation uses current contribution for channel and outer flags', () {
      const ChartOption option = ChartOption(
        xAxes: axes,
        series: <SeriesOption>[
          BarSeriesOption(name: 'A', data: <num>[-10], stack: 's'),
        ],
      );
      final SeriesStackResolver resolver = SeriesStackResolver(
        option: option,
        fromData: const <List<num?>>[
          <num?>[10],
        ],
        progress: 0.25,
        visibility: null,
      );
      final StackedValue value = resolver.resolve(0, 0);
      expect(value.base, 0);
      expect(value.top, 5);
      expect(value.isOuterPositive, isTrue);
      expect(value.isOuterNegative, isFalse);
    });

    test('target zero keeps its previous sign chain and does not jump at completion', () {
      const ChartOption negativeOption = ChartOption(
        xAxes: axes,
        series: <SeriesOption>[
          BarSeriesOption(name: 'A', data: <num>[10], stack: 's'),
          BarSeriesOption(name: 'B', data: <num>[0], stack: 's'),
        ],
      );
      SeriesStackResolver resolver = SeriesStackResolver(
        option: negativeOption,
        fromData: const <List<num?>>[
          <num?>[10],
          <num?>[-5],
        ],
        progress: 0.99,
        visibility: null,
      );
      final StackedValue approaching = resolver.resolve(1, 0);
      expect(approaching.base, 0);
      expect(approaching.top, closeTo(-0.05, 1e-9));
      expect(approaching.isOuterNegative, isTrue);
      expect(approaching.isOuterPositive, isFalse);

      resolver = SeriesStackResolver(
        option: negativeOption,
        fromData: const <List<num?>>[
          <num?>[10],
          <num?>[-5],
        ],
        progress: 1,
        visibility: null,
      );
      final StackedValue arrived = resolver.resolve(1, 0);
      expect(arrived.base, 0);
      expect(arrived.top, 0);
      expect(arrived.isOuterNegative, isFalse);
      expect(arrived.isOuterPositive, isFalse);

      const ChartOption positiveOption = ChartOption(
        xAxes: axes,
        series: <SeriesOption>[
          BarSeriesOption(name: 'A', data: <num>[10], stack: 's'),
          BarSeriesOption(name: 'B', data: <num>[0], stack: 's'),
        ],
      );
      resolver = SeriesStackResolver(
        option: positiveOption,
        fromData: const <List<num?>>[
          <num?>[10],
          <num?>[5],
        ],
        progress: 0.99,
        visibility: null,
      );
      final StackedValue approachingPositive = resolver.resolve(1, 0);
      expect(approachingPositive.base, 10);
      expect(approachingPositive.top, closeTo(10.05, 1e-9));
      expect(approachingPositive.isOuterPositive, isTrue);

      resolver = SeriesStackResolver(
        option: positiveOption,
        fromData: const <List<num?>>[
          <num?>[10],
          <num?>[5],
        ],
        progress: 1,
        visibility: null,
      );
      final StackedValue arrivedPositive = resolver.resolve(1, 0);
      expect(arrivedPositive.base, 10);
      expect(arrivedPositive.top, 10);
    });

    test('zero starting value to negative target transitions without a chain jump', () {
      const ChartOption option = ChartOption(
        xAxes: axes,
        series: <SeriesOption>[
          BarSeriesOption(name: 'A', data: <num>[-5], stack: 's'),
        ],
      );
      SeriesStackResolver resolver = SeriesStackResolver(
        option: option,
        fromData: const <List<num?>>[
          <num?>[0],
        ],
        progress: 0,
        visibility: null,
      );
      final StackedValue start = resolver.resolve(0, 0);
      expect(start.base, 0);
      expect(start.top, 0);

      resolver = SeriesStackResolver(
        option: option,
        fromData: const <List<num?>>[
          <num?>[0],
        ],
        progress: 0.5,
        visibility: null,
      );
      final StackedValue middle = resolver.resolve(0, 0);
      expect(middle.base, 0);
      expect(middle.top, closeTo(-2.5, 1e-9));
      expect(middle.isOuterNegative, isTrue);
    });

    test('later members below the visibility threshold do not block outer corner flags', () {
      const ChartOption positiveOption = ChartOption(
        xAxes: axes,
        series: <SeriesOption>[
          BarSeriesOption(name: 'A', data: <num>[10], stack: 's'),
          BarSeriesOption(name: 'B', data: <num>[10], stack: 's'),
        ],
      );
      SeriesStackResolver resolver = SeriesStackResolver(
        option: positiveOption,
        fromData: const <List<num?>>[],
        progress: 1,
        visibility: const <double>[1.0, 0.0005],
      );
      expect(resolver.resolve(0, 0).isOuterPositive, isTrue);
      resolver = SeriesStackResolver(
        option: positiveOption,
        fromData: const <List<num?>>[],
        progress: 1,
        visibility: const <double>[1.0, 0.002],
      );
      expect(resolver.resolve(0, 0).isOuterPositive, isFalse);
      expect(resolver.resolve(1, 0).isOuterPositive, isTrue);

      const ChartOption negativeOption = ChartOption(
        xAxes: axes,
        series: <SeriesOption>[
          BarSeriesOption(name: 'A', data: <num>[-10], stack: 's'),
          BarSeriesOption(name: 'B', data: <num>[-10], stack: 's'),
        ],
      );
      resolver = SeriesStackResolver(
        option: negativeOption,
        fromData: const <List<num?>>[],
        progress: 1,
        visibility: const <double>[1.0, 0.0005],
      );
      expect(resolver.resolve(0, 0).isOuterNegative, isTrue);
      resolver = SeriesStackResolver(
        option: negativeOption,
        fromData: const <List<num?>>[],
        progress: 1,
        visibility: const <double>[1.0, 0.002],
      );
      expect(resolver.resolve(0, 0).isOuterNegative, isFalse);
      expect(resolver.resolve(1, 0).isOuterNegative, isTrue);
    });
  });

  group('stacked layout and bar slots', () {
    const CategoryAxisOption xAxis = CategoryAxisOption(data: <String>['一', '二', '三']);

    test('Y axis range uses stacked positive sums and negative sums', () {
      const ChartOption stacked = ChartOption(
        xAxes: <CategoryAxisOption>[xAxis],
        series: <SeriesOption>[
          BarSeriesOption(name: 'A', data: <num>[10, 20, 30], stack: 's'),
          BarSeriesOption(name: 'B', data: <num>[40, 50, 60], stack: 's'),
          BarSeriesOption(name: 'C', data: <num>[-15, -5, -25], stack: 'n'),
          BarSeriesOption(name: 'D', data: <num>[-35, -15, -45], stack: 'n'),
        ],
      );
      const ChartOption unstacked = ChartOption(
        xAxes: <CategoryAxisOption>[xAxis],
        series: <SeriesOption>[
          BarSeriesOption(name: 'A', data: <num>[10, 20, 30]),
          BarSeriesOption(name: 'B', data: <num>[40, 50, 60]),
          BarSeriesOption(name: 'C', data: <num>[-15, -5, -25]),
          BarSeriesOption(name: 'D', data: <num>[-35, -15, -45]),
        ],
      );
      final ValueAxisTicks stackedTicks = _layoutOf(stacked).yAxes.single.ticks;
      final ValueAxisTicks unstackedTicks = _layoutOf(unstacked).yAxes.single.ticks;
      expect(stackedTicks.max, greaterThanOrEqualTo(90)); // 30 + 60
      expect(stackedTicks.min, lessThanOrEqualTo(-70)); // -25 + -45
      expect(unstackedTicks.max, lessThan(stackedTicks.max));
      expect(unstackedTicks.min, greaterThan(stackedTicks.min));
    });

    test('stack groups share bar slots; unstacked series and other axes get their own slots', () {
      const ChartOption option = ChartOption(
        xAxes: <CategoryAxisOption>[
          CategoryAxisOption(data: <String>['A', 'B']),
          CategoryAxisOption(data: <String>['A', 'B']),
        ],
        yAxes: <ValueAxisOption>[ValueAxisOption(), ValueAxisOption()],
        series: <SeriesOption>[
          BarSeriesOption(name: 'stack1-a', data: <num>[1, 2], stack: 's1'),
          BarSeriesOption(name: 'stack1-b', data: <num>[3, 4], stack: 's1'),
          BarSeriesOption(name: 'plain', data: <num>[5, 6]),
          BarSeriesOption(name: 'stack1-other-y', data: <num>[7, 8], stack: 's1', yAxisIndex: 1),
          BarSeriesOption(name: 'stack2-a', data: <num>[1, 2], stack: 's2'),
          BarSeriesOption(name: 'other-x', data: <num>[1, 2], stack: 's1', xAxisIndex: 1),
          LineSeriesOption(name: 'line-stack', data: <num>[1, 2], stack: 's3'),
        ],
      );
      final BarSlotLayout layout = computeBarSlotLayout(option);
      // X 轴 0：s1 槽 0，plain 槽 1，s1@yAxis1 槽 2，s2 槽 3；X 轴 1：s1 槽 0。
      expect(layout.slots, <int>[0, 0, 1, 2, 3, 0, 0]);
      expect(layout.counts[0], 4);
      expect(layout.counts[1], 1);
    });

    test('stacked group uses the minimum explicit barWidth for every member', () {
      const ChartOption option = ChartOption(
        xAxes: <CategoryAxisOption>[
          CategoryAxisOption(data: <String>['一', '二']),
        ],
        series: <SeriesOption>[
          BarSeriesOption(
            name: 'A',
            data: <num>[10, 10],
            stack: 's',
            barWidth: 20,
            label: LabelOption(show: true),
          ),
          BarSeriesOption(
            name: 'B',
            data: <num>[30, 30],
            stack: 's',
            barWidth: 40,
            label: LabelOption(show: true),
          ),
          BarSeriesOption(name: 'C', data: <num>[5, 5]),
        ],
      );
      final BarSlotLayout barLayout = computeBarSlotLayout(option);
      expect(barLayout.counts[0], 2);
      expect(barLayout.slots.sublist(0, 2), <int>[0, 0]);
      expect(barLayout.barWidths[0], 20);
      expect(barLayout.barWidths[1], 20);
      final ChartLayout layout = _layoutOf(option);
      final Rect rectA = LabelGeometry.stackedBarRect(
        series: option.series[0] as BarSeriesOption,
        dataIndex: 0,
        baseValue: 0,
        topValue: 10,
        xAxis: layout.xAxes[0],
        yAxis: layout.yAxes[0],
        slot: barLayout.slots[0],
        slotCount: barLayout.counts[0]!,
        plotRect: layout.plotRect,
        barWidthOverride: barLayout.barWidths[0],
      );
      final Rect rectB = LabelGeometry.stackedBarRect(
        series: option.series[1] as BarSeriesOption,
        dataIndex: 0,
        baseValue: 10,
        topValue: 40,
        xAxis: layout.xAxes[0],
        yAxis: layout.yAxes[0],
        slot: barLayout.slots[1],
        slotCount: barLayout.counts[0]!,
        plotRect: layout.plotRect,
        barWidthOverride: barLayout.barWidths[1],
      );
      expect(rectA.width, closeTo(20, 1e-9));
      expect(rectB.width, closeTo(20, 1e-9));
      expect(rectA.center.dx, closeTo(rectB.center.dx, 1e-9));
      expect(rectA.left, closeTo(rectB.left, 1e-9));
      expect(rectA.right, closeTo(rectB.right, 1e-9));
      final List<LabelItemPlan> plans = buildVisibleLabelItems(
        option: option,
        layout: layout,
        fromData: const <List<num?>>[],
        progress: 1,
        visibility: null,
        barLayout: barLayout,
        forWidgetLabels: false,
      );
      Rect anchorOf(int seriesIndex) {
        return plans
            .firstWhere((LabelItemPlan plan) =>
                plan.key.seriesIndex == seriesIndex && plan.key.dataIndex == 0)
            .anchor;
      }

      final Rect anchorA = anchorOf(0);
      final Rect anchorB = anchorOf(1);
      expect(anchorA.width, closeTo(20, 1e-9));
      expect(anchorB.width, closeTo(20, 1e-9));
      expect(anchorA.center.dx, closeTo(anchorB.center.dx, 1e-9));
    });
  });

  group('stacked painting', () {
    const List<CategoryAxisOption> axes = <CategoryAxisOption>[
      CategoryAxisOption(data: <String>['一', '二']),
    ];

    testWidgets('stacked bars share x center, are contiguous, and only outer tips are rounded',
        (WidgetTester tester) async {
      const ChartOption option = ChartOption(
        xAxes: axes,
        series: <SeriesOption>[
          BarSeriesOption(
            name: '底',
            data: <num>[10, 20],
            stack: 'sales',
            color: Color(0xFF5470C6),
            barRadius: 4,
          ),
          BarSeriesOption(
            name: '顶',
            data: <num>[30, 0],
            stack: 'sales',
            color: Color(0xFF91CC75),
            barRadius: 4,
          ),
        ],
      );
      await _pump(tester, option);
      final _RecordingCanvas canvas = _paint(_painterOf(tester));
      final List<RRect> rrects = <RRect>[
        for (final Invocation call in canvas.calls)
          if (call.memberName == #drawRRect) call.positionalArguments[0] as RRect,
      ];
      // 索引 0 有两段（10 底 + 30 顶），索引 1 顶系列为 0 只剩 20 一段。
      expect(rrects.length, 3);
      // 按绘制顺序：底系列索引 0、索引 1，再顶系列索引 0（series 顺序绘制）。
      final RRect bottom0 = rrects[0];
      final RRect bottom1 = rrects[1];
      final RRect top0 = rrects[2];
      expect(top0.outerRect.center.dx, closeTo(bottom0.outerRect.center.dx, 1e-9));
      expect(top0.outerRect.width, closeTo(bottom0.outerRect.width, 1e-9));
      // 顶段（30）底边与底段（10）顶边衔接，形成连续堆叠。
      expect(top0.outerRect.bottom, closeTo(bottom0.outerRect.top, 1e-9));
      // 正堆叠：内部底段直角；最外顶段只圆顶部。
      expect(bottom0.tlRadiusX, 0);
      expect(bottom0.trRadiusX, 0);
      expect(bottom0.blRadiusX, 0);
      expect(bottom0.brRadiusX, 0);
      expect(top0.tlRadiusX, greaterThan(0));
      expect(top0.trRadiusX, greaterThan(0));
      expect(top0.blRadiusX, 0);
      expect(top0.brRadiusX, 0);
      // 索引 1 的 B 为 0 不贡献；A 成为最外正值段，圆顶部。
      expect(bottom1.outerRect.width, closeTo(bottom0.outerRect.width, 1e-9));
      expect(bottom1.tlRadiusX, greaterThan(0));
      expect(bottom1.blRadiusX, 0);
      // 两个索引共享同一个槽位（同 x 分组宽度，而非两个并排槽位）。
      expect(bottom1.outerRect.center.dx, isNot(closeTo(bottom0.outerRect.center.dx, 1e-9)));
    });

    testWidgets('stacked negative bars round only the outermost bottom segment', (WidgetTester tester) async {
      const ChartOption option = ChartOption(
        xAxes: axes,
        series: <SeriesOption>[
          BarSeriesOption(name: 'A', data: <num>[-10, -20], stack: 'neg', barRadius: 4),
          BarSeriesOption(name: 'B', data: <num>[-30, -40], stack: 'neg', barRadius: 4),
        ],
      );
      await _pump(tester, option);
      final _RecordingCanvas canvas = _paint(_painterOf(tester));
      final List<RRect> rrects = <RRect>[
        for (final Invocation call in canvas.calls)
          if (call.memberName == #drawRRect) call.positionalArguments[0] as RRect,
      ];
      expect(rrects.length, 4);
      // A 在负值链内部：全部直角。
      expect(rrects[0].tlRadiusX, 0);
      expect(rrects[0].blRadiusX, 0);
      // B 是最外层负段：只圆底部。
      expect(rrects[2].tlRadiusX, 0);
      expect(rrects[2].blRadiusX, greaterThan(0));
      expect(rrects[2].brRadiusX, greaterThan(0));
    });

    testWidgets('stacked bars with different explicit barWidth paint aligned in one slot',
        (WidgetTester tester) async {
      const ChartOption option = ChartOption(
        xAxes: axes,
        series: <SeriesOption>[
          BarSeriesOption(name: 'A', data: <num>[10, 20], stack: 's', barWidth: 20),
          BarSeriesOption(name: 'B', data: <num>[30, 40], stack: 's', barWidth: 40),
        ],
      );
      await _pump(tester, option);
      final _RecordingCanvas canvas = _paint(_painterOf(tester));
      final List<Rect> rects = <Rect>[
        for (final Invocation call in canvas.calls)
          if (call.memberName == #drawRRect) (call.positionalArguments[0] as RRect).outerRect,
      ];
      expect(rects.length, 4);
      for (int i = 0; i < 2; i++) {
        // A 的两个类目先画，随后 B 的两个类目；共享槽位后宽度与中心一致。
        expect(rects[i].width, closeTo(20, 1e-9));
        expect(rects[i + 2].width, closeTo(20, 1e-9));
        expect(rects[i].center.dx, closeTo(rects[i + 2].center.dx, 1e-9));
      }
    });

    test('outer corner rounding ignores later members below the visibility threshold', () {
      const ChartOption option = ChartOption(
        xAxes: axes,
        series: <SeriesOption>[
          BarSeriesOption(name: 'A', data: <num>[10, 10], stack: 's', barRadius: 4),
          BarSeriesOption(name: 'B', data: <num>[30, 30], stack: 's', barRadius: 4),
        ],
      );
      ChartPainter painterWithVisibility(List<double> visibility) {
        return ChartPainter(
          option: option,
          layout: _layoutOf(option),
          labelStyle: const TextStyle(fontSize: 11),
          dataLabelBaseStyle: const TextStyle(fontSize: 11),
          gridColor: const Color(0xFFE0E0E0),
          crosshairColor: const Color(0xFF888888),
          surfaceColor: const Color(0xFFFFFFFF),
          textScaler: TextScaler.noScaling,
          textDirection: TextDirection.ltr,
          visibility: visibility,
        );
      }

      List<RRect> rrectsOf(List<double> visibility) {
        final _RecordingCanvas canvas = _paint(painterWithVisibility(visibility));
        return <RRect>[
          for (final Invocation call in canvas.calls)
            if (call.memberName == #drawRRect) call.positionalArguments[0] as RRect,
        ];
      }

      // B 因子 0.0005 低于绘制阈值被跳过，A 成为实际最外层正段，仍需圆顶部。
      final List<RRect> hiddenLater = rrectsOf(const <double>[1.0, 0.0005]);
      expect(hiddenLater.length, 2);
      for (final RRect rrect in hiddenLater) {
        expect(rrect.tlRadiusX, greaterThan(0));
        expect(rrect.trRadiusX, greaterThan(0));
        expect(rrect.blRadiusX, 0);
      }
      // B 因子 0.002 高于阈值会绘制，A 是内部段直角，B 为最外层圆顶部。
      final List<RRect> visibleLater = rrectsOf(const <double>[1.0, 0.002]);
      expect(visibleLater.length, 4);
      for (int i = 0; i < 2; i++) {
        expect(visibleLater[i].tlRadiusX, 0);
        expect(visibleLater[i + 2].tlRadiusX, greaterThan(0));
      }
    });

    testWidgets('stacked line and area draw both bands without exceptions', (WidgetTester tester) async {
      const ChartOption option = ChartOption(
        xAxes: axes,
        series: <SeriesOption>[
          LineSeriesOption(name: 'A', data: <num>[10, 20], stack: 's', area: true, smooth: true),
          LineSeriesOption(name: 'B', data: <num>[30, 40], stack: 's', area: true, smooth: true),
        ],
      );
      await _pump(tester, option);
      expect(tester.takeException(), isNull);
      final _RecordingCanvas canvas = _paint(_painterOf(tester));
      // 每系列 1 个面积带 + 1 条折线路径。
      expect(canvas.count(#drawPath), 4);
      final List<Rect> pathBounds = <Rect>[
        for (final Invocation call in canvas.calls)
          if (call.memberName == #drawPath) (call.positionalArguments[0] as Path).getBounds(),
      ];
      expect(pathBounds.where((Rect r) => r.width > 0 && r.height > 0).length, 4);
    });

    testWidgets('stacked labels and tooltip use raw series values', (WidgetTester tester) async {
      final List<num> labelValues = <num>[];
      final ChartOption option = ChartOption(
        xAxes: axes,
        series: <SeriesOption>[
          BarSeriesOption(
            name: 'A',
            data: const <num>[10, 20],
            stack: 's',
            label: LabelOption(
              show: true,
              formatter: (ChartLabelData data) {
                labelValues.add(data.value);
                return 'A${data.value}';
              },
            ),
          ),
          const BarSeriesOption(name: 'B', data: <num>[30, 40], stack: 's'),
        ],
      );
      await _pump(tester, option);
      expect(labelValues, containsAll(<num>[10, 20]));
      expect(labelValues, isNot(contains(40)));
      expect(labelValues, isNot(contains(60)));
      // Tooltip 仍显示原始值而非累计值。
      final ChartPainter painter = _painterOf(tester);
      final Offset origin = tester.getTopLeft(_canvasFinder);
      await tester.tapAt(origin + Offset(painter.layout.xOf(0, 1), painter.layout.plotRect.center.dy));
      await tester.pump();
      final Finder tooltip = find.byKey(const ValueKey<String>('fl_device_charts_tooltip'));
      expect(tooltip, findsOneWidget);
      final Iterable<String> texts = tester
          .widgetList<Text>(find.descendant(of: tooltip, matching: find.byType(Text)))
          .map((Text t) => t.data ?? '');
      expect(texts, containsAll(<String>['20', '40']));
      expect(texts, isNot(contains('60')));
    });

    testWidgets('hit testing uses stacked bar geometry on dual X axes', (WidgetTester tester) async {
      const ChartOption option = ChartOption(
        xAxes: <CategoryAxisOption>[
          CategoryAxisOption(data: <String>['底一', '底二']),
          CategoryAxisOption(data: <String>['顶一', '顶二']),
        ],
        yAxes: <ValueAxisOption>[
          ValueAxisOption(name: '左轴', min: 0, max: 1000),
          ValueAxisOption(name: '右轴'),
        ],
        series: <SeriesOption>[
          LineSeriesOption(name: '底线', data: <num>[150, 150]),
          BarSeriesOption(name: '柱A', data: <num>[100, 100], xAxisIndex: 1, yAxisIndex: 1, stack: 's'),
          BarSeriesOption(name: '柱B', data: <num>[100, 100], xAxisIndex: 1, yAxisIndex: 1, stack: 's'),
        ],
      );
      await _pump(tester, option);
      final ChartPainter painter = _painterOf(tester);
      final Offset origin = tester.getTopLeft(_canvasFinder);
      await tester.tapAt(origin + Offset(painter.layout.xOf(0, 0), painter.layout.yOf(1, 150)));
      await tester.pump();
      expect(_painterOf(tester).activeIndices, <int?>[null, 0]);
    });

    testWidgets('hit testing uses cumulative stacked line points on dual X axes', (WidgetTester tester) async {
      const ChartOption option = ChartOption(
        xAxes: <CategoryAxisOption>[
          CategoryAxisOption(data: <String>['底一', '底二']),
          CategoryAxisOption(data: <String>['顶一', '顶二']),
        ],
        yAxes: <ValueAxisOption>[
          ValueAxisOption(name: '左轴', min: 0, max: 1000),
          ValueAxisOption(name: '右轴'),
        ],
        series: <SeriesOption>[
          LineSeriesOption(name: '底线', data: <num>[150, 150]),
          LineSeriesOption(name: '顶A', data: <num>[100, 100], xAxisIndex: 1, yAxisIndex: 1, stack: 's'),
          LineSeriesOption(name: '顶B', data: <num>[100, 100], xAxisIndex: 1, yAxisIndex: 1, stack: 's'),
        ],
      );
      await _pump(tester, option);
      final ChartPainter painter = _painterOf(tester);
      final Offset origin = tester.getTopLeft(_canvasFinder);
      await tester.tapAt(origin + Offset(painter.layout.xOf(0, 0), painter.layout.yOf(1, 200)));
      await tester.pump();
      expect(_painterOf(tester).activeIndices, <int?>[null, 0]);
    });

    testWidgets('stacked legend hide/show keeps upper lines inside the synchronized Y range',
        (WidgetTester tester) async {
      const ChartOption option = ChartOption(
        xAxes: axes,
        yAxes: <ValueAxisOption>[ValueAxisOption(min: 0)],
        series: <SeriesOption>[
          LineSeriesOption(name: '底', data: <num>[120, 170], stack: 's', area: true),
          LineSeriesOption(name: '中', data: <num>[80, 104], stack: 's', area: true),
          LineSeriesOption(name: '顶', data: <num>[40, 56], stack: 's', area: true),
        ],
      );
      await _pump(
        tester,
        option,
        legendAnimationDuration: const Duration(milliseconds: 200),
      );

      void expectTopInsideRange(ChartPainter painter) {
        final SeriesStackResolver resolver = SeriesStackResolver(
          option: painter.option,
          fromData: painter.fromData,
          progress: painter.animation?.value ?? 1,
          visibility: painter.visibility,
        );
        final ValueAxisTicks ticks = painter.layout.yAxes.single.ticks;
        for (int i = 0; i < 2; i++) {
          final double top = resolver.resolve(2, i).top;
          expect(top, lessThanOrEqualTo(ticks.max + 1e-6));
          expect(top, greaterThanOrEqualTo(ticks.min - 1e-6));
          final double y = painter.layout.yOf(0, top);
          expect(y, greaterThanOrEqualTo(painter.layout.plotRect.top - 1e-6));
          expect(y, lessThanOrEqualTo(painter.layout.plotRect.bottom + 1e-6));
        }
      }

      // 隐藏底部堆叠折线：过渡期间上层折线保持在新的 Y 轴范围内。
      await tester.tap(find.byKey(const ValueKey<String>('fl_device_charts_legend_0')));
      await tester.pump();
      expectTopInsideRange(_painterOf(tester));
      for (int i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 50));
        expectTopInsideRange(_painterOf(tester));
      }
      await tester.pumpAndSettle();
      expectTopInsideRange(_painterOf(tester));

      // 恢复底部堆叠折线：不能因为显隐动画比轴范围过渡快而先冲出绘图区顶边。
      await tester.tap(find.byKey(const ValueKey<String>('fl_device_charts_legend_0')));
      await tester.pump();
      expectTopInsideRange(_painterOf(tester));
      for (int i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 50));
        expectTopInsideRange(_painterOf(tester));
      }
      await tester.pumpAndSettle();
      expectTopInsideRange(_painterOf(tester));
      expect(tester.takeException(), isNull);
    });
  });
}
