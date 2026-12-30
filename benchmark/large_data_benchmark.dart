import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:fl_device_charts/fl_device_charts.dart';
import 'package:fl_device_charts/src/render/bar_geometry.dart';
import 'package:fl_device_charts/src/render/label_geometry.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const TextStyle _labelStyle = TextStyle(fontSize: 11);
const Size _size = Size(360, 280);

ChartPainter _painterOf(ChartOption option, ChartLayout layout) {
  return ChartPainter(
    option: option,
    layout: layout,
    labelStyle: _labelStyle,
    dataLabelBaseStyle: _labelStyle,
    gridColor: const Color(0xFFCCCCCC),
    crosshairColor: const Color(0xFF999999),
    surfaceColor: const Color(0xFFFFFFFF),
    textScaler: TextScaler.noScaling,
    textDirection: TextDirection.ltr,
  );
}

ChartLayout _layoutOf(ChartOption option) {
  return computeChartLayout(
    size: _size,
    option: option,
    labelStyle: _labelStyle,
    textScaler: TextScaler.noScaling,
    textDirection: TextDirection.ltr,
  );
}

double _medianMs(int iterations, void Function() action) {
  for (int i = 0; i < 3; i++) {
    action();
  }
  final List<double> samples = <double>[];
  for (int i = 0; i < iterations; i++) {
    final Stopwatch watch = Stopwatch()..start();
    action();
    watch.stop();
    samples.add(watch.elapsedMicroseconds / 1000);
  }
  samples.sort();
  return samples[samples.length ~/ 2];
}

void _recordPaint(ChartPainter painter) {
  final ui.PictureRecorder recorder = ui.PictureRecorder();
  final Canvas canvas = Canvas(recorder);
  painter.paint(canvas, painter.layout.size);
  final ui.Picture picture = recorder.endRecording();
  picture.dispose();
}

void _recordOldBars(ChartOption option, ChartLayout layout) {
  final ui.PictureRecorder recorder = ui.PictureRecorder();
  final Canvas canvas = Canvas(recorder);
  final XAxisLayout xAxis = layout.xAxes.single;
  final YAxisLayout yAxis = layout.yAxes.single;
  final BarSeriesOption series = option.series.single as BarSeriesOption;
  final Paint paint = Paint()..color = const Color(0xFF5470C6);
  final int start = math.max(0, xAxis.firstIndex);
  final int end = math.min(series.data.length - 1, xAxis.lastIndex);
  for (int i = start; i <= end; i++) {
    final double? raw = series.data[i]?.toDouble();
    if (raw == null || raw == 0) {
      continue;
    }
    final Rect rect = LabelGeometry.barRect(
      series: series,
      dataIndex: i,
      animatedValue: raw,
      visibilityFactor: 1,
      xAxis: xAxis,
      yAxis: yAxis,
      slot: 0,
      slotCount: 1,
      plotRect: layout.plotRect,
    );
    if (rect.width <= 0 || rect.height <= 0) {
      continue;
    }
    final double radius = math.max(0, math.min(series.barRadius, math.min(rect.width, rect.height) / 2));
    final Radius corner = Radius.circular(radius);
    final RRect rrect = RRect.fromRectAndCorners(
      rect,
      topLeft: corner,
      topRight: corner,
    );
    canvas.drawRRect(rrect, paint);
  }
  _disposeRecording(recorder);
}

void _recordNewBars(ChartOption option, ChartLayout layout) {
  final ui.PictureRecorder recorder = ui.PictureRecorder();
  final Canvas canvas = Canvas(recorder);
  final XAxisLayout xAxis = layout.xAxes.single;
  final YAxisLayout yAxis = layout.yAxes.single;
  final BarSeriesOption series = option.series.single as BarSeriesOption;
  final Paint paint = Paint()..color = const Color(0xFF5470C6);
  final List<double> segments = <double>[];
  double? strokeWidth;
  Path? roundedPath;
  final int start = math.max(0, xAxis.firstIndex);
  final int end = math.min(series.data.length - 1, xAxis.lastIndex);
  for (int i = start; i <= end; i++) {
    final double? raw = series.data[i]?.toDouble();
    if (raw == null || raw == 0) {
      continue;
    }
    final Rect rect = LabelGeometry.barRect(
      series: series,
      dataIndex: i,
      animatedValue: raw,
      visibilityFactor: 1,
      xAxis: xAxis,
      yAxis: yAxis,
      slot: 0,
      slotCount: 1,
      plotRect: layout.plotRect,
    );
    if (rect.width <= 0 || rect.height <= 0) {
      continue;
    }
    final double radius = effectiveBarCornerRadius(rect: rect, requestedRadius: series.barRadius);
    if (radius <= 0) {
      strokeWidth ??= rect.width;
      segments
        ..add(rect.center.dx)
        ..add(rect.top)
        ..add(rect.center.dx)
        ..add(rect.bottom);
    } else {
      roundedPath ??= Path();
      addBarToPath(roundedPath, rect: rect, radius: radius, positive: raw > 0);
    }
  }
  if (segments.isNotEmpty) {
    final Paint linePaint = Paint()
      ..color = const Color(0xFF5470C6)
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth!
      ..strokeCap = StrokeCap.butt;
    canvas.drawRawPoints(ui.PointMode.lines, Float32List.fromList(segments), linePaint);
  }
  if (roundedPath != null) {
    canvas.drawPath(roundedPath, paint);
  }
  _disposeRecording(recorder);
}

void _disposeRecording(ui.PictureRecorder recorder) {
  final ui.Picture picture = recorder.endRecording();
  picture.dispose();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('large data benchmark (100k line / 10k bars at 360 logical px)', () {
    const int lineCount = 100000;
    final List<num> lineData = List<num>.generate(
      lineCount,
      (int i) => 50 + 30 * math.sin(i / 500) + 15 * math.sin(i / 37) + 6 * math.sin(i / 7.3),
    );
    final List<String> lineCategories = List<String>.generate(lineCount, (int i) => '$i');
    ChartOption lineOption(LineSampling mode) {
      return ChartOption(
        xAxes: <CategoryAxisOption>[CategoryAxisOption(data: lineCategories)],
        series: <SeriesOption>[
          LineSeriesOption(name: 'L', data: lineData, sampling: mode, smooth: false),
        ],
      );
    }

    final ChartOption autoOption = lineOption(LineSampling.auto);
    final ChartLayout lineLayout = _layoutOf(autoOption);
    stdout.writeln('=== 100k point line, 360x280 logical px ===');
    stdout.writeln('x labels drawn: ${lineLayout.xAxes.single.labels.length}');
    stdout.writeln(
      'layout median: ${_medianMs(11, () => _layoutOf(autoOption)).toStringAsFixed(2)} ms',
    );
    for (final LineSampling mode in <LineSampling>[
      LineSampling.none,
      LineSampling.auto,
      LineSampling.lttb,
      LineSampling.average,
      LineSampling.minMax,
    ]) {
      // 每帧新建 option 模拟 dataZoom 平移/缩放导致 layout 变化的最坏路径（缓存未命中）。
      final double paintMs = _medianMs(9, () {
        final ChartOption option = lineOption(mode);
        _recordPaint(_painterOf(option, lineLayout));
      });
      stdout.writeln('paint uncached ${mode.name.padRight(8)}: ${paintMs.toStringAsFixed(2)} ms');
    }
    final ChartOption cachedOption = lineOption(LineSampling.auto);
    final ChartPainter cachedPainter = _painterOf(cachedOption, lineLayout);
    _recordPaint(cachedPainter);
    stdout.writeln(
      'paint cached auto (tooltip drag repaint): '
      '${_medianMs(9, () => _recordPaint(cachedPainter)).toStringAsFixed(2)} ms',
    );

    const int barCount = 10000;
    final List<num> barData = List<num>.generate(barCount, (int i) => 40 + 25 * math.sin(i / 17));
    final List<String> barCategories = List<String>.generate(barCount, (int i) => '$i');
    final ChartOption bars = ChartOption(
      xAxes: <CategoryAxisOption>[CategoryAxisOption(data: barCategories)],
      series: <SeriesOption>[
        BarSeriesOption(name: 'B', data: barData, barRadius: 4),
      ],
    );
    final ChartLayout barLayout = _layoutOf(bars);
    stdout.writeln('=== 10k category bars, 360x280 logical px ===');
    stdout.writeln('x labels drawn: ${barLayout.xAxes.single.labels.length}');
    stdout.writeln(
      'bars old-style per-bar drawRRect (bars only): '
      '${_medianMs(9, () => _recordOldBars(bars, barLayout)).toStringAsFixed(2)} ms',
    );
    stdout.writeln(
      'bars batched drawRawPoints / Path (bars only): '
      '${_medianMs(9, () => _recordNewBars(bars, barLayout)).toStringAsFixed(2)} ms',
    );
    final ChartPainter barPainter = _painterOf(bars, barLayout);
    stdout.writeln(
      'bars full ChartPainter paint: '
      '${_medianMs(9, () => _recordPaint(barPainter)).toStringAsFixed(2)} ms',
    );
  });
}
