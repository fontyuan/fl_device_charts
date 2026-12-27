import 'dart:ui' show Offset, Rect, Size;

import 'package:fl_device_charts/fl_device_charts.dart';
import 'package:fl_device_charts/src/render/label_geometry.dart';
import 'package:flutter_test/flutter_test.dart';

const Rect _plot = Rect.fromLTWH(0, 0, 200, 100);

XAxisLayout _xAxis({
  int totalCount = 4,
  int firstIndex = 0,
  int lastIndex = 3,
  double bandStep = 50,
  double windowStart = 0,
  double windowSpan = 4,
}) {
  return XAxisLayout(
    axisIndex: 0,
    position: XAxisPosition.bottom,
    plotRect: _plot,
    totalCount: totalCount,
    firstIndex: firstIndex,
    lastIndex: lastIndex,
    bandStep: bandStep,
    windowStart: windowStart,
    windowSpan: windowSpan,
    labels: const <XAxisLabelLayout>[],
  );
}

YAxisLayout _yAxis({double min = 0, double max = 100}) {
  return YAxisLayout(
    axisIndex: 0,
    position: YAxisPosition.left,
    plotRect: _plot,
    ticks: ValueAxisTicks(min: min, max: max, interval: 50, values: const <double>[]),
    labels: const <YAxisLabelLayout>[],
    showSplitLine: true,
  );
}

void main() {
  group('LabelKey', () {
    test('uses value equality on seriesIndex and dataIndex', () {
      expect(const LabelKey(0, 1), const LabelKey(0, 1));
      expect(const LabelKey(0, 1), isNot(const LabelKey(1, 0)));
      expect(const LabelKey(0, 1).hashCode, const LabelKey(0, 1).hashCode);
      expect(<LabelKey>{const LabelKey(0, 1)}.contains(const LabelKey(0, 1)), isTrue);
    });
  });

  group('LabelGeometry.animatedValue', () {
    const LineSeriesOption series = LineSeriesOption(name: 'A', data: <num>[10, 20, 30]);

    test('interpolates from previous data and clamps at progress 1', () {
      expect(
        LabelGeometry.animatedValue(
          fromData: const <List<num?>>[<num?>[0, 10, null]],
          series: series,
          seriesIndex: 0,
          dataIndex: 0,
          progress: 0.5,
        ),
        5,
      );
      expect(
        LabelGeometry.animatedValue(
          fromData: const <List<num?>>[<num?>[0, 10, null]],
          series: series,
          seriesIndex: 0,
          dataIndex: 1,
          progress: 0.5,
        ),
        15,
      );
      expect(
        LabelGeometry.animatedValue(
          fromData: const <List<num?>>[<num?>[0, 10, null]],
          series: series,
          seriesIndex: 0,
          dataIndex: 2,
          progress: 0.5,
        ),
        15,
      );
      expect(
        LabelGeometry.animatedValue(
          fromData: const <List<num?>>[<num?>[0, 10, 20]],
          series: series,
          seriesIndex: 0,
          dataIndex: 2,
          progress: 1,
        ),
        30,
      );
    });

    test('returns target when fromData is missing and treats non-finite from as 0', () {
      expect(
        LabelGeometry.animatedValue(
          fromData: const <List<num?>>[],
          series: series,
          seriesIndex: 0,
          dataIndex: 0,
          progress: 0.25,
        ),
        10,
      );
      expect(
        LabelGeometry.animatedValue(
          fromData: const <List<num?>>[<num?>[double.nan]],
          series: series,
          seriesIndex: 0,
          dataIndex: 0,
          progress: 0.5,
        ),
        5,
      );
    });

    test('returns null for missing, null, non-finite or out-of-range targets', () {
      const LineSeriesOption withNulls = LineSeriesOption(name: 'B', data: <num?>[null, double.infinity, double.nan, 5]);
      for (int i = 0; i < 3; i++) {
        expect(
          LabelGeometry.animatedValue(
            fromData: const <List<num?>>[],
            series: withNulls,
            seriesIndex: 0,
            dataIndex: i,
            progress: 0.5,
          ),
          isNull,
        );
      }
      expect(
        LabelGeometry.animatedValue(
          fromData: const <List<num?>>[],
          series: withNulls,
          seriesIndex: 0,
          dataIndex: 3,
          progress: 0.5,
        ),
        5,
      );
      expect(
        LabelGeometry.animatedValue(
          fromData: const <List<num?>>[],
          series: withNulls,
          seriesIndex: 0,
          dataIndex: 4,
          progress: 0.5,
        ),
        isNull,
      );
    });
  });

  group('LabelGeometry candidates and positions', () {
    test('candidateIndices requires finite values, data bounds, axis totalCount and visibility', () {
      const LineSeriesOption series = LineSeriesOption(
        name: 'A',
        data: <num?>[1, null, double.nan, 4, 5],
      );
      expect(LabelGeometry.candidateIndices(series, _xAxis(firstIndex: 1, lastIndex: 3)), <int>[3]);
      expect(LabelGeometry.candidateIndices(series, _xAxis(firstIndex: 0, lastIndex: 3)), <int>[0, 3]);
      expect(LabelGeometry.candidateIndices(series, _xAxis(totalCount: 2, firstIndex: 0, lastIndex: 1)), <int>[0]);
      expect(LabelGeometry.candidateIndices(series, _xAxis(totalCount: 0, firstIndex: 0, lastIndex: -1)), isEmpty);
    });

    test('visibleLabelIndices respects label.show and visibility epsilon', () {
      const LineSeriesOption hidden = LineSeriesOption(name: 'A', data: <num>[1, 2]);
      const LineSeriesOption shown = LineSeriesOption(
        name: 'B',
        data: <num>[1, 2],
        label: LabelOption(show: true),
      );
      final XAxisLayout axis = _xAxis(totalCount: 2, firstIndex: 0, lastIndex: 1);
      expect(LabelGeometry.visibleLabelIndices(series: hidden, axis: axis, visibilityFactor: 1), isEmpty);
      expect(LabelGeometry.visibleLabelIndices(series: shown, axis: axis, visibilityFactor: 0), isEmpty);
      expect(
        LabelGeometry.visibleLabelIndices(series: shown, axis: axis, visibilityFactor: 0.001),
        isEmpty,
      );
      expect(
        LabelGeometry.visibleLabelIndices(series: shown, axis: axis, visibilityFactor: 0.0011),
        <int>[0, 1],
      );
    });

    test('resolvePosition resolves auto by chart type and sign', () {
      expect(
        LabelGeometry.resolvePosition(position: LabelPosition.auto, isBar: false, rawValue: -5),
        LabelPosition.top,
      );
      expect(
        LabelGeometry.resolvePosition(position: LabelPosition.auto, isBar: true, rawValue: 5),
        LabelPosition.top,
      );
      expect(
        LabelGeometry.resolvePosition(position: LabelPosition.auto, isBar: true, rawValue: -5),
        LabelPosition.bottom,
      );
      expect(
        LabelGeometry.resolvePosition(position: LabelPosition.auto, isBar: true, rawValue: 0),
        LabelPosition.top,
      );
      expect(
        LabelGeometry.resolvePosition(position: LabelPosition.left, isBar: true, rawValue: 5),
        LabelPosition.left,
      );
    });

    test('lineAnchorRect centers on animated point with symbolSize square', () {
      const LineSeriesOption series = LineSeriesOption(name: 'A', data: <num>[1], symbolSize: 8);
      final XAxisLayout xAxis = _xAxis();
      final YAxisLayout yAxis = _yAxis();
      final Rect rect = LabelGeometry.lineAnchorRect(
        series: series,
        dataIndex: 1,
        animatedValue: 25,
        xAxis: xAxis,
        yAxis: yAxis,
      );
      final double expectedX = xAxis.xOf(1);
      final double expectedY = yAxis.yOf(25);
      expect(rect, Rect.fromCenter(center: Offset(expectedX, expectedY), width: 8, height: 8));
    });

    test('barRect implements the bar width, slot, baseline and visibility formula', () {
      const BarSeriesOption series = BarSeriesOption(name: 'B', data: <num>[50]);
      final XAxisLayout xAxis = _xAxis();
      final YAxisLayout yAxis = _yAxis();
      Rect rect = LabelGeometry.barRect(
        series: series,
        dataIndex: 0,
        animatedValue: 50,
        visibilityFactor: 1,
        xAxis: xAxis,
        yAxis: yAxis,
        slot: 0,
        slotCount: 2,
        plotRect: _plot,
      );
      // bandStep=50, slotCount=2: defaultWidth = 50*0.64/2 = 16, maxWidth = 50*0.8/2 = 20.
      // xOf(0)=25; centerX = 25 - 16 + 8 = 17; left=9, right=25.
      expect(rect.left, closeTo(9, 1e-9));
      expect(rect.right, closeTo(25, 1e-9));
      expect(rect.top, closeTo(50, 1e-9));
      expect(rect.bottom, closeTo(100, 1e-9));

      rect = LabelGeometry.barRect(
        series: series,
        dataIndex: 0,
        animatedValue: 50,
        visibilityFactor: 0.5,
        xAxis: xAxis,
        yAxis: yAxis,
        slot: 0,
        slotCount: 2,
        plotRect: _plot,
      );
      expect(rect.top, closeTo(75, 1e-9));
      expect(rect.bottom, closeTo(100, 1e-9));

      rect = LabelGeometry.barRect(
        series: series,
        dataIndex: 0,
        animatedValue: 0,
        visibilityFactor: 1,
        xAxis: xAxis,
        yAxis: yAxis,
        slot: 0,
        slotCount: 2,
        plotRect: _plot,
      );
      expect(rect.top, closeTo(100, 1e-9));
      expect(rect.bottom, closeTo(100, 1e-9));
      expect(rect.height, 0);

      rect = LabelGeometry.barRect(
        series: series,
        dataIndex: 0,
        animatedValue: 50,
        visibilityFactor: 1,
        xAxis: xAxis,
        yAxis: yAxis,
        slot: 1,
        slotCount: 2,
        plotRect: _plot,
      );
      expect(rect.left, closeTo(25, 1e-9));
      expect(rect.right, closeTo(41, 1e-9));

      expect(
        LabelGeometry.barRect(
          series: const BarSeriesOption(name: 'C', data: <num>[1], barWidth: 100),
          dataIndex: 0,
          animatedValue: 50,
          visibilityFactor: 1,
          xAxis: xAxis,
          yAxis: yAxis,
          slot: 0,
          slotCount: 2,
          plotRect: _plot,
        ).width,
        closeTo(20, 1e-9),
      );
      expect(
        LabelGeometry.barRect(
          series: series,
          dataIndex: 0,
          animatedValue: 50,
          visibilityFactor: 1,
          xAxis: _xAxis(bandStep: 0),
          yAxis: yAxis,
          slot: 0,
          slotCount: 2,
          plotRect: _plot,
        ),
        Rect.zero,
      );
      expect(
        LabelGeometry.barRect(
          series: series,
          dataIndex: 0,
          animatedValue: 50,
          visibilityFactor: 1,
          xAxis: xAxis,
          yAxis: yAxis,
          slot: 0,
          slotCount: 0,
          plotRect: _plot,
        ),
        Rect.zero,
      );
    });

    test('preferredRect follows the six resolved positions and fixed gap', () {
      const Rect anchor = Rect.fromLTWH(100, 50, 4, 4); // center (102, 52)
      const Size size = Size(30, 12);
      expect(
        LabelGeometry.preferredRect(anchor: anchor, resolvedPosition: LabelPosition.top, labelSize: size),
        const Rect.fromLTWH(87, 36, 30, 12),
      );
      expect(
        LabelGeometry.preferredRect(anchor: anchor, resolvedPosition: LabelPosition.bottom, labelSize: size),
        const Rect.fromLTWH(87, 56, 30, 12),
      );
      expect(
        LabelGeometry.preferredRect(anchor: anchor, resolvedPosition: LabelPosition.inside, labelSize: size),
        const Rect.fromLTWH(87, 46, 30, 12),
      );
      expect(
        LabelGeometry.preferredRect(anchor: anchor, resolvedPosition: LabelPosition.left, labelSize: size),
        const Rect.fromLTWH(68, 46, 30, 12),
      );
      expect(
        LabelGeometry.preferredRect(anchor: anchor, resolvedPosition: LabelPosition.right, labelSize: size),
        const Rect.fromLTWH(106, 46, 30, 12),
      );
      expect(
        () => LabelGeometry.preferredRect(anchor: anchor, resolvedPosition: LabelPosition.auto, labelSize: size),
        throwsArgumentError,
      );
    });

    test('clampToPlot shifts inside on all edges and aligns oversized labels', () {
      expect(
        LabelGeometry.clampToPlot(const Rect.fromLTWH(-10, -5, 30, 12), _plot),
        const Rect.fromLTWH(0, 0, 30, 12),
      );
      expect(
        LabelGeometry.clampToPlot(const Rect.fromLTWH(190, 95, 30, 12), _plot),
        const Rect.fromLTWH(170, 88, 30, 12),
      );
      expect(
        LabelGeometry.clampToPlot(const Rect.fromLTWH(-10, -5, 300, 12), _plot),
        const Rect.fromLTWH(0, 0, 300, 12),
      );
      expect(
        LabelGeometry.clampToPlot(const Rect.fromLTWH(10, 95, 30, 150), _plot),
        const Rect.fromLTWH(10, 0, 30, 150),
      );
    });

    test('resolveOverlap keeps the first of overlapping rectangles greedily', () {
      final Set<LabelKey> kept = LabelGeometry.resolveOverlap(const <LabelOverlapItem>[
        LabelOverlapItem(key: LabelKey(1, 2), rect: Rect.fromLTWH(0, 0, 50, 20)),
        LabelOverlapItem(key: LabelKey(1, 1), rect: Rect.fromLTWH(10, 5, 50, 20)),
        LabelOverlapItem(key: LabelKey(1, 0), rect: Rect.fromLTWH(50, 0, 40, 20)),
        LabelOverlapItem(key: LabelKey(0, 0), rect: Rect.fromLTWH(49, 19, 10, 20)),
      ]);
      // (1,1) overlaps (1,2); (1,0) only touches its right edge (width 0) so it is kept;
      // (0,0) overlaps (1,0) with positive area and is hidden.
      expect(kept, <LabelKey>{const LabelKey(1, 2), const LabelKey(1, 0)});
    });
  });
}
