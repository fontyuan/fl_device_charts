import 'dart:math' as math;

import 'package:fl_device_charts/src/model/chart_option.dart';
import 'package:fl_device_charts/src/render/chart_layout.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// 图表绘制层：网格、坐标轴、折线 / 柱状系列、十字线与高亮点。
///
/// 动画说明：
/// - [animation] 为数据过渡进度 0..1（入场动画从 0 生长，数据切换从 [fromData] 插值到新数据）；
/// - [visibility] 为各系列显隐动画因子 0..1（图例切换时淡入淡出 / 柱状从基线伸缩）；
/// - 两者变化通过 `repaint`（Listenable）驱动重绘，无需重建 Widget 树。
///
/// 绘制裁剪说明：
/// - 只遍历 `layout.firstIndex..layout.lastIndex` 的可见类目，窗口外的数据不会被计算与绘制；
/// - 折线为衔接边界额外读取至多 1 个相邻锚点，由 `canvas.clipRect(plotRect)` 保证窗口外不可见。
class ChartPainter extends CustomPainter {
  ChartPainter({
    required this.option,
    required this.layout,
    required this.labelStyle,
    required this.gridColor,
    required this.crosshairColor,
    required this.surfaceColor,
    required this.textScaler,
    required this.textDirection,
    this.activeIndex,
    this.hiddenSeries = const <int>{},
    this.animation,
    this.fromData = const <List<num?>>[],
    this.visibility,
    super.repaint,
  });

  final ChartOption option;
  final ChartLayout layout;
  final TextStyle labelStyle;
  final Color gridColor;
  final Color crosshairColor;

  /// 十字线高亮点的描边色（取主题 surface，避免硬编码白色）。
  final Color surfaceColor;
  final TextScaler textScaler;
  final TextDirection textDirection;

  /// 当前命中的类目索引；为 null 或不在可见窗口内时不绘制十字线。
  final int? activeIndex;

  /// 被图例隐藏（目标状态为隐藏）的系列索引集合。
  final Set<int> hiddenSeries;

  /// 数据过渡进度（0..1，已完成缓动）；为 null 时视为 1（无动画）。
  final Animation<double>? animation;

  /// 数据过渡起点（与 [option.series] 对齐），用于新旧数据插值。
  final List<List<num?>> fromData;

  /// 每个系列的显隐动画进度（0..1）；为 null 时全部视为 1。
  final List<double>? visibility;

  double get _progress => animation?.value ?? 1.0;

  double _factor(int seriesIndex) {
    final List<double>? factors = visibility;
    if (factors == null || seriesIndex < 0 || seriesIndex >= factors.length) {
      return 1;
    }
    return factors[seriesIndex].clamp(0.0, 1.0).toDouble();
  }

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
    final List<num?> target = option.series[seriesIndex].data;
    if (dataIndex < 0 || dataIndex >= target.length) {
      return null;
    }
    final num? raw = target[dataIndex];
    if (raw == null || !raw.isFinite) {
      return null;
    }
    final double to = raw.toDouble();
    final double t = _progress;
    if (t >= 1 || seriesIndex >= fromData.length) {
      return to;
    }
    final List<num?> fromSeries = fromData[seriesIndex];
    final double from = dataIndex < fromSeries.length ? (fromSeries[dataIndex]?.toDouble() ?? 0) : 0;
    final double safeFrom = from.isFinite ? from : 0;
    return safeFrom + (to - safeFrom) * t;
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (!layout.isDrawable) {
      return;
    }
    _paintGrid(canvas);
    _paintSeries(canvas);
    _paintYAxisLabels(canvas);
    _paintXAxisLabels(canvas);
    _paintAxisName(canvas);
    _paintCrosshair(canvas);
  }

  void _paintGrid(Canvas canvas) {
    final Paint paint = Paint()
      ..color = gridColor
      ..strokeWidth = 1
      ..style = PaintingStyle.stroke;
    for (final YAxisLabelLayout label in layout.yLabels) {
      canvas.drawLine(
        Offset(layout.plotRect.left, label.y),
        Offset(layout.plotRect.right, label.y),
        paint,
      );
    }
  }

  void _paintSeries(Canvas canvas) {
    canvas.save();
    canvas.clipRect(layout.plotRect);

    // 柱状分组槽位始终按全部柱状系列计算，避免图例显隐时其余柱子宽度跳变。
    final List<int> barIndices = <int>[
      for (int i = 0; i < option.series.length; i++)
        if (option.series[i] is BarSeriesOption) i,
    ];
    final Map<int, int> barSlots = <int, int>{
      for (int slot = 0; slot < barIndices.length; slot++) barIndices[slot]: slot,
    };

    for (int i = 0; i < option.series.length; i++) {
      final double factor = _factor(i);
      if (factor <= 0.001) {
        continue;
      }
      final SeriesOption series = option.series[i];
      final Color color = _withFactor(option.colorOf(i), factor);
      switch (series) {
        case BarSeriesOption():
          _paintBarSeries(canvas, series, color, i, barSlots[i] ?? 0, barIndices.length, factor);
        case LineSeriesOption():
          _paintLineSeries(canvas, series, color, i);
      }
    }
    canvas.restore();
  }

  void _paintLineSeries(Canvas canvas, LineSeriesOption series, Color color, int seriesIndex) {
    final int length = math.min(layout.totalCount, series.data.length);
    if (length <= 0 || layout.visibleCount <= 0) {
      return;
    }
    // 仅遍历可见窗口；向两侧多取至多 1 个相邻锚点让折线延伸到绘图区边缘（由 clipRect 裁剪）。
    final int start = math.max(0, layout.firstIndex - 1);
    final int end = math.min(length - 1, layout.lastIndex + 1);
    if (start > end) {
      return;
    }
    final List<List<Offset>> segments = <List<Offset>>[];
    final List<Offset> symbols = <Offset>[];
    List<Offset> current = <Offset>[];

    for (int i = start; i <= end; i++) {
      final double? value = _animatedValue(seriesIndex, i);
      if (value == null) {
        if (current.isNotEmpty) {
          segments.add(current);
          current = <Offset>[];
        }
        continue;
      }
      final Offset point = Offset(layout.xOfIndex(i), layout.yForValue(value));
      current.add(point);
      if (layout.isVisible(i)) {
        symbols.add(point);
      }
    }
    if (current.isNotEmpty) {
      segments.add(current);
    }
    if (segments.isEmpty) {
      return;
    }

    if (series.area) {
      _paintArea(canvas, segments, color, series.smooth);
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
      final double radius = series.symbolSize / 2;
      for (final Offset point in symbols) {
        canvas.drawCircle(point, radius, symbolPaint);
      }
    }
  }

  void _paintArea(Canvas canvas, List<List<Offset>> segments, Color color, bool smooth) {
    final Paint paint = Paint()
      ..color = color.withValues(alpha: color.a * 0.14)
      ..style = PaintingStyle.fill;
    final double zeroY = layout.yForValue(0).clamp(layout.plotRect.top, layout.plotRect.bottom).toDouble();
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
    if (!smooth || points.length < 3) {
      for (int i = 1; i < points.length; i++) {
        path.lineTo(points[i].dx, points[i].dy);
      }
      return path;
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
    return path;
  }

  void _paintBarSeries(
    Canvas canvas,
    BarSeriesOption series,
    Color color,
    int seriesIndex,
    int slot,
    int slotCount,
    double factor,
  ) {
    final int length = math.min(layout.totalCount, series.data.length);
    final double bandStep = layout.bandStep;
    if (length <= 0 || bandStep <= 0 || slotCount <= 0 || layout.visibleCount <= 0) {
      return;
    }
    final double defaultWidth = bandStep * 0.64 / slotCount;
    final double maxWidth = bandStep * 0.8 / slotCount;
    final double barWidth = math.min(series.barWidth ?? defaultWidth, maxWidth);
    if (barWidth <= 0) {
      return;
    }
    final double groupWidth = barWidth * slotCount;
    final double zeroY = layout.yForValue(0).clamp(layout.plotRect.top, layout.plotRect.bottom).toDouble();
    final Paint paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;
    final int start = math.max(0, layout.firstIndex);
    final int end = math.min(length - 1, layout.lastIndex);

    for (int i = start; i <= end; i++) {
      final double? value = _animatedValue(seriesIndex, i);
      if (value == null || value == 0) {
        continue;
      }
      final double centerX = layout.xOfIndex(i) - groupWidth / 2 + barWidth * (slot + 0.5);
      double valueY = layout.yForValue(value).clamp(layout.plotRect.top, layout.plotRect.bottom).toDouble();
      // 显隐动画期间柱体从 0 基线伸缩。
      valueY = zeroY + (valueY - zeroY) * factor;
      final double top = math.min(zeroY, valueY);
      final double bottom = math.max(zeroY, valueY);
      if (bottom - top <= 0) {
        continue;
      }
      final Rect rect = Rect.fromLTRB(centerX - barWidth / 2, top, centerX + barWidth / 2, bottom);
      final double radius = math.max(0, math.min(series.barRadius, math.min(barWidth, bottom - top) / 2));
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

  void _paintYAxisLabels(Canvas canvas) {
    for (final YAxisLabelLayout label in layout.yLabels) {
      final TextPainter painter = _layoutText(label.text);
      final double dx = layout.plotRect.left - chartYLabelGap - painter.width;
      final double maxDy = math.max(0.0, layout.size.height - painter.height);
      final double dy = (label.y - painter.height / 2).clamp(0.0, maxDy).toDouble();
      painter.paint(canvas, Offset(math.max(0.0, dx), dy));
      painter.dispose();
    }
  }

  void _paintXAxisLabels(Canvas canvas) {
    final double top = layout.plotRect.bottom + chartXLabelGap;
    for (final XAxisLabelLayout label in layout.xLabels) {
      final TextPainter painter = _layoutText(label.text);
      final double maxDx = math.max(0.0, layout.size.width - painter.width);
      final double dx = (label.x - painter.width / 2).clamp(0.0, maxDx).toDouble();
      painter.paint(canvas, Offset(dx, top));
      painter.dispose();
    }
  }

  void _paintAxisName(Canvas canvas) {
    final String? name = option.yAxis.name;
    if (name == null || name.isEmpty) {
      return;
    }
    final TextPainter painter = _layoutText(name);
    final double dy = math.max(0.0, layout.plotRect.top - chartAxisNameGap - painter.height);
    painter.paint(canvas, Offset(layout.plotRect.left, dy));
    painter.dispose();
  }

  void _paintCrosshair(Canvas canvas) {
    final int? index = activeIndex;
    if (index == null || !layout.isVisible(index)) {
      return;
    }
    final double x = layout.xOfIndex(index);
    final Paint linePaint = Paint()
      ..color = crosshairColor
      ..strokeWidth = 1
      ..style = PaintingStyle.stroke;
    const double dash = 4;
    const double gap = 4;
    double y = layout.plotRect.top;
    while (y < layout.plotRect.bottom) {
      final double end = math.min(y + dash, layout.plotRect.bottom);
      canvas.drawLine(Offset(x, y), Offset(x, end), linePaint);
      y += dash + gap;
    }

    for (int i = 0; i < option.series.length; i++) {
      if (hiddenSeries.contains(i)) {
        continue;
      }
      final SeriesOption series = option.series[i];
      if (series is! LineSeriesOption) {
        continue;
      }
      final double? value = _animatedValue(i, index);
      if (value == null) {
        continue;
      }
      final double pointY = layout.yForValue(value);
      if (pointY < layout.plotRect.top - 0.5 || pointY > layout.plotRect.bottom + 0.5) {
        continue;
      }
      final Offset center = Offset(x, pointY);
      canvas.drawCircle(center, 5.5, Paint()..color = surfaceColor);
      canvas.drawCircle(center, 4, Paint()..color = option.colorOf(i));
    }
  }

  TextPainter _layoutText(String text) {
    return TextPainter(
      text: TextSpan(text: text, style: labelStyle),
      textDirection: textDirection,
      textScaler: textScaler,
      maxLines: 1,
    )..layout();
  }

  @override
  bool shouldRepaint(covariant ChartPainter oldDelegate) {
    return oldDelegate.option != option ||
        oldDelegate.layout != layout ||
        oldDelegate.activeIndex != activeIndex ||
        !setEquals(oldDelegate.hiddenSeries, hiddenSeries) ||
        oldDelegate.labelStyle != labelStyle ||
        oldDelegate.gridColor != gridColor ||
        oldDelegate.crosshairColor != crosshairColor ||
        oldDelegate.surfaceColor != surfaceColor ||
        oldDelegate.textScaler != textScaler ||
        oldDelegate.textDirection != textDirection ||
        oldDelegate.animation != animation ||
        !identical(oldDelegate.fromData, fromData) ||
        !identical(oldDelegate.visibility, visibility);
  }
}
