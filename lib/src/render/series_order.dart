import 'package:fl_device_charts/src/model/chart_option.dart';
import 'package:fl_device_charts/src/render/series_stack.dart';

/// 系列绘制顺序的唯一排序器：按 `(zIndex 升序, 声明索引升序)` 稳定排序。
///
/// 后绘制者覆盖先绘制者；全部默认 `zIndex == 0` 时与声明顺序一致。
/// ChartPainter 的绘制/标签层叠与 ChartView 的 Widget 标签叠放都调用本函数。
List<int> seriesDrawOrder(ChartOption option) {
  final List<int> order = <int>[for (int i = 0; i < option.series.length; i++) i];
  order.sort((int a, int b) {
    final int byZ = option.series[a].zIndex.compareTo(option.series[b].zIndex);
    return byZ != 0 ? byZ : a.compareTo(b);
  });
  return order;
}

/// 柱状槽位布局计划：同一 X 轴上的柱状系列按声明顺序占槽位；同 `stack` 分组合并为一个槽位。
/// 槽位只与声明顺序有关，与 `zIndex` 无关。
class BarSlotLayout {
  const BarSlotLayout({
    required this.slots,
    required this.counts,
    required this.barWidths,
  });

  /// 每个系列索引对应的槽位序号；非柱状系列为 0。
  final List<int> slots;

  /// 每个 `xAxisIndex` 下的槽位总数（每个堆叠组或单个非堆叠柱系列占一个槽位）。
  final Map<int, int> counts;

  /// 每个系列索引实际使用的柱宽覆盖值；非柱状系列与未指定时为 null。
  ///
  /// 非堆叠系列使用自身 `barWidth`；堆叠组统一使用组内所有非空 `barWidth` 的最小值，
  /// 组内全部未指定时为 null（由 [LabelGeometry] 的默认槽位宽度公式计算），
  /// 保证共享槽位的上下段与标签锚点水平对齐。
  final List<double?> barWidths;
}

/// 计算柱状槽位布局，供 `ChartPainter` 绘制柱体与 `ChartView` 的 Widget 标签定位共用。
BarSlotLayout computeBarSlotLayout(ChartOption option) {
  final Map<int, int> counts = <int, int>{};
  final Map<int, int> nextSlots = <int, int>{};
  final Map<StackGroupKey, int> stackSlots = <StackGroupKey, int>{};
  final List<int> slots = List<int>.filled(option.series.length, 0);
  final Map<StackGroupKey, double> stackBarWidths = <StackGroupKey, double>{};
  for (final SeriesOption series in option.series) {
    if (series is! BarSeriesOption) {
      continue;
    }
    final StackGroupKey? key = stackGroupKeyOf(series);
    final double? width = series.barWidth;
    if (key != null && width != null) {
      final double? current = stackBarWidths[key];
      stackBarWidths[key] = current == null || width < current ? width : current;
    }
  }
  final List<double?> barWidths = List<double?>.filled(option.series.length, null);
  for (int i = 0; i < option.series.length; i++) {
    final SeriesOption series = option.series[i];
    if (series is BarSeriesOption) {
      final StackGroupKey? key = stackGroupKeyOf(series);
      barWidths[i] = key == null ? series.barWidth : stackBarWidths[key];
      int? slot;
      if (key != null) {
        slot = stackSlots[key];
      }
      if (slot == null) {
        slot = nextSlots[series.xAxisIndex] ?? 0;
        nextSlots[series.xAxisIndex] = slot + 1;
        if (key != null) {
          stackSlots[key] = slot;
        }
      }
      slots[i] = slot;
    }
  }
  counts.addAll(nextSlots);
  return BarSlotLayout(slots: slots, counts: counts, barWidths: barWidths);
}
