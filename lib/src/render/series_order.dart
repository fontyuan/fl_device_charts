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
