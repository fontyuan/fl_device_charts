import 'dart:math' as math;

import 'package:fl_device_charts/src/core/nice_ticks.dart';
import 'package:fl_device_charts/src/model/chart_option.dart';
import 'package:fl_device_charts/src/model/chart_validation.dart';
import 'package:fl_device_charts/src/render/axis_transition.dart';
import 'package:fl_device_charts/src/render/chart_layout.dart';
import 'package:fl_device_charts/src/render/chart_painter.dart';
import 'package:fl_device_charts/src/render/label_assembly.dart';
import 'package:fl_device_charts/src/render/label_geometry.dart';
import 'package:fl_device_charts/src/render/legend_icon.dart';
import 'package:fl_device_charts/src/render/series_order.dart';
import 'package:fl_device_charts/src/render/zoom_window.dart';
import 'package:fl_device_charts/src/widget/label_layer.dart';
import 'package:flutter/material.dart';

/// 声明式图表组件，首期支持折线图、柱状图及二者组合。
///
/// 内置能力：
/// - 入场 / 数据切换动画（数值从起点插值到新值）；
/// - 图例切换系列显隐动画；
/// - [DataZoomOption] 横向平移窗口（拖动绘图区或底部滑块，窗口外不绘制）；
/// - 图例图形：圆 / 方 / 三角 / 菱形 / 自定义 builder；
/// - Tooltip 内容默认卡片或通过 [TooltipOption.builder] 自定义。
///
/// 组件必须有确定高度（由 [height] 指定），宽度默认撑满父容器。
/// 数据变化时请传入新的 [ChartOption] 实例，以便触发动画与重绘。
class ChartView extends StatefulWidget {
  const ChartView({
    super.key,
    required this.option,
    this.height = 240,
    this.width,
    this.animationDuration = const Duration(milliseconds: 450),
    this.legendAnimationDuration = const Duration(milliseconds: 250),
    this.emptyBuilder,
  });

  /// 图表配置。
  final ChartOption option;

  /// 图表总高度（含图例与 dataZoom 滑块区域）。
  final double height;

  /// 图表宽度，为 null 时撑满父容器。
  final double? width;

  /// 数据入场 / 数据切换动画时长；设为 [Duration.zero] 可关闭。
  final Duration animationDuration;

  /// 图例切换系列显隐的动画时长；设为 [Duration.zero] 可关闭。
  /// 双 Y 轴时图例显隐不改变刻度范围；单 Y 轴且范围变化时，数据位置过渡使用该时长的 2 倍：
  /// 范围变化 ≤ 30% 时值域/刻度平滑插值并交叉淡化；变化 > 30% 时刻度与网格直接切到最终位置，
  /// 仅系列与数据标签平滑移动，避免大跨度刻度（如 600→120）滑动或重影。
  final Duration legendAnimationDuration;

  /// 无数据时的占位构建器，默认显示“暂无数据”。
  final WidgetBuilder? emptyBuilder;

  @override
  State<ChartView> createState() => _ChartViewState();
}

class _ChartViewState extends State<ChartView> with TickerProviderStateMixin {
  late final AnimationController _dataController;
  late final AnimationController _visibilityController;
  late final AnimationController _axisController;
  late final Animation<double> _dataProgress;
  late final Listenable _repaint;

  Set<int> _hiddenSeries = <int>{};
  List<int?> _activeIndices = <int?>[];

  /// 数据过渡起点（与当前 option.series 对齐）。
  List<List<num?>> _fromData = const <List<num?>>[];

  /// 每个系列的显隐动画当前因子 0..1。
  List<double> _visibility = <double>[];
  List<double> _visibilityFrom = <double>[];
  List<double> _visibilityTo = <double>[];

  /// 横向可见窗口（0..1 归一化）。
  double _zoomStart = 0;
  double _zoomEnd = 1;

  /// 图例显隐动画期间用于 Y 轴刻度插值的起始隐藏集合；为 null 表示没有刻度过渡。
  Set<int>? _axisTransitionFromHidden;

  /// 连续切换图例时，用上一帧实际渲染的 layout 作为新过渡起点，避免跳回上一轮目标。
  ChartLayout? _axisTransitionFromLayout;

  /// 最近一帧实际渲染的 layout（含刻度插值结果），供连续图例切换续接使用。
  ChartLayout? _lastVisualLayout;

  /// 连续切换图例时承接的上一帧可见刻度层（含即时固定刻度与淡入淡出透明度）。
  Map<int, List<AxisTickLayer>>? _axisTransitionVisualFrom;

  /// 最近一帧实际渲染的 AxisTransition，用于中途切换时捕获其当前可见刻度层。
  AxisTransition? _lastRenderedAxisTransition;

  // 目标布局缓存键：Tooltip/高亮等只改变 activeIndices 的重建复用同一份布局，
  // 避免每次指针移动都重新扫描大数据系列或重算标签。
  ChartLayout? _targetLayoutCache;
  ChartOption? _layoutOption;
  Size? _layoutSize;
  TextStyle? _layoutLabelStyle;
  TextScaler? _layoutTextScaler;
  TextDirection? _layoutTextDirection;
  double? _layoutZoomStart;
  double? _layoutZoomEnd;
  Set<int> _layoutHiddenSeries = <int>{};

  @override
  void initState() {
    super.initState();
    _dataController = AnimationController(vsync: this, duration: widget.animationDuration);
    _visibilityController = AnimationController(vsync: this, duration: widget.legendAnimationDuration)
      ..value = 1;
    _axisController = AnimationController(vsync: this, duration: _axisTransitionDuration)
      ..value = 1
      ..addStatusListener(_handleAxisTransitionStatus);
    _dataProgress = _dataController.drive(CurveTween(curve: Curves.easeOutCubic));
    _repaint = Listenable.merge(<Listenable>[_dataController, _visibilityController]);
    _visibilityController.addListener(_applyVisibility);

    final int count = widget.option.series.length;
    _visibility = List<double>.filled(count, 1);
    _visibilityFrom = List<double>.of(_visibility);
    _visibilityTo = List<double>.of(_visibility);
    _fromData = _buildFromData(widget.option, null);
    _syncZoomFromOption(widget.option);
    _activeIndices = List<int?>.filled(widget.option.xAxes.length, null);
    _runDataAnimation();
  }

  @override
  void didUpdateWidget(covariant ChartView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_dataController.duration != widget.animationDuration) {
      _dataController.duration = widget.animationDuration;
    }
    if (_visibilityController.duration != widget.legendAnimationDuration) {
      _visibilityController.duration = widget.legendAnimationDuration;
    }
    if (_axisController.duration != _axisTransitionDuration) {
      _axisController.duration = _axisTransitionDuration;
    }

    final ChartOption option = widget.option;
    // 先按新 xAxes 长度迁移激活索引：保留共同索引、新轴补 null、移除轴丢弃；
    // 再在 tooltip 关闭时全部清空，否则剔除越界项。
    final List<int?> nextActive = List<int?>.filled(option.xAxes.length, null);
    for (int i = 0; i < option.xAxes.length && i < _activeIndices.length; i++) {
      nextActive[i] = _activeIndices[i];
    }
    if (!option.tooltip.show) {
      for (int i = 0; i < nextActive.length; i++) {
        nextActive[i] = null;
      }
    } else {
      for (int i = 0; i < nextActive.length; i++) {
        final int? index = nextActive[i];
        if (index != null && index >= option.xAxes[i].data.length) {
          nextActive[i] = null;
        }
      }
    }
    _activeIndices = nextActive;

    final int seriesCount = option.series.length;
    final Set<int> nextHidden = _hiddenSeries.where((int i) => i < seriesCount).toSet();
    if (nextHidden.length != _hiddenSeries.length) {
      _hiddenSeries = nextHidden;
    }
    if (_visibility.length != seriesCount) {
      _visibility = List<double>.generate(seriesCount, (int i) {
        if (i < _visibility.length) {
          return _visibility[i];
        }
        return _hiddenSeries.contains(i) ? 0 : 1;
      });
      _visibilityFrom = List<double>.of(_visibility);
      _visibilityTo = List<double>.of(_visibility);
    }

    if (!_sameSeriesData(oldWidget.option, option)) {
      _fromData = _buildFromData(option, oldWidget.option);
      _runDataAnimation();
    }

    final DataZoomOption? oldZoom = oldWidget.option.dataZoom;
    final DataZoomOption? newZoom = option.dataZoom;
    if (oldZoom?.start != newZoom?.start || oldZoom?.end != newZoom?.end) {
      _syncZoomFromOption(option);
    }

  }

  @override
  void dispose() {
    _visibilityController.removeListener(_applyVisibility);
    _visibilityController.dispose();
    _axisController.removeStatusListener(_handleAxisTransitionStatus);
    _axisController.dispose();
    _dataController.dispose();
    super.dispose();
  }

  /// Y 轴刻度过渡时长：比图例显隐更慢（2 倍）且用 easeInOutCubic，
  /// 避免 600→120 这类大范围变化在 250ms 内快速滑动。
  Duration get _axisTransitionDuration =>
      Duration(microseconds: widget.legendAnimationDuration.inMicroseconds * 2);

  void _runDataAnimation() {
    if (widget.animationDuration <= Duration.zero) {
      _dataController.value = 1;
      return;
    }
    _dataController.forward(from: 0);
  }

  void _applyVisibility() {
    final double t = Curves.easeOutCubic.transform(_visibilityController.value);
    for (int i = 0; i < _visibility.length; i++) {
      final double from = i < _visibilityFrom.length ? _visibilityFrom[i] : _visibility[i];
      final double to = i < _visibilityTo.length ? _visibilityTo[i] : _visibility[i];
      _visibility[i] = from + (to - from) * t;
    }
  }

  void _handleAxisTransitionStatus(AnimationStatus status) {
    // forward(from: 0) 会先把 value 设为 0 并短暂报告 dismissed，不能把它当作动画结束。
    if (status != AnimationStatus.completed) {
      return;
    }
    if (_axisTransitionFromHidden == null &&
        _axisTransitionFromLayout == null &&
        _axisTransitionVisualFrom == null) {
      return;
    }
    setState(() {
      _axisTransitionFromHidden = null;
      _axisTransitionFromLayout = null;
      _axisTransitionVisualFrom = null;
      _lastRenderedAxisTransition = null;
    });
  }

  void _syncZoomFromOption(ChartOption option) {
    final DataZoomOption? zoom = option.dataZoom;
    if (zoom == null) {
      _zoomStart = 0;
      _zoomEnd = 1;
      return;
    }
    final ({double start, double end}) normalized = normalizeZoomWindow(zoom.start, zoom.end);
    _zoomStart = normalized.start;
    _zoomEnd = normalized.end;
  }

  List<List<num?>> _buildFromData(ChartOption next, ChartOption? previous) {
    return <List<num?>>[
      for (int i = 0; i < next.series.length; i++) _fromSeriesData(next, previous, i),
    ];
  }

  List<num?> _fromSeriesData(ChartOption next, ChartOption? previous, int index) {
    final List<num?> target = next.series[index].data;
    final List<num?>? prev =
        previous != null && index < previous.series.length ? previous.series[index].data : null;
    return <num?>[
      for (int j = 0; j < target.length; j++)
        if (prev != null && j < prev.length && prev[j] != null && prev[j]!.isFinite) prev[j] else 0,
    ];
  }

  bool _sameSeriesData(ChartOption a, ChartOption b) {
    if (a.series.length != b.series.length) {
      return false;
    }
    for (int i = 0; i < a.series.length; i++) {
      final List<num?> da = a.series[i].data;
      final List<num?> db = b.series[i].data;
      if (identical(da, db)) {
        continue;
      }
      if (da.length != db.length) {
        return false;
      }
      for (int j = 0; j < da.length; j++) {
        final num? x = da[j];
        final num? y = db[j];
        if (x == y) {
          continue;
        }
        if (x == null || y == null || x.toDouble() != y.toDouble()) {
          return false;
        }
      }
    }
    return true;
  }

  bool get _isEmpty {
    final ChartOption option = widget.option;
    if (option.series.isEmpty) {
      return true;
    }
    if (option.xAxes.every((CategoryAxisOption axis) => axis.data.isEmpty)) {
      return true;
    }
    return option.series.every(
      (SeriesOption series) => series.data.every((num? value) => value == null || !value.isFinite),
    );
  }

  void _toggleSeries(int index) {
    final Set<int> next = Set<int>.from(_hiddenSeries);
    if (!next.remove(index)) {
      next.add(index);
    }
    setState(() {
      if (widget.legendAnimationDuration > Duration.zero) {
        if (_axisController.isAnimating && _lastVisualLayout != null) {
          _axisTransitionFromLayout = _lastVisualLayout;
          _axisTransitionVisualFrom = _lastRenderedAxisTransition?.captureVisualState();
          _axisTransitionFromHidden = null;
        } else {
          _axisTransitionFromLayout = null;
          _axisTransitionVisualFrom = null;
          _axisTransitionFromHidden = _hiddenSeries;
        }
      } else {
        _axisTransitionFromHidden = null;
        _axisTransitionFromLayout = null;
        _axisTransitionVisualFrom = null;
        _lastRenderedAxisTransition = null;
      }
      _hiddenSeries = next;
    });
    _startVisibilityAnimation();
    if (widget.legendAnimationDuration > Duration.zero) {
      _axisController.duration = _axisTransitionDuration;
      _axisController.forward(from: 0);
    } else {
      _axisController.value = 1;
    }
  }

  void _startVisibilityAnimation() {
    final int count = widget.option.series.length;
    _visibilityFrom = List<double>.generate(
      count,
      (int i) => i < _visibility.length ? _visibility[i] : 1,
    );
    _visibilityTo = <double>[
      for (int i = 0; i < count; i++) _hiddenSeries.contains(i) ? 0 : 1,
    ];
    if (widget.legendAnimationDuration <= Duration.zero) {
      _visibilityController.value = 1;
      _applyVisibility();
      return;
    }
    _visibilityController.forward(from: 0);
  }

  void _handlePointer(Offset localPosition, ChartLayout layout) {
    if (!widget.option.tooltip.show || !layout.isDrawable) {
      return;
    }
    final Rect plot = layout.plotRect;
    if (localPosition.dx < plot.left || localPosition.dx > plot.right) {
      return;
    }
    final int? axisIndex = _pickAxisForPointer(localPosition, layout);
    final List<int?> next = List<int?>.filled(layout.xAxes.length, null);
    if (axisIndex != null) {
      next[axisIndex] = layout.xAxes[axisIndex].indexAtX(localPosition.dx);
    }
    bool changed = next.length != _activeIndices.length;
    if (!changed) {
      for (int i = 0; i < next.length; i++) {
        if (next[i] != _activeIndices[i]) {
          changed = true;
          break;
        }
      }
    }
    if (!changed) {
      return;
    }
    setState(() {
      _activeIndices = next;
    });
  }

  /// 为指针位置选择唯一一条 X 轴：优先命中绘制顺序最上层的可见系列，
  /// 未命中任何系列时退回到类目中心距离最近的轴。
  int? _pickAxisForPointer(Offset localPosition, ChartLayout layout) {
    final ChartOption option = widget.option;
    final BarSlotLayout barLayout = computeBarSlotLayout(option);
    final List<int> order = seriesDrawOrder(option);
    for (int oi = order.length - 1; oi >= 0; oi--) {
      final int seriesIndex = order[oi];
      if (_hiddenSeries.contains(seriesIndex)) {
        continue;
      }
      final double factor = LabelGeometry.visibilityFactor(
        visibility: _visibility,
        seriesIndex: seriesIndex,
      );
      if (factor <= labelVisibilityEpsilon) {
        continue;
      }
      final SeriesOption series = option.series[seriesIndex];
      final XAxisLayout xAxis = layout.xAxes[series.xAxisIndex];
      final YAxisLayout yAxis = layout.yAxes[series.yAxisIndex];
      final int? dataIndex = xAxis.indexAtX(localPosition.dx);
      if (dataIndex == null || !xAxis.isVisible(dataIndex) || dataIndex >= series.data.length) {
        continue;
      }
      final double? animated = LabelGeometry.animatedValue(
        fromData: _fromData,
        series: series,
        seriesIndex: seriesIndex,
        dataIndex: dataIndex,
        progress: _dataProgress.value,
      );
      if (animated == null) {
        continue;
      }
      if (series is BarSeriesOption) {
        if (animated == 0) {
          continue;
        }
        final Rect rect = LabelGeometry.barRect(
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
        if (rect.width > 0 && rect.height > 0 && rect.inflate(2).contains(localPosition)) {
          return series.xAxisIndex;
        }
      } else if (series is LineSeriesOption) {
        final Offset point = Offset(xAxis.xOf(dataIndex), yAxis.yOf(animated));
        final double hitRadius = math.max(series.symbolSize + 6, 14);
        if (point.dy >= layout.plotRect.top - hitRadius &&
            point.dy <= layout.plotRect.bottom + hitRadius &&
            (localPosition - point).distance <= hitRadius) {
          return series.xAxisIndex;
        }
      }
    }
    int? bestAxis;
    double bestDistance = double.infinity;
    for (int axisIndex = 0; axisIndex < layout.xAxes.length; axisIndex++) {
      final XAxisLayout axis = layout.xAxes[axisIndex];
      final int? index = axis.indexAtX(localPosition.dx);
      if (index == null) {
        continue;
      }
      final double distance = (axis.xOf(index) - localPosition.dx).abs();
      if (distance < bestDistance) {
        bestDistance = distance;
        bestAxis = axisIndex;
      }
    }
    return bestAxis;
  }

  void _hideTooltip() {
    if (!_activeIndices.any((int? index) => index != null)) {
      return;
    }
    setState(() {
      _activeIndices = List<int?>.filled(_activeIndices.length, null);
    });
  }

  void _panZoomByPixels(double dx, ChartLayout layout) {
    if (widget.option.dataZoom == null || layout.plotRect.width <= 0) {
      return;
    }
    final double span = _zoomEnd - _zoomStart;
    if (span >= 1) {
      return;
    }
    _setZoomStart(_zoomStart - dx / layout.plotRect.width * span);
  }

  void _panZoomByFraction(double deltaFraction) {
    final double span = _zoomEnd - _zoomStart;
    if (span >= 1) {
      return;
    }
    _setZoomStart(_zoomStart + deltaFraction);
  }

  void _centerZoomAt(double fraction) {
    final double span = _zoomEnd - _zoomStart;
    if (span >= 1 || span <= 0) {
      return;
    }
    _setZoomStart(fraction - span / 2);
  }

  void _setZoomStart(double value) {
    final double span = _zoomEnd - _zoomStart;
    final double maxStart = math.max(0.0, 1.0 - span);
    final double newStart = value.clamp(0.0, maxStart).toDouble();
    if ((newStart - _zoomStart).abs() < 1e-9) {
      return;
    }
    setState(() {
      _zoomStart = newStart;
      _zoomEnd = newStart + span;
    });
  }

  ChartLayout _resolveTargetLayout({
    required ChartOption option,
    required Size size,
    required TextStyle labelStyle,
    required TextScaler textScaler,
    required TextDirection textDirection,
  }) {
    final ChartLayout? cached = _targetLayoutCache;
    if (cached != null &&
        identical(option, _layoutOption) &&
        size == _layoutSize &&
        labelStyle == _layoutLabelStyle &&
        textScaler == _layoutTextScaler &&
        textDirection == _layoutTextDirection &&
        _zoomStart == _layoutZoomStart &&
        _zoomEnd == _layoutZoomEnd &&
        _hiddenSeries.length == _layoutHiddenSeries.length &&
        _hiddenSeries.containsAll(_layoutHiddenSeries)) {
      return cached;
    }
    final ChartLayout layout = computeChartLayout(
      size: size,
      option: option,
      labelStyle: labelStyle,
      textScaler: textScaler,
      textDirection: textDirection,
      zoomStart: _zoomStart,
      zoomEnd: _zoomEnd,
      hiddenSeries: _hiddenSeries,
    );
    _targetLayoutCache = layout;
    _layoutOption = option;
    _layoutSize = size;
    _layoutLabelStyle = labelStyle;
    _layoutTextScaler = textScaler;
    _layoutTextDirection = textDirection;
    _layoutZoomStart = _zoomStart;
    _layoutZoomEnd = _zoomEnd;
    _layoutHiddenSeries = Set<int>.of(_hiddenSeries);
    return layout;
  }

  @override
  Widget build(BuildContext context) {
    final ChartOption option = widget.option;
    validateChartOption(option);
    final ThemeData theme = Theme.of(context);
    final ColorScheme colorScheme = theme.colorScheme;
    final TextStyle baseLabel = theme.textTheme.labelSmall ?? const TextStyle(fontSize: 11, height: 1.2);
    final TextStyle labelStyle = baseLabel.copyWith(color: colorScheme.onSurfaceVariant).merge(option.axisLabelStyle);
    final TextScaler textScaler = MediaQuery.textScalerOf(context);
    final TextDirection textDirection = Directionality.of(context);

    if (_isEmpty) {
      return SizedBox(
        width: widget.width ?? double.infinity,
        height: widget.height,
        child: widget.emptyBuilder?.call(context) ??
            Center(child: Text('暂无数据', style: labelStyle)),
      );
    }

    final DataZoomOption? zoom = option.dataZoom;
    final bool showLegend = option.legend.show;
    final bool hasWidgetLabels = option.series.any(
      (SeriesOption series) => series.label.show && series.label.builder != null,
    );
    return SizedBox(
      width: widget.width ?? double.infinity,
      height: widget.height,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (showLegend) _buildLegend(option, labelStyle),
          Expanded(
            child: LayoutBuilder(
              builder: (BuildContext context, BoxConstraints constraints) {
                final Size size = Size(
                  constraints.maxWidth.isFinite ? constraints.maxWidth : 0,
                  constraints.maxHeight.isFinite ? constraints.maxHeight : 0,
                );
                final ChartLayout targetLayout = _resolveTargetLayout(
                  option: option,
                  size: size,
                  labelStyle: labelStyle,
                  textScaler: textScaler,
                  textDirection: textDirection,
                );
                final ChartLayout? fromLayoutOverride = _axisTransitionFromLayout;
                final Set<int>? fromHidden = _axisTransitionFromHidden;
                final ChartLayout? rawFromLayout = fromLayoutOverride ??
                    (fromHidden == null
                        ? null
                        : computeChartLayout(
                            size: size,
                            option: option,
                            labelStyle: labelStyle,
                            textScaler: textScaler,
                            textDirection: textDirection,
                            zoomStart: _zoomStart,
                            zoomEnd: _zoomEnd,
                            hiddenSeries: fromHidden,
                          ));
                final ChartLayout? fromLayout = rawFromLayout != null &&
                        AxisTransition.hasDifferentYAxisRanges(rawFromLayout, targetLayout)
                    ? rawFromLayout
                    : null;
                final Map<int, List<AxisTickLayer>>? visualFrom =
                    fromLayout != null ? _axisTransitionVisualFrom : null;

                Widget buildStack(double progress) {
                  final double t = progress.clamp(0.0, 1.0).toDouble();
                  final AxisTransition? axisTransition =
                      fromLayout != null && t < 1
                          ? AxisTransition(
                              from: fromLayout,
                              to: targetLayout,
                              progress: t,
                              visualFrom: visualFrom,
                            )
                          : null;
                  final ChartLayout layout = axisTransition?.currentLayout ?? targetLayout;
                  _lastVisualLayout = layout;
                  _lastRenderedAxisTransition = axisTransition;
                  final List<int?> activeIndices =
                      option.tooltip.show ? _activeIndices : const <int?>[];
                  final ChartTooltipData? tooltipData = option.tooltip.show && layout.isDrawable
                      ? _buildTooltipData(option, layout)
                      : null;
                  final double span = _zoomEnd - _zoomStart;
                  final bool canPan = zoom != null && span < 1 - 1e-6;
                  return Stack(
                    children: <Widget>[
                      Positioned.fill(
                        child: RepaintBoundary(
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTapDown: (TapDownDetails details) => _handlePointer(details.localPosition, layout),
                            onHorizontalDragStart: canPan
                                ? null
                                : (DragStartDetails details) => _handlePointer(details.localPosition, layout),
                            onHorizontalDragUpdate: canPan
                                ? (DragUpdateDetails details) => _panZoomByPixels(details.delta.dx, layout)
                                : (DragUpdateDetails details) => _handlePointer(details.localPosition, layout),
                            onLongPressStart: (LongPressStartDetails details) =>
                                _handlePointer(details.localPosition, layout),
                            onLongPressMoveUpdate: (LongPressMoveUpdateDetails details) =>
                                _handlePointer(details.localPosition, layout),
                            child: CustomPaint(
                              painter: ChartPainter(
                                option: option,
                                layout: layout,
                                labelStyle: labelStyle,
                                dataLabelBaseStyle: baseLabel,
                                gridColor: option.gridColor ?? colorScheme.outlineVariant,
                                crosshairColor: colorScheme.outline,
                                surfaceColor: colorScheme.surface,
                                textScaler: textScaler,
                                textDirection: textDirection,
                                activeIndices: activeIndices,
                                hiddenSeries: _hiddenSeries,
                                animation: _dataProgress,
                                fromData: _fromData,
                                visibility: _visibility,
                                axisTransition: axisTransition,
                                repaint: _repaint,
                              ),
                              child: const SizedBox.expand(),
                            ),
                          ),
                        ),
                      ),
                      if (layout.isDrawable && hasWidgetLabels)
                        Positioned.fromRect(
                          rect: layout.plotRect,
                          child: IgnorePointer(
                            child: ClipRect(
                              child: ListenableBuilder(
                                listenable: _repaint,
                                builder: (BuildContext context, Widget? child) =>
                                    _buildWidgetLabelLayer(context, option, layout),
                              ),
                            ),
                          ),
                        ),
                      if (tooltipData != null)
                        Positioned.fill(
                          child: _buildTooltipOverlay(
                            context: context,
                            option: option,
                            layout: layout,
                            data: tooltipData,
                            labelStyle: labelStyle,
                          ),
                        ),
                    ],
                  );
                }

                if (fromLayout == null) {
                  return buildStack(1);
                }
                return AnimatedBuilder(
                  animation: _axisController,
                  builder: (BuildContext context, Widget? child) {
                    final double t = Curves.easeInOutCubic.transform(_axisController.value);
                    return buildStack(t);
                  },
                );
              },
            ),
          ),
          if (zoom != null && zoom.showSlider)
            KeyedSubtree(
              key: const ValueKey<String>('fl_device_charts_data_zoom_slider'),
              child: _buildZoomSlider(context, zoom),
            ),
        ],
      ),
    );
  }

  Widget _buildZoomSlider(BuildContext context, DataZoomOption zoom) {
    final ChartDataZoomSliderBuilder? builder = zoom.sliderBuilder;
    if (builder != null) {
      return builder(
        context,
        ChartDataZoomSliderData(
          start: _zoomStart,
          end: _zoomEnd,
          panByFraction: _panZoomByFraction,
          jumpTo: _centerZoomAt,
        ),
      );
    }
    return _DataZoomSlider(
      zoom: zoom,
      start: _zoomStart,
      end: _zoomEnd,
      onDragFraction: _panZoomByFraction,
      onTapFraction: _centerZoomAt,
    );
  }

  Widget _buildLegend(ChartOption option, TextStyle labelStyle) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Wrap(
        spacing: option.legend.spacing,
        runSpacing: 6,
        children: <Widget>[
          for (int i = 0; i < option.series.length; i++)
            _LegendItem(
              key: ValueKey<String>('fl_device_charts_legend_$i'),
              color: option.colorOf(i),
              label: option.series[i].name,
              active: !_hiddenSeries.contains(i),
              labelStyle: labelStyle,
              shape: _legendShapeFor(option, i),
              iconSize: option.legend.iconSize,
              iconBuilder: option.series[i].legendIconBuilder ?? option.legend.iconBuilder,
              onTap: () => _toggleSeries(i),
            ),
        ],
      ),
    );
  }

  LegendIconShape _legendShapeFor(ChartOption option, int seriesIndex) {
    final SeriesOption series = option.series[seriesIndex];
    final LegendIconShape? explicit = series.legendIconShape;
    if (explicit != null) {
      return explicit;
    }
    final LegendIconShape? global = option.legend.iconShape;
    if (global != null) {
      return global;
    }
    if (series is LineSeriesOption) {
      return series.symbolShape ?? LegendIconShape.circle;
    }
    return LegendIconShape.circle;
  }

  Widget _buildWidgetLabelLayer(BuildContext context, ChartOption option, ChartLayout layout) {
    final BarSlotLayout barLayout = computeBarSlotLayout(option);
    final List<WidgetLabelPlacement> placements = <WidgetLabelPlacement>[];
    final List<Widget> children = <Widget>[];
    final List<LabelItemPlan> items = buildVisibleLabelItems(
      option: option,
      layout: layout,
      fromData: _fromData,
      progress: _dataProgress.value,
      visibility: _visibility,
      barLayout: barLayout,
      forWidgetLabels: true,
    );
    for (final LabelItemPlan item in items) {
      final ChartLabelBuilder builder = item.data.series.label.builder!;
      placements.add(
        WidgetLabelPlacement(
          key: item.key,
          anchor: item.anchor,
          resolvedPosition: item.resolvedPosition,
          factor: item.factor,
        ),
      );
      children.add(
        Opacity(
          opacity: item.factor,
          child: KeyedSubtree(
            key: ValueKey<String>(
              'fl_device_charts_widget_label_${item.data.seriesIndex}_${item.data.dataIndex}',
            ),
            child: builder(context, item.data),
          ),
        ),
      );
    }
    return WidgetLabelLayer(plotRect: layout.plotRect, placements: placements, children: children);
  }

  ChartTooltipData? _buildTooltipData(ChartOption option, ChartLayout layout) {
    final List<ChartTooltipGroup> groups = <ChartTooltipGroup>[];
    for (int axisIndex = 0; axisIndex < layout.xAxes.length; axisIndex++) {
      final int? index = axisIndex < _activeIndices.length ? _activeIndices[axisIndex] : null;
      if (index == null) {
        continue;
      }
      final XAxisLayout xAxis = layout.xAxes[axisIndex];
      if (!xAxis.isVisible(index)) {
        continue;
      }
      final List<ChartTooltipItem> items = <ChartTooltipItem>[];
      for (int i = 0; i < option.series.length; i++) {
        if (_hiddenSeries.contains(i)) {
          continue;
        }
        final SeriesOption series = option.series[i];
        // 每个分组只包含绑定到该 X 轴的系列，不串轴、不重复。
        if (series.xAxisIndex != axisIndex) {
          continue;
        }
        if (index >= series.data.length) {
          continue;
        }
        final num? raw = series.data[index];
        if (raw == null || !raw.isFinite) {
          continue;
        }
        final String Function(num value) formatter =
            option.yAxes[series.yAxisIndex].formatter ?? formatAxisNumber;
        items.add(
          ChartTooltipItem(
            seriesIndex: i,
            series: series,
            name: series.name,
            value: raw,
            color: option.colorOf(i),
            formattedValue: formatter(raw),
          ),
        );
      }
      if (items.isEmpty) {
        continue;
      }
      groups.add(
        ChartTooltipGroup(
          xAxisIndex: axisIndex,
          index: index,
          category: option.xAxes[axisIndex].data[index],
          items: items,
        ),
      );
    }
    if (groups.isEmpty) {
      return null;
    }
    return ChartTooltipData(groups: groups);
  }

  Widget _buildTooltipOverlay({
    required BuildContext context,
    required ChartOption option,
    required ChartLayout layout,
    required ChartTooltipData data,
    required TextStyle labelStyle,
  }) {
    final ChartTooltipGroup first = data.groups.first;
    final Widget child = option.tooltip.builder?.call(context, data) ??
        _TooltipCard(
          groups: <_TooltipGroup>[
            for (final ChartTooltipGroup group in data.groups)
              _TooltipGroup(
                title: group.category,
                rows: <_TooltipRow>[
                  for (final ChartTooltipItem item in group.items)
                    _TooltipRow(color: item.color, name: item.name, value: item.formattedValue),
                ],
              ),
          ],
          labelStyle: labelStyle,
        );
    final Widget card = KeyedSubtree(
      key: const ValueKey<String>('fl_device_charts_tooltip'),
      child: child,
    );
    // TapRegion 始终包住卡片：tapOutside 时监听外部按下隐藏 Tooltip；
    // alwaysShow 时不监听外部点击，但卡片仍吸收点击，避免穿透到图表改选数据点。
    final Widget content = TapRegion(
      behavior: HitTestBehavior.opaque,
      onTapOutside: option.tooltip.dismissMode == TooltipDismissMode.tapOutside
          ? (PointerDownEvent event) => _hideTooltip()
          : null,
      child: IgnorePointer(child: card),
    );
    return CustomSingleChildLayout(
      delegate: _TooltipLayoutDelegate(
        anchor: Offset(
          layout.xAxes[first.xAxisIndex].xOf(first.index),
          layout.plotRect.center.dy,
        ),
      ),
      child: content,
    );
  }
}

class _LegendItem extends StatelessWidget {
  const _LegendItem({
    super.key,
    required this.color,
    required this.label,
    required this.active,
    required this.labelStyle,
    required this.shape,
    required this.iconSize,
    required this.iconBuilder,
    required this.onTap,
  });

  final Color color;
  final String label;
  final bool active;
  final TextStyle labelStyle;
  final LegendIconShape shape;
  final double iconSize;
  final ChartLegendIconBuilder? iconBuilder;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final Color iconColor = active ? color : colorScheme.outlineVariant;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            ChartLegendIcon(
              shape: shape,
              color: iconColor,
              size: iconSize,
              builder: iconBuilder,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: labelStyle.copyWith(color: active ? colorScheme.onSurface : colorScheme.outline),
            ),
          ],
        ),
      ),
    );
  }
}

class _DataZoomSlider extends StatelessWidget {
  const _DataZoomSlider({
    required this.zoom,
    required this.start,
    required this.end,
    required this.onDragFraction,
    required this.onTapFraction,
  });

  final DataZoomOption zoom;
  final double start;
  final double end;

  /// 拖动时回调的相对位移（占轨道宽度的比例，向右为正）。
  final ValueChanged<double> onDragFraction;

  /// 点击轨道时回调的点击位置比例（0..1），用于把窗口中心跳到该位置。
  final ValueChanged<double> onTapFraction;

  @override
  Widget build(BuildContext context) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final double height = math.max(zoom.trackHeight, zoom.height);
    final double trackHeight = math.max(1.0, math.min(zoom.trackHeight, height));
    final double windowHeight = math.max(trackHeight, math.min(height, math.max(16.0, trackHeight + 8)));
    final Color trackColor = zoom.trackColor ?? colorScheme.surfaceContainerHighest;
    final Color selectedColor = zoom.selectedColor ?? colorScheme.primary.withValues(alpha: 0.28);
    final Color borderColor = zoom.borderColor ?? colorScheme.primary.withValues(alpha: 0.7);
    return Padding(
      padding: zoom.padding,
      child: SizedBox(
        height: height,
        child: LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            final double width = constraints.maxWidth;
            if (width <= 0) {
              return const SizedBox.shrink();
            }
            final double left = (start.clamp(0.0, 1.0) * width).toDouble();
            final double right = (end.clamp(0.0, 1.0) * width).toDouble();
            final double windowWidth = math.min(width, math.max(8.0, right - left));
            final double windowLeft = left.clamp(0.0, math.max(0.0, width - windowWidth)).toDouble();
            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onHorizontalDragUpdate: (DragUpdateDetails details) =>
                  onDragFraction(details.delta.dx / width),
              onTapDown: (TapDownDetails details) => onTapFraction(
                (details.localPosition.dx / width).clamp(0.0, 1.0).toDouble(),
              ),
              child: Stack(
                children: <Widget>[
                  Positioned(
                    left: 0,
                    right: 0,
                    top: (height - trackHeight) / 2,
                    height: trackHeight,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: trackColor,
                        borderRadius: BorderRadius.circular(zoom.trackRadius),
                      ),
                    ),
                  ),
                  Positioned(
                    left: windowLeft,
                    top: (height - windowHeight) / 2,
                    width: windowWidth,
                    height: windowHeight,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: selectedColor,
                        borderRadius: BorderRadius.circular(zoom.windowRadius),
                        border: zoom.borderWidth > 0
                            ? Border.all(color: borderColor, width: zoom.borderWidth)
                            : null,
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _TooltipRow {
  const _TooltipRow({required this.color, required this.name, required this.value});

  final Color color;
  final String name;
  final String value;
}

class _TooltipGroup {
  const _TooltipGroup({required this.title, required this.rows});

  final String title;
  final List<_TooltipRow> rows;
}

class _TooltipCard extends StatelessWidget {
  const _TooltipCard({
    required this.groups,
    required this.labelStyle,
  });

  final List<_TooltipGroup> groups;
  final TextStyle labelStyle;

  @override
  Widget build(BuildContext context) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colorScheme.surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: colorScheme.outlineVariant),
        boxShadow: const <BoxShadow>[
          BoxShadow(color: Color(0x14000000), blurRadius: 12, offset: Offset(0, 4)),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            for (int g = 0; g < groups.length; g++) ...<Widget>[
              if (g > 0) const SizedBox(height: 8),
              Text(
                groups[g].title,
                style: labelStyle.copyWith(color: colorScheme.onSurface, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 4),
              for (final _TooltipRow row in groups[g].rows)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(color: row.color, shape: BoxShape.circle),
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          row.name,
                          overflow: TextOverflow.ellipsis,
                          style: labelStyle.copyWith(color: colorScheme.onSurfaceVariant),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Text(
                        row.value,
                        style: labelStyle.copyWith(
                          color: colorScheme.onSurface,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

class _TooltipLayoutDelegate extends SingleChildLayoutDelegate {
  const _TooltipLayoutDelegate({required this.anchor});

  /// 十字线在图表区域中的锚点（类目中心 X、绘图区中心 Y）。
  final Offset anchor;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) => constraints.loosen();

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    const double gap = 12;
    const double edge = 4;
    double dx = anchor.dx + gap;
    if (dx + childSize.width > size.width - edge) {
      dx = anchor.dx - gap - childSize.width;
    }
    final double maxDx = math.max(edge, size.width - childSize.width - edge);
    dx = dx.clamp(edge, maxDx).toDouble();
    final double maxDy = math.max(edge, size.height - childSize.height - edge);
    final double dy = (anchor.dy - childSize.height / 2).clamp(edge, maxDy).toDouble();
    return Offset(dx, dy);
  }

  @override
  bool shouldRelayout(covariant _TooltipLayoutDelegate oldDelegate) => oldDelegate.anchor != anchor;
}
