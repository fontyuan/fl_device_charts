import 'package:fl_device_charts/fl_device_charts.dart';
import 'package:fl_device_charts/src/render/series_order.dart';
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

Widget _wrap(ChartOption option, {double width = 320}) {
  return MaterialApp(
    home: Scaffold(
      body: Center(
        child: SizedBox(width: width, child: ChartView(option: option, height: 280)),
      ),
    ),
  );
}

Future<void> _pump(WidgetTester tester, ChartOption option) async {
  await tester.pumpWidget(_wrap(option));
  await tester.pumpAndSettle();
}

const Color _firstColor = Color(0xFF5470C6);
const Color _secondColor = Color(0xFF91CC75);

ChartOption _twoLines({int z0 = 0, int z1 = 0, bool labels = false}) {
  return ChartOption(
    xAxes: const <CategoryAxisOption>[
      CategoryAxisOption(data: <String>['A', 'B']),
    ],
    series: <SeriesOption>[
      LineSeriesOption(
        name: '高系列',
        data: const <num>[10, 20],
        color: _firstColor,
        zIndex: z0,
        label: LabelOption(show: labels),
      ),
      LineSeriesOption(
        name: '低系列',
        data: const <num>[20, 10],
        color: _secondColor,
        zIndex: z1,
        label: LabelOption(show: labels),
      ),
    ],
  );
}

List<int> _linePathColors(_RecordingCanvas canvas) {
  return <int>[
    for (final Invocation call in canvas.calls)
      if (call.memberName == #drawPath) (call.positionalArguments[1] as Paint).color.toARGB32(),
  ];
}

void main() {
  group('seriesDrawOrder', () {
    test('sorts by zIndex ascending then declaration index', () {
      final ChartOption option = _twoLines(z0: 10, z1: 0);
      expect(seriesDrawOrder(option), <int>[1, 0]);
      final ChartOption equal = _twoLines(z0: 2, z1: 2);
      expect(seriesDrawOrder(equal), <int>[0, 1]);
      final ChartOption negative = _twoLines(z0: -3, z1: -5);
      expect(seriesDrawOrder(negative), <int>[1, 0]);
    });
  });

  testWidgets('higher zIndex draws later and its labels share the same series layer', (WidgetTester tester) async {
    await _pump(tester, _twoLines(z0: 10, z1: 0, labels: true));
    final _RecordingCanvas canvas = _paint(_painterOf(tester));

    // 低系列（声明索引 1，zIndex 0）先画，高系列（声明索引 0，zIndex 10）后画。
    expect(_linePathColors(canvas), <int>[_secondColor.toARGB32(), _firstColor.toARGB32()]);

    final List<int> pathPositions = <int>[
      for (int i = 0; i < canvas.calls.length; i++)
        if (canvas.calls[i].memberName == #drawPath) i,
    ];
    final List<int> paragraphPositions = <int>[
      for (int i = 0; i < canvas.calls.length; i++)
        if (canvas.calls[i].memberName == #drawParagraph) i,
    ];
    expect(pathPositions.length, 2);
    final int lowPath = pathPositions[0];
    final int highPath = pathPositions[1];
    // 低系列的 2 个标签紧跟在低系列折线之后、高系列折线之前（属于同一系列层）。
    expect(paragraphPositions[0], greaterThan(lowPath));
    expect(paragraphPositions[0], lessThan(highPath));
    expect(paragraphPositions[1], lessThan(highPath));
    // 高系列的 2 个标签紧跟在高系列折线之后、坐标轴标签之前。
    expect(paragraphPositions[2], greaterThan(highPath));
    expect(paragraphPositions[3], greaterThan(highPath));
  });

  testWidgets('equal zIndex and default zIndex keep declaration order', (WidgetTester tester) async {
    await _pump(tester, _twoLines());
    expect(
      _linePathColors(_paint(_painterOf(tester))),
      <int>[_firstColor.toARGB32(), _secondColor.toARGB32()],
    );
    await _pump(tester, _twoLines(z0: 3, z1: 3));
    expect(
      _linePathColors(_paint(_painterOf(tester))),
      <int>[_firstColor.toARGB32(), _secondColor.toARGB32()],
    );
  });

  testWidgets('zIndex does not change bar slots or widths', (WidgetTester tester) async {
    ChartOption bars({int z0 = 0, int z1 = 0}) {
      return ChartOption(
        xAxes: const <CategoryAxisOption>[
          CategoryAxisOption(data: <String>['A', 'B', 'C']),
        ],
        series: <SeriesOption>[
          BarSeriesOption(name: '一组', data: const <num>[10, 20, 30], color: _firstColor, zIndex: z0),
          BarSeriesOption(name: '二组', data: const <num>[30, 20, 10], color: _secondColor, zIndex: z1),
        ],
      );
    }

    await _pump(tester, bars());
    final _RecordingCanvas baseline = _paint(_painterOf(tester));
    final List<String> baseRects = <String>[
      for (final Invocation call in baseline.calls)
        if (call.memberName == #drawRRect) (call.positionalArguments[0] as RRect).toString(),
    ]..sort();
    expect(baseRects.length, 6);

    await _pump(tester, bars(z0: 5, z1: -1));
    final _RecordingCanvas reordered = _paint(_painterOf(tester));
    final List<String> reorderedRects = <String>[
      for (final Invocation call in reordered.calls)
        if (call.memberName == #drawRRect) (call.positionalArguments[0] as RRect).toString(),
    ]..sort();
    expect(reorderedRects, baseRects);

    final List<int> colors = <int>[
      for (final Invocation call in reordered.calls)
        if (call.memberName == #drawRRect) ((call.positionalArguments[1] as Paint).color.toARGB32()),
    ];
    // 槽位不变，但低的 zIndex 先绘制：二组（3 根）在前，一组（3 根）在后。
    expect(colors, <int>[
      _secondColor.toARGB32(), _secondColor.toARGB32(), _secondColor.toARGB32(),
      _firstColor.toARGB32(), _firstColor.toARGB32(), _firstColor.toARGB32(),
    ]);
  });

  testWidgets('zIndex does not reorder legend items or tooltip rows', (WidgetTester tester) async {
    await _pump(tester, _twoLines(z0: 10, z1: 0));
    expect(tester.getCenter(find.text('高系列')).dx, lessThan(tester.getCenter(find.text('低系列')).dx));

    final Offset origin = tester.getTopLeft(_canvasFinder);
    final Rect plot = _painterOf(tester).layout.plotRect;
    await tester.tapAt(origin + plot.center);
    await tester.pump();
    final Finder tooltip = find.byKey(const ValueKey<String>('fl_device_charts_tooltip'));
    expect(tooltip, findsOneWidget);
    final List<String?> texts = tester
        .widgetList<Text>(find.descendant(of: tooltip, matching: find.byType(Text)))
        .map((Text text) => text.data)
        .toList();
    expect(texts.indexOf('高系列'), greaterThanOrEqualTo(0));
    expect(texts.indexOf('高系列'), lessThan(texts.indexOf('低系列')));
  });

  testWidgets('widget label stacking order follows the shared series order', (WidgetTester tester) async {
    final ChartOption option = ChartOption(
      xAxes: const <CategoryAxisOption>[
        CategoryAxisOption(data: <String>['A']),
      ],
      series: <SeriesOption>[
        LineSeriesOption(
          name: '高',
          data: const <num>[10],
          zIndex: 10,
          label: LabelOption(
            show: true,
            builder: (BuildContext context, ChartLabelData data) => const Text('H'),
          ),
        ),
        LineSeriesOption(
          name: '低',
          data: const <num>[20],
          zIndex: 0,
          label: LabelOption(
            show: true,
            builder: (BuildContext context, ChartLabelData data) => const Text('L'),
          ),
        ),
      ],
    );
    await _pump(tester, option);
    final WidgetLabelLayer layer = tester.widget<WidgetLabelLayer>(find.byType(WidgetLabelLayer));
    expect(layer.placements.map((WidgetLabelPlacement p) => p.key.seriesIndex).toList(), <int>[1, 0]);
    expect(layer.children.length, 2);
  });
}
