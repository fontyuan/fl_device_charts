import 'dart:math' as math;

import 'package:fl_device_charts/src/core/nice_ticks.dart';
import 'package:fl_device_charts/src/model/chart_option.dart';
import 'package:fl_device_charts/src/model/chart_validation.dart';
import 'package:fl_device_charts/src/render/series_stack.dart';
import 'package:fl_device_charts/src/render/zoom_window.dart';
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

  /// 刻度值。
  final double value;

  /// 已格式化的刻度文本。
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

  /// 类目在原始数据中的索引。
  final int index;

  /// 类目文本。
  final String text;

  /// 标签中心对应的画布 X 坐标。
  final double x;

  /// 标签文本宽度。
  final double width;
}

/// 单条 X 轴的布局结果。
class XAxisLayout {
  const XAxisLayout({
    required this.axisIndex,
    required this.position,
    required this.plotRect,
    required this.totalCount,
    required this.firstIndex,
    required this.lastIndex,
    required this.bandStep,
    required this.windowStart,
    required this.windowSpan,
    required this.labels,
  });

  /// 该轴在 [ChartOption.xAxes] 中的索引。
  final int axisIndex;

  /// 解析后的轴位置。
  final XAxisPosition position;

  /// 绘图区矩形（与 [ChartLayout.plotRect] 为同一矩形）。
  final Rect plotRect;

  /// 该轴的类目总数。
  final int totalCount;

  /// 可见窗口中首个类目索引（原始索引，含边界）；空类目轴为 0。
  final int firstIndex;

  /// 可见窗口中末尾类目索引（原始索引，含边界）；空类目轴为 -1。
  final int lastIndex;

  /// 单个类目占据的像素宽度（随窗口放大而变大）；空类目轴为 0。
  final double bandStep;

  /// 可见窗口起点（以“类目索引”为单位的连续坐标）；空类目轴为 0。
  final double windowStart;

  /// 可见窗口跨度（以“类目索引”为单位的连续宽度）；空类目轴为 0。
  final double windowSpan;

  /// 已完成抽稀的该轴标签列表（仅包含可见窗口内的类目）。
  final List<XAxisLabelLayout> labels;

  /// 可见窗口内的类目数量；空类目轴为 0。
  int get visibleCount {
    if (totalCount <= 0 || lastIndex < firstIndex) {
      return 0;
    }
    return lastIndex - firstIndex + 1;
  }

  /// 原始索引是否落在本轴的可见窗口内；空类目轴恒为 false。
  bool isVisible(int index) => totalCount > 0 && index >= firstIndex && index <= lastIndex;

  /// 把原始类目索引映射到画布 X 坐标（连续窗口，边界类目可能被裁剪）。
  ///
  /// 本轴类目总数为 0 时返回 `double.nan`。
  double xOf(int dataIndex) {
    if (totalCount <= 0) {
      return double.nan;
    }
    return plotRect.left + (dataIndex + 0.5 - windowStart) * bandStep;
  }

  /// 根据画布 X 坐标找到本轴最近的可见类目索引（钳制在可见窗口内）。
  ///
  /// 空类目、无可见类目或带宽非正时返回 null。
  int? indexAtX(double dx) {
    if (totalCount <= 0 || visibleCount <= 0 || bandStep <= 0) {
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
}

/// 单条 Y 轴的布局结果。
class YAxisLayout {
  const YAxisLayout({
    required this.axisIndex,
    required this.position,
    required this.plotRect,
    required this.ticks,
    required this.labels,
    required this.showSplitLine,
  });

  /// 该轴在 [ChartOption.yAxes] 中的索引。
  final int axisIndex;

  /// 解析后的轴位置。
  final YAxisPosition position;

  /// 绘图区矩形（与 [ChartLayout.plotRect] 为同一矩形）。
  final Rect plotRect;

  /// 该轴的刻度计算结果。
  final ValueAxisTicks ticks;

  /// 该轴的刻度标签布局。
  final List<YAxisLabelLayout> labels;

  /// 是否绘制该轴刻度对应的横向网格线。
  final bool showSplitLine;

  /// 把数值映射到画布 Y 坐标（线性，不钳制；越界部分由绘制层裁剪）。
  ///
  /// 范围非法（`max <= min` 或非有限）时返回 [plotRect] 的中心 Y。
  double yOf(double value) {
    final double range = ticks.max - ticks.min;
    if (range <= 0 || !range.isFinite) {
      return plotRect.center.dy;
    }
    return plotRect.bottom - ((value - ticks.min) / range) * plotRect.height;
  }
}

/// 图表几何布局结果：绘图区、各 X / Y 轴布局与坐标映射。
class ChartLayout {
  const ChartLayout({
    required this.size,
    required this.plotRect,
    required this.xAxes,
    required this.yAxes,
  });

  /// 画布尺寸。
  final Size size;

  /// 系列与网格实际绘制的矩形区域（不含坐标轴标签）。
  final Rect plotRect;

  /// 各 X 轴布局，与 [ChartOption.xAxes] 同序同长（不可绘制时为空）。
  final List<XAxisLayout> xAxes;

  /// 各 Y 轴布局，与 [ChartOption.yAxes] 同序同长（不可绘制时为空）。
  final List<YAxisLayout> yAxes;

  /// 绘图区是否具有正的宽高。
  bool get isDrawable => plotRect.width > 0 && plotRect.height > 0;

  /// 转发到 [XAxisLayout.xOf]；不可绘制、轴索引越界或该轴为空时返回 `double.nan`。
  double xOf(int xAxisIndex, int dataIndex) {
    if (!isDrawable || xAxisIndex < 0 || xAxisIndex >= xAxes.length) {
      return double.nan;
    }
    return xAxes[xAxisIndex].xOf(dataIndex);
  }

  /// 转发到 [XAxisLayout.indexAtX]；不可绘制或轴索引越界时返回 null。
  int? indexAtX(int xAxisIndex, double dx) {
    if (!isDrawable || xAxisIndex < 0 || xAxisIndex >= xAxes.length) {
      return null;
    }
    return xAxes[xAxisIndex].indexAtX(dx);
  }

  /// 转发到 [YAxisLayout.yOf]；不可绘制或轴索引越界时返回 `double.nan`。
  double yOf(int yAxisIndex, double value) {
    if (!isDrawable || yAxisIndex < 0 || yAxisIndex >= yAxes.length) {
      return double.nan;
    }
    return yAxes[yAxisIndex].yOf(value);
  }
}

/// 计算图表布局：两遍布局（先测量各轴标签尺寸，再确定共享绘图区与各轴刻度位置）。
///
/// 入口先调用 [validateChartOption]（非法轴配置或越界系列索引抛 [ArgumentError]），
/// 再归一化 [zoomStart]/[zoomEnd]：任一为非有限数时回退为 0 与 1；否则各自 clamp 到
/// `[0, 1]`，若 clamp 后 `zoomEnd <= zoomStart` 同样回退为 0 与 1。
///
/// 各 Y 轴刻度范围基于绑定到该轴的系列数据（不随 dataZoom 窗口变化）：
/// - 只有一条 Y 轴时，按 [hiddenSeries] 排除被图例隐藏的系列；若全部隐藏则回退到全部绑定系列；
/// - 有两条 Y 轴时，两条轴始终按各自全部绑定系列计算，不随图例显隐变化（对齐 ECharts 双轴行为）。
/// 各 X 轴共享同一窗口比例，按各自类目数换算可见索引窗口。
ChartLayout computeChartLayout({
  required Size size,
  required ChartOption option,
  required TextStyle labelStyle,
  required TextScaler textScaler,
  required TextDirection textDirection,
  double zoomStart = 0,
  double zoomEnd = 1,
  Set<int> hiddenSeries = const <int>{},
}) {
  validateChartOption(option);

  final EdgeInsets padding = option.padding;
  final List<XAxisPosition> xPositions = resolveXAxisPositions(option.xAxes);
  final List<YAxisPosition> yPositions = resolveYAxisPositions(option.yAxes);

  // 1. 归一化缩放窗口：先判非有限，再 clamp，再判反向/相等。
  final ({double start, double end}) zoom = normalizeZoomWindow(zoomStart, zoomEnd);
  final double zs = zoom.start;
  final double ze = zoom.end;

  // 2. 各 Y 轴独立收集绑定系列的有限数值并计算刻度。
  final List<ValueAxisTicks> yTicks = <ValueAxisTicks>[];
  final List<List<String>> yLabelTexts = <List<String>>[];
  final List<double> yLabelWidths = <double>[];
  double maxLeftLabelWidth = 0;
  double maxRightLabelWidth = 0;
  final Map<StackGroupKey, List<int>> stackGroups = buildStackGroups(option);
  for (int j = 0; j < option.yAxes.length; j++) {
    final ValueAxisOption axis = option.yAxes[j];
    final List<double> values = <double>[];
    final bool followVisibleSeries = option.yAxes.length == 1;
    bool hasVisibleBoundSeries = false;
    final List<MapEntry<StackGroupKey, List<int>>> axisStackGroups = <MapEntry<StackGroupKey, List<int>>>[
      for (final MapEntry<StackGroupKey, List<int>> entry in stackGroups.entries)
        if (entry.key.yAxisIndex == j) entry,
    ];

    void addStackGroupValues(Iterable<int> members) {
      int maxLength = 0;
      for (final int seriesIndex in members) {
        maxLength = math.max(maxLength, option.series[seriesIndex].data.length);
      }
      for (int k = 0; k < maxLength; k++) {
        double positive = 0;
        double negative = 0;
        bool anyFinite = false;
        for (final int seriesIndex in members) {
          final List<num?> data = option.series[seriesIndex].data;
          final num? value = k < data.length ? data[k] : null;
          if (value != null && value.isFinite) {
            anyFinite = true;
            if (value > 0) {
              positive += value.toDouble();
            } else if (value < 0) {
              negative += value.toDouble();
            }
          }
        }
        if (!anyFinite) {
          continue;
        }
        if (positive > 0) {
          values.add(positive);
        }
        if (negative < 0) {
          values.add(negative);
        }
        if (positive <= 0 && negative >= 0) {
          values.add(0);
        }
      }
    }

    for (int i = 0; i < option.series.length; i++) {
      final SeriesOption series = option.series[i];
      if (series.yAxisIndex != j) {
        continue;
      }
      final bool visible = !followVisibleSeries || !hiddenSeries.contains(i);
      if (visible) {
        hasVisibleBoundSeries = true;
      }
      if (!visible || isStackedSeries(series)) {
        continue;
      }
      for (final num? value in series.data) {
        if (value != null && value.isFinite) {
          values.add(value.toDouble());
        }
      }
    }
    for (final MapEntry<StackGroupKey, List<int>> entry in axisStackGroups) {
      final List<int> visibleMembers = <int>[
        for (final int seriesIndex in entry.value)
          if (!followVisibleSeries || !hiddenSeries.contains(seriesIndex)) seriesIndex,
      ];
      if (visibleMembers.isEmpty) {
        continue;
      }
      addStackGroupValues(visibleMembers);
    }
    // 仅当该轴绑定的系列全部被图例隐藏时，回退到全部绑定系列的完整范围；
    // 可见系列只是没有有限值时保持空轴 0..1，不借用隐藏系列的数据。
    if (followVisibleSeries && !hasVisibleBoundSeries) {
      values.clear();
      for (int i = 0; i < option.series.length; i++) {
        final SeriesOption series = option.series[i];
        if (series.yAxisIndex != j || isStackedSeries(series)) {
          continue;
        }
        for (final num? value in series.data) {
          if (value != null && value.isFinite) {
            values.add(value.toDouble());
          }
        }
      }
      for (final MapEntry<StackGroupKey, List<int>> entry in axisStackGroups) {
        addStackGroupValues(entry.value);
      }
    }
    final ValueAxisTicks ticks = buildValueAxisTicks(
      data: values,
      min: axis.min,
      max: axis.max,
      splitNumber: axis.splitNumber,
      includeZero: true,
    );
    yTicks.add(ticks);
    final String Function(num value) formatter = axis.formatter ?? formatAxisNumber;
    double maxWidth = 0;
    final List<String> texts = <String>[];
    for (final double value in ticks.values) {
      final String text = formatter(value);
      texts.add(text);
      final double width = _measureText(text, labelStyle, textScaler, textDirection).width;
      if (width > maxWidth) {
        maxWidth = width;
      }
    }
    yLabelTexts.add(texts);
    yLabelWidths.add(maxWidth);
    if (yPositions[j] == YAxisPosition.left) {
      maxLeftLabelWidth = math.max(maxLeftLabelWidth, maxWidth);
    } else {
      maxRightLabelWidth = math.max(maxRightLabelWidth, maxWidth);
    }
  }

  // 3. 测量轴名行、顶部/底部 X 轴标签行占用的高度。
  double yNameRowHeight = 0;
  for (final ValueAxisOption axis in option.yAxes) {
    final String? name = axis.name;
    if (name != null && name.isNotEmpty) {
      final double height = _measureText(name, labelStyle, textScaler, textDirection).height;
      yNameRowHeight = math.max(yNameRowHeight, height);
    }
  }
  final bool hasYNameRow = yNameRowHeight > 0;
  final double sampleLabelHeight = _measureText('0', labelStyle, textScaler, textDirection).height;
  final bool hasBottomX = xPositions.contains(XAxisPosition.bottom);
  final bool hasTopX = xPositions.contains(XAxisPosition.top);

  // 4. 计算共享绘图区。无左/右轴时只保留对应 padding，与旧单轴布局一致。
  final double left = padding.left + (maxLeftLabelWidth > 0 ? maxLeftLabelWidth + chartYLabelGap : 0);
  final double right =
      size.width - padding.right - (maxRightLabelWidth > 0 ? maxRightLabelWidth + chartYLabelGap : 0);
  final double top = padding.top +
      (hasYNameRow ? yNameRowHeight + chartAxisNameGap : 0) +
      (hasTopX ? sampleLabelHeight + chartXLabelGap : 0);
  final double bottom =
      size.height - padding.bottom - (hasBottomX ? sampleLabelHeight + chartXLabelGap : 0);
  final Rect plotRect = Rect.fromLTRB(left, top, right, bottom);
  if (plotRect.width <= 0 || plotRect.height <= 0) {
    return ChartLayout(
      size: size,
      plotRect: Rect.zero,
      xAxes: const <XAxisLayout>[],
      yAxes: const <YAxisLayout>[],
    );
  }

  // 5. 组装各 Y 轴布局与刻度标签位置。
  final List<YAxisLayout> yLayouts = <YAxisLayout>[];
  for (int j = 0; j < option.yAxes.length; j++) {
    final ValueAxisTicks ticks = yTicks[j];
    final double range = ticks.max - ticks.min;
    final List<YAxisLabelLayout> labels = <YAxisLabelLayout>[
      for (int k = 0; k < ticks.values.length; k++)
        YAxisLabelLayout(
          value: ticks.values[k],
          text: yLabelTexts[j][k],
          y: plotRect.bottom -
              (range > 0 ? (ticks.values[k] - ticks.min) / range : 0.0) * plotRect.height,
        ),
    ];
    yLayouts.add(
      YAxisLayout(
        axisIndex: j,
        position: yPositions[j],
        plotRect: plotRect,
        ticks: ticks,
        labels: labels,
        showSplitLine: option.yAxes[j].splitLine.show,
      ),
    );
  }

  // 6. 组装各 X 轴布局：共享窗口比例，各自按类目数换算；空类目轴使用哨兵。
  final List<XAxisLayout> xLayouts = <XAxisLayout>[];
  for (int k = 0; k < option.xAxes.length; k++) {
    final List<String> xData = option.xAxes[k].data;
    final int totalCount = xData.length;
    if (totalCount <= 0) {
      xLayouts.add(
        XAxisLayout(
          axisIndex: k,
          position: xPositions[k],
          plotRect: plotRect,
          totalCount: 0,
          firstIndex: 0,
          lastIndex: -1,
          bandStep: 0,
          windowStart: 0,
          windowSpan: 0,
          labels: const <XAxisLabelLayout>[],
        ),
      );
      continue;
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

    final List<XAxisLabelLayout> labels = <XAxisLabelLayout>[];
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
      labels.add(
        XAxisLabelLayout(
          index: i,
          text: xData[i],
          x: plotRect.left + (i + 0.5 - windowStart) * bandStep,
          width: widths[i - firstIndex],
        ),
      );
    }

    xLayouts.add(
      XAxisLayout(
        axisIndex: k,
        position: xPositions[k],
        plotRect: plotRect,
        totalCount: totalCount,
        firstIndex: firstIndex,
        lastIndex: lastIndex,
        bandStep: bandStep,
        windowStart: windowStart,
        windowSpan: windowSpan,
        labels: labels,
      ),
    );
  }

  return ChartLayout(size: size, plotRect: plotRect, xAxes: xLayouts, yAxes: yLayouts);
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
