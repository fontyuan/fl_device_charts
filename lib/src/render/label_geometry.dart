import 'dart:math' as math;
import 'dart:ui' show Offset, Rect, Size;

import 'package:fl_device_charts/src/model/chart_option.dart';
import 'package:fl_device_charts/src/render/chart_layout.dart';

/// 数据标签与锚定框之间的固定间隔（逻辑像素）。
const double chartDataLabelGap = 2.0;

/// 系列显隐因子小于等于该值时，视为不可见标签项。
const double labelVisibilityEpsilon = 0.001;

/// 标签在「系列 + 数据索引」上的唯一标识。
class LabelKey {
  const LabelKey(this.seriesIndex, this.dataIndex);

  /// 系列索引。
  final int seriesIndex;

  /// 数据索引。
  final int dataIndex;

  @override
  bool operator ==(Object other) {
    return other is LabelKey && other.seriesIndex == seriesIndex && other.dataIndex == dataIndex;
  }

  @override
  int get hashCode => Object.hash(seriesIndex, dataIndex);

  @override
  String toString() => 'LabelKey($seriesIndex, $dataIndex)';
}

/// `hideOverlap` 的输入项。
class LabelOverlapItem {
  const LabelOverlapItem({required this.key, required this.rect});

  /// 标签标识。
  final LabelKey key;

  /// 标签最终矩形（画布坐标）。
  final Rect rect;
}

/// 数据标签几何与柱体几何的唯一实现；Canvas 文本与 Widget 两条渲染路径都调用本类。
///
/// 所有函数使用画布坐标（即 [ChartLayout.plotRect] 所在坐标系）；
/// Widget 标签层挂载在 `Positioned.fromRect(rect: plotRect)` 内，定位时只把最终左上角
/// 减去 `plotRect.topLeft` 转为局部坐标。
class LabelGeometry {
  const LabelGeometry._();

  /// 计算第 [seriesIndex] 个系列的显隐因子（0..1）；缺失、越界或为空时按 1。
  static double visibilityFactor({
    required List<double>? visibility,
    required int seriesIndex,
  }) {
    if (visibility == null || seriesIndex < 0 || seriesIndex >= visibility.length) {
      return 1;
    }
    return visibility[seriesIndex].clamp(0.0, 1.0).toDouble();
  }

  /// 数据动画插值，与 ChartPainter 旧 `_animatedValue` 同一公式（ChartPainter 也调用它）。
  ///
  /// 目标值非有限或缺失返回 null；`progress >= 1` 或 `fromData` 不含该系列时取目标值；
  /// 否则 `from = (dataIndex < fromData[seriesIndex].length ? fromData[seriesIndex][dataIndex] ?? 0 : 0)`，
  /// 非有限 `from` 按 0，返回 `from + (to - from) * progress`。
  static double? animatedValue({
    required List<List<num?>> fromData,
    required SeriesOption series,
    required int seriesIndex,
    required int dataIndex,
    required double progress,
  }) {
    final List<num?> target = series.data;
    if (dataIndex < 0 || dataIndex >= target.length) {
      return null;
    }
    final num? raw = target[dataIndex];
    if (raw == null || !raw.isFinite) {
      return null;
    }
    final double to = raw.toDouble();
    if (progress >= 1 || seriesIndex < 0 || seriesIndex >= fromData.length) {
      return to;
    }
    final List<num?> fromSeries = fromData[seriesIndex];
    final double from = dataIndex < fromSeries.length ? (fromSeries[dataIndex]?.toDouble() ?? 0) : 0;
    final double safeFrom = from.isFinite ? from : 0;
    return safeFrom + (to - safeFrom) * progress;
  }

  /// 几何候选数据索引（升序）：`i < series.data.length`、`i < axis.totalCount`、
  /// 值为非 null 的有限数，且所绑 X 轴 `axis.isVisible(i)`。
  ///
  /// 只表示几何上可能绘制，不含 `label.show` 与系列显隐状态。
  static List<int> candidateIndices(SeriesOption series, XAxisLayout axis) {
    final int length = math.min(series.data.length, axis.totalCount);
    final List<int> result = <int>[];
    for (int i = 0; i < length; i++) {
      final num? raw = series.data[i];
      if (raw != null && raw.isFinite && axis.isVisible(i)) {
        result.add(i);
      }
    }
    return result;
  }

  /// 可见标签项（升序）：几何候选 ∩ `series.label.show` ∩ `visibilityFactor > labelVisibilityEpsilon`。
  static List<int> visibleLabelIndices({
    required SeriesOption series,
    required XAxisLayout axis,
    required double visibilityFactor,
  }) {
    if (!series.label.show || visibilityFactor <= labelVisibilityEpsilon) {
      return const <int>[];
    }
    return candidateIndices(series, axis);
  }

  /// 解析 `auto` 位置：折线 → top；柱状正值 → top、负值 → bottom、0 → top；非 auto 原样返回。
  static LabelPosition resolvePosition({
    required LabelPosition position,
    required bool isBar,
    required num rawValue,
  }) {
    if (position != LabelPosition.auto) {
      return position;
    }
    if (!isBar) {
      return LabelPosition.top;
    }
    if (rawValue < 0) {
      return LabelPosition.bottom;
    }
    return LabelPosition.top;
  }

  /// 折线锚定框（画布坐标）：以动画值映射的数据点为中心、边长 `series.symbolSize` 的正方形。
  static Rect lineAnchorRect({
    required LineSeriesOption series,
    required int dataIndex,
    required double animatedValue,
    required XAxisLayout xAxis,
    required YAxisLayout yAxis,
  }) {
    final Offset point = Offset(xAxis.xOf(dataIndex), yAxis.yOf(animatedValue));
    final double size = series.symbolSize;
    return Rect.fromCenter(center: point, width: size, height: size);
  }

  /// 柱体矩形（画布坐标）；ChartPainter 绘制柱体与两条标签路径的柱状锚定框共用。
  ///
  /// 公式：`barWidth = min(series.barWidth ?? bandStep * 0.64 / slotCount, bandStep * 0.8 / slotCount)`；
  /// `centerX = xAxis.xOf(dataIndex) - barWidth * slotCount / 2 + barWidth * (slot + 0.5)`；
  /// `zeroY = yAxis.yOf(0)` 与 `valueY = yAxis.yOf(animatedValue)` 各自钳制到 plotRect 上下界；
  /// `valueY = zeroY + (valueY - zeroY) * visibilityFactor`；
  /// 返回 `Rect.fromLTRB(centerX - barWidth / 2, min(zeroY, valueY), centerX + barWidth / 2, max(zeroY, valueY))`。
  ///
  /// `animatedValue == 0` 时得到零基线处零高度矩形；
  /// `bandStep <= 0` / `slotCount <= 0` / `barWidth <= 0` / 轴为空时返回 [Rect.zero]。
  /// [barWidthOverride] 用于堆叠组统一组内柱宽（见 [BarSlotLayout.barWidths]）。
  static ({double barWidth, double centerX})? _barSlotGeometry({
    required double? requestedBarWidth,
    required XAxisLayout xAxis,
    required int dataIndex,
    required int slot,
    required int slotCount,
  }) {
    final double bandStep = xAxis.bandStep;
    if (xAxis.totalCount <= 0 || bandStep <= 0 || slotCount <= 0) {
      return null;
    }
    final double defaultWidth = bandStep * 0.64 / slotCount;
    final double maxWidth = bandStep * 0.8 / slotCount;
    final double barWidth = math.min(requestedBarWidth ?? defaultWidth, maxWidth);
    if (barWidth <= 0) {
      return null;
    }
    final double groupWidth = barWidth * slotCount;
    final double centerX = xAxis.xOf(dataIndex) - groupWidth / 2 + barWidth * (slot + 0.5);
    return (barWidth: barWidth, centerX: centerX);
  }

  static Rect barRect({
    required BarSeriesOption series,
    required int dataIndex,
    required double animatedValue,
    required double visibilityFactor,
    required XAxisLayout xAxis,
    required YAxisLayout yAxis,
    required int slot,
    required int slotCount,
    required Rect plotRect,
    double? barWidthOverride,
  }) {
    final ({double barWidth, double centerX})? geometry = _barSlotGeometry(
      requestedBarWidth: barWidthOverride ?? series.barWidth,
      xAxis: xAxis,
      dataIndex: dataIndex,
      slot: slot,
      slotCount: slotCount,
    );
    if (geometry == null) {
      return Rect.zero;
    }
    final double barWidth = geometry.barWidth;
    final double centerX = geometry.centerX;
    final double zeroY = yAxis.yOf(0).clamp(plotRect.top, plotRect.bottom).toDouble();
    double valueY = yAxis.yOf(animatedValue).clamp(plotRect.top, plotRect.bottom).toDouble();
    valueY = zeroY + (valueY - zeroY) * visibilityFactor;
    final double top = math.min(zeroY, valueY);
    final double bottom = math.max(zeroY, valueY);
    return Rect.fromLTRB(centerX - barWidth / 2, top, centerX + barWidth / 2, bottom);
  }

  /// 堆叠柱体中一段柱体的矩形（画布坐标）。
  ///
  /// [baseValue]/[topValue] 为已经计入当前动画与显隐因子的堆叠基线与累计值，
  /// 因此不再二次乘显隐因子；柱宽/槽位公式与 [barRect] 相同。
  static Rect stackedBarRect({
    required BarSeriesOption series,
    required int dataIndex,
    required double baseValue,
    required double topValue,
    required XAxisLayout xAxis,
    required YAxisLayout yAxis,
    required int slot,
    required int slotCount,
    required Rect plotRect,
    double? barWidthOverride,
  }) {
    final ({double barWidth, double centerX})? geometry = _barSlotGeometry(
      requestedBarWidth: barWidthOverride ?? series.barWidth,
      xAxis: xAxis,
      dataIndex: dataIndex,
      slot: slot,
      slotCount: slotCount,
    );
    if (geometry == null) {
      return Rect.zero;
    }
    final double barWidth = geometry.barWidth;
    final double centerX = geometry.centerX;
    final double baseY = yAxis.yOf(baseValue).clamp(plotRect.top, plotRect.bottom).toDouble();
    final double topY = yAxis.yOf(topValue).clamp(plotRect.top, plotRect.bottom).toDouble();
    final double top = math.min(baseY, topY);
    final double bottom = math.max(baseY, topY);
    return Rect.fromLTRB(centerX - barWidth / 2, top, centerX + barWidth / 2, bottom);
  }

  /// 首选标签矩形：`resolvedPosition` 必须是 [resolvePosition] 的结果（非 auto）；
  /// `labelSize` 为实测宽高；间隔固定使用 [chartDataLabelGap]。返回未做边缘内移的首选矩形。
  static Rect preferredRect({
    required Rect anchor,
    required LabelPosition resolvedPosition,
    required Size labelSize,
  }) {
    const double gap = chartDataLabelGap;
    final double left;
    final double top;
    switch (resolvedPosition) {
      case LabelPosition.top:
        left = anchor.center.dx - labelSize.width / 2;
        top = anchor.top - gap - labelSize.height;
      case LabelPosition.bottom:
        left = anchor.center.dx - labelSize.width / 2;
        top = anchor.bottom + gap;
      case LabelPosition.inside:
        left = anchor.center.dx - labelSize.width / 2;
        top = anchor.center.dy - labelSize.height / 2;
      case LabelPosition.left:
        left = anchor.left - gap - labelSize.width;
        top = anchor.center.dy - labelSize.height / 2;
      case LabelPosition.right:
        left = anchor.right + gap;
        top = anchor.center.dy - labelSize.height / 2;
      case LabelPosition.auto:
        throw ArgumentError.value(
          resolvedPosition,
          'resolvedPosition',
          'must be resolved via LabelGeometry.resolvePosition',
        );
    }
    return Rect.fromLTWH(left, top, labelSize.width, labelSize.height);
  }

  /// 边缘内移：把 [preferred] 移入 [plotRect]；超宽左对齐 `plotRect.left`、超高顶对齐
  /// `plotRect.top`。返回最终矩形（仍应被裁剪到 plotRect）。
  static Rect clampToPlot(Rect preferred, Rect plotRect) {
    final double left;
    if (preferred.width >= plotRect.width) {
      left = plotRect.left;
    } else if (preferred.left < plotRect.left) {
      left = plotRect.left;
    } else if (preferred.right > plotRect.right) {
      left = plotRect.right - preferred.width;
    } else {
      left = preferred.left;
    }

    final double top;
    if (preferred.height >= plotRect.height) {
      top = plotRect.top;
    } else if (preferred.top < plotRect.top) {
      top = plotRect.top;
    } else if (preferred.bottom > plotRect.bottom) {
      top = plotRect.bottom - preferred.height;
    } else {
      top = preferred.top;
    }

    return Rect.fromLTWH(left, top, preferred.width, preferred.height);
  }

  /// `hideOverlap`：仅 Canvas 文本路径调用。`items` 已按“最上层优先”（绘制顺序的逆序）
  /// 排列，贪心保留与已保留矩形无正面积重叠者，返回保留项的 [LabelKey] 集合。
  static Set<LabelKey> resolveOverlap(List<LabelOverlapItem> items) {
    final List<Rect> kept = <Rect>[];
    final Set<LabelKey> result = <LabelKey>{};
    for (final LabelOverlapItem item in items) {
      bool overlaps = false;
      for (final Rect rect in kept) {
        final double width = math.min(rect.right, item.rect.right) - math.max(rect.left, item.rect.left);
        final double height = math.min(rect.bottom, item.rect.bottom) - math.max(rect.top, item.rect.top);
        if (width > 0 && height > 0) {
          overlaps = true;
          break;
        }
      }
      if (!overlaps) {
        kept.add(item.rect);
        result.add(item.key);
      }
    }
    return result;
  }
}
