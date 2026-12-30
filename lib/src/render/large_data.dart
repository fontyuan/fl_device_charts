import 'dart:math' as math;

import 'package:fl_device_charts/src/model/chart_option.dart';
import 'package:fl_device_charts/src/render/chart_layout.dart';

class _FinitePointCountCache {
  int? length;
  int? firstIndex;
  int? lastIndex;
  int? totalCount;
  int? count;
}

final Expando<_FinitePointCountCache> _finitePointCountCaches =
    Expando<_FinitePointCountCache>();

/// 折线采样输入 / 输出点：保留原始数据索引、画布 X 坐标与数值。
class LineSamplePoint {
  const LineSamplePoint({
    required this.index,
    required this.x,
    required this.value,
  });

  /// 原始数据索引（用于 Tooltip、点击命中与原始索引映射）。
  final int index;

  /// 画布 X 坐标（逻辑像素）。
  final double x;

  /// 数据值（动画期间为插值后的当前值）。
  final double value;
}

/// 统计一条系列在当前 X 轴可见窗口内的有限数值点数。
///
/// 只统计 `xAxis.firstIndex..lastIndex` 且落在 `series.data` 与类目数量范围内的有效值。
int visibleFinitePointCount({required List<num?> data, required XAxisLayout axis}) {
  if (axis.visibleCount <= 0 || axis.totalCount <= 0) {
    return 0;
  }
  final int length = math.min(data.length, axis.totalCount);
  final int start = math.max(0, axis.firstIndex);
  final int end = math.min(length - 1, axis.lastIndex);
  if (start > end) {
    return 0;
  }
  final _FinitePointCountCache? cached = _finitePointCountCaches[data];
  if (cached != null &&
      cached.length == data.length &&
      cached.firstIndex == axis.firstIndex &&
      cached.lastIndex == axis.lastIndex &&
      cached.totalCount == axis.totalCount &&
      cached.count != null) {
    return cached.count!;
  }
  int count = 0;
  for (int i = start; i <= end; i++) {
    final num? value = data[i];
    if (value != null && value.isFinite) {
      count++;
    }
  }
  final _FinitePointCountCache cache = cached ?? _FinitePointCountCache();
  cache
    ..length = data.length
    ..firstIndex = axis.firstIndex
    ..lastIndex = axis.lastIndex
    ..totalCount = axis.totalCount
    ..count = count;
  if (cached == null) {
    _finitePointCountCaches[data] = cache;
  }
  return count;
}

/// 折线当前是否处于高密度状态：可见有限原始点数超过 `2 × plotWidth`。
///
/// 高密度时即使 `sampling == LineSampling.none` 也会自动跳过 symbol 与数据标签，
/// 避免大量文本 / 数据点绘制拖慢帧率；缩入稀疏窗口后恢复。
bool isLineHighDensity({
  required LineSeriesOption series,
  required XAxisLayout axis,
  required double plotWidth,
}) {
  if (plotWidth <= 0) {
    return false;
  }
  final double threshold = 2 * plotWidth;
  // 可见类目数都不超过阈值时无需扫描数据。
  if (axis.visibleCount <= threshold) {
    return false;
  }
  return visibleFinitePointCount(data: series.data, axis: axis) > threshold;
}

/// 柱状数据标签是否处于高密度状态：平均类目带宽 < 2 逻辑像素，
/// 即可见类目数超过 `plotWidth / 2`。
bool isBarLabelHighDensity({required XAxisLayout axis, required double plotWidth}) {
  if (plotWidth <= 0) {
    return false;
  }
  return axis.visibleCount > plotWidth / 2;
}

/// 对按断点拆分后的连续折线段应用采样。
///
/// [segments] 中每一段都是一段连续的非断点折线（按原始索引升序，含最多一个相邻锚点）；
/// [visibleFinitePointCount] 是当前可见窗口内的有限原始点数；[plotLeft]/[plotWidth]
/// 为绘图区左边界与宽度（逻辑像素）。返回新的分段列表，原始索引按升序保留在
/// [LineSamplePoint.index] 中。
///
/// - [LineSampling.none] 与未达到阈值的 [LineSampling.auto] 返回原始分段；
/// - [LineSampling.auto] / [LineSampling.minMax] 按 1 逻辑像素桶保留首、最小、最大、末点
///   （去重，最多 4 点/桶）；
/// - [LineSampling.average] / [min] / [max] 每桶输出 1 个点；
/// - [LineSampling.lttb] 目标总点数约 `2 × plotWidth`，按各段点数比例分配目标。
List<List<LineSamplePoint>> sampleLineSegments({
  required List<List<LineSamplePoint>> segments,
  required LineSampling mode,
  required double plotLeft,
  required double plotWidth,
  required int visibleFinitePointCount,
}) {
  if (segments.isEmpty || plotWidth <= 0 || mode == LineSampling.none) {
    return segments;
  }
  if (mode == LineSampling.auto && visibleFinitePointCount <= 2 * plotWidth) {
    return segments;
  }
  switch (mode) {
    case LineSampling.none:
      return segments;
    case LineSampling.auto:
    case LineSampling.minMax:
      return <List<LineSamplePoint>>[
        for (final List<LineSamplePoint> segment in segments)
          _minMaxSegment(segment, plotLeft),
      ];
    case LineSampling.average:
      return <List<LineSamplePoint>>[
        for (final List<LineSamplePoint> segment in segments)
          _bucketReduceSegment(segment, plotLeft, _BucketReducer.average),
      ];
    case LineSampling.min:
      return <List<LineSamplePoint>>[
        for (final List<LineSamplePoint> segment in segments)
          _bucketReduceSegment(segment, plotLeft, _BucketReducer.min),
      ];
    case LineSampling.max:
      return <List<LineSamplePoint>>[
        for (final List<LineSamplePoint> segment in segments)
          _bucketReduceSegment(segment, plotLeft, _BucketReducer.max),
      ];
    case LineSampling.lttb:
      return _lttbSegments(segments, plotWidth);
  }
}

enum _BucketReducer { average, min, max }

int _bucketKey(double x, double plotLeft) => (x - plotLeft).floor();

List<LineSamplePoint> _minMaxSegment(List<LineSamplePoint> points, double plotLeft) {
  if (points.length <= 2) {
    return points;
  }
  final List<LineSamplePoint> result = <LineSamplePoint>[];
  int start = 0;
  while (start < points.length) {
    final int bucket = _bucketKey(points[start].x, plotLeft);
    int end = start + 1;
    while (end < points.length && _bucketKey(points[end].x, plotLeft) == bucket) {
      end++;
    }
    if (end - start <= 2) {
      for (int i = start; i < end; i++) {
        result.add(points[i]);
      }
      start = end;
      continue;
    }
    int minIndex = start;
    int maxIndex = start;
    for (int i = start + 1; i < end; i++) {
      if (points[i].value < points[minIndex].value) {
        minIndex = i;
      }
      if (points[i].value > points[maxIndex].value) {
        maxIndex = i;
      }
    }
    final List<int> indices = <int>[start, minIndex, maxIndex, end - 1]..sort();
    int lastAdded = -1;
    for (final int index in indices) {
      if (index != lastAdded) {
        result.add(points[index]);
        lastAdded = index;
      }
    }
    start = end;
  }
  return result;
}

List<LineSamplePoint> _bucketReduceSegment(
  List<LineSamplePoint> points,
  double plotLeft,
  _BucketReducer reducer,
) {
  if (points.length <= 1) {
    return points;
  }
  final List<LineSamplePoint> result = <LineSamplePoint>[];
  int start = 0;
  while (start < points.length) {
    final int bucket = _bucketKey(points[start].x, plotLeft);
    int end = start + 1;
    while (end < points.length && _bucketKey(points[end].x, plotLeft) == bucket) {
      end++;
    }
    if (reducer == _BucketReducer.average) {
      double sum = 0;
      for (int i = start; i < end; i++) {
        sum += points[i].value;
      }
      final double mean = sum / (end - start);
      int closest = start;
      double closestDistance = (points[start].value - mean).abs();
      for (int i = start + 1; i < end; i++) {
        final double distance = (points[i].value - mean).abs();
        if (distance < closestDistance) {
          closest = i;
          closestDistance = distance;
        }
      }
      result.add(
        LineSamplePoint(
          index: points[closest].index,
          x: points[closest].x,
          value: mean,
        ),
      );
    } else {
      int chosen = start;
      for (int i = start + 1; i < end; i++) {
        final bool better = reducer == _BucketReducer.min
            ? points[i].value < points[chosen].value
            : points[i].value > points[chosen].value;
        if (better) {
          chosen = i;
        }
      }
      result.add(points[chosen]);
    }
    start = end;
  }
  return result;
}

List<List<LineSamplePoint>> _lttbSegments(
  List<List<LineSamplePoint>> segments,
  double plotWidth,
) {
  final int targetTotal = math.max(3, (plotWidth * 2).ceil());
  int total = 0;
  for (final List<LineSamplePoint> segment in segments) {
    total += segment.length;
  }
  if (total <= targetTotal) {
    return segments;
  }
  final List<List<LineSamplePoint>> result = <List<LineSamplePoint>>[];
  for (final List<LineSamplePoint> segment in segments) {
    if (segment.length <= 3) {
      result.add(segment);
      continue;
    }
    int target = (targetTotal * segment.length / total).round();
    if (target < 3) {
      target = 3;
    }
    if (target >= segment.length) {
      result.add(segment);
      continue;
    }
    result.add(_lttbSegment(segment, target));
  }
  return result;
}

List<LineSamplePoint> _lttbSegment(List<LineSamplePoint> points, int target) {
  final int length = points.length;
  if (target >= length || target < 3) {
    return points;
  }
  final List<LineSamplePoint> sampled = <LineSamplePoint>[points.first];
  final double every = (length - 2) / (target - 2);
  int anchor = 0;
  for (int i = 0; i < target - 2; i++) {
    int avgStart = ((i + 1) * every).floor() + 1;
    int avgEnd = ((i + 2) * every).floor() + 1;
    if (avgStart >= length) {
      avgStart = length - 1;
    }
    if (avgEnd > length) {
      avgEnd = length;
    }
    if (avgEnd <= avgStart) {
      avgEnd = math.min(length, avgStart + 1);
    }
    double avgX = 0;
    double avgValue = 0;
    final int avgCount = avgEnd - avgStart;
    for (int j = avgStart; j < avgEnd; j++) {
      avgX += points[j].x;
      avgValue += points[j].value;
    }
    avgX /= avgCount;
    avgValue /= avgCount;

    int rangeStart = (i * every).floor() + 1;
    int rangeEnd = ((i + 1) * every).floor() + 1;
    if (rangeStart >= length) {
      rangeStart = length - 1;
    }
    if (rangeEnd > length) {
      rangeEnd = length;
    }
    if (rangeEnd <= rangeStart) {
      rangeEnd = math.min(length, rangeStart + 1);
    }
    final double ax = points[anchor].x;
    final double ay = points[anchor].value;
    double maxArea = -1;
    int selected = rangeStart;
    for (int j = rangeStart; j < rangeEnd; j++) {
      final double area = ((ax - avgX) * (points[j].value - ay) - (ax - points[j].x) * (avgValue - ay)).abs();
      if (area > maxArea) {
        maxArea = area;
        selected = j;
      }
    }
    sampled.add(points[selected]);
    anchor = selected;
  }
  sampled.add(points.last);
  return sampled;
}
