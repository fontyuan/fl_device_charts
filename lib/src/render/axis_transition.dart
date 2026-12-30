import 'dart:math' as math;

import 'package:fl_device_charts/src/core/nice_ticks.dart';
import 'package:fl_device_charts/src/render/chart_layout.dart';

/// 某一帧中可见的一组 Y 轴刻度/网格层：标签文本、坐标映射与当前不透明度。
///
/// [layout] 提供该层刻度标签的 `yOf` 映射、绘图区与画布尺寸；快速连续切换图例时，
/// 旧过渡的可见层会原样作为新过渡的起点淡出，避免已固定在目标位置的刻度或交叉淡化中的
/// 旧刻度瞬跳。
class AxisTickLayer {
  const AxisTickLayer({
    required this.labels,
    required this.layout,
    required this.opacity,
  });

  /// 该层的刻度标签集合（含文本与数值）。
  final List<YAxisLabelLayout> labels;

  /// 该层的坐标映射与绘图区布局。
  final ChartLayout layout;

  /// 该层当前不透明度（0..1）。
  final double opacity;
}

/// Y 轴刻度过渡配置：承载图例切换时旧/新布局、过渡进度与大跨度刻度轴的即时切换判定。
///
/// [ChartView] 在图例显隐导致单 Y 轴范围变化时创建并随动画帧更新，[ChartPainter] 用它
/// 插值数据映射、交叉淡化刻度/网格线，或让大跨度轴的刻度直接固定在最终位置。
class AxisTransition {
  AxisTransition({
    required this.from,
    required this.to,
    required double progress,
    Map<int, List<AxisTickLayer>>? visualFrom,
  })  : progress = progress.clamp(0.0, 1.0).toDouble(),
        immediateAxisIndices = Set<int>.unmodifiable(_instantYAxisIndices(from, to)),
        _visualFrom = visualFrom;

  /// 起始布局（图例切换前的 Y 轴范围）。
  final ChartLayout from;

  /// 目标布局（图例切换完成后的 Y 轴范围）。
  final ChartLayout to;

  /// 过渡进度 0..1（已缓动）；0 表示 [from]，1 表示 [to]。
  final double progress;

  /// 变化幅度超过 [instantRangeChangeThreshold] 的 Y 轴索引集合；这些轴的刻度与网格线
  /// 直接固定在 [to] 的最终位置，不参与滑动/交叉淡化，仅数据系列平滑移动。
  final Set<int> immediateAxisIndices;

  /// 单轴范围端点位移与新/旧较大跨度的比值超过该阈值时，刻度与网格线即时切换。
  static const double instantRangeChangeThreshold = 0.3;

  /// 快速连续切换时承接的上一帧可见刻度层（按 Y 轴索引分组）；为 null 表示普通新过渡。
  final Map<int, List<AxisTickLayer>>? _visualFrom;

  /// 是否仍在过渡中且两端布局的 Y 轴数量一致。
  bool get isActive => progress < 1 && from.yAxes.length == to.yAxes.length;

  /// 是否承接了上一段过渡的可视刻度层（快速连续切换时为 true）。
  bool get hasCapturedVisual => _visualFrom != null && _visualFrom!.isNotEmpty;

  /// 当前帧用于数据映射的布局：各 Y 轴 ticks.min/max 按 [progress] 线性插值，
  /// X 轴与 plotRect 直接采用目标布局。
  ChartLayout get currentLayout {
    if (!isActive) {
      return to;
    }
    final List<YAxisLayout> yAxes = <YAxisLayout>[
      for (int i = 0; i < to.yAxes.length; i++)
        _interpolateYAxisLayout(
          i < from.yAxes.length ? from.yAxes[i] : to.yAxes[i],
          to.yAxes[i],
          progress,
        ),
    ];
    return ChartLayout(
      size: to.size,
      plotRect: to.plotRect,
      xAxes: to.xAxes,
      yAxes: yAxes,
    );
  }

  /// 当前帧各 Y 轴实际应绘制的刻度/网格层（按 Y 轴索引分组）。
  ///
  /// 普通小范围变化从 `(1-progress)`/`progress` 的旧/新层交叉淡化；大范围变化在无续接
  /// 状态时直接返回目标布局的固定刻度层；若构造时传入 `visualFrom`，上一帧的可见层按
  /// `opacity * (1-progress)` 原位淡出，同时目标刻度层按 `progress` 淡入（大跨度轴固定
  /// 在目标位置），保证连续切换首帧与上一帧的绘制结果一致。
  Map<int, List<AxisTickLayer>> get visualLayers {
    final ChartLayout layout = currentLayout;
    return <int, List<AxisTickLayer>>{
      for (int i = 0; i < to.yAxes.length; i++) i: _layersForAxis(i, layout),
    };
  }

  /// 捕获当前帧的可见刻度层，供快速连续切换时作为下一段过渡的 `visualFrom`。
  Map<int, List<AxisTickLayer>> captureVisualState() => visualLayers;

  List<AxisTickLayer> _layersForAxis(int axisIndex, ChartLayout layout) {
    final List<YAxisLabelLayout> toLabels = to.yAxes[axisIndex].labels;
    if (!isActive) {
      return <AxisTickLayer>[
        AxisTickLayer(labels: toLabels, layout: to, opacity: 1),
      ];
    }
    final double fade = 1 - progress;
    final List<AxisTickLayer> captured = _visualFrom?[axisIndex] ?? const <AxisTickLayer>[];
    if (captured.isNotEmpty) {
      final List<AxisTickLayer> result = <AxisTickLayer>[
        for (final AxisTickLayer layer in captured)
          if (layer.opacity * fade > 1e-6)
            AxisTickLayer(
              labels: layer.labels,
              layout: layer.layout,
              opacity: layer.opacity * fade,
            ),
      ];
      if (progress > 1e-6) {
        final bool immediate = immediateAxisIndices.contains(axisIndex);
        result.add(
          AxisTickLayer(
            labels: toLabels,
            layout: immediate ? to : layout,
            opacity: progress,
          ),
        );
      }
      return result;
    }
    if (immediateAxisIndices.contains(axisIndex)) {
      return <AxisTickLayer>[
        AxisTickLayer(labels: toLabels, layout: to, opacity: 1),
      ];
    }
    final List<AxisTickLayer> result = <AxisTickLayer>[];
    if (fade > 1e-6 && axisIndex < from.yAxes.length) {
      result.add(
        AxisTickLayer(
          labels: from.yAxes[axisIndex].labels,
          layout: layout,
          opacity: fade,
        ),
      );
    }
    if (progress > 1e-6) {
      result.add(AxisTickLayer(labels: toLabels, layout: layout, opacity: progress));
    }
    return result;
  }

  /// 两个布局的 Y 轴值域是否不同；相同则不需要创建过渡。
  static bool hasDifferentYAxisRanges(ChartLayout a, ChartLayout b) {
    if (a.yAxes.length != b.yAxes.length) {
      return true;
    }
    for (int i = 0; i < a.yAxes.length; i++) {
      final ValueAxisTicks ta = a.yAxes[i].ticks;
      final ValueAxisTicks tb = b.yAxes[i].ticks;
      if ((ta.min - tb.min).abs() > 1e-9 || (ta.max - tb.max).abs() > 1e-9) {
        return true;
      }
    }
    return false;
  }

  static Set<int> _instantYAxisIndices(ChartLayout from, ChartLayout to) {
    final Set<int> result = <int>{};
    for (int i = 0; i < from.yAxes.length && i < to.yAxes.length; i++) {
      final ValueAxisTicks oldTicks = from.yAxes[i].ticks;
      final ValueAxisTicks newTicks = to.yAxes[i].ticks;
      final double oldSpan = (oldTicks.max - oldTicks.min).abs();
      final double newSpan = (newTicks.max - newTicks.min).abs();
      final double denominator = math.max(math.max(oldSpan, newSpan), 1e-9);
      final double delta = math.max(
        (newTicks.min - oldTicks.min).abs(),
        (newTicks.max - oldTicks.max).abs(),
      );
      if (delta / denominator > instantRangeChangeThreshold) {
        result.add(to.yAxes[i].axisIndex);
      }
    }
    return result;
  }

  static YAxisLayout _interpolateYAxisLayout(YAxisLayout source, YAxisLayout target, double t) {
    double lerpValue(double a, double b) => a.isFinite && b.isFinite ? a + (b - a) * t : (t < 0.5 ? a : b);
    return YAxisLayout(
      axisIndex: target.axisIndex,
      position: target.position,
      plotRect: target.plotRect,
      ticks: ValueAxisTicks(
        min: lerpValue(source.ticks.min, target.ticks.min),
        max: lerpValue(source.ticks.max, target.ticks.max),
        interval: target.ticks.interval,
        values: target.ticks.values,
      ),
      labels: target.labels,
      showSplitLine: target.showSplitLine,
    );
  }
}
