import 'dart:math' as math;

import 'package:fl_device_charts/fl_device_charts.dart';
import 'package:fl_device_charts/src/render/large_data.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

List<LineSamplePoint> _points(List<double> values, {double spacing = 0.25, double startX = 0.1}) {
  return <LineSamplePoint>[
    for (int i = 0; i < values.length; i++)
      LineSamplePoint(index: i, x: startX + i * spacing, value: values[i]),
  ];
}

List<LineSamplePoint> _sampleOne(List<double> values, LineSampling mode,
    {double plotWidth = 10, double spacing = 0.25, int? visibleCount}) {
  final List<LineSamplePoint> input = _points(values, spacing: spacing);
  return sampleLineSegments(
    segments: <List<LineSamplePoint>>[input],
    mode: mode,
    plotLeft: 0,
    plotWidth: plotWidth,
    visibleFinitePointCount: visibleCount ?? input.length,
  ).single;
}

ChartLayout _layoutFor(int count, {double zoomStart = 0, double zoomEnd = 1}) {
  return computeChartLayout(
    size: const Size(300, 200),
    option: ChartOption(
      xAxes: <CategoryAxisOption>[
        CategoryAxisOption(data: List<String>.generate(count, (int i) => '$i')),
      ],
      series: const <SeriesOption>[
        LineSeriesOption(name: 'L', data: <num>[1, 2, 3]),
      ],
    ),
    labelStyle: const TextStyle(fontSize: 11),
    textScaler: TextScaler.noScaling,
    textDirection: TextDirection.ltr,
    zoomStart: zoomStart,
    zoomEnd: zoomEnd,
  );
}

void main() {
  group('line sampling algorithms', () {
    test('auto returns raw segments below the 2x width threshold and samples above it', () {
      final List<LineSamplePoint> small = _points(List<double>.generate(20, (int i) => i.toDouble()));
      final List<List<LineSamplePoint>> kept = sampleLineSegments(
        segments: <List<LineSamplePoint>>[small],
        mode: LineSampling.auto,
        plotLeft: 0,
        plotWidth: 10,
        visibleFinitePointCount: 20,
      );
      expect(identical(kept.single, small), isTrue);

      final List<double> values = List<double>.generate(60, (int i) => i.isEven ? 0.0 : 9.0);
      final List<LineSamplePoint> sampled =
          _sampleOne(values, LineSampling.auto, visibleCount: 21, spacing: 0.15);
      expect(sampled.length, lessThan(values.length));
      expect(sampled.length, lessThanOrEqualTo(4 * 10 + 1));
      expect(sampled.first.index, 0);
      expect(sampled.last.index, values.length - 1);
    });

    test('none never samples even when visible point count is huge', () {
      final List<double> values = List<double>.generate(1000, (int i) => i.toDouble());
      final List<LineSamplePoint> sampled = _sampleOne(values, LineSampling.none, visibleCount: 1000);
      expect(sampled.length, values.length);
      expect(sampled[123].index, 123);
    });

    test('minMax keeps first, minimum, maximum and last of each 1px bucket in original index order', () {
      // 第一个像素桶 0：索引 0..3；第二个像素桶 1：索引 4..7；其余点位于右侧桶。
      final List<double> values = <double>[
        5, 1, 9, 4, // bucket 0 => first 0, min 1, max 2, last 3
        5, 2, 2, 2, // bucket 1 => first 4, min 5 (earliest), max 4, last 7 => 4,5,7
        7, 7, // bucket 2 => 8,9
      ];
      final List<LineSamplePoint> points = _points(values, spacing: 0.25, startX: 0.1);
      final List<LineSamplePoint> sampled = sampleLineSegments(
        segments: <List<LineSamplePoint>>[points],
        mode: LineSampling.minMax,
        plotLeft: 0,
        plotWidth: 10,
        visibleFinitePointCount: points.length,
      ).single;
      expect(sampled.map((LineSamplePoint p) => p.index).toList(), <int>[0, 1, 2, 3, 4, 5, 7, 8, 9]);
      expect(sampled.map((LineSamplePoint p) => p.value).toList(), <double>[5, 1, 9, 4, 5, 2, 2, 7, 7]);
    });

    test('average, min and max produce one point per pixel bucket with original index references', () {
      final List<LineSamplePoint> points = <LineSamplePoint>[
        const LineSamplePoint(index: 0, x: 0.1, value: 1),
        const LineSamplePoint(index: 1, x: 0.2, value: 2),
        const LineSamplePoint(index: 2, x: 0.3, value: 3),
        const LineSamplePoint(index: 3, x: 1.1, value: 10),
        const LineSamplePoint(index: 4, x: 1.2, value: 4),
        const LineSamplePoint(index: 5, x: 1.3, value: 6),
        const LineSamplePoint(index: 6, x: 1.4, value: 2),
      ];
      // bucket0: 1,2,3 (indices 0,1,2); bucket1: 10,4,6,2 (indices 3,4,5,6)
      final List<LineSamplePoint> average = sampleLineSegments(
        segments: <List<LineSamplePoint>>[points],
        mode: LineSampling.average,
        plotLeft: 0,
        plotWidth: 10,
        visibleFinitePointCount: points.length,
      ).single;
      expect(average.length, 2);
      expect(average[0].value, closeTo(2, 1e-9));
      expect(average[0].index, 1);
      expect(average[1].value, closeTo(5.5, 1e-9));
      expect(average[1].index, anyOf(3, 4, 5, 6));

      final List<LineSamplePoint> minimum = sampleLineSegments(
        segments: <List<LineSamplePoint>>[points],
        mode: LineSampling.min,
        plotLeft: 0,
        plotWidth: 10,
        visibleFinitePointCount: points.length,
      ).single;
      expect(minimum.length, 2);
      expect(minimum[0].index, 0);
      expect(minimum[0].value, 1);
      expect(minimum[1].index, 6);
      expect(minimum[1].value, 2);

      final List<LineSamplePoint> maximum = sampleLineSegments(
        segments: <List<LineSamplePoint>>[points],
        mode: LineSampling.max,
        plotLeft: 0,
        plotWidth: 10,
        visibleFinitePointCount: points.length,
      ).single;
      expect(maximum.length, 2);
      expect(maximum[0].index, 2);
      expect(maximum[0].value, 3);
      expect(maximum[1].index, 3);
      expect(maximum[1].value, 10);
    });

    test('lttb hits the 2x width target and preserves endpoints and original indices per segment', () {
      final List<double> values = List<double>.generate(
        1000,
        (int i) => 50 + 30 * math.sin(i / 50) + 10 * math.cos(i / 7),
      );
      final List<LineSamplePoint> points = _points(values, spacing: 0.05);
      final List<LineSamplePoint> sampled = sampleLineSegments(
        segments: <List<LineSamplePoint>>[points],
        mode: LineSampling.lttb,
        plotLeft: 0,
        plotWidth: 10, // target 20
        visibleFinitePointCount: points.length,
      ).single;
      expect(sampled.length, 20);
      expect(sampled.first.index, 0);
      expect(sampled.last.index, 999);
      for (int i = 1; i < sampled.length; i++) {
        expect(sampled[i].index, greaterThan(sampled[i - 1].index));
      }
      for (final LineSamplePoint point in sampled) {
        final LineSamplePoint original = points[point.index];
        expect(point.index, original.index);
        expect(point.x, original.x);
        expect(point.value, original.value);
      }
    });

    test('lttb returns all points when segment is already sparse and allocates across multiple segments', () {
      final List<LineSamplePoint> sparse = _points(<double>[1, 5, 2, 8, 3], spacing: 2);
      final List<List<LineSamplePoint>> raw = sampleLineSegments(
        segments: <List<LineSamplePoint>>[sparse],
        mode: LineSampling.lttb,
        plotLeft: 0,
        plotWidth: 100,
        visibleFinitePointCount: sparse.length,
      );
      expect(identical(raw.single, sparse), isTrue);

      final List<LineSamplePoint> first = _points(List<double>.generate(100, (int i) => i.toDouble()));
      final List<LineSamplePoint> second = _points(
        List<double>.generate(100, (int i) => 100.0 - i),
      );
      final List<List<LineSamplePoint>> result = sampleLineSegments(
        segments: <List<LineSamplePoint>>[first, second],
        mode: LineSampling.lttb,
        plotLeft: 0,
        plotWidth: 10,
        visibleFinitePointCount: 200,
      );
      expect(result.length, 2);
      expect(result[0].first.index, 0);
      expect(result[0].last.index, 99);
      expect(result[1].first.index, 0);
      expect(result[1].last.index, 99);
      expect(result[0].length, greaterThanOrEqualTo(3));
      expect(result[1].length, greaterThanOrEqualTo(3));
      expect(result[0].length, lessThan(100));
      expect(result[1].length, lessThan(100));
    });

    test('sampling keeps null-gap segments separate and preserves each segment boundary', () {
      final List<LineSamplePoint> first = <LineSamplePoint>[
        for (int i = 0; i < 20; i++)
          LineSamplePoint(index: i, x: i * 0.1, value: i.isEven ? 5.0 : 1.0),
      ];
      final List<LineSamplePoint> second = <LineSamplePoint>[
        for (int i = 0; i < 20; i++)
          LineSamplePoint(index: 40 + i, x: 2 + i * 0.1, value: i.isEven ? 9.0 : 2.0),
      ];
      final List<List<LineSamplePoint>> result = sampleLineSegments(
        segments: <List<LineSamplePoint>>[first, second],
        mode: LineSampling.auto,
        plotLeft: 0,
        plotWidth: 10,
        visibleFinitePointCount: 40,
      );
      expect(result.length, 2);
      expect(result[0].first.index, 0);
      expect(result[0].last.index, 19);
      expect(result[1].first.index, 40);
      expect(result[1].last.index, 59);
      for (final LineSamplePoint point in result[0]) {
        expect(point.index, lessThan(20));
      }
      for (final LineSamplePoint point in result[1]) {
        expect(point.index, greaterThanOrEqualTo(40));
      }
    });
  });

  group('large data density helpers', () {
    test('counts only finite visible points and applies line/bar density thresholds', () {
      final ChartLayout full = _layoutFor(1000);
      final XAxisLayout axis = full.xAxes.single;
      final List<num?> data = <num?>[for (int i = 0; i < 1000; i++) i % 3 == 0 ? null : i.toDouble()];
      expect(visibleFinitePointCount(data: data, axis: axis), 666);

      final LineSeriesOption line = LineSeriesOption(name: 'L', data: data);
      expect(isLineHighDensity(series: line, axis: axis, plotWidth: 100), isTrue); // 666 > 200
      expect(isLineHighDensity(series: line, axis: axis, plotWidth: 400), isFalse); // 666 <= 800
    });

    test('line high density is false when visible finite count does not exceed 2x width', () {
      final ChartLayout full = _layoutFor(1000);
      final XAxisLayout axis = full.xAxes.single;
      final List<num?> data = <num?>[for (int i = 0; i < 1000; i++) i % 3 == 0 ? null : i.toDouble()];
      final LineSeriesOption line = LineSeriesOption(name: 'L', data: data);
      expect(isLineHighDensity(series: line, axis: axis, plotWidth: 400), isFalse);
      expect(isBarLabelHighDensity(axis: axis, plotWidth: 2500), isFalse);
      expect(isBarLabelHighDensity(axis: axis, plotWidth: 1990), isTrue);
      expect(isBarLabelHighDensity(axis: axis, plotWidth: 0), isFalse);
    });

    test('zoomed-in sparse window disables density and visible count respects the window', () {
      final ChartLayout sparse = _layoutFor(1000, zoomStart: 0.1, zoomEnd: 0.11);
      final XAxisLayout axis = sparse.xAxes.single;
      final List<num?> data = <num?>[for (int i = 0; i < 1000; i++) i.toDouble()];
      expect(axis.visibleCount, 10);
      expect(visibleFinitePointCount(data: data, axis: axis), 10);
      final LineSeriesOption line = LineSeriesOption(name: 'L', data: data);
      expect(isLineHighDensity(series: line, axis: axis, plotWidth: 100), isFalse);
      expect(isBarLabelHighDensity(axis: axis, plotWidth: 100), isFalse);
    });
  });
}
