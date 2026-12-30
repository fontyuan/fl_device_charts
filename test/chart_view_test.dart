import 'package:fl_device_charts/fl_device_charts.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

ChartOption _buildOption({
  bool tooltip = true,
  TooltipDismissMode dismissMode = TooltipDismissMode.tapOutside,
}) {
  return ChartOption(
    xAxes: const <CategoryAxisOption>[CategoryAxisOption(data: <String>['1月', '2月', '3月', '4月'])],
    yAxes: const <ValueAxisOption>[ValueAxisOption(name: '销售额（万元）')],
    tooltip: TooltipOption(show: tooltip, dismissMode: dismissMode),
    series: const <SeriesOption>[
      LineSeriesOption(name: '本年', data: <num>[120, 132, 101, 134], smooth: true, area: true),
      BarSeriesOption(name: '目标', data: <num>[100, 110, 120, 130]),
    ],
  );
}

ChartOption _animatedOption(List<num?> values) {
  return ChartOption(
    xAxes: const <CategoryAxisOption>[CategoryAxisOption(data: <String>['1月', '2月', '3月'])],
    series: <SeriesOption>[
      LineSeriesOption(name: '销售额', data: values),
    ],
  );
}

ChartOption _zoomOption() {
  const List<String> months = <String>[
    '1', '2', '3', '4', '5', '6', '7', '8', '9', '10', '11', '12',
  ];
  return const ChartOption(
    xAxes: <CategoryAxisOption>[CategoryAxisOption(data: months)],
    dataZoom: DataZoomOption(start: 0, end: 7 / 12),
    series: <SeriesOption>[
      LineSeriesOption(name: 'A', data: <num>[1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12]),
    ],
  );
}

Widget _wrap(ChartOption option) {
  return MaterialApp(
    home: Scaffold(
      body: Center(
        child: SizedBox(width: 360, child: ChartView(option: option, height: 260)),
      ),
    ),
  );
}

Future<void> _pumpChart(WidgetTester tester, ChartOption option) async {
  await tester.pumpWidget(_wrap(option));
  await tester.pumpAndSettle();
}

Finder get _chartCanvasFinder => find.byWidgetPredicate(
      (Widget widget) => widget is CustomPaint && widget.painter is ChartPainter,
    );

ChartPainter _painterOf(WidgetTester tester) {
  final CustomPaint paint = tester.widget<CustomPaint>(_chartCanvasFinder);
  return paint.painter! as ChartPainter;
}

XAxisLayout _xAxisOf(WidgetTester tester) => _painterOf(tester).layout.xAxes.first;

Widget _customLegendIcon(Color color, double size) {
  return SizedBox(key: const ValueKey<String>('custom_legend_icon'), width: size, height: size);
}

void main() {
  testWidgets('renders line + bar combination chart without exceptions', (WidgetTester tester) async {
    await _pumpChart(tester, _buildOption());

    expect(tester.takeException(), isNull);
    expect(_chartCanvasFinder, findsOneWidget);
    final ChartPainter painter = _painterOf(tester);
    expect(painter.option.series.length, 2);
    expect(painter.layout.isDrawable, isTrue);
    expect(painter.hiddenSeries, isEmpty);
    expect(painter.animation!.value, 1);
    expect(painter.visibility, <double>[1, 1]);
  });

  testWidgets('shows empty placeholder when there is no data', (WidgetTester tester) async {
    const ChartOption option = ChartOption(
      xAxes: <CategoryAxisOption>[CategoryAxisOption(data: <String>[])],
      series: <SeriesOption>[],
    );
    await _pumpChart(tester, option);

    expect(find.text('暂无数据'), findsOneWidget);
    expect(_chartCanvasFinder, findsNothing);
  });

  testWidgets('entry animation progresses from 0 to 1 on first render', (WidgetTester tester) async {
    await tester.pumpWidget(_wrap(_animateOptionForTest()));
    ChartPainter painter = _painterOf(tester);
    expect(painter.fromData, <List<num?>>[
      <num?>[0, 0, 0],
    ]);

    await tester.pump(const Duration(milliseconds: 200));
    painter = _painterOf(tester);
    expect(painter.animation!.value, greaterThan(0));
    expect(painter.animation!.value, lessThan(1));

    await tester.pumpAndSettle();
    expect(_painterOf(tester).animation!.value, 1);
  });

  testWidgets('data change animates from previous values to new values', (WidgetTester tester) async {
    await _pumpChart(tester, _animatedOption(<num?>[10, 20, 30]));

    await tester.pumpWidget(_wrap(_animatedOption(<num?>[100, 50, 80])));
    await tester.pump();
    ChartPainter painter = _painterOf(tester);
    expect(painter.fromData, <List<num?>>[
      <num?>[10, 20, 30],
    ]);
    expect(painter.animation!.value, lessThan(1));

    await tester.pump(const Duration(milliseconds: 150));
    painter = _painterOf(tester);
    expect(painter.animation!.value, greaterThan(0));
    expect(painter.animation!.value, lessThan(1));

    await tester.pumpAndSettle();
    expect(_painterOf(tester).animation!.value, 1);
  });

  testWidgets('tapping legend toggles visibility with animation', (WidgetTester tester) async {
    await _pumpChart(tester, _buildOption());
    expect(_painterOf(tester).visibility, <double>[1, 1]);

    await tester.tap(find.byKey(const ValueKey<String>('fl_device_charts_legend_0')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    ChartPainter painter = _painterOf(tester);
    expect(painter.visibility![0], greaterThan(0));
    expect(painter.visibility![0], lessThan(1));

    await tester.pumpAndSettle();
    painter = _painterOf(tester);
    expect(painter.hiddenSeries, contains(0));
    expect(painter.visibility![0], 0);
    expect(painter.visibility![1], 1);

    await tester.tap(find.byKey(const ValueKey<String>('fl_device_charts_legend_0')));
    await tester.pumpAndSettle();
    painter = _painterOf(tester);
    expect(painter.hiddenSeries, isEmpty);
    expect(painter.visibility![0], 1);
  });

  testWidgets('dataZoom limits visible indices and panning moves the window', (WidgetTester tester) async {
    await _pumpChart(tester, _zoomOption());
    ChartPainter painter = _painterOf(tester);
    XAxisLayout xAxis = painter.layout.xAxes.first;
    expect(xAxis.totalCount, 12);
    expect(xAxis.firstIndex, 0);
    expect(xAxis.lastIndex, 6);
    expect(xAxis.visibleCount, 7);
    expect(find.byKey(const ValueKey<String>('fl_device_charts_data_zoom_slider')), findsOneWidget);

    final Offset origin = tester.getTopLeft(_chartCanvasFinder);
    final Rect plot = painter.layout.plotRect;
    final ChartPainter beforePan = painter;
    await tester.dragFrom(origin + plot.center, Offset(-plot.width * 0.5, 0));
    await tester.pumpAndSettle();
    painter = _painterOf(tester);
    xAxis = painter.layout.xAxes.first;
    // 平移后布局变化必须触发重绘，否则图表内容会停留在旧窗口。
    expect(painter.shouldRepaint(beforePan), isTrue);
    expect(xAxis.firstIndex, greaterThan(0));
    expect(xAxis.visibleCount, 7);
    expect(xAxis.lastIndex, xAxis.firstIndex + 6);

    // 继续向左拖动，窗口应被钳制到末尾（显示最后 7 个类目）。
    await tester.dragFrom(origin + plot.center, Offset(-plot.width * 3, 0));
    await tester.pumpAndSettle();
    painter = _painterOf(tester);
    xAxis = painter.layout.xAxes.first;
    expect(xAxis.firstIndex, 5);
    expect(xAxis.lastIndex, 11);
  });

  testWidgets('dataZoom slider drag moves the window', (WidgetTester tester) async {
    await _pumpChart(tester, _zoomOption());
    final Finder slider = find.byKey(const ValueKey<String>('fl_device_charts_data_zoom_slider'));
    await tester.drag(slider, const Offset(120, 0));
    await tester.pumpAndSettle();
    final ChartPainter painter = _painterOf(tester);
    expect(painter.layout.xAxes.first.firstIndex, greaterThan(0));
    expect(painter.layout.xAxes.first.visibleCount, 7);

    // 继续向右拖到底：窗口应被钳制到末尾（显示最后 7 个类目）。
    await tester.drag(slider, const Offset(1000, 0));
    await tester.pumpAndSettle();
    final XAxisLayout atEnd = _xAxisOf(tester);
    expect(atEnd.firstIndex, 5);
    expect(atEnd.lastIndex, 11);
  });

  testWidgets('dataZoom supports style configuration', (WidgetTester tester) async {
    const ChartOption option = ChartOption(
      xAxes: <CategoryAxisOption>[
        CategoryAxisOption(data: <String>['1', '2', '3', '4', '5', '6', '7', '8']),
      ],
      yAxes: <ValueAxisOption>[ValueAxisOption()],
      dataZoom: DataZoomOption(
        end: 0.5,
        height: 32,
        trackHeight: 6,
        trackRadius: 3,
        trackColor: Color(0xFF112233),
        selectedColor: Color(0x44556677),
        borderColor: Color(0xFF8899AA),
        borderWidth: 2,
        windowRadius: 10,
        padding: EdgeInsets.only(top: 10),
      ),
      series: <SeriesOption>[
        LineSeriesOption(name: 'A', data: <num>[1, 2, 3, 4, 5, 6, 7, 8]),
      ],
    );
    await _pumpChart(tester, option);
    final Finder slider = find.byKey(const ValueKey<String>('fl_device_charts_data_zoom_slider'));
    expect(slider, findsOneWidget);

    final List<BoxDecoration> decorations = <BoxDecoration>[
      for (final DecoratedBox box
          in tester.widgetList<DecoratedBox>(find.descendant(of: slider, matching: find.byType(DecoratedBox))))
        if (box.decoration is BoxDecoration) box.decoration as BoxDecoration,
    ];
    final BoxDecoration track = decorations.firstWhere(
      (BoxDecoration d) => d.color == const Color(0xFF112233),
    );
    expect(track.borderRadius, BorderRadius.circular(3));
    final BoxDecoration window = decorations.firstWhere(
      (BoxDecoration d) => d.color == const Color(0x44556677),
    );
    expect(window.borderRadius, BorderRadius.circular(10));
    final Border border = window.border! as Border;
    expect(border.top.color, const Color(0xFF8899AA));
    expect(border.top.width, 2);

    final Padding padding = tester.widget<Padding>(
      find.descendant(of: slider, matching: find.byType(Padding)).first,
    );
    expect(padding.padding, const EdgeInsets.only(top: 10));
    final SizedBox sliderBox = tester.widget<SizedBox>(
      find.descendant(of: slider, matching: find.byType(SizedBox)).first,
    );
    expect(sliderBox.height, 32);
  });

  testWidgets('dataZoom supports custom slider builder with pan and jump callbacks',
      (WidgetTester tester) async {
    ChartDataZoomSliderData? sliderData;
    final ChartOption option = ChartOption(
      xAxes: const <CategoryAxisOption>[
        CategoryAxisOption(
          data: <String>['1', '2', '3', '4', '5', '6', '7', '8', '9', '10', '11', '12'],
        ),
      ],
      dataZoom: DataZoomOption(
        end: 7 / 12,
        sliderBuilder: (BuildContext context, ChartDataZoomSliderData data) {
          sliderData = data;
          return const SizedBox(key: ValueKey<String>('custom_zoom_slider'), height: 24);
        },
      ),
      series: const <SeriesOption>[
        LineSeriesOption(name: 'A', data: <num>[1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12]),
      ],
    );
    await _pumpChart(tester, option);
    expect(find.byKey(const ValueKey<String>('custom_zoom_slider')), findsOneWidget);
    expect(sliderData, isNotNull);
    expect(sliderData!.start, 0);
    expect(sliderData!.end, closeTo(7 / 12, 1e-9));

    sliderData!.jumpTo(0.5);
    await tester.pumpAndSettle();
    ChartPainter painter = _painterOf(tester);
    expect(painter.layout.xAxes.first.firstIndex, 2);
    expect(painter.layout.xAxes.first.lastIndex, 8);

    sliderData!.panByFraction(0.2);
    await tester.pumpAndSettle();
    painter = _painterOf(tester);
    expect(painter.layout.xAxes.first.firstIndex, greaterThan(2));
    expect(painter.layout.xAxes.first.visibleCount, 7);
  });

  testWidgets('legend supports built-in shapes, per-series override and custom builder',
      (WidgetTester tester) async {
    const ChartOption option = ChartOption(
      xAxes: <CategoryAxisOption>[CategoryAxisOption(data: <String>['A', 'B'])],
      legend: LegendOption(iconShape: LegendIconShape.triangle, iconSize: 12),
      series: <SeriesOption>[
        LineSeriesOption(name: 'S1', data: <num>[1, 2]),
        LineSeriesOption(name: 'S2', data: <num>[2, 1], legendIconShape: LegendIconShape.diamond),
        BarSeriesOption(name: 'S3', data: <num>[1, 1], legendIconBuilder: _customLegendIcon),
      ],
    );
    await _pumpChart(tester, option);

    final List<ChartLegendIcon> icons = tester.widgetList<ChartLegendIcon>(find.byType(ChartLegendIcon)).toList();
    expect(icons.length, 3);
    expect(icons[0].shape, LegendIconShape.triangle);
    expect(icons[1].shape, LegendIconShape.diamond);
    expect(icons[2].builder, isNotNull);
    expect(find.byKey(const ValueKey<String>('custom_legend_icon')), findsOneWidget);
  });

  testWidgets('tooltip supports custom builder driven by hit data', (WidgetTester tester) async {
    final ChartOption option = ChartOption(
      xAxes: const <CategoryAxisOption>[CategoryAxisOption(data: <String>['1月', '2月', '3月'])],
      tooltip: TooltipOption(
        builder: (BuildContext context, ChartTooltipData data) {
          final ChartTooltipGroup group = data.groups.single;
          final String values = group.items
              .map((ChartTooltipItem item) => '${item.name}=${item.formattedValue}')
              .join(',');
          return Text('custom:${group.index}:${group.category}:$values');
        },
      ),
      series: const <SeriesOption>[
        LineSeriesOption(name: '销售额', data: <num>[10, 20, 30]),
        BarSeriesOption(name: '目标', data: <num>[15, 15, 15]),
      ],
    );
    await _pumpChart(tester, option);

    final ChartPainter painter = _painterOf(tester);
    final Offset origin = tester.getTopLeft(_chartCanvasFinder);
    await tester.tapAt(origin + Offset(painter.layout.xOf(0, 1), painter.layout.plotRect.center.dy));
    await tester.pump();

    expect(find.byKey(const ValueKey<String>('fl_device_charts_tooltip')), findsOneWidget);
    expect(find.text('custom:1:2月:销售额=20,目标=15'), findsOneWidget);
  });

  testWidgets('tap shows crosshair tooltip with category and series values', (WidgetTester tester) async {
    await _pumpChart(tester, _buildOption());

    final ChartPainter painter = _painterOf(tester);
    final Offset origin = tester.getTopLeft(_chartCanvasFinder);
    await tester.tapAt(origin + Offset(painter.layout.xOf(0, 1), painter.layout.plotRect.center.dy));
    await tester.pump();

    expect(find.byKey(const ValueKey<String>('fl_device_charts_tooltip')), findsOneWidget);
    expect(find.text('2月'), findsOneWidget);
    expect(find.text('132'), findsOneWidget);
    expect(find.text('110'), findsOneWidget);
    expect(_painterOf(tester).activeIndices, <int?>[1]);
  });

  testWidgets('tooltip interaction is disabled when tooltip.show is false', (WidgetTester tester) async {
    await _pumpChart(tester, _buildOption(tooltip: false));

    final ChartPainter painter = _painterOf(tester);
    final Offset origin = tester.getTopLeft(_chartCanvasFinder);
    await tester.tapAt(origin + Offset(painter.layout.xOf(0, 1), painter.layout.plotRect.center.dy));
    await tester.pump();

    expect(find.byKey(const ValueKey<String>('fl_device_charts_tooltip')), findsNothing);
    expect(_painterOf(tester).activeIndices, isEmpty);
  });

  testWidgets('tooltip hides on taps outside the card and stays when the card is tapped',
      (WidgetTester tester) async {
    await _pumpChart(tester, _buildOption());
    final ChartPainter painter = _painterOf(tester);
    final Offset origin = tester.getTopLeft(_chartCanvasFinder);
    final Finder tooltip = find.byKey(const ValueKey<String>('fl_device_charts_tooltip'));
    await tester.tapAt(origin + Offset(painter.layout.xOf(0, 1), painter.layout.plotRect.center.dy));
    await tester.pump();
    expect(tooltip, findsOneWidget);
    expect(_painterOf(tester).activeIndices, <int?>[1]);

    await tester.tapAt(tester.getRect(tooltip).center);
    await tester.pump();
    expect(tooltip, findsOneWidget);
    expect(_painterOf(tester).activeIndices, <int?>[1]);

    // 点击绘图区左上角内边距（不触发新的命中）。
    await tester.tapAt(origin + const Offset(5, 5));
    await tester.pump();
    expect(tooltip, findsNothing);
    expect(_painterOf(tester).activeIndices, <int?>[null]);
  });

  testWidgets('alwaysShow tooltip survives taps outside the chart', (WidgetTester tester) async {
    await _pumpChart(
      tester,
      _buildOption(dismissMode: TooltipDismissMode.alwaysShow),
    );
    final ChartPainter painter = _painterOf(tester);
    final Offset origin = tester.getTopLeft(_chartCanvasFinder);
    final Finder tooltip = find.byKey(const ValueKey<String>('fl_device_charts_tooltip'));
    await tester.tapAt(origin + Offset(painter.layout.xOf(0, 1), painter.layout.plotRect.center.dy));
    await tester.pump();
    expect(tooltip, findsOneWidget);

    await tester.tapAt(origin + const Offset(5, 5));
    await tester.pump();
    expect(tooltip, findsOneWidget);
    expect(_painterOf(tester).activeIndices, <int?>[1]);
  });

  testWidgets('alwaysShow tooltip card absorbs taps instead of selecting a new point',
      (WidgetTester tester) async {
    final ChartOption option = ChartOption(
      xAxes: const <CategoryAxisOption>[
        CategoryAxisOption(data: <String>['1', '2', '3', '4']),
      ],
      tooltip: TooltipOption(
        dismissMode: TooltipDismissMode.alwaysShow,
        builder: (BuildContext context, ChartTooltipData data) {
          return SizedBox(
            width: 200,
            height: 100,
            child: Center(child: Text('custom:${data.groups.single.index}')),
          );
        },
      ),
      series: const <SeriesOption>[
        LineSeriesOption(name: 'L', data: <num>[10, 20, 30, 40]),
      ],
    );
    await _pumpChart(tester, option);

    final ChartPainter painter = _painterOf(tester);
    final Offset origin = tester.getTopLeft(_chartCanvasFinder);
    final Finder tooltip = find.byKey(const ValueKey<String>('fl_device_charts_tooltip'));
    await tester.tapAt(origin + Offset(painter.layout.xOf(0, 0), painter.layout.plotRect.center.dy));
    await tester.pump();
    expect(tooltip, findsOneWidget);
    expect(find.text('custom:0'), findsOneWidget);
    expect(_painterOf(tester).activeIndices, <int?>[0]);

    // 点击卡片中心：TapRegion 吸收点击，没有穿透到图表改选第 2 个类目。
    await tester.tapAt(tester.getRect(tooltip).center);
    await tester.pump();
    expect(tooltip, findsOneWidget);
    expect(find.text('custom:0'), findsOneWidget);
    expect(_painterOf(tester).activeIndices, <int?>[0]);
  });

  testWidgets('non-finite dataZoom values fall back to the full window in ChartView', (WidgetTester tester) async {
    const List<String> months = <String>['1', '2', '3', '4', '5', '6', '7', '8', '9', '10', '11', '12'];
    ChartOption optionFor(double start, double end) {
      return ChartOption(
        xAxes: const <CategoryAxisOption>[CategoryAxisOption(data: months)],
        dataZoom: DataZoomOption(start: start, end: end),
        series: const <SeriesOption>[
          LineSeriesOption(name: 'A', data: <num>[1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12]),
        ],
      );
    }

    final List<List<double>> fallbackWindows = <List<double>>[
      <double>[0.5, double.infinity],
      <double>[double.negativeInfinity, 0.8],
      <double>[double.nan, 0.8],
      <double>[0.2, double.nan],
      <double>[-0.5, 1.5],
      <double>[0.8, 0.2],
      <double>[0.5, 0.5],
    ];
    for (final List<double> window in fallbackWindows) {
      await _pumpChart(tester, optionFor(window[0], window[1]));
      final XAxisLayout axis = _xAxisOf(tester);
      expect(axis.firstIndex, 0, reason: 'zoom $window');
      expect(axis.lastIndex, 11, reason: 'zoom $window');
      expect(axis.visibleCount, 12, reason: 'zoom $window');
      expect(axis.bandStep, closeTo(axis.plotRect.width / 12, 1e-9), reason: 'zoom $window');
    }

    // 有限合法窗口仍正常生效，不受回退逻辑影响。
    await _pumpChart(tester, optionFor(0.5, 1));
    final XAxisLayout half = _xAxisOf(tester);
    expect(half.firstIndex, 6);
    expect(half.lastIndex, 11);
    expect(half.visibleCount, 6);
  });
}

ChartOption _animateOptionForTest() => _animatedOption(<num?>[10, 20, 30]);
