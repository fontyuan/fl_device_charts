import 'dart:math' as math;

import 'package:fl_device_charts/src/core/nice_ticks.dart';
import 'package:fl_device_charts/src/model/chart_option.dart';
import 'package:flutter/material.dart';

/// Y 轴标签与绘图区之间的水平间距。
const double chartYLabelGap = 8.0;

/// 绘图区与 X 轴标签之间的垂直间距。
const double chartXLabelGap = 10.0;

/// 轴名称与绘图区之间的垂直间距。
const double chartAxisNameGap = 6.0;

/// Y 轴刻度标签布局信息（画布坐标系）。
class YAxisLabelLayout {
  const YAxisLabelLayout({required this.value, required this.text, required this.y});

  final double value;
  final String text;

  /// 标签垂直中心对应的画布 Y 坐标。
  final double y;
}

/// X 轴类目标签布局信息（画布坐标系）。
class XAxisLabelLayout {
  const XAxisLabelLayout({
    required this.index,
    required this.text,
    required this.x,
    required this.width,
  });

  final int index;
  final String text;

  /// 标签中心对应的画布 X 坐标。
  final double x;

  /// 标签文本宽度。
  final double width;
}

/// 图表几何布局结果：绘图区、可见窗口范围、刻度与标签位置。
class ChartLayout {
  const ChartLayout({
    required this.size,
    required this.plotRect,
    required this.ticks,
    required this.yLabels,
    required this.xLabels,
    required this.totalCount,
    required this.firstIndex,
    required this.lastIndex,
    required this.bandStep,
    required this.windowStart,
    required this.windowSpan,
  });

  final Size size;

  /// 系列实际绘制的矩形区域（不含坐标轴标签）。
  final Rect plotRect;

  final ValueAxisTicks ticks;
  final List<YAxisLabelLayout> yLabels;

  /// 已完成抽稀的 X 轴标签列表（仅包含可见窗口内的类目）。
  final List<XAxisLabelLayout> xLabels;

  /// 类目总数。
  final int totalCount;

  /// 可见窗口中首个类目索引（原始索引，含边界）。
  final int firstIndex;

  /// 可见窗口中末尾类目索引（原始索引，含边界）。
  final int lastIndex;

  /// 单个类目占据的像素宽度（随窗口放大而变大）。
  final double bandStep;

  /// 可见窗口起点（以“类目索引”为单位的连续坐标）。
  final double windowStart;

  /// 可见窗口跨度（以“类目索引”为单位的连续宽度）。
  final double windowSpan;

  bool get isDrawable => plotRect.width > 0 && plotRect.height > 0;

  /// 可见窗口内的类目数量。
  int get visibleCount {
    if (totalCount <= 0 || lastIndex < firstIndex) {
      return 0;
    }
    return lastIndex - firstIndex + 1;
  }

  /// 原始索引是否落在可见窗口内。
  bool isVisible(int index) => totalCount > 0 && index >= firstIndex && index <= lastIndex;

  /// 把原始类目索引映射到画布 X 坐标（连续窗口，边界类目可能被裁剪）。
  double xOfIndex(int index) {
    return plotRect.left + (index + 0.5 - windowStart) * bandStep;
  }

  /// 根据画布 X 坐标找到最近的可见类目索引（钳制在可见窗口内）。
  int? indexAtX(double dx) {
    if (!isDrawable || visibleCount <= 0 || bandStep <= 0) {
      return null;
    }
    final double position = (dx - plotRect.left) / bandStep + windowStart - 0.5;
    final int index = position.round();
    if (index < firstIndex) {
      return firstIndex;
    }
    if (index > lastIndex) {
      return lastIndex;
    }
    return index;
  }

  /// 把数值映射到画布 Y 坐标（线性，不钳制；越界部分由绘制层裁剪）。
  double yForValue(double value) {
    final double range = ticks.max - ticks.min;
    if (range <= 0 || !range.isFinite) {
      return plotRect.center.dy;
    }
    return plotRect.bottom - ((value - ticks.min) / range) * plotRect.height;
  }
}

/// 计算图表布局：两遍布局（先测量轴标签尺寸，再确定绘图区与刻度位置）。
///
/// [zoomStart]/[zoomEnd] 为 0..1 的可见窗口范围（对应 [DataZoomOption]）。
/// Y 轴刻度范围始终基于全部系列数据计算，平移窗口时 Y 轴保持稳定；
/// 只有落在可见窗口内的类目才会生成标签并参与绘制。
ChartLayout computeChartLayout({
  required Size size,
  required ChartOption option,
  required TextStyle labelStyle,
  required TextScaler textScaler,
  required TextDirection textDirection,
  double zoomStart = 0,
  double zoomEnd = 1,
}) {
  final EdgeInsets padding = option.padding;

  // 1. 收集所有系列的有效数值；含柱状系列时数值轴必须包含 0 基线。
  final List<double> values = <double>[];
  bool hasBarSeries = false;
  for (final SeriesOption series in option.series) {
    if (series is BarSeriesOption) {
      hasBarSeries = true;
    }
    for (final num? value in series.data) {
      if (value != null && value.isFinite) {
        values.add(value.toDouble());
      }
    }
  }
  final ValueAxisTicks ticks = buildValueAxisTicks(
    data: values,
    min: option.yAxis.min,
    max: option.yAxis.max,
    splitNumber: option.yAxis.splitNumber,
    includeZero: hasBarSeries || values.isEmpty,
  );

  // 2. 测量 Y 轴标签宽度。
  final String Function(num value) formatter = option.yAxis.formatter ?? formatAxisNumber;
  double maxYLabelWidth = 0;
  final List<String> yLabelTexts = <String>[];
  for (final double value in ticks.values) {
    final String text = formatter(value);
    yLabelTexts.add(text);
    final double width = _measureText(text, labelStyle, textScaler, textDirection).width;
    if (width > maxYLabelWidth) {
      maxYLabelWidth = width;
    }
  }

  // 3. 测量轴名称占用的顶部高度与单个标签高度。
  final String? axisName = option.yAxis.name;
  double topExtra = 0;
  if (axisName != null && axisName.isNotEmpty) {
    topExtra = _measureText(axisName, labelStyle, textScaler, textDirection).height + chartAxisNameGap;
  }
  final double sampleLabelHeight = _measureText('0', labelStyle, textScaler, textDirection).height;
  final List<String> xData = option.xAxis.data;
  final int totalCount = xData.length;

  // 4. 计算绘图区。
  final double left = padding.left + (maxYLabelWidth > 0 ? maxYLabelWidth + chartYLabelGap : 0);
  final double top = padding.top + topExtra;
  final double right = size.width - padding.right;
  final double bottom =
      size.height - padding.bottom - (xData.isNotEmpty ? sampleLabelHeight + chartXLabelGap : 0);
  final Rect plotRect = Rect.fromLTRB(left, top, right, bottom);
  if (plotRect.width <= 0 || plotRect.height <= 0 || totalCount <= 0) {
    return ChartLayout(
      size: size,
      plotRect: Rect.zero,
      ticks: ticks,
      yLabels: const <YAxisLabelLayout>[],
      xLabels: const <XAxisLabelLayout>[],
      totalCount: totalCount,
      firstIndex: 0,
      lastIndex: -1,
      bandStep: 0,
      windowStart: 0,
      windowSpan: 1,
    );
  }

  // 5. 计算可见窗口与可见索引范围。
  double zs = zoomStart.clamp(0.0, 1.0).toDouble();
  double ze = zoomEnd.clamp(0.0, 1.0).toDouble();
  if (ze <= zs) {
    zs = 0;
    ze = 1;
  }
  final double windowStart = zs * totalCount;
  final double windowSpan = (ze - zs) * totalCount;
  final double bandStep = plotRect.width / windowSpan;

  // 可见索引：类目中心 (i + 0.5) 落在 [windowStart, windowStart + windowSpan) 内；
  // 使用容差避免窗口边界正好在两类目中间时因浮点误差多算/少算一个类目。
  const double epsilon = 1e-9;
  final int firstIndex = math.max(
    0,
    math.min(totalCount - 1, (windowStart - 0.5 - epsilon).ceil()),
  );
  int lastIndex = math.min(
    totalCount - 1,
    (windowStart + windowSpan - 0.5 - epsilon).ceil() - 1,
  );
  if (lastIndex < firstIndex) {
    lastIndex = firstIndex;
  }

  // 6. 刻度与 Y 轴标签位置。
  final double range = ticks.max - ticks.min;
  final List<YAxisLabelLayout> yLabels = <YAxisLabelLayout>[
    for (int i = 0; i < ticks.values.length; i++)
      YAxisLabelLayout(
        value: ticks.values[i],
        text: yLabelTexts[i],
        y: plotRect.bottom - (range > 0 ? (ticks.values[i] - ticks.min) / range : 0.0) * plotRect.height,
      ),
  ];

  // 7. X 轴标签：只为可见类目生成，并按带宽自动抽稀避免重叠。
  final List<XAxisLabelLayout> xLabels = <XAxisLabelLayout>[];
  final List<double> widths = <double>[];
  double maxLabelWidth = 0;
  for (int i = firstIndex; i <= lastIndex; i++) {
    final double width = _measureText(xData[i], labelStyle, textScaler, textDirection).width;
    widths.add(width);
    if (width > maxLabelWidth) {
      maxLabelWidth = width;
    }
  }
  int interval = 1;
  if (bandStep > 0 && maxLabelWidth + 6 > bandStep) {
    interval = ((maxLabelWidth + 6) / bandStep).ceil();
    if (interval < 1) {
      interval = 1;
    }
  }
  for (int i = firstIndex; i <= lastIndex; i += interval) {
    xLabels.add(
      XAxisLabelLayout(
        index: i,
        text: xData[i],
        x: plotRect.left + (i + 0.5 - windowStart) * bandStep,
        width: widths[i - firstIndex],
      ),
    );
  }

  return ChartLayout(
    size: size,
    plotRect: plotRect,
    ticks: ticks,
    yLabels: yLabels,
    xLabels: xLabels,
    totalCount: totalCount,
    firstIndex: firstIndex,
    lastIndex: lastIndex,
    bandStep: bandStep,
    windowStart: windowStart,
    windowSpan: windowSpan,
  );
}

Size _measureText(String text, TextStyle style, TextScaler textScaler, TextDirection textDirection) {
  if (text.isEmpty) {
    return Size.zero;
  }
  final TextPainter painter = TextPainter(
    text: TextSpan(text: text, style: style),
    textDirection: textDirection,
    textScaler: textScaler,
    maxLines: 1,
  )..layout();
  final Size size = painter.size;
  painter.dispose();
  return size;
}
