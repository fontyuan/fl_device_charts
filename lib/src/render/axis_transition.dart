import 'dart:math' as math;

import 'package:fl_device_charts/src/core/nice_ticks.dart';
import 'package:fl_device_charts/src/render/chart_layout.dart';

/// Y 轴刻度过渡配置：承载图例切换时旧/新布局、过渡进度与大跨度刻度轴的即时切换判定。
///
/// [ChartView] 在图例显隐导致单 Y 轴范围变化时创建并随动画帧更新，[ChartPainter] 用它
/// 插值数据映射、交叉淡化刻度/网格线，或让大跨度轴的刻度直接固定在最终位置。
class AxisTransition {
  AxisTransition({
    required this.from,
    required this.to,
    required double progress,
  })  : progress = progress.clamp(0.0, 1.0).toDouble(),
        immediateAxisIndices = Set<int>.unmodifiable(_instantYAxisIndices(from, to));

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

  /// 是否仍在过渡中且两端布局的 Y 轴数量一致。
  bool get isActive => progress < 1 && from.yAxes.length == to.yAxes.length;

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
