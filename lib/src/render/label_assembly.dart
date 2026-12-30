import 'dart:ui' show Rect;

import 'package:fl_device_charts/src/model/chart_option.dart';
import 'package:fl_device_charts/src/render/chart_layout.dart';
import 'package:fl_device_charts/src/render/label_geometry.dart';
import 'package:fl_device_charts/src/render/large_data.dart';
import 'package:fl_device_charts/src/render/series_order.dart';

/// 单个可见标签项的装配结果（Canvas 文本与 Widget 标签共用）。
class LabelItemPlan {
  const LabelItemPlan({
    required this.key,
    required this.data,
    required this.anchor,
    required this.resolvedPosition,
    required this.factor,
  });

  /// 标签唯一标识。
  final LabelKey key;

  /// 传给 formatter / builder 的标签数据（value 为最终目标值）。
  final ChartLabelData data;

  /// 锚定框（画布坐标）。
  final Rect anchor;

  /// 已解析的位置（非 auto）。
  final LabelPosition resolvedPosition;

  /// 系列当前显隐因子 0..1。
  final double factor;
}

/// 按系列绘制顺序装配全部可见标签项（`label.show` 且显隐因子 > 0.001 的几何候选）。
///
/// 负责循环、条件判断、动画值、锚定框、位置解析与 `ChartLabelData` 构造；
/// Canvas 文本与 Widget 标签两条路径只按 `label.builder` 分流并完成各自的测量与绘制。
List<LabelItemPlan> buildVisibleLabelItems({
  required ChartOption option,
  required ChartLayout layout,
  required List<List<num?>> fromData,
  required double progress,
  required List<double>? visibility,
  required BarSlotLayout barLayout,
  required bool forWidgetLabels,
}) {
  final List<LabelItemPlan> items = <LabelItemPlan>[];
  for (final int seriesIndex in seriesDrawOrder(option)) {
    final SeriesOption series = option.series[seriesIndex];
    final LabelOption label = series.label;
    if (!label.show) {
      continue;
    }
    // 只装配当前路径需要的标签项：Canvas 文本（无 builder）或 Widget（有 builder）。
    if ((label.builder != null) != forWidgetLabels) {
      continue;
    }
    final double factor = LabelGeometry.visibilityFactor(visibility: visibility, seriesIndex: seriesIndex);
    if (factor <= labelVisibilityEpsilon) {
      continue;
    }
    final XAxisLayout xAxis = layout.xAxes[series.xAxisIndex];
    final YAxisLayout yAxis = layout.yAxes[series.yAxisIndex];
    // 高密度时自动跳过该系列数据标签（formatter / builder 都不调用），缩入稀疏窗口后恢复。
    if (series is LineSeriesOption &&
        isLineHighDensity(series: series, axis: xAxis, plotWidth: layout.plotRect.width)) {
      continue;
    }
    if (series is BarSeriesOption &&
        isBarLabelHighDensity(axis: xAxis, plotWidth: layout.plotRect.width)) {
      continue;
    }
    final List<int> indices = LabelGeometry.visibleLabelIndices(
      series: series,
      axis: xAxis,
      visibilityFactor: factor,
    );
    for (final int dataIndex in indices) {
      final double? animated = LabelGeometry.animatedValue(
        fromData: fromData,
        series: series,
        seriesIndex: seriesIndex,
        dataIndex: dataIndex,
        progress: progress,
      );
      if (animated == null) {
        continue;
      }
      final num rawValue = series.data[dataIndex]!;
      final bool isBar = series is BarSeriesOption;
      final Rect anchor;
      if (series is BarSeriesOption) {
        anchor = LabelGeometry.barRect(
          series: series,
          dataIndex: dataIndex,
          animatedValue: animated,
          visibilityFactor: factor,
          xAxis: xAxis,
          yAxis: yAxis,
          slot: barLayout.slots[seriesIndex],
          slotCount: barLayout.counts[series.xAxisIndex] ?? 1,
          plotRect: layout.plotRect,
        );
      } else if (series is LineSeriesOption) {
        anchor = LabelGeometry.lineAnchorRect(
          series: series,
          dataIndex: dataIndex,
          animatedValue: animated,
          xAxis: xAxis,
          yAxis: yAxis,
        );
      } else {
        continue;
      }
      final LabelPosition resolved = LabelGeometry.resolvePosition(
        position: label.position,
        isBar: isBar,
        rawValue: rawValue,
      );
      items.add(
        LabelItemPlan(
          key: LabelKey(seriesIndex, dataIndex),
          data: ChartLabelData(
            seriesIndex: seriesIndex,
            dataIndex: dataIndex,
            series: series,
            seriesName: series.name,
            value: rawValue,
            defaultText: rawValue.toString(),
            category: option.xAxes[series.xAxisIndex].data[dataIndex],
            xAxisIndex: series.xAxisIndex,
            yAxisIndex: series.yAxisIndex,
            color: option.colorOf(seriesIndex),
          ),
          anchor: anchor,
          resolvedPosition: resolved,
          factor: factor,
        ),
      );
    }
  }
  return items;
}
