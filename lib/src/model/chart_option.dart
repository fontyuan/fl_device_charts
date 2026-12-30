import 'package:flutter/material.dart';

/// ECharts 风格默认调色板，用于未显式指定颜色的系列。
const List<Color> kDefaultSeriesColors = <Color>[
  Color(0xFF5470C6),
  Color(0xFF91CC75),
  Color(0xFFFAC858),
  Color(0xFFEE6666),
  Color(0xFF73C0DE),
  Color(0xFF3BA272),
  Color(0xFFFC8452),
  Color(0xFF9A60B4),
  Color(0xFFEA7CCC),
];

/// 图例图形类型。
enum LegendIconShape { circle, square, triangle, diamond }

/// 折线大规模数据采样模式。
///
/// - [none]：不采样，绘制全部可见原始点；
/// - [auto]：可见原始点数超过 `2 × plotRect.width` 时按逻辑像素桶做 min-max 包络采样，
///   缩回稀疏窗口后自动恢复原始点；
/// - [lttb]：Largest-Triangle-Three-Buckets，目标点数约为 `2 × plotRect.width`；
/// - [average] / [min] / [max]：按逻辑像素桶取均值 / 最小值 / 最大值；
/// - [minMax]：强制按逻辑像素桶做 min-max 包络（保留每桶首、最小、最大、末点）。
enum LineSampling { none, auto, lttb, average, min, max, minMax }

/// X 轴位置。
enum XAxisPosition { bottom, top }

/// Y 轴位置。
enum YAxisPosition { left, right }

/// 自定义图例图形构建器：参数为图标最终颜色与边长。
typedef ChartLegendIconBuilder = Widget Function(Color color, double size);

/// 自定义 Tooltip 内容构建器：根据命中数据自行绘制 Tooltip。
typedef ChartTooltipBuilder = Widget Function(BuildContext context, ChartTooltipData data);

/// 自定义 dataZoom 滑块构建器：可获得当前窗口范围与平移/跳转回调。
typedef ChartDataZoomSliderBuilder = Widget Function(
  BuildContext context,
  ChartDataZoomSliderData data,
);

/// 数据标签相对于锚定框（折线数据点 / 柱体矩形）的位置。
enum LabelPosition { auto, top, inside, bottom, left, right }

/// 数据标签文本格式化回调：返回要显示的单行文本。
typedef ChartLabelFormatter = String Function(ChartLabelData data);

/// 数据标签 Widget 构建器：返回自定义 Widget（如文本 + 图标），由图表负责定位。
typedef ChartLabelBuilder = Widget Function(BuildContext context, ChartLabelData data);

/// 图表顶层配置，采用 ECharts 风格的声明式描述。
///
/// ```dart
/// ChartOption(
///   xAxes: const [CategoryAxisOption(data: ['1月', '2月', '3月'])],
///   yAxes: const [ValueAxisOption(name: '销售额（万元）')],
///   series: [
///     LineSeriesOption(name: '本年', data: [120, 132, 101], smooth: true),
///     BarSeriesOption(name: '目标', data: [100, 110, 120]),
///   ],
/// )
/// ```
class ChartOption {
  const ChartOption({
    required this.xAxes,
    required this.series,
    this.yAxes = const <ValueAxisOption>[ValueAxisOption()],
    this.legend = const LegendOption(),
    this.tooltip = const TooltipOption(),
    this.dataZoom,
    this.padding = const EdgeInsets.fromLTRB(8, 8, 12, 6),
    this.gridColor,
    this.axisLabelStyle,
  });

  /// 类目 X 轴配置列表，支持 1～2 条（底部 / 顶部各一）。
  final List<CategoryAxisOption> xAxes;

  /// 数值 Y 轴配置列表，支持 1～2 条（左侧 / 右侧各一）。
  final List<ValueAxisOption> yAxes;

  /// 系列列表；默认按声明顺序绘制（高 [SeriesOption.zIndex] 优先）。
  final List<SeriesOption> series;

  /// 图例配置。
  final LegendOption legend;

  /// Tooltip 与十字线配置。
  final TooltipOption tooltip;

  /// 横向数据窗口配置；为 null 时展示全部类目且不支持平移。
  final DataZoomOption? dataZoom;

  /// 图表内边距。
  final EdgeInsets padding;

  /// 网格线颜色，默认取 `Theme.colorScheme.outlineVariant`。
  final Color? gridColor;

  /// 坐标轴文字样式，默认取 `Theme.textTheme.labelSmall` 并叠加 `onSurfaceVariant` 颜色。
  final TextStyle? axisLabelStyle;

  /// 第 [index] 个系列的最终颜色：优先系列自身颜色，其次默认调色板。
  Color colorOf(int index) {
    return series[index].color ?? kDefaultSeriesColors[index % kDefaultSeriesColors.length];
  }
}

/// 横向数据缩放（平移）配置。
///
/// [start] 与 [end] 为 0..1 的归一化窗口范围，表示可见数据占全部类目的比例。
/// 设置后可通过左右拖动绘图区或底部滑块平移窗口；窗口外的数据不参与绘制。
///
/// 底部滑块样式均可通过以下字段覆盖（为 null 时跟随主题）：
/// [height]、[trackHeight]、[trackRadius]、[trackColor]、[selectedColor]、
/// [windowRadius]、[borderColor]、[borderWidth]、[padding]；
/// 如需完全自定义滑块外观，可传入 [sliderBuilder]。
class DataZoomOption {
  const DataZoomOption({
    this.start = 0,
    this.end = 1,
    this.showSlider = true,
    this.height = 22,
    this.trackHeight = 4,
    this.trackRadius = 2,
    this.trackColor,
    this.windowRadius = 8,
    this.selectedColor,
    this.borderColor,
    this.borderWidth = 1,
    this.padding = const EdgeInsets.only(top: 6),
    this.sliderBuilder,
  });

  /// 可见窗口起点（0..1）。
  final double start;

  /// 可见窗口终点（0..1，需大于 [start]）。
  final double end;

  /// 是否显示底部滑动条。
  final bool showSlider;

  /// 滑块区域高度。
  final double height;

  /// 轨道高度。
  final double trackHeight;

  /// 轨道圆角半径。
  final double trackRadius;

  /// 轨道颜色；为 null 时取 `Theme.colorScheme.surfaceContainerHighest`。
  final Color? trackColor;

  /// 选中窗口圆角半径。
  final double windowRadius;

  /// 选中窗口填充色；为 null 时取 `Theme.colorScheme.primary` 的 28% 透明度。
  final Color? selectedColor;

  /// 选中窗口边框色；为 null 时取 `Theme.colorScheme.primary` 的 70% 透明度。
  final Color? borderColor;

  /// 选中窗口边框宽度；设为 0 不绘制边框。
  final double borderWidth;

  /// 滑块区域的外边距。
  final EdgeInsets padding;

  /// 自定义滑块；非空时忽略上述内置样式字段。
  final ChartDataZoomSliderBuilder? sliderBuilder;
}

/// 自定义 dataZoom 滑块收到的数据与交互回调。
class ChartDataZoomSliderData {
  const ChartDataZoomSliderData({
    required this.start,
    required this.end,
    required this.panByFraction,
    required this.jumpTo,
  });

  /// 当前窗口起点（0..1）。
  final double start;

  /// 当前窗口终点（0..1）。
  final double end;

  /// 按轨道宽度比例平移窗口；向右拖动为正，内部会自动钳制在 [0, 1] 内。
  final ValueChanged<double> panByFraction;

  /// 把窗口中心跳到指定比例位置（0..1），内部会自动钳制在 [0, 1] 内。
  final ValueChanged<double> jumpTo;
}

/// 数据标签配置（折线图与柱状图通用）。
class LabelOption {
  const LabelOption({
    this.show = false,
    this.position = LabelPosition.auto,
    this.formatter,
    this.builder,
    this.hideOverlap = false,
    this.color,
    this.fontSize,
    this.fontWeight,
  });

  /// 是否显示数据标签，默认关闭。
  final bool show;

  /// 标签相对锚定框的位置；[LabelPosition.auto] 表示折线在点上方、柱状正值在柱顶上方 / 负值在柱底下方 / 0 在零基线上方。
  final LabelPosition position;

  /// 自定义纯文本标签；返回空字符串时不绘制该标签。未设置时使用原始数值字符串。
  final ChartLabelFormatter? formatter;

  /// 自定义 Widget 标签；非空时优先于 [formatter] 与内置样式。
  final ChartLabelBuilder? builder;

  /// 是否隐藏与更高优先级标签重叠的 Canvas 文本标签；只对纯文本标签生效，默认关闭。
  final bool hideOverlap;

  /// 文本标签颜色；未设置时跟随系列颜色。
  final Color? color;

  /// 文本标签字号；未设置时沿用基底样式。
  final double? fontSize;

  /// 文本标签字重；未设置时沿用基底样式。
  final FontWeight? fontWeight;
}

/// 传给 [ChartLabelFormatter] / [ChartLabelBuilder] 的标签数据。
class ChartLabelData {
  const ChartLabelData({
    required this.seriesIndex,
    required this.dataIndex,
    required this.series,
    required this.seriesName,
    required this.value,
    required this.defaultText,
    required this.category,
    required this.xAxisIndex,
    required this.yAxisIndex,
    required this.color,
  });

  /// 系列在 [ChartOption.series] 中的索引。
  final int seriesIndex;

  /// 数据点在系列数据中的索引。
  final int dataIndex;

  /// 原始系列配置。
  final SeriesOption series;

  /// 系列名称。
  final String seriesName;

  /// 该数据点的最终目标值（动画期间也是最终值）。
  final num value;

  /// 默认文本：`value.toString()`。
  final String defaultText;

  /// 系列所绑 X 轴在该索引处的类目文本。
  final String category;

  /// 系列绑定的 X 轴索引。
  final int xAxisIndex;

  /// 系列绑定的 Y 轴索引。
  final int yAxisIndex;

  /// 系列最终颜色。
  final Color color;
}

/// 类目 X 轴配置。
class CategoryAxisOption {
  const CategoryAxisOption({required this.data, this.position});

  /// 类目文本列表，同时决定 X 轴的数据点数量。
  final List<String> data;

  /// 轴位置；为 null 时按索引解析：索引 0 为底部，索引 1 取另一侧。
  final XAxisPosition? position;
}

/// 横向网格线（分割线）配置，仅作用于数值 Y 轴。
class SplitLineOption {
  const SplitLineOption({this.show = true});

  /// 是否绘制该 Y 轴刻度对应的横向网格线。
  final bool show;
}

/// 数值 Y 轴配置。
class ValueAxisOption {
  const ValueAxisOption({
    this.name,
    this.min,
    this.max,
    this.splitNumber = 5,
    this.formatter,
    this.position,
    this.splitLine = const SplitLineOption(),
  });

  /// Y 轴名称，绘制在绘图区上方（左轴左对齐、右轴右对齐）。
  final String? name;

  /// 指定轴下界；为 null 时按数据自动计算“漂亮刻度”。
  final double? min;

  /// 指定轴上界；为 null 时按数据自动向外取整。
  final double? max;

  /// 期望的刻度分段数量（实际数量会按漂亮刻度算法微调）。
  final int splitNumber;

  /// 刻度与 Tooltip 数值格式化函数，默认 [formatAxisNumber]。
  final String Function(num value)? formatter;

  /// 轴位置；为 null 时按索引解析：索引 0 为左侧，索引 1 取另一侧。
  final YAxisPosition? position;

  /// 横向网格线配置；每条数值 Y 轴独立绘制自己的刻度网格线。
  final SplitLineOption splitLine;
}

/// 图例配置：显示在图表上方，点击可切换对应系列显隐。
class LegendOption {
  const LegendOption({
    this.show = true,
    this.spacing = 16,
    this.iconShape,
    this.iconSize = 10,
    this.iconBuilder,
  });

  /// 是否显示图例，默认显示。
  final bool show;

  /// 图例项之间的水平间距。
  final double spacing;

  /// 全局图例图形类型；为 null 时默认跟随系列的 symbol（折线用 [LineSeriesOption.symbolShape]，
  /// 未设置或柱状等无 symbol 的系列用圆形）。系列可用 [SeriesOption.legendIconShape] 单独覆盖。
  final LegendIconShape? iconShape;

  /// 图例图形边长。
  final double iconSize;

  /// 自定义图例图形；优先级高于 [iconShape]，系列级 [SeriesOption.legendIconBuilder] 优先于全局。
  final ChartLegendIconBuilder? iconBuilder;
}

/// Tooltip 命中后的保持 / 关闭方式。
enum TooltipDismissMode {
  /// 一直展示：命中后保持显示，直到再次点击绘图区更新命中或 [TooltipOption.show] 关闭。
  alwaysShow,

  /// 点击 Tooltip 卡片之外的任意位置时隐藏（同时清除十字线与高亮点）。
  tapOutside,
}

/// 交互提示配置。
class TooltipOption {
  const TooltipOption({
    this.show = true,
    this.builder,
    this.dismissMode = TooltipDismissMode.tapOutside,
  });

  /// 是否启用命中高亮、十字线与 Tooltip；关闭后手势不再响应。
  final bool show;

  /// 自定义 Tooltip 内容；为 null 时使用内置卡片样式。
  final ChartTooltipBuilder? builder;

  /// Tooltip 命中后的关闭行为；默认 [TooltipDismissMode.tapOutside]（点击卡片外隐藏）。
  final TooltipDismissMode dismissMode;
}

/// Tooltip 命中数据：由组件在点击/拖动命中后生成，供 [ChartTooltipBuilder] 自行绘制。
///
/// 双 X 轴时按 [xAxisIndex] 升序分组；单轴时通常只有一个分组。
class ChartTooltipData {
  const ChartTooltipData({required this.groups});

  /// 按 [ChartTooltipGroup.xAxisIndex] 升序；只包含至少有一条可见数据项的 X 轴。
  final List<ChartTooltipGroup> groups;
}

/// 某条 X 轴在一次命中中的 Tooltip 分组。
class ChartTooltipGroup {
  const ChartTooltipGroup({
    required this.xAxisIndex,
    required this.index,
    required this.category,
    required this.items,
  });

  /// 所属 X 轴在 [ChartOption.xAxes] 中的索引。
  final int xAxisIndex;

  /// 该 X 轴上命中的类目索引。
  final int index;

  /// 命中的类目文本（该 X 轴的标签）。
  final String category;

  /// 绑定到该 X 轴的可见系列数据项（按声明顺序，跳过 null 与已隐藏系列）。
  final List<ChartTooltipItem> items;
}

/// Tooltip 中的单条系列数据。
class ChartTooltipItem {
  const ChartTooltipItem({
    required this.seriesIndex,
    required this.series,
    required this.name,
    required this.value,
    required this.color,
    required this.formattedValue,
  });

  /// 系列在 [ChartOption.series] 中的索引。
  final int seriesIndex;

  /// 原始系列配置，可用于判断系列类型或自定义扩展字段。
  final SeriesOption series;

  /// 系列名称。
  final String name;

  /// 原始数值。
  final num value;

  /// 系列颜色。
  final Color color;

  /// 按 [ValueAxisOption.formatter] 格式化后的文本。
  final String formattedValue;
}

/// 系列配置基类。
sealed class SeriesOption {
  const SeriesOption({
    required this.name,
    required this.data,
    this.color,
    this.legendIconShape,
    this.legendIconBuilder,
    this.xAxisIndex = 0,
    this.yAxisIndex = 0,
    this.zIndex = 0,
    this.label = const LabelOption(),
  });

  /// 系列名称，用于图例与 Tooltip。
  final String name;

  /// 系列数据，长度不足 [CategoryAxisOption.data] 的位置按缺失值处理；
  /// 元素为 null 或非有限数时视为断点。
  final List<num?> data;

  /// 系列颜色，默认取 [kDefaultSeriesColors] 调色板。
  final Color? color;

  /// 单独覆盖该系列在图例中的图形类型；未设置时跟随全局 [LegendOption.iconShape]，
  /// 全局也为 null 时折线跟随 [LineSeriesOption.symbolShape]，无 symbol 的系列用圆形。
  final LegendIconShape? legendIconShape;

  /// 单独覆盖该系列在图例中的自定义图形。
  final ChartLegendIconBuilder? legendIconBuilder;

  /// 绑定的 X 轴索引（[ChartOption.xAxes] 中的位置），默认 0。
  final int xAxisIndex;

  /// 绑定的 Y 轴索引（[ChartOption.yAxes] 中的位置），默认 0。
  final int yAxisIndex;

  /// 系列绘制层级，值越大越后绘制、越在上层；同值按系列声明顺序。默认 0。
  /// 只影响绘制层叠，不影响图例、Tooltip 顺序、柱状槽位与柱宽。
  final int zIndex;

  /// 数据标签配置；默认关闭。
  final LabelOption label;
}

/// 折线系列配置。
final class LineSeriesOption extends SeriesOption {
  const LineSeriesOption({
    required super.name,
    required super.data,
    super.color,
    super.legendIconShape,
    super.legendIconBuilder,
    super.xAxisIndex,
    super.yAxisIndex,
    super.zIndex,
    super.label,
    this.lineWidth = 2,
    this.smooth = false,
    this.showSymbol = true,
    this.symbolSize = 6,
    this.area = false,
    this.symbolShape,
    this.sampling = LineSampling.auto,
  });

  /// 折线宽度。
  final double lineWidth;

  /// 是否使用平滑曲线（Catmull-Rom 三次贝塞尔）。
  final bool smooth;

  /// 是否绘制数据点标记。
  final bool showSymbol;

  /// 数据点直径。
  final double symbolSize;

  /// 数据点形状；为 null 时画圆。未显式设置图例形状或全局 `LegendOption.iconShape` 时，
  /// 图例默认跟随该形状。
  final LegendIconShape? symbolShape;

  /// 是否在折线下方绘制面积填充。
  final bool area;

  /// 大规模数据采样模式，默认 [LineSampling.auto]；
  /// 只作用于当前 dataZoom 可见窗口，遇到断点分段处理，保留原始数据索引映射。
  final LineSampling sampling;
}

/// 柱状系列配置。
final class BarSeriesOption extends SeriesOption {
  const BarSeriesOption({
    required super.name,
    required super.data,
    super.color,
    super.legendIconShape,
    super.legendIconBuilder,
    super.xAxisIndex,
    super.yAxisIndex,
    super.zIndex,
    super.label,
    this.barWidth,
    this.barRadius = 0,
  });

  /// 单根柱子的宽度；为 null 时按类目带宽与柱状系列数量自动计算。
  final double? barWidth;

  /// 柱子圆角半径，默认 0（直角）；正值圆顶部，负值圆底部。
  final double barRadius;
}
