import 'dart:math' as math;

import 'package:fl_device_charts/src/model/chart_option.dart';
import 'package:fl_device_charts/src/render/axis_transition.dart';
import 'package:fl_device_charts/src/render/chart_layout.dart';
import 'package:fl_device_charts/src/render/label_assembly.dart';
import 'package:fl_device_charts/src/render/label_geometry.dart';
import 'package:fl_device_charts/src/render/series_order.dart';
import 'package:fl_device_charts/src/render/series_stack.dart';
import 'package:fl_device_charts/src/render/shape_geometry.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// 图表绘制层：网格、各坐标轴、折线 / 柱状系列、十字线与高亮点。
///
/// 动画说明：
/// - [animation] 为数据过渡进度 0..1（入场动画从 0 生长，数据切换从 [fromData] 插值到新数据）；
/// - [visibility] 为各系列显隐动画因子 0..1（图例切换时淡入淡出 / 柱状从基线伸缩）；
/// - 两者变化通过 `repaint`（Listenable）驱动重绘，无需重建 Widget 树。
///
/// 绘制裁剪说明：
/// - 每条系列只遍历所绑定 X 轴的可见类目；
/// - 折线为衔接边界额外读取至多 1 个相邻锚点，由 `canvas.clipRect(plotRect)` 保证窗口外不可见。
class ChartPainter extends CustomPainter {
  ChartPainter({
    required this.option,
    required this.layout,
    required this.labelStyle,
    required this.dataLabelBaseStyle,
    required this.gridColor,
    required this.crosshairColor,
    required this.surfaceColor,
    required this.textScaler,
    required this.textDirection,
    this.activeIndices = const <int?>[],
    this.hiddenSeries = const <int>{},
    this.animation,
    this.fromData = const <List<num?>>[],
    this.visibility,
    this.axisTransition,
    super.repaint,
  });

  /// 当前图表配置。
  final ChartOption option;

  /// 由 [computeChartLayout] 计算得到的布局。
  final ChartLayout layout;

  /// 坐标轴文字样式（与主题合并后的结果）。
  final TextStyle labelStyle;

  /// 数据标签的基底文字样式（主题 textTheme.labelSmall 的回退值），与轴标签样式独立。
  final TextStyle dataLabelBaseStyle;
  /// 横向网格线颜色。
  final Color gridColor;

  /// 十字线颜色。
  final Color crosshairColor;

  /// 十字线高亮点的描边色（取主题 surface，避免硬编码白色）。
  final Color surfaceColor;
  /// 系统字体缩放。
  final TextScaler textScaler;

  /// 文字方向（支持 RTL）。
  final TextDirection textDirection;

  /// 每条 X 轴的激活类目索引，按 xAxisIndex 排列；缺失项或 null 视为无激活。
  final List<int?> activeIndices;

  /// 被图例隐藏（目标状态为隐藏）的系列索引集合。
  final Set<int> hiddenSeries;

  /// 数据过渡进度（0..1，已完成缓动）；为 null 时视为 1（无动画）。
  final Animation<double>? animation;

  /// 数据过渡起点（与 [option.series] 对齐），用于新旧数据插值。
  final List<List<num?>> fromData;

  /// 每个系列的显隐动画进度（0..1）；为 null 时全部视为 1。
  final List<double>? visibility;

  /// 图例显隐动画期间的 Y 轴刻度过渡配置；为 null、已完成或两端轴数不一致时按目标布局绘制。
  final AxisTransition? axisTransition;

  double get _progress => animation?.value ?? 1.0;

  double _factor(int seriesIndex) => LabelGeometry.visibilityFactor(visibility: visibility, seriesIndex: seriesIndex);

  Color _withFactor(Color color, double factor) {
    if (factor >= 1) {
      return color;
    }
    return color.withValues(alpha: color.a * factor);
  }

  /// 取第 [seriesIndex] 个系列在 [dataIndex] 处的当前动画值（新旧数据按进度插值）。
  double? _animatedValue(int seriesIndex, int dataIndex) {
    if (seriesIndex < 0 || seriesIndex >= option.series.length) {
      return null;
    }
    return LabelGeometry.animatedValue(
      fromData: fromData,
      series: option.series[seriesIndex],
      seriesIndex: seriesIndex,
      dataIndex: dataIndex,
      progress: _progress,
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (!layout.isDrawable) {
      return;
    }
    final AxisTransition? transition = axisTransition?.isActive == true ? axisTransition : null;
    final Map<int, List<AxisTickLayer>>? tickLayers = transition?.visualLayers;
    _paintGrid(canvas, tickLayers);
    // 堆叠解析必须按当前动画进度重建，不能缓存进 painter 字段（动画期间由 repaint 驱动，不会重建 painter）。
    final SeriesStackResolver stackResolver = SeriesStackResolver(
      option: option,
      fromData: fromData,
      progress: _progress,
      visibility: visibility,
    );
    _paintSeries(canvas, stackResolver);
    _paintYAxisLabels(canvas, tickLayers);
    _paintXAxisLabels(canvas);
    _paintAxisNames(canvas);
    _paintCrosshair(canvas, stackResolver);
  }

  Color _withOpacity(Color color, double opacity) {
    if (opacity >= 1) {
      return color;
    }
    return color.withValues(alpha: color.a * opacity.clamp(0.0, 1.0));
  }

  void _paintGrid(Canvas canvas, Map<int, List<AxisTickLayer>>? tickLayers) {
    if (tickLayers == null) {
      for (final YAxisLayout axis in layout.yAxes) {
        if (!axis.showSplitLine) {
          continue;
        }
        _drawGridLines(canvas, axis, axis.labels, layout.plotRect, gridColor);
      }
      return;
    }
    for (int i = 0; i < layout.yAxes.length; i++) {
      final List<AxisTickLayer> layers = tickLayers[i] ?? const <AxisTickLayer>[];
      for (final AxisTickLayer layer in layers) {
        final YAxisLayout layerAxis = layer.layout.yAxes[i];
        if (!layerAxis.showSplitLine) {
          continue;
        }
        _drawGridLines(
          canvas,
          layerAxis,
          layer.labels,
          layer.layout.plotRect,
          _withOpacity(gridColor, layer.opacity),
        );
      }
    }
  }

  /// 按给定轴映射与透明度绘制一组水平网格线（每组只构造一次 Paint）。
  void _drawGridLines(
    Canvas canvas,
    YAxisLayout axis,
    List<YAxisLabelLayout> labels,
    Rect plotRect,
    Color color,
  ) {
    if (color.a <= 0.001) {
      return;
    }
    final Paint paint = Paint()
      ..color = color
      ..strokeWidth = 1
      ..style = PaintingStyle.stroke;
    for (final YAxisLabelLayout label in labels) {
      final double y = axis.yOf(label.value);
      if (y < plotRect.top - 0.5 || y > plotRect.bottom + 0.5) {
        continue;
      }
      canvas.drawLine(Offset(plotRect.left, y), Offset(plotRect.right, y), paint);
    }
  }

  void _paintSeries(Canvas canvas, SeriesStackResolver stackResolver) {
    canvas.save();
    canvas.clipRect(layout.plotRect);

    // 柱状分组槽位按 X 轴分组，并始终按全部柱状系列与声明顺序计算，避免图例显隐时柱宽跳动。
    final BarSlotLayout barLayout = computeBarSlotLayout(option);

    final List<int> drawOrder = seriesDrawOrder(option);
    final List<_CanvasLabelPlan> labelPlans = _buildCanvasLabelPlans(barLayout);
    final Set<LabelKey> keptLabels = _resolveKeptLabels(labelPlans, drawOrder);
    for (final int i in drawOrder) {
      final double factor = _factor(i);
      if (factor <= 0.001) {
        continue;
      }
      final SeriesOption series = option.series[i];
      final Color color = _withFactor(option.colorOf(i), factor);
      final XAxisLayout xAxis = layout.xAxes[series.xAxisIndex];
      final YAxisLayout yAxis = layout.yAxes[series.yAxisIndex];
      switch (series) {
        case BarSeriesOption():
          _paintBarSeries(
            canvas,
            series,
            color,
            i,
            xAxis,
            yAxis,
            barLayout.slots[i],
            barLayout.counts[series.xAxisIndex] ?? 1,
            factor,
            stackResolver,
            barLayout.barWidths[i],
          );
        case LineSeriesOption():
          _paintLineSeries(canvas, series, color, i, xAxis, yAxis, stackResolver);
      }
      for (final _CanvasLabelPlan plan in labelPlans) {
        if (plan.key.seriesIndex == i && keptLabels.contains(plan.key)) {
          plan.painter.paint(canvas, plan.rect.topLeft);
        }
      }
    }
    for (final _CanvasLabelPlan plan in labelPlans) {
      plan.painter.dispose();
    }
    canvas.restore();
  }

  /// 构建所有可见 Canvas 文本标签的绘制计划（不含 Widget builder 标签）。
  List<_CanvasLabelPlan> _buildCanvasLabelPlans(BarSlotLayout barLayout) {
    final List<_CanvasLabelPlan> plans = <_CanvasLabelPlan>[];
    final List<LabelItemPlan> items = buildVisibleLabelItems(
      option: option,
      layout: layout,
      fromData: fromData,
      progress: _progress,
      visibility: visibility,
      barLayout: barLayout,
      forWidgetLabels: false,
    );
    for (final LabelItemPlan item in items) {
      final LabelOption label = item.data.series.label;
      final String text = label.formatter?.call(item.data) ?? item.data.defaultText;
      if (text.isEmpty) {
        continue;
      }
      final Color baseColor = label.color ?? item.data.color;
      final TextStyle style = dataLabelBaseStyle.copyWith(
        color: baseColor.withValues(alpha: baseColor.a * item.factor),
        fontSize: label.fontSize ?? dataLabelBaseStyle.fontSize,
        fontWeight: label.fontWeight ?? dataLabelBaseStyle.fontWeight,
      );
      final TextPainter painter = TextPainter(
        text: TextSpan(text: text, style: style),
        textDirection: textDirection,
        textScaler: textScaler,
        maxLines: 1,
      )..layout();
      final Rect preferred = LabelGeometry.preferredRect(
        anchor: item.anchor,
        resolvedPosition: item.resolvedPosition,
        labelSize: painter.size,
      );
      final Rect finalRect = LabelGeometry.clampToPlot(preferred, layout.plotRect);
      plans.add(_CanvasLabelPlan(key: item.key, rect: finalRect, painter: painter));
    }
    return plans;
  }

  /// hideOverlap：只处理开启 hideOverlap 的 Canvas 文本标签；按“最上层优先”贪心保留。
  /// 未开启 hideOverlap 的标签始终保留，也不作为障碍参与重叠判定。
  Set<LabelKey> _resolveKeptLabels(List<_CanvasLabelPlan> plans, List<int> drawOrder) {
    final Set<LabelKey> participating = <LabelKey>{};
    final List<LabelOverlapItem> items = <LabelOverlapItem>[];
    for (int oi = drawOrder.length - 1; oi >= 0; oi--) {
      final int seriesIndex = drawOrder[oi];
      final LabelOption label = option.series[seriesIndex].label;
      if (!label.hideOverlap || label.builder != null) {
        continue;
      }
      final List<_CanvasLabelPlan> seriesPlans = <_CanvasLabelPlan>[
        for (final _CanvasLabelPlan plan in plans)
          if (plan.key.seriesIndex == seriesIndex) plan,
      ];
      for (int k = seriesPlans.length - 1; k >= 0; k--) {
        final _CanvasLabelPlan plan = seriesPlans[k];
        participating.add(plan.key);
        items.add(LabelOverlapItem(key: plan.key, rect: plan.rect));
      }
    }
    if (participating.isEmpty) {
      return <LabelKey>{for (final _CanvasLabelPlan plan in plans) plan.key};
    }
    final Set<LabelKey> keptByOverlap = LabelGeometry.resolveOverlap(items);
    return <LabelKey>{
      for (final _CanvasLabelPlan plan in plans)
        if (!participating.contains(plan.key) || keptByOverlap.contains(plan.key)) plan.key,
    };
  }

  void _paintLineSeries(
    Canvas canvas,
    LineSeriesOption series,
    Color color,
    int seriesIndex,
    XAxisLayout xAxis,
    YAxisLayout yAxis,
    SeriesStackResolver stackResolver,
  ) {
    final int length = math.min(xAxis.totalCount, series.data.length);
    if (length <= 0 || xAxis.visibleCount <= 0) {
      return;
    }
    // 仅遍历所绑 X 轴的可见窗口；向两侧多取至多 1 个相邻锚点让折线延伸到绘图区边缘（由 clipRect 裁剪）。
    final int start = math.max(0, xAxis.firstIndex - 1);
    final int end = math.min(length - 1, xAxis.lastIndex + 1);
    if (start > end) {
      return;
    }
    final bool stacked = isStackedSeries(series);
    final List<List<Offset>> segments = <List<Offset>>[];
    final List<List<Offset>> areaBaseSegments = <List<Offset>>[];
    final List<Offset> symbols = <Offset>[];
    List<Offset> current = <Offset>[];
    List<Offset> currentBase = <Offset>[];

    for (int i = start; i <= end; i++) {
      final double? animated = _animatedValue(seriesIndex, i);
      if (animated == null) {
        if (current.isNotEmpty) {
          segments.add(current);
          if (stacked) {
            areaBaseSegments.add(currentBase);
          }
          current = <Offset>[];
          currentBase = <Offset>[];
        }
        continue;
      }
      final double x = xAxis.xOf(i);
      final double value;
      if (stacked) {
        final StackedValue stackedValue = stackResolver.resolve(seriesIndex, i);
        value = stackedValue.top;
        currentBase.add(Offset(x, yAxis.yOf(stackedValue.base)));
      } else {
        value = animated;
      }
      final Offset point = Offset(x, yAxis.yOf(value));
      current.add(point);
      if (xAxis.isVisible(i)) {
        symbols.add(point);
      }
    }
    if (current.isNotEmpty) {
      segments.add(current);
      if (stacked) {
        areaBaseSegments.add(currentBase);
      }
    }
    if (segments.isEmpty) {
      return;
    }

    if (series.area) {
      if (stacked) {
        _paintStackedArea(canvas, segments, areaBaseSegments, color, series.smooth);
      } else {
        _paintArea(canvas, segments, color, series.smooth, yAxis);
      }
    }

    final Paint linePaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = series.lineWidth
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    for (final List<Offset> segment in segments) {
      if (segment.length == 1) {
        if (!series.showSymbol) {
          canvas.drawCircle(segment.first, series.lineWidth, Paint()..color = color);
        }
        continue;
      }
      canvas.drawPath(_buildLinePath(segment, smooth: series.smooth), linePaint);
    }

    if (series.showSymbol) {
      final Paint symbolPaint = Paint()..color = color;
      final LegendIconShape shape = series.symbolShape ?? LegendIconShape.circle;
      for (final Offset point in symbols) {
        _paintSymbol(canvas, point, series.symbolSize, shape, symbolPaint);
      }
    }
  }

  /// 堆叠折线/面积：每个系列的面积填充在其累计线与前序同号累计线之间（层带）。
  void _paintStackedArea(
    Canvas canvas,
    List<List<Offset>> topSegments,
    List<List<Offset>> baseSegments,
    Color color,
    bool smooth,
  ) {
    final Paint paint = Paint()
      ..color = color.withValues(alpha: color.a * 0.14)
      ..style = PaintingStyle.fill;
    for (int s = 0; s < topSegments.length; s++) {
      final List<Offset> top = topSegments[s];
      if (top.length < 2 || s >= baseSegments.length) {
        continue;
      }
      final List<Offset> base = baseSegments[s];
      final Path path = Path()..moveTo(top.first.dx, top.first.dy);
      _appendCurve(path, top, smooth);
      path.lineTo(base.last.dx, base.last.dy);
      _appendCurve(path, base.reversed.toList(), smooth);
      path.close();
      canvas.drawPath(path, paint);
    }
  }

  /// 绘制折线数据点：外接正方形以 [center] 为中心、边长 [size] 实心填充。
  void _paintSymbol(Canvas canvas, Offset center, double size, LegendIconShape shape, Paint paint) {
    paintShapeInRect(
      canvas,
      Rect.fromCenter(center: center, width: size, height: size),
      shape,
      paint,
    );
  }

  void _paintArea(Canvas canvas, List<List<Offset>> segments, Color color, bool smooth, YAxisLayout yAxis) {
    final Paint paint = Paint()
      ..color = color.withValues(alpha: color.a * 0.14)
      ..style = PaintingStyle.fill;
    final double zeroY = yAxis.yOf(0).clamp(layout.plotRect.top, layout.plotRect.bottom).toDouble();
    for (final List<Offset> segment in segments) {
      if (segment.length < 2) {
        continue;
      }
      final Path path = _buildLinePath(segment, smooth: smooth);
      path
        ..lineTo(segment.last.dx, zeroY)
        ..lineTo(segment.first.dx, zeroY)
        ..close();
      canvas.drawPath(path, paint);
    }
  }

  Path _buildLinePath(List<Offset> points, {required bool smooth}) {
    final Path path = Path()..moveTo(points.first.dx, points.first.dy);
    _appendCurve(path, points, smooth);
    return path;
  }

  /// 假设 [path] 当前已移动到 `points.first`，追加经过 `points` 的折线/平滑曲线。
  void _appendCurve(Path path, List<Offset> points, bool smooth) {
    if (!smooth || points.length < 3) {
      for (int i = 1; i < points.length; i++) {
        path.lineTo(points[i].dx, points[i].dy);
      }
      return;
    }
    for (int i = 0; i < points.length - 1; i++) {
      final Offset p0 = i == 0 ? points[i] : points[i - 1];
      final Offset p1 = points[i];
      final Offset p2 = points[i + 1];
      final Offset p3 = i + 2 < points.length ? points[i + 2] : p2;
      final Offset cp1 = Offset(p1.dx + (p2.dx - p0.dx) / 6, p1.dy + (p2.dy - p0.dy) / 6);
      final Offset cp2 = Offset(p2.dx - (p3.dx - p1.dx) / 6, p2.dy - (p3.dy - p1.dy) / 6);
      path.cubicTo(cp1.dx, cp1.dy, cp2.dx, cp2.dy, p2.dx, p2.dy);
    }
  }

  void _paintBarSeries(
    Canvas canvas,
    BarSeriesOption series,
    Color color,
    int seriesIndex,
    XAxisLayout xAxis,
    YAxisLayout yAxis,
    int slot,
    int slotCount,
    double factor,
    SeriesStackResolver stackResolver,
    double? barWidthOverride,
  ) {
    final int length = math.min(xAxis.totalCount, series.data.length);
    if (length <= 0 || xAxis.bandStep <= 0 || slotCount <= 0 || xAxis.visibleCount <= 0) {
      return;
    }
    final Paint paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;
    final int start = math.max(0, xAxis.firstIndex);
    final int end = math.min(length - 1, xAxis.lastIndex);
    final bool stacked = isStackedSeries(series);
    for (int i = start; i <= end; i++) {
      if (stacked) {
        final StackedValue stackedValue = stackResolver.resolve(seriesIndex, i);
        final Rect rect = LabelGeometry.stackedBarRect(
          series: series,
          dataIndex: i,
          baseValue: stackedValue.base,
          topValue: stackedValue.top,
          xAxis: xAxis,
          yAxis: yAxis,
          slot: slot,
          slotCount: slotCount,
          plotRect: layout.plotRect,
          barWidthOverride: barWidthOverride,
        );
        if (rect.width <= 0 || rect.height <= 0) {
          continue;
        }
        final double radius = math.max(0, math.min(series.barRadius, math.min(rect.width, rect.height) / 2));
        final Radius corner = Radius.circular(radius);
        final RRect rrect = RRect.fromRectAndCorners(
          rect,
          topLeft: stackedValue.isOuterPositive ? corner : Radius.zero,
          topRight: stackedValue.isOuterPositive ? corner : Radius.zero,
          bottomLeft: stackedValue.isOuterNegative ? corner : Radius.zero,
          bottomRight: stackedValue.isOuterNegative ? corner : Radius.zero,
        );
        canvas.drawRRect(rrect, paint);
        continue;
      }
      final double? value = _animatedValue(seriesIndex, i);
      if (value == null || value == 0) {
        continue;
      }
      final Rect rect = LabelGeometry.barRect(
        series: series,
        dataIndex: i,
        animatedValue: value,
        visibilityFactor: factor,
        xAxis: xAxis,
        yAxis: yAxis,
        slot: slot,
        slotCount: slotCount,
        plotRect: layout.plotRect,
        barWidthOverride: barWidthOverride,
      );
      if (rect.width <= 0 || rect.height <= 0) {
        continue;
      }
      final double radius = math.max(0, math.min(series.barRadius, math.min(rect.width, rect.height) / 2));
      final Radius corner = Radius.circular(radius);
      final bool positive = value > 0;
      final RRect rrect = RRect.fromRectAndCorners(
        rect,
        topLeft: positive ? corner : Radius.zero,
        topRight: positive ? corner : Radius.zero,
        bottomLeft: positive ? Radius.zero : corner,
        bottomRight: positive ? Radius.zero : corner,
      );
      canvas.drawRRect(rrect, paint);
    }
  }

  void _paintYAxisLabels(Canvas canvas, Map<int, List<AxisTickLayer>>? tickLayers) {
    if (tickLayers == null) {
      for (int i = 0; i < layout.yAxes.length; i++) {
        _paintYAxisLabelsFor(canvas, layout, i, layout.yAxes[i].labels, 1);
      }
      return;
    }
    for (int i = 0; i < layout.yAxes.length; i++) {
      final List<AxisTickLayer> layers = tickLayers[i] ?? const <AxisTickLayer>[];
      for (final AxisTickLayer layer in layers) {
        _paintYAxisLabelsFor(canvas, layer.layout, i, layer.labels, layer.opacity);
      }
    }
  }

  void _paintYAxisLabelsFor(
    Canvas canvas,
    ChartLayout current,
    int axisIndex,
    List<YAxisLabelLayout> labels,
    double opacity,
  ) {
    if (opacity <= 0.001) {
      return;
    }
    final YAxisLayout axis = current.yAxes[axisIndex];
    final bool onLeft = axis.position == YAxisPosition.left;
    for (final YAxisLabelLayout label in labels) {
      final TextPainter painter = _layoutText(label.text, opacity: opacity);
      final double dx = onLeft
          ? current.plotRect.left - chartYLabelGap - painter.width
          : current.plotRect.right + chartYLabelGap;
      final double maxDy = math.max(0.0, current.size.height - painter.height);
      // 过渡期间旧/新刻度值可能暂时超出插值值域：把标签中心钳制在绘图区上下边界内，
      // 让减小中的最小值在底部原位淡入，而不是掉到 X 轴标签区域里“消失”。
      final double centerY = axis.yOf(label.value).clamp(current.plotRect.top, current.plotRect.bottom).toDouble();
      final double dy = (centerY - painter.height / 2).clamp(0.0, maxDy).toDouble();
      painter.paint(canvas, Offset(math.max(0.0, dx), dy));
      painter.dispose();
    }
  }

  void _paintXAxisLabels(Canvas canvas) {
    for (final XAxisLayout axis in layout.xAxes) {
      final bool onBottom = axis.position == XAxisPosition.bottom;
      for (final XAxisLabelLayout label in axis.labels) {
        final TextPainter painter = _layoutText(label.text);
        final double maxDx = math.max(0.0, layout.size.width - painter.width);
        final double dx = (label.x - painter.width / 2).clamp(0.0, maxDx).toDouble();
        final double dy = onBottom
            ? layout.plotRect.bottom + chartXLabelGap
            : math.max(0.0, layout.plotRect.top - chartXLabelGap - painter.height);
        painter.paint(canvas, Offset(dx, dy));
        painter.dispose();
      }
    }
  }

  void _paintAxisNames(Canvas canvas) {
    final double dy = math.max(0.0, option.padding.top);
    for (final YAxisLayout axis in layout.yAxes) {
      final String? name = option.yAxes[axis.axisIndex].name;
      if (name == null || name.isEmpty) {
        continue;
      }
      final TextPainter painter = _layoutText(name);
      final double dx = axis.position == YAxisPosition.left
          ? layout.plotRect.left
          : layout.plotRect.right - painter.width;
      painter.paint(canvas, Offset(math.max(0.0, dx), dy));
      painter.dispose();
    }
  }

  void _paintCrosshair(Canvas canvas, SeriesStackResolver stackResolver) {
    final Paint linePaint = Paint()
      ..color = crosshairColor
      ..strokeWidth = 1
      ..style = PaintingStyle.stroke;
    const double dash = 4;
    const double gap = 4;

    for (int axisIndex = 0; axisIndex < layout.xAxes.length; axisIndex++) {
      final int? index = axisIndex < activeIndices.length ? activeIndices[axisIndex] : null;
      final XAxisLayout xAxis = layout.xAxes[axisIndex];
      if (index == null || !xAxis.isVisible(index)) {
        continue;
      }
      final double x = xAxis.xOf(index);
      double y = layout.plotRect.top;
      while (y < layout.plotRect.bottom) {
        final double end = math.min(y + dash, layout.plotRect.bottom);
        canvas.drawLine(Offset(x, y), Offset(x, end), linePaint);
        y += dash + gap;
      }
    }

    for (int i = 0; i < option.series.length; i++) {
      if (hiddenSeries.contains(i)) {
        continue;
      }
      final SeriesOption series = option.series[i];
      if (series is! LineSeriesOption) {
        continue;
      }
      final int axisIndex = series.xAxisIndex;
      if (axisIndex < 0 || axisIndex >= layout.xAxes.length || axisIndex >= activeIndices.length) {
        continue;
      }
      final int? index = activeIndices[axisIndex];
      if (index == null) {
        continue;
      }
      final XAxisLayout xAxis = layout.xAxes[axisIndex];
      if (!xAxis.isVisible(index)) {
        continue;
      }
      final double? value = _animatedValue(i, index);
      if (value == null) {
        continue;
      }
      final YAxisLayout yAxis = layout.yAxes[series.yAxisIndex];
      final double plottedValue = isStackedSeries(series) ? stackResolver.resolve(i, index).top : value;
      final double pointY = yAxis.yOf(plottedValue);
      if (pointY < layout.plotRect.top - 0.5 || pointY > layout.plotRect.bottom + 0.5) {
        continue;
      }
      final Offset center = Offset(xAxis.xOf(index), pointY);
      // 高亮点沿用折线自己的 symbol 形状与尺寸（按默认比例略放大），保证圆/方/三角/菱形一致。
      final LegendIconShape shape = series.symbolShape ?? LegendIconShape.circle;
      final double size = math.max(0.0, series.symbolSize);
      paintShapeInRect(
        canvas,
        Rect.fromCenter(center: center, width: size + 5, height: size + 5),
        shape,
        Paint()..color = surfaceColor,
      );
      paintShapeInRect(
        canvas,
        Rect.fromCenter(center: center, width: size + 2, height: size + 2),
        shape,
        Paint()..color = option.colorOf(i),
      );
    }
  }

  TextPainter _layoutText(String text, {double opacity = 1}) {
    TextStyle style = labelStyle;
    final Color? color = labelStyle.color;
    if (opacity < 1 && color != null) {
      style = labelStyle.copyWith(color: color.withValues(alpha: color.a * opacity.clamp(0.0, 1.0)));
    }
    return TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: textDirection,
      textScaler: textScaler,
      maxLines: 1,
    )..layout();
  }

  @override
  bool shouldRepaint(covariant ChartPainter oldDelegate) {
    return oldDelegate.option != option ||
        oldDelegate.layout != layout ||
        !listEquals(oldDelegate.activeIndices, activeIndices) ||
        !setEquals(oldDelegate.hiddenSeries, hiddenSeries) ||
        oldDelegate.labelStyle != labelStyle ||
        oldDelegate.dataLabelBaseStyle != dataLabelBaseStyle ||
        oldDelegate.gridColor != gridColor ||
        oldDelegate.crosshairColor != crosshairColor ||
        oldDelegate.surfaceColor != surfaceColor ||
        oldDelegate.textScaler != textScaler ||
        oldDelegate.textDirection != textDirection ||
        oldDelegate.animation != animation ||
        !identical(oldDelegate.fromData, fromData) ||
        !identical(oldDelegate.visibility, visibility) ||
        oldDelegate.axisTransition != axisTransition;
  }
}

/// Canvas 文本标签的绘制计划（仅在一次 paint 内使用）。
class _CanvasLabelPlan {
  const _CanvasLabelPlan({required this.key, required this.rect, required this.painter});

  final LabelKey key;
  final Rect rect;
  final TextPainter painter;
}
