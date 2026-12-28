import 'package:fl_device_charts/src/model/chart_option.dart';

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

/// 柱状槽位布局计划：同一 X 轴上的柱状系列按声明顺序共享槽位，与 `zIndex` 无关。
class BarSlotLayout {
  const BarSlotLayout({required this.slots, required this.counts});

  /// 每个系列索引对应的槽位序号；非柱状系列为 0。
  final List<int> slots;

  /// 每个 `xAxisIndex` 下的柱状系列总数。
  final Map<int, int> counts;
}

/// 计算柱状槽位布局，供 `ChartPainter` 绘制柱体与 `ChartView` 的 Widget 标签定位共用。
BarSlotLayout computeBarSlotLayout(ChartOption option) {
  final Map<int, int> counts = <int, int>{};
  for (final SeriesOption series in option.series) {
    if (series is BarSeriesOption) {
      counts[series.xAxisIndex] = (counts[series.xAxisIndex] ?? 0) + 1;
    }
  }
  final Map<int, int> nextSlots = <int, int>{};
  final List<int> slots = List<int>.filled(option.series.length, 0);
  for (int i = 0; i < option.series.length; i++) {
    final SeriesOption series = option.series[i];
    if (series is BarSeriesOption) {
      final int slot = nextSlots[series.xAxisIndex] ?? 0;
      slots[i] = slot;
      nextSlots[series.xAxisIndex] = slot + 1;
    }
  }
  return BarSlotLayout(slots: slots, counts: counts);
}
