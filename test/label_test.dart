import 'package:fl_device_charts/fl_device_charts.dart';
import 'package:fl_device_charts/src/widget/label_layer.dart';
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

_RecordingCanvas _paint(ChartPainter painter) {
  final _RecordingCanvas canvas = _RecordingCanvas();
  painter.paint(canvas, painter.layout.size);
  return canvas;
}

Finder get _canvasFinder => find.byWidgetPredicate(
      (Widget widget) => widget is CustomPaint && widget.painter is ChartPainter,
    );

ChartPainter _painterOf(WidgetTester tester) {
  return tester.widget<CustomPaint>(_canvasFinder).painter! as ChartPainter;
}

Widget _wrap(ChartOption option, {double width = 360, double height = 280}) {
  return MaterialApp(
    home: Scaffold(
      body: Center(
        child: SizedBox(width: width, child: ChartView(option: option, height: height)),
      ),
    ),
  );
}

Future<void> _pump(WidgetTester tester, ChartOption option, {double width = 360, double height = 280}) async {
  await tester.pumpWidget(_wrap(option, width: width, height: height));
  await tester.pumpAndSettle();
}

ChartOption _lineOption({
  required LabelOption label,
  List<num?> data = const <num?>[10, 20, 30],
}) {
  return ChartOption(
    xAxes: const <CategoryAxisOption>[
      CategoryAxisOption(data: <String>['一', '二', '三']),
    ],
    series: <SeriesOption>[
      LineSeriesOption(name: '线', data: data, label: label),
    ],
  );
}

void main() {
  testWidgets('canvas labels are off by default, draw default raw values and respect formatted text',
      (WidgetTester tester) async {
    await _pump(tester, _lineOption(label: const LabelOption()));
    final ChartPainter offPainter = _painterOf(tester);
    final int base = _paint(offPainter).count(#drawParagraph);

    await _pump(tester, _lineOption(label: const LabelOption(show: true)));
    final ChartPainter onPainter = _painterOf(tester);
    expect(_paint(onPainter).count(#drawParagraph) - base, 3);

    await _pump(
      tester,
      _lineOption(
        label: LabelOption(
          show: true,
          formatter: (ChartLabelData data) => data.dataIndex == 1 ? '' : '#${data.dataIndex}',
        ),
      ),
    );
    final ChartPainter formattedPainter = _painterOf(tester);
    // 索引 1 返回空字符串不绘制，只新增两个文本标签。
    expect(_paint(formattedPainter).count(#drawParagraph) - base, 2);
  });

  testWidgets('formatter receives complete label data and is not called for hidden labels or non-visible indices',
      (WidgetTester tester) async {
    final List<ChartLabelData> calls = <ChartLabelData>[];
    final ChartOption option = ChartOption(
      xAxes: const <CategoryAxisOption>[
        CategoryAxisOption(data: <String>['一', '二', '三', '四']),
      ],
      yAxes: const <ValueAxisOption>[
        ValueAxisOption(),
        ValueAxisOption(),
      ],
      dataZoom: const DataZoomOption(end: 0.75),
      series: <SeriesOption>[
        LineSeriesOption(
          name: '带标签',
          data: const <num?>[10, 20, 30, 40],
          yAxisIndex: 1,
          label: LabelOption(
            show: true,
            formatter: (ChartLabelData data) {
              calls.add(data);
              return '${data.value}';
            },
          ),
        ),
        const LineSeriesOption(
          name: '未开启标签',
          data: <num?>[1, 2, 3, 4],
          label: LabelOption(
            formatter: _shouldNotBeCalled,
          ),
        ),
      ],
    );
    await _pump(tester, option);

    // 窗口覆盖索引 0..2；索引 3 不在可见窗口，不调用 formatter。
    expect(calls.map((ChartLabelData data) => data.dataIndex).toSet(), <int>{0, 1, 2});
    for (final ChartLabelData data in calls) {
      expect(data.seriesIndex, 0);
      expect(data.series, same(option.series[0]));
      expect(data.seriesName, '带标签');
      expect(data.xAxisIndex, 0);
      expect(data.yAxisIndex, 1);
      expect(data.color, kDefaultSeriesColors[0]);
      expect(data.category, option.xAxes[0].data[data.dataIndex]);
      expect(data.value, option.series[0].data[data.dataIndex]);
      expect(data.defaultText, data.value.toString());
    }
  });

  testWidgets('widget labels use builder over formatter, render with natural size and stay inside plotRect',
      (WidgetTester tester) async {
    final List<ChartLabelData> formatterCalls = <ChartLabelData>[];
    final List<ChartLabelData> builderCalls = <ChartLabelData>[];
    final ChartOption option = ChartOption(
      xAxes: const <CategoryAxisOption>[
        CategoryAxisOption(data: <String>['一', '二', '三']),
      ],
      series: <SeriesOption>[
        LineSeriesOption(
          name: '线',
          data: const <num>[100, 10, 90],
          label: LabelOption(
            show: true,
            formatter: (ChartLabelData data) {
              formatterCalls.add(data);
              return 'text';
            },
            builder: (BuildContext context, ChartLabelData data) {
              builderCalls.add(data);
              return Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  const Icon(Icons.star, size: 10),
                  Text('item${data.dataIndex}:${data.value}'),
                ],
              );
            },
          ),
        ),
      ],
    );
    await _pump(tester, option);

    expect(formatterCalls, isEmpty);
    expect(builderCalls.map((ChartLabelData data) => data.dataIndex).toSet(), <int>{0, 1, 2});
    for (int i = 0; i < 3; i++) {
      final Finder label = find.byKey(ValueKey<String>('fl_device_charts_widget_label_0_$i'));
      expect(label, findsOneWidget);
      final Finder text = find.text('item$i:${option.series[0].data[i]}');
      expect(text, findsOneWidget);
      final Offset origin = tester.getTopLeft(_canvasFinder);
      final Rect plot = _painterOf(tester).layout.plotRect.shift(origin);
      final Rect labelRect = tester.getRect(text);
      expect(labelRect.left, greaterThanOrEqualTo(plot.left - 0.01));
      expect(labelRect.top, greaterThanOrEqualTo(plot.top - 0.01));
      expect(labelRect.right, lessThanOrEqualTo(plot.right + 0.01));
      expect(labelRect.bottom, lessThanOrEqualTo(plot.bottom + 0.01));
      expect(find.descendant(of: label, matching: find.byIcon(Icons.star)), findsOneWidget);
    }
  });

  testWidgets('widget labels survive legend hide/show because the layer mounts structurally',
      (WidgetTester tester) async {
    final List<int> calls = <int>[];
    final ChartOption option = _lineOption(
      label: LabelOption(
        show: true,
        builder: (BuildContext context, ChartLabelData data) {
          calls.add(data.dataIndex);
          return Text('label-${data.dataIndex}');
        },
      ),
    );
    await _pump(tester, option);
    expect(find.byType(WidgetLabelLayer), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('fl_device_charts_widget_label_0_0')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('fl_device_charts_widget_label_0_2')), findsOneWidget);
    expect(calls.toSet(), <int>{0, 1, 2});

    await tester.tap(find.byKey(const ValueKey<String>('fl_device_charts_legend_0')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey<String>('fl_device_charts_widget_label_0_0')), findsNothing);
    expect(find.byKey(const ValueKey<String>('fl_device_charts_widget_label_0_2')), findsNothing);
    // 层始终挂载并监听 _repaint，即使显隐因子为 0 没有可见子项。
    expect(find.byType(WidgetLabelLayer), findsOneWidget);
    calls.clear();
    await tester.pump(const Duration(milliseconds: 100));
    expect(calls, isEmpty);

    await tester.tap(find.byKey(const ValueKey<String>('fl_device_charts_legend_0')));
    await tester.pump();
    // 刚点击的瞬间因子仍为 0：尚不调用 builder；随后 tick 驱动重建后标签恢复。
    expect(calls, isEmpty);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey<String>('fl_device_charts_widget_label_0_0')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('fl_device_charts_widget_label_0_2')), findsOneWidget);
    expect(calls.toSet(), <int>{0, 1, 2});
  });

  testWidgets('widget labels keep final data values while their position follows the animation',
      (WidgetTester tester) async {
    final List<num> values = <num>[];
    final ChartOption option = ChartOption(
      xAxes: const <CategoryAxisOption>[
        CategoryAxisOption(data: <String>['一', '二']),
      ],
      series: <SeriesOption>[
        BarSeriesOption(
          name: '柱',
          data: const <num>[50, 100],
          label: LabelOption(
            show: true,
            position: LabelPosition.top,
            builder: (BuildContext context, ChartLabelData data) {
              values.add(data.value);
              return Text('bar-${data.dataIndex}-${data.value}');
            },
          ),
        ),
      ],
    );
    await tester.pumpWidget(_wrap(option));
    final Finder label = find.text('bar-1-100');
    expect(label, findsOneWidget);
    final double startTop = tester.getRect(label).top;
    expect(values, isNotEmpty);
    expect(values.every((num value) => value == 100 || value == 50), isTrue);

    await tester.pump(const Duration(milliseconds: 120));
    final double midTop = tester.getRect(label).top;
    await tester.pumpAndSettle();
    final double endTop = tester.getRect(label).top;
    expect(midTop, lessThan(startTop));
    expect(endTop, lessThanOrEqualTo(midTop));
    expect(values.every((num value) => value == 100 || value == 50), isTrue);
  });

  testWidgets('hideOverlap hides overlapping canvas texts only, never widget labels', (WidgetTester tester) async {
    ChartOption optionFor(LabelOption label) {
      return ChartOption(
        xAxes: const <CategoryAxisOption>[
          CategoryAxisOption(data: <String>['一', '二', '三', '四']),
        ],
        series: <SeriesOption>[
          LineSeriesOption(
            name: 'A',
            data: const <num>[100, 100, 100, 100],
            label: label,
          ),
        ],
      );
    }

    String formatter(ChartLabelData data) => 'VALUE-${data.value}';
    await _pump(tester, optionFor(LabelOption(show: true, formatter: formatter)), width: 120);
    final ChartPainter offPainter = _painterOf(tester);
    final int base = _paint(offPainter).count(#drawParagraph);
    await _pump(tester, optionFor(const LabelOption()), width: 120);
    final int withoutLabels = _paint(_painterOf(tester)).count(#drawParagraph);
    expect(base - withoutLabels, 4);

    await _pump(tester, optionFor(LabelOption(show: true, formatter: formatter, hideOverlap: true)), width: 120);
    final int overlapped = _paint(_painterOf(tester)).count(#drawParagraph);
    expect(overlapped - withoutLabels, lessThan(4));
    expect(overlapped - withoutLabels, greaterThan(0));

    // Widget 标签不参与 hideOverlap，全部保留。
    final List<int> calls = <int>[];
    final ChartOption widgetOption = optionFor(
      LabelOption(
        show: true,
        hideOverlap: true,
        builder: (BuildContext context, ChartLabelData data) {
          calls.add(data.dataIndex);
          return Text('W-${data.dataIndex}');
        },
      ),
    );
    await _pump(tester, widgetOption, width: 120);
    for (int i = 0; i < 4; i++) {
      expect(find.byKey(ValueKey<String>('fl_device_charts_widget_label_0_$i')), findsOneWidget);
    }
    expect(calls.toSet(), <int>{0, 1, 2, 3});
  });

  testWidgets('zero-value bar shows its "0" label while the bar itself is not drawn', (WidgetTester tester) async {
    ChartOption optionFor(LabelOption label) {
      return ChartOption(
        xAxes: const <CategoryAxisOption>[
          CategoryAxisOption(data: <String>['一', '二', '三']),
        ],
        series: <SeriesOption>[
          BarSeriesOption(name: 'B', data: const <num>[0, 60, -40], label: label),
        ],
      );
    }

    await _pump(tester, optionFor(const LabelOption()));
    final _RecordingCanvas off = _paint(_painterOf(tester));
    // 两根非零直角柱合并为一次 drawRawPoints 批量绘制，不再逐根 drawRRect。
    expect(off.count(#drawRawPoints), 1);
    final int paragraphsOff = off.count(#drawParagraph);

    await _pump(tester, optionFor(const LabelOption(show: true)));
    final _RecordingCanvas on = _paint(_painterOf(tester));
    expect(on.count(#drawRawPoints), 1);
    expect(on.count(#drawParagraph) - paragraphsOff, 3);
  });
}

String _shouldNotBeCalled(ChartLabelData data) {
  fail('formatter must not be called when label.show is false; got dataIndex=${data.dataIndex}');
}
