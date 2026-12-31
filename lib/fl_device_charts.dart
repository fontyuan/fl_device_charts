/// 轻量、零第三方依赖的 Flutter 图表包，采用 ECharts 风格声明式 API。
///
/// 支持：
/// - [LineSeriesOption]：直线 / 平滑折线、可选面积填充、数据点标记；
/// - [BarSeriesOption]：分组柱状图、圆角、正值 / 负值；
/// - 堆叠折线与堆叠柱状图：通过 `stack` 将同类型、同轴系列分组，正值 / 负值分别累计，仅最外端圆角；
/// - 折线 + 柱状组合图（共享同一笛卡尔坐标系）；
/// - 最多两条 X 轴（底部 / 顶部）与两条 Y 轴（左侧 / 右侧）；
/// - 数据标签、系列层级、十字线 Tooltip、交互式图例与自动坐标轴布局。
library;

export 'package:fl_device_charts/src/core/nice_ticks.dart';
export 'package:fl_device_charts/src/core/scale.dart';
export 'package:fl_device_charts/src/model/chart_option.dart';
export 'package:fl_device_charts/src/model/chart_validation.dart' show validateChartOption;
export 'package:fl_device_charts/src/render/axis_transition.dart';
export 'package:fl_device_charts/src/render/chart_layout.dart';
export 'package:fl_device_charts/src/render/chart_painter.dart';
export 'package:fl_device_charts/src/render/legend_icon.dart';
export 'package:fl_device_charts/src/widget/chart_view.dart';
