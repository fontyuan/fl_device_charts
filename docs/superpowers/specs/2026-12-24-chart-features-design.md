# fl_device_charts 0.2.0 设计规格

- 日期：2026-12-24
- 状态：已按第三轮 Draft 设计评审意见修订（待复评）
- 分支：`feat/dual-axes-labels-zindex`
- 目标版本：`0.2.0`（破坏性变更清单见 5.1）

## 1. 目标

在一个 PR 内交付 6 项需求（README 双语、折线 symbol 与图例规则、平滑曲线、数据标签、双 X/Y 轴、系列层级），并同步更新示例、测试与截图。

平滑曲线经确认已由现有 `LineSeriesOption(smooth: true)`（Catmull-Rom 三次贝塞尔）满足，本次不修改平滑算法，也不新增张力或其它曲线算法，只在文档与示例中体现。

## 2. 已确认决策

| 主题 | 决策 |
|---|---|
| README | `README.md` 为英文（默认）；`README.zh-CN.md` 为中文；两版顶部互相链接（`English \| 简体中文`），章节、表格、截图说明一一对应，改一版必须同步另一版 |
| CHANGELOG | 同样双语：`CHANGELOG.md` 英文（默认）+ `CHANGELOG.zh-CN.md` 中文，顶部互链；0.2.0 严格按 AGENTS.md:96 的 `Added / Changed / Fixed / Removed / Security` 五组（中文五组）同步更新，五组全列、无内容写「无」；0.1.0 历史只翻译不改写；dartdoc 与 AGENTS.md 保持中文 |
| symbol 形状 | 折线新增 `symbolShape`，只支持内置四种形状；不设时默认圆，与默认图例一致；图例与 symbol 各自独立覆盖，互不联动；柱状图无此要求，图例规则不变 |
| 平滑曲线 | 不改代码；`smooth` 默认仍为 `false` |
| 标签默认显示 | 折线与柱状 `label.show` 都默认 `false` |
| 标签默认文本 | 原始数值字符串 `value.toString()`（如 `12000` 显示 `12000`） |
| 标签自定义 | 系列级 `formatter` 返回字符串与 `builder` 返回 Widget 都支持；`builder` 优先于 `formatter` |
| 标签位置 | `LabelPosition`：`auto`（默认）、`top`、`inside`、`bottom`、`left`、`right`；默认外侧，靠边自动内移 |
| 标签重叠 | `hideOverlap` 默认 `false`；开启后仅对 Canvas 字符串标签生效，Widget 标签不参与 |
| 标签动画 | 文本/Widget 数据取**最终值**，位置跟随入场、数据切换与显隐动画 |
| 标签样式 | 默认颜色跟随系列色；`color`、`fontSize`、`fontWeight` 可配 |
| 标签与 symbol | 参考 ECharts：`showSymbol: false` 不影响标签；值为 0 的柱状项在开启标签时仍显示 `"0"`（位于零基线） |
| 双轴 API | 列表式 breaking 改动：`xAxes` / `yAxes` + 系列 `xAxisIndex` / `yAxisIndex` + 轴 `position` |
| 轴数量 | 最多 2 条 X（下/上各一）与 2 条 Y（左/右各一），至少各 1 条 |
| 双 X 语义 | 参考 ECharts：每条 X 轴有独立 `data` 与独立带宽，系列绑定哪条轴就按哪条轴的类目布局；两轴数据等长时位置自然对齐，否则不对齐 |
| 双 X 交互 | 每个 X 轴按指针横向位置各自吸附最近可见类目；十字线各画在各自类目中心；Tooltip 按 X 轴分组，每个分组只列出绑定该 X 轴的可见系列 |
| 双 Y 网格线 | 参考 ECharts：每个数值轴默认都画自己的 `splitLine`，可用每轴 `splitLine.show: false` 关闭；不强制两轴刻度对齐 |
| 柱状分组 | 参考 ECharts：同一 X 轴上的柱状系列（无论绑左轴还是右轴）共享一组槽位并排；不同 X 轴各自计算槽位 |
| 层级 | 系列新增 `zIndex`（int，默认 0），值越大越在上层；排序与作用域统一由 4.7 定义，仅影响绘制层叠 |
| Widget 标签限制 | 作为 Canvas 之上的 Flutter 叠层渲染：不拦截手势、不参与 `hideOverlap`、不会被其它系列的 Canvas 图形按 zIndex 遮挡；位置仍按 `label.position` 与边缘内移规则跟随动画（维护者已明确确认接受） |
| 交付 | 单个分支 `feat/dual-axes-labels-zindex`、单个 PR，标题 `feat(charts)!: add dual axes, data labels, zIndex and bilingual docs`，Squash 合并；版本升 `0.2.0`；示例与测试更新并更新 README 截图。单分支单 PR 承载 6 项需求是维护者“一大 PR 一次交付”的明确选择，属于对 AGENTS.md「一个分支只做一件事」的一次性豁免，记录在本规格与 PR 描述中；规则本身不变 |

**需求方确认记录**（澄清阶段维护者已明确选择，不属于待决歧义）：

1. symbol 规则是「默认一致（都不设置时都是圆）、之后各自独立覆盖」；改全局或系列图例形状不会让未显式设置的数据点跟随。
2. 「每轴独立 splitLine」只指数值 Y 轴：每轴默认 `show: true`、可单独关闭；分类 X 轴不新增 splitLine、不画竖向网格线。
3. Widget 标签永远位于 Canvas 之上、不受 zIndex 遮挡，且不参与 `hideOverlap`、不可交互——维护者已确认接受这些限制。
4. 6 项需求放入单分支单 PR 属于上述一次性豁免；AGENTS.md 的规则保持不变。

## 3. 公开 API

所有新增/修改的公开类、字段、方法提供中文 dartdoc，并从 `lib/fl_device_charts.dart` 导出。

### 3.1 轴（breaking）

```dart
enum XAxisPosition { bottom, top }
enum YAxisPosition { left, right }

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

  final List<CategoryAxisOption> xAxes;
  final List<ValueAxisOption> yAxes;
  // 其余字段与 colorOf(int index) 保持现有语义
}

class CategoryAxisOption {
  const CategoryAxisOption({required this.data, this.position});

  final List<String> data;
  final XAxisPosition? position;
}

class SplitLineOption {
  const SplitLineOption({this.show = true});

  final bool show;
}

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

  final YAxisPosition? position;
  final SplitLineOption splitLine;
  // name / min / max / splitNumber / formatter 保持现状
}

/// 校验轴数量、位置冲突与系列轴索引；非法时抛 ArgumentError。
/// ChartView.build 在空态判断之前调用；computeChartLayout 入口也会调用。
void validateChartOption(ChartOption option);
```

- 旧的 `ChartOption.xAxis`、`ChartOption.yAxis` 字段删除；不提供弃用别名。
- 不新增 X 轴 `name`。
- `splitLine` 仅属于数值 Y 轴；分类 X 轴没有 `splitLine`，不产生竖向网格线。

### 3.2 系列

```dart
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

  final int xAxisIndex;
  final int yAxisIndex;
  final int zIndex;
  final LabelOption label;
  // 其余字段保持现状
}

final class LineSeriesOption extends SeriesOption {
  const LineSeriesOption({
    // 继承字段...
    this.symbolShape,
    // lineWidth / smooth / showSymbol / symbolSize / area 保持现状
  });

  /// 数据点形状；为 null 时恒为 circle，不读取图例的 iconShape。
  final LegendIconShape? symbolShape;
}
```

- `LegendIconShape` 枚举（`circle`、`square`、`triangle`、`diamond`）复用给 `symbolShape`，不新增枚举。
- `BarSeriesOption` 除继承的新字段外无改动。

### 3.3 数据标签

```dart
enum LabelPosition { auto, top, inside, bottom, left, right }

typedef ChartLabelFormatter = String Function(ChartLabelData data);
typedef ChartLabelBuilder = Widget Function(BuildContext context, ChartLabelData data);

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

  final bool show;
  final LabelPosition position;
  final ChartLabelFormatter? formatter;
  final ChartLabelBuilder? builder;
  final bool hideOverlap;
  final Color? color;
  final double? fontSize;
  final FontWeight? fontWeight;
}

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

  final int seriesIndex;
  final int dataIndex;
  final SeriesOption series;
  final String seriesName;

  /// 该数据点的最终目标值（动画期间也是最终值）。
  final num value;

  /// 默认文本：value.toString()。
  final String defaultText;

  /// 系列所绑 X 轴在该索引处的类目文本。
  final String category;
  final int xAxisIndex;
  final int yAxisIndex;

  /// 系列最终颜色。
  final Color color;
}
```

### 3.4 Tooltip 数据（breaking）

```dart
class ChartTooltipData {
  const ChartTooltipData({required this.groups});

  /// 按 xAxisIndex 升序；只包含有至少一条可见数据项的轴。
  final List<ChartTooltipGroup> groups;
}

class ChartTooltipGroup {
  const ChartTooltipGroup({
    required this.xAxisIndex,
    required this.index,
    required this.category,
    required this.items,
  });

  final int xAxisIndex;
  final int index;
  final String category;
  final List<ChartTooltipItem> items;
}
```

- `ChartTooltipData` 旧的 `index`、`category`、`items` 字段移除；`TooltipOption.builder` 签名不变，收到新的分组数据。
- `ChartTooltipItem` 字段不变；其中 `formattedValue` 使用该系列所绑 Y 轴的 `formatter ?? formatAxisNumber`。

### 3.5 布局对象（breaking，签名已冻结）

```dart
/// 单条 X 轴的布局结果。
class XAxisLayout {
  const XAxisLayout({
    required this.axisIndex,
    required this.position,
    required this.plotRect,
    required this.totalCount,
    required this.firstIndex,
    required this.lastIndex,
    required this.bandStep,
    required this.windowStart,
    required this.windowSpan,
    required this.labels,
  });

  final int axisIndex;
  final XAxisPosition position;
  /// 绘图区矩形（与 ChartLayout.plotRect 为同一矩形）。
  final Rect plotRect;
  final int totalCount;
  final int firstIndex;      // 空类目轴为 0
  final int lastIndex;       // 空类目轴为 -1
  final double bandStep;     // 空类目轴为 0
  final double windowStart;  // 空类目轴为 0
  final double windowSpan;   // 空类目轴为 0
  final List<XAxisLabelLayout> labels; // 已完成抽稀

  int get visibleCount;
  bool isVisible(int index);

  /// 本轴几何映射：totalCount == 0 时返回 double.nan；
  /// 否则 plotRect.left + (dataIndex + 0.5 - windowStart) * bandStep。
  double xOf(int dataIndex);

  /// 本轴命中：totalCount == 0 或 visibleCount <= 0 或 bandStep <= 0 时返回 null；
  /// 否则 round((dx - plotRect.left) / bandStep + windowStart - 0.5)，
  /// 再钳制到本轴 [firstIndex, lastIndex]。
  int? indexAtX(double dx);
}

/// 单条 Y 轴的布局结果。
class YAxisLayout {
  const YAxisLayout({
    required this.axisIndex,
    required this.position,
    required this.plotRect,
    required this.ticks,
    required this.labels,
    required this.showSplitLine,
  });

  final int axisIndex;
  final YAxisPosition position;
  final Rect plotRect;
  final ValueAxisTicks ticks;
  final List<YAxisLabelLayout> labels;
  final bool showSplitLine;

  /// 本轴几何映射：范围非法（max <= min 或非有限）时返回 plotRect.center.dy；
  /// 否则用本轴 ticks 线性映射到 plotRect，不钳制。
  double yOf(double value);
}

class ChartLayout {
  const ChartLayout({
    required this.size,
    required this.plotRect,
    required this.xAxes,
    required this.yAxes,
  });

  final Size size;
  final Rect plotRect;
  final List<XAxisLayout> xAxes; // 与 option.xAxes 同序、同长度（不可绘制时为空）
  final List<YAxisLayout> yAxes; // 与 option.yAxes 同序、同长度（不可绘制时为空）

  bool get isDrawable; // plotRect.width > 0 && plotRect.height > 0
  // 以下三个方法只做索引边界检查并转发到对应轴布局；越界或不可绘制时返回哨兵。
  double xOf(int xAxisIndex, int dataIndex);
  int? indexAtX(int xAxisIndex, double dx);
  double yOf(int yAxisIndex, double value);
}
```

- `YAxisLabelLayout`、`XAxisLabelLayout`、`computeChartLayout` 保留；`computeChartLayout` 的参数列表不变，返回类型仍为 `ChartLayout`，但返回结构 breaking。
- 旧 `ChartLayout` 的构造参数与单轴成员全部移除，不保留兼容别名：`ticks`、`yLabels`、`xLabels`、`totalCount`、`firstIndex`、`lastIndex`、`bandStep`、`windowStart`、`windowSpan`、`visibleCount`、`isVisible`、`xOfIndex(int index)`、`yForValue(double value)`、`indexAtX(double dx)`。
- 按轴几何映射下沉到轴布局：`XAxisLayout.xOf(dataIndex)` / `indexAtX(dx)` 与 `YAxisLayout.yOf(value)` 直接读取自身字段完成计算；`ChartLayout.xOf/indexAtX/yOf` 仅做索引边界检查与转发（不可绘制或轴索引越界时 `xOf` 返回 `double.nan`、`indexAtX` 返回 `null`、`yOf` 返回 `double.nan`），不重复实现窗口与带宽公式。
- `visibleCount` 与 `isVisible(index)` 移到 `XAxisLayout`；`XAxisLayout`、`YAxisLayout` 各自持有 `plotRect`（与 `ChartLayout.plotRect` 同一矩形）。具体哨兵规则见 4.2。
- `computeChartLayout` 入口调用 `validateChartOption`，因此直接调用它对非法输入也会抛 `ArgumentError`。

### 3.6 ChartPainter（breaking，签名已冻结）

```dart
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
    super.repaint,
  });

  /// 每条 X 轴的激活索引，按 xAxisIndex 排列；缺失项或 null 视为无激活。
  final List<int?> activeIndices;

  /// 数据标签的基底文字样式（主题 textTheme.labelSmall），与轴标签样式独立。
  final TextStyle dataLabelBaseStyle;
  // 其余字段含义与现状一致
}
```

- 旧的 `int? activeIndex` 字段与构造参数移除，改为 `List<int?> activeIndices`。
- 上图为 0.2.0 最终签名，但两项新增参数分属不同提交：`activeIndices` 在 `feat(axes)!` 提交引入（该提交内 `dataLabelBaseStyle` 尚不存在）；`required TextStyle dataLabelBaseStyle` 在 `feat(labels)!` 提交引入，由 `ChartView` 从主题传入（`textTheme.labelSmall` 回退 `TextStyle(fontSize: 11, height: 1.2)`），使数据标签默认样式不混用 `axisLabelStyle` 覆盖。两处各自在对应提交的 `BREAKING CHANGE:` 段说明。
- `ChartPainter.shouldRepaint` 在 `feat(axes)!` 增加对 `activeIndices` 的比较，在 `feat(labels)!` 增加对 `dataLabelBaseStyle` 的比较。

### 3.7 内部模块（不加入 barrel 导出）

以下内部实现不在 `lib/fl_device_charts.dart` 导出；测试可按 `package:fl_device_charts/src/...` 直接导入单测，不扩大公开 API。

```dart
// lib/src/render/label_geometry.dart —— 数据标签共享几何与柱体几何（Canvas 与 Widget 两条路径共用）
/// 标签与锚定框的固定间隔（逻辑像素）。
const double chartDataLabelGap = 2.0;
/// 系列显隐因子 ≤ 该值时视为不可见标签项。
const double labelVisibilityEpsilon = 0.001;

/// 标签在「系列 + 数据索引」上的唯一标识（按两个字段实现 == 与 hashCode）。
class LabelKey {
  const LabelKey(this.seriesIndex, this.dataIndex);
  final int seriesIndex;
  final int dataIndex;
}

/// hideOverlap 的输入项。
class LabelOverlapItem {
  const LabelOverlapItem({required this.key, required this.rect});
  final LabelKey key;
  final Rect rect;
}

/// 数据标签几何的唯一实现；两条渲染路径都只调用本类，不复制公式。
class LabelGeometry {
  /// 数据动画插值（与 ChartPainter 现状 `_animatedValue` 同一公式；ChartPainter 也改为调用它）：
  /// 目标值非有限或缺失返回 null；progress >= 1 或 fromData 不含该系列时取目标值；
  /// 否则 from = (dataIndex < fromData[seriesIndex].length ? fromData[seriesIndex][dataIndex] ?? 0 : 0)，
  /// 非有限 from 按 0，返回 from + (to - from) * progress。
  static double? animatedValue({
    required List<List<num?>> fromData,
    required SeriesOption series,
    required int seriesIndex,
    required int dataIndex,
    required double progress, // 已缓动进度 0..1（即 ChartView 的 _dataProgress.value）
  });

  /// 几何候选索引：i < series.data.length、i < 所绑 X 轴 totalCount、
  /// 值为非 null 有限数、且所绑 X 轴 isVisible(i)。升序返回。
  static List<int> candidateIndices(SeriesOption series, XAxisLayout axis);

  /// 可见标签项：候选 ∩ series.label.show ∩ visibilityFactor > labelVisibilityEpsilon。升序返回。
  static List<int> visibleLabelIndices({
    required SeriesOption series,
    required XAxisLayout axis,
    required double visibilityFactor,
  });

  /// auto 位置解析：折线 → top；柱状正值 → top、负值 → bottom、0 → top；非 auto 原样返回。
  static LabelPosition resolvePosition({
    required LabelPosition position,
    required bool isBar,
    required num rawValue,
  });

  /// 折线锚定框（画布坐标）：以动画值映射的数据点为中心、边长 series.symbolSize 的正方形。
  /// 数据点 = Offset(xAxis.xOf(dataIndex), yAxis.yOf(animatedValue))。
  static Rect lineAnchorRect({
    required LineSeriesOption series,
    required int dataIndex,
    required double animatedValue,
    required XAxisLayout xAxis,
    required YAxisLayout yAxis,
  });

  /// 柱体矩形（画布坐标）：ChartPainter 绘制柱体与两条标签路径的柱状锚定框共用。
  /// 公式：barWidth = min(series.barWidth ?? xAxis.bandStep*0.64/slotCount, xAxis.bandStep*0.8/slotCount)；
  /// centerX = xAxis.xOf(dataIndex) - barWidth*slotCount/2 + barWidth*(slot+0.5)；
  /// zeroY = yAxis.yOf(0).clamp(plotRect.top, plotRect.bottom)；
  /// valueY = yAxis.yOf(animatedValue).clamp(plotRect.top, plotRect.bottom)；
  /// valueY = zeroY + (valueY - zeroY) * visibilityFactor；
  /// 返回 Rect.fromLTRB(centerX - barWidth/2, min(zeroY, valueY), centerX + barWidth/2, max(zeroY, valueY))。
  /// animatedValue == 0 时得到零基线处零高度矩形；bandStep <= 0 / barWidth <= 0 / slotCount <= 0 时返回 Rect.zero。
  static Rect barRect({
    required BarSeriesOption series,
    required int dataIndex,
    required double animatedValue,
    required double visibilityFactor,
    required XAxisLayout xAxis,
    required YAxisLayout yAxis,
    required int slot,
    required int slotCount,
    required Rect plotRect,
  });

  /// 首选标签矩形：resolvedPosition 必须是 resolvePosition 的结果（非 auto）；labelSize 为实测宽高；
  /// 间隔固定使用 chartDataLabelGap（不是参数）。返回未做边缘内移的首选矩形。
  static Rect preferredRect({
    required Rect anchor,
    required LabelPosition resolvedPosition,
    required Size labelSize,
  });

  /// 边缘内移：把 preferred 移入 plotRect；超宽左对齐 plotRect.left、超高顶对齐 plotRect.top。返回最终矩形。
  static Rect clampToPlot(Rect preferred, Rect plotRect);

  /// hideOverlap：仅 Canvas 文本路径调用。items 已按“最上层优先”（4.7 逆序）排列，
  /// 贪心保留与已保留矩形无正面积重叠者，返回保留项的 LabelKey 集合。
  static Set<LabelKey> resolveOverlap(List<LabelOverlapItem> items);
}
```

- `LabelGeometry` 是数据动画插值、候选判定、可见标签项过滤、auto 位置解析、锚定框/柱体矩形、位置表、边缘内移与 `hideOverlap` 的唯一实现；`ChartPainter`（绘制柱体、Canvas 文本标签）与 `WidgetLabelLayer`（Widget 标签叠层）都只调用它，不复制公式。
- 坐标系约定：`LabelGeometry` 全部函数使用**画布坐标**（即 `layout.plotRect` 所在坐标）；Widget 标签层挂载在 `Positioned.fromRect(rect: plotRect)` 内，定位时只把 `LabelGeometry` 求出的最终矩形 `topLeft` 减去 `plotRect.topLeft` 转为局部坐标，几何计算本身不换坐标系。
- `lib/src/widget/label_layer.dart`：Widget 标签叠层，包含**内部公开类 `WidgetLabelLayer`**（非下划线；下划线名是 Dart library 私有，`chart_view.dart` 无法跨文件引用）与同文件的私有 `MultiChildLayoutDelegate` 子类；`chart_view.dart` 直接 import 并使用。不加入 barrel，不算公开 API；内部实现见 4.5「Widget 标签叠层」。

## 4. 行为规格

### 4.1 轴解析与校验

- 校验逻辑集中在独立公开函数 `validateChartOption(ChartOption option)`（不在布局函数里重复实现）。以下任一情况抛 `ArgumentError`，消息指出冲突的轴或索引：
  - `xAxes` 长度不在 1..2，或 `yAxes` 长度不在 1..2；
  - 位置默认解析后冲突（两条轴最终落在同一侧，例如两条都显式 `bottom`）；
  - 任一系列的 `xAxisIndex` 或 `yAxisIndex` 超出对应列表范围。
- 位置默认值与 ECharts 一致：
  - X 轴：索引 0 未指定时为 `bottom`；存在索引 1 时，未指定则取与索引 0 已解析位置相反的一侧。
  - Y 轴：索引 0 未指定时为 `left`；存在索引 1 时，未指定则取与索引 0 已解析位置相反的一侧。
- **校验先于空态**：`ChartView.build` 首先调用 `validateChartOption(option)`，通过后才判断空态；`computeChartLayout` 入口也调用它。因此 `xAxes: []`、越界 `xAxisIndex` 等即使同时数据为空也会抛错，不会被「暂无数据」占位吞掉。
- 空状态（仅在上述校验通过后判断）：`series` 为空、或所有 X 轴都没有类目、或所有系列都没有任何有限数值时，沿用现有空态占位（`emptyBuilder` / 「暂无数据」）。仅部分 X 轴没有类目时，该轴没有点与标签，图表照常绘制其它轴（其布局哨兵见 4.2）。

### 4.2 布局

- 所有轴共享同一个 `plotRect`（同一 grid）。
- 绘图区留白：
  - 左：`padding.left` + 左 Y 轴标签最大宽度 + `chartYLabelGap`（无左轴时仅 `padding.left`）。
  - 右：`padding.right` + 右 Y 轴标签最大宽度 + `chartYLabelGap`（无右轴时仅 `padding.right`，与左侧对称，保持现单轴布局 `chart_layout.dart:198` 的右留白）。
  - 上：`padding.top` 起，若任一 Y 轴有名称则留一行轴名高度 + `chartAxisNameGap`；若有顶部 X 轴再留一行标签高度 + `chartXLabelGap`；顺序为自上而下「Y 轴名 → 顶部 X 轴标签 → 绘图区」。
  - 下：`padding.bottom` + 底部 X 轴存在时一行标签高度 + `chartXLabelGap`。
- 若计算出的 `plotRect` 宽或高 ≤ 0：返回 `ChartLayout(size: size, plotRect: Rect.zero, xAxes: const [], yAxes: const [])`，`isDrawable` 为 `false`；所有映射走 4.2 的哨兵。
- 每条 Y 轴独立计算：
  - 绑定到该轴的系列为所有 `yAxisIndex == i` 的系列；收集其全部有限数值（不按 dataZoom 窗口过滤）。
  - 若其中有 `BarSeriesOption`，该轴 `includeZero` 为 `true`；无任何有效值时也沿用现有 `values.isEmpty` 处理。
  - `buildValueAxisTicks(data, min: axis.min, max: axis.max, splitNumber: axis.splitNumber, includeZero: ...)`；标签文本用 `axis.formatter ?? formatAxisNumber`。
  - `YAxisLayout.yOf(value)` 用自身 ticks 把数值线性映射到自身 `plotRect`；范围非法（`max <= min` 或非有限）时返回 `plotRect.center.dy`；结果不钳制（绘制处裁剪）。`ChartLayout.yOf(yAxisIndex, value)` 仅转发。
  - 未绑定任何系列的轴仍然绘制（刻度按空数据与自身 `min` / `max` 规则生成）。
  - `YAxisLayout.showSplitLine = axis.splitLine.show`（默认 `true`）：每条数值 Y 轴各自画自己刻度的横向网格线，两条 Y 轴不强制对齐也不合并刻度。分类 X 轴不新增 `splitLine`、不画竖向网格线（维护者确认「每轴独立」只指数值 Y 轴）。
- **zoom 入口归一化（在 `computeChartLayout` 内完成，不依赖 Widget 层）**：顺序固定为「① 判非有限 → ② clamp → ③ 判反向/相等」：`zoomStart` 或 `zoomEnd` 为 NaN / +Infinity / -Infinity 时直接回退为 `0` 与 `1`；两者都有限时各自 clamp 到 `[0, 1]`，若 clamp 后 `zoomEnd <= zoomStart` 再回退为 `0` 与 `1`。先判非有限是必要的：Dart 中 `double.infinity.clamp(0.0, 1.0)` 返回 `1.0`、`double.negativeInfinity.clamp(0.0, 1.0)` 返回 `0.0`，若先 clamp 会把 `(0.5, Infinity)` 吞成 `(0.5, 1.0)` 而不回退；按此顺序 `(0.5, Infinity)`、`(-Infinity, 0.8)`、`(NaN, 0.8)` 都回退为 `0..1`。该规则属于公开函数 `computeChartLayout` 自身契约（现状 `chart_layout.dart:219-224` 同样在布局内 clamp/回退），`ChartView` 传入的 `_zoomStart/_zoomEnd` 也经同一入口归一化，Widget 层不重复实现。
- 每条 X 轴独立计算（以下公式仅在该轴 `totalCount > 0` 且布局可绘制时使用，`zoomStart`/`zoomEnd` 指归一化后的值）：
  - 可见窗口比例对所有 X 轴共享，分别作用到各自的 `totalCount`：`windowStart = zoomStart * totalCount`、`windowSpan = (zoomEnd - zoomStart) * totalCount`、`bandStep = plotRect.width / windowSpan`；`firstIndex` / `lastIndex` 用与现有相同的类目中心含边界算法，按各自 `totalCount` 计算。
  - **空类目哨兵**：`totalCount == 0` 的轴不得做除法；固定 `windowStart = 0`、`windowSpan = 0`、`bandStep = 0`、`firstIndex = 0`、`lastIndex = -1`、`labels = const []`；`visibleCount = 0`，`isVisible(index)` 恒为 `false`。该轴不产生标签、点、柱、数据标签或高亮点；`xOf` 对该轴返回 `double.nan`，`indexAtX` 对该轴返回 `null`。
  - `XAxisLayout.xOf(dataIndex)`：`totalCount == 0` 时返回 `double.nan`；否则 `plotRect.left + (dataIndex + 0.5 - windowStart) * bandStep`。
  - `XAxisLayout.indexAtX(dx)`：`totalCount == 0`、`visibleCount <= 0` 或 `bandStep <= 0` 时返回 `null`；否则 `round((dx - plotRect.left) / bandStep + windowStart - 0.5)`，并钳制到本轴 `[firstIndex, lastIndex]`（与现有一致）。
  - `ChartLayout.xOf(index, dataIndex)` / `indexAtX(index, dx)` / `yOf(index, value)` 只做范围检查与转发：布局不可绘制（`xAxes`/`yAxes` 为空）或索引越界时返回各自哨兵（`double.nan` / `null` / `double.nan`），否则调用对应 `XAxisLayout` / `YAxisLayout` 的同名方法。
  - 每条轴只为自己的可见索引用自己的 `bandStep` 与标签宽度抽稀（规则同现有：`maxLabelWidth + 6 > bandStep` 时按 `ceil` 增大间隔）。
  - 底部轴标签：顶边在 `plotRect.bottom + chartXLabelGap`；顶部轴标签：底边在 `plotRect.top - chartXLabelGap`；水平居中于 `xOf(i, index)`，并在画布水平范围内钳制。
- Y 轴标签与轴名：
  - 左轴标签右对齐，右边缘在 `plotRect.left - chartYLabelGap`；右轴标签左对齐，左边缘在 `plotRect.right + chartYLabelGap`；垂直中心在其刻度 y，按画布高度钳制（沿用现有做法）。
  - 左轴名称（非空时）在绘图区上方左对齐于 `plotRect.left`；右轴名称在绘图区上方右对齐于 `plotRect.right`；两者位于同一行（Y 轴名行），字体样式沿用 `axisLabelStyle`。两个名称过长时不做避让。

### 4.3 双轴绘制、系列绑定与分组

- 每条系列在绑定轴上取值：`x = xOf(series.xAxisIndex, i)`、`y = yOf(series.yAxisIndex, value)`；折线、面积、symbol、柱体、Canvas 文本标签都遵守这一映射。
- 折线：
  - 只遍历所绑 X 轴的可见窗口并多取两侧至多 1 个相邻锚点，范围同时受 `min(所绑 X 轴 totalCount, series.data.length)` 限制；`null` / 非有限值断线（沿用现状）。
  - symbol 只画在所绑 X 轴可见索引内。
  - `area` 的零基线用该系列所绑 Y 轴的 `yOf(series.yAxisIndex, 0)` 钳制到绘图区。
  - `smooth` 与 Catmull-Rom 路径算法保持不变。
- 柱状：
  - 槽位按 **X 轴**分组：同一 `xAxisIndex` 的所有柱状系列按 `series` 声明顺序占槽位 `0..n-1`；`yAxisIndex` 不影响槽位；不同 `xAxisIndex` 各自成组。
  - 柱宽公式沿用现状，`bandStep` 取该 X 轴的：默认 `bandStep * 0.64 / n`，上限 `bandStep * 0.8 / n`，显式 `barWidth` 同样受上限约束。
  - 中心 x 以 `xOf(series.xAxisIndex, i)` 为基准排布；零基线与数值 y 取所绑 Y 轴；正负圆角规则不变；值为 0 的柱体仍不绘制（沿用现状）。
  - 槽位按声明顺序固定计算，不随图例隐藏或 `zIndex` 改变而重排/变宽。
- 绘制顺序见 4.7（唯一来源）：横向网格线（按 Y 轴）→ 按 zIndex 排序的系列 → 各轴标签/轴名 → 十字线与高亮点；Widget 标签叠层见 4.5。

### 4.4 折线 symbol 形状与图例

- `LineSeriesOption.symbolShape` 为 `null` 时数据点形状恒为 `circle`；不读取 `LegendOption.iconShape` 或 `SeriesOption.legendIconShape`。这是维护者确认的「默认一致、各自独立覆盖」语义：只改全局或系列图例形状不会让未显式设置的数据点跟随。
- 显式设置 `symbolShape` 只影响该系列数据点标记，不影响图例图标；显式设置图例（全局或系列级）只影响图例，不影响数据点；两边都设置时各自生效。两边都不设置时都是圆（形状一致）。
- 四种形状都用系列最终颜色实心绘制，外接正方形为 `symbolSize × symbolSize`，中心在数据点：
  - `circle`：直径 `symbolSize` 的圆（与现状一致）。
  - `square`：边长 `symbolSize` 的正方形。
  - `triangle`：正向等腰三角形，顶点在方框上边中点，底边为方框下边。
  - `diamond`：菱形，四个顶点在方框四边中点。
- `showSymbol: false` 隐藏所有 symbol 标记（不使用 `symbolShape` / `symbolSize`），但保留现有单点兜底：当某个折线分段只有一个有效点（单点系列，或 `null` 隔开的孤立点）且 `showSymbol: false` 时，仍在该点画一个半径 = `series.lineWidth` 的圆点（chart_painter.dart 现状），该兜底点不受 `symbolShape` 影响。
- 图例 `iconBuilder` 仍只作用于图例，不复用为数据点绘制；不提供自定义 Canvas symbol 回调。
- 柱状系列与柱状图例行为不变。

### 4.5 数据标签

**可见范围**

- 术语分两层（实现集中在 `LabelGeometry.candidateIndices` 与 `LabelGeometry.visibleLabelIndices`，两条渲染路径复用）：
  - **候选数据项（几何候选）**：数据索引 i 同时小于 `series.data.length` 与该系列所绑 X 轴类目数，值为非 null 的有限数，且 i 落在该 X 轴当前 dataZoom 可见窗口（`isVisible(i)`）。它只表示几何上可能绘制，不含 `label.show` 与系列显隐状态。
  - **可见标签项**：候选数据项 ∧ `series.label.show == true` ∧ 该系列当前显隐因子 `> 0.001`。只有可见标签项才会调用 `formatter` / `builder`、测量并绘制；`label.show == false` 的系列、以及显隐因子 `≤ 0.001`（被图例隐藏或显隐动画起点）的系列不调用 `builder` 与 `formatter`，也不绘制标签。
- 系列显隐动画中（因子从 `≤ 0.001` 变为 `> 0.001` 及之后）按可见标签项处理，文本标签透明度乘以因子，Widget 标签用 `Opacity(opacity: factor)`；因子 `≤ 0.001` 时移除该系列的 Widget 标签且不调用 builder。
- 折线 `showSymbol: false` 不影响标签。
- 值为 0 的柱状项：柱体仍不画，但开启标签时在零基线位置显示 `"0"`（ECharts 行为）。

**文本、回调与优先级**

- 优先级：`label.builder != null` → 渲染 Widget 标签；否则文本 = `label.formatter?.call(data) ?? data.value.toString()`。
- 文本为空的字符串则不绘制该标签。
- `ChartLabelData.value` 始终是系列配置里的最终目标值（不是动画中间值）；`defaultText = value.toString()`；`category` 取系列所绑 X 轴在该索引处的类目（候选数据项已保证索引有效）。
- Canvas 文本样式：以主题 `textTheme.labelSmall` 为基底；`color` 未设时取系列最终颜色，`fontSize` / `fontWeight` 未设时沿用基底；设置后分别覆盖。使用传入 painter 的 `TextScaler` 与 `TextDirection`（支持系统字体缩放与 RTL），单行不换行。
- Widget 标签：对每个**可见标签项**，在每次 `ChartView.build` 以及每个动画 tick 的位置重算步中调用一次 `builder(context, data)`（`data` 同最终值），返回的 Widget 原样使用，样式由 builder 自己决定。即同一帧每个可见标签项一次，不承诺跨帧或跨重建只调用一次；builder 必须是幂等的（可无状态、可重复调用），不要依赖只被调用一次。被 `hideOverlap` 隐藏的 Canvas 文本标签仍会先调用 `formatter` 并测量（需要先得到矩形才能判断重叠），只是最终不绘制。

**位置与边缘内移**

- 折线的锚定框是中心在数据点、边长 `symbolSize` 的正方形（与是否 `showSymbol` 无关）；柱状的锚定框是动画后的柱体矩形，值为 0 时是零基线上的零高度矩形。
- 标签与锚定框之间固定间隔 2 个逻辑像素（常量 `chartDataLabelGap = 2.0`）：

| position | 折线（相对锚定框/点） | 柱状（相对柱体矩形） |
|---|---|---|
| `auto` | 同 `top` | 正值：柱顶上方（同 `top`）；负值：柱底下方（同 `bottom`）；值为 0：零基线上方（同 `top`） |
| `top` | 水平居中，底边在锚定框上边之上 | 水平居中于柱中心，底边在柱体上边之上（负值柱上边即零基线） |
| `bottom` | 水平居中，顶边在锚定框下边之下 | 水平居中于柱中心，顶边在柱体下边之下（正值柱下边即零基线） |
| `inside` | 居中覆盖数据点 | 居中于柱体矩形（0 值即零基线） |
| `left` | 右边缘在锚定框左边之左，垂直居中 | 右边缘在柱体左边之左，垂直居中于柱体中心 |
| `right` | 左边缘在锚定框右边之右，垂直居中 | 左边缘在柱体右边之右，垂直居中于柱体中心 |

- 得到首选矩形后做边缘内移：超出 `plotRect` 左边则整体右移、超出右边则整体左移、超出上/下则整体下/上移；若标签宽度超过绘图区宽度则左对齐 `plotRect.left`，高度超过绘图区高度则顶对齐 `plotRect.top`。所有标签裁剪到 `plotRect` 内（Canvas 用 `clipRect`，Widget 叠层用 `ClipRect`）。
- Canvas 文本用 `TextPainter` 实测宽高；Widget 标签用其布局后的实际尺寸按同一规则摆放。

**hideOverlap（默认关闭）**

- 只处理 Canvas 字符串标签；Widget 标签既不隐藏，也不作为文本标签的重叠障碍。
- 开启时按「最上层优先」贪心保留：优先级为 4.7 系列绘制顺序的逆序（`zIndex` 降序 → 同 `zIndex` 下声明索引降序 → 同系列数据索引降序），不另定义一套排序。依次检查每个候选标签矩形，与已保留标签矩形有正面积重叠则隐藏，否则保留；最终保留的标签仍按正常绘制顺序绘制。
- 关闭时不做任何隐藏（标签可以重叠）。

**动画**

- 入场与数据切换：标签文本/Widget 数据始终是最终目标值；位置按当前动画的插值数值计算，因此从基线移动到终点。文本标签绘制在入场动画期间就可见（随系列因子生效）；Widget 标签同样在动画期间按帧更新位置：Widget 标签叠层监听动画 `Listenable`，每个 tick 重新计算位置并重建该叠层（因此配置了 Widget 标签时会重建这部分 Widget 树；纯 Canvas 文本标签不重建 Widget 树）。README 与 AGENTS 的动画不变量必须同步说明这一点。
- 图例显隐动画：柱体与系列按现有显隐因子伸缩/淡出，标签位置跟随伸缩后的几何；因子 ≤ 0.001 时移除/不画。
- 关闭动画（`Duration.zero`）时直接显示在最终位置。

**Widget 标签叠层**

- 渲染在 `CustomPaint` 之上的独立叠层，与 Canvas 图形不能交错。因此 Widget 标签永远在全部 Canvas 内容（包括更高 `zIndex` 系列的图形与文本）之上，不会被它们遮挡，也不参与系列层级的遮挡关系；Widget 标签彼此之间的叠放顺序复用 4.7 的系列绘制顺序（`zIndex` 升序、声明顺序升序），同系列按数据索引升序，后绘制的在上。这些限制已由维护者确认接受，并在 README 的「已知限制」中写明。
- 整个叠层包在 `IgnorePointer` 中，不拦截点击/拖动/长按手势，Tooltip 与 dataZoom 手势保持可用；标签本身不可交互。
- 只有可见标签项才调用 builder；Widget 数量可能很多，性能由使用方控制。
- **内部布局方案（测量与定位机制）**：新增内部类 `WidgetLabelLayer`（`lib/src/widget/label_layer.dart`，非下划线名、不加入 barrel，`chart_view.dart` 直接 import 使用），由 `ChartView` 在绘图区的 `Stack` 中这样挂载：
  1. 最底层 `Positioned.fill(RepaintBoundary(GestureDetector(CustomPaint(painter: ChartPainter(...)))))`（现有画布与手势，不变）。
  2. 中间层：**挂载条件只看结构配置，与显隐因子、图例当前隐藏状态、dataZoom 窗口、动画进度无关**：`final bool hasWidgetLabels = option.series.any((SeriesOption s) => s.label.show && s.label.builder != null);`。当 `layout.isDrawable && hasWidgetLabels` 时挂载 `Positioned.fromRect(rect: layout.plotRect, child: IgnorePointer(child: ClipRect(child: ListenableBuilder(listenable: _repaint, builder: (context, _) => WidgetLabelLayer(...)))))`。`Positioned.fromRect` 让叠层的布局矩形恰好等于 `plotRect`、本地原点为 `plotRect.topLeft`，`ClipRect` 因此严格裁剪到绘图区（不会溢出到坐标轴、图例或内边距区域）。只要结构条件为真，叠层就一直挂载并监听 `_repaint`：即使图例刚由隐藏切回显示时 build 当下显隐因子仍为 0、层内暂时没有可见子项，后续动画 tick 仍会驱动 `ListenableBuilder` 重建，因子升过 `0.001` 后标签重新出现；`label.show == false` 或没有 `builder` 的系列不触发挂载，之后 option 更新使结构条件变真时由 `ChartView.build` 重新挂载。
  3. 最顶层：现有 Tooltip 叠层（`if (有激活索引)` 时 `Positioned.fill(IgnorePointer(_buildTooltipOverlay(...)))`），位于 Widget 标签叠层之上，保证 Tooltip 不被标签遮挡。
  - `WidgetLabelLayer` 用 `CustomMultiChildLayout` + 私有 `MultiChildLayoutDelegate` 子类实现：每次重建时只把**当前可见标签项**（由 `LabelGeometry.visibleLabelIndices` 过滤 `label.show` 与因子 `> labelVisibilityEpsilon`）作为子项，`LayoutId(id: LabelKey(seriesIndex, dataIndex), child: Opacity(opacity: factor, child: KeyedSubtree(key: ValueKey('fl_device_charts_widget_label_<seriesIndex>_<dataIndex>'), child: builder(context, data))))`；子项按 4.7 系列绘制顺序升序排列（后绘制者在上）。没有可见子项时 `CustomMultiChildLayout` 保持挂载但 children 为空。
  - `WidgetLabelLayer` 的入参是 `plotRect` 与每个可见标签项的定位数据 `WidgetLabelPlacement`：`LabelKey key`、`Rect anchor`（画布坐标，由 `LabelGeometry.lineAnchorRect` 或 `LabelGeometry.barRect` 用与 ChartPainter 相同的 `animatedValue`/`visibilityFactor`/槽位参数算出）、`LabelPosition resolvedPosition`（`LabelGeometry.resolvePosition` 的结果）、`double factor`。delegate 持同样的 `plotRect` 与 placements。
  - delegate 覆写的是 Flutter 的真实签名 `void performLayout(Size size)`（**没有 constraints 参数**；`size` 由父级 `Positioned.fromRect` 紧约束为本层大小 = `plotRect.size`）。对每个子项：先 `final Size labelSize = layoutChild(id, const BoxConstraints());`（无约束，让标签按自身自然尺寸布局，不用绘图区尺寸压缩它），再 `preferred = LabelGeometry.preferredRect(anchor: anchorCanvas, resolvedPosition: pos, labelSize: labelSize)`、`finalRect = LabelGeometry.clampToPlot(preferred, plotRect)`（两者都用画布坐标），最后 `positionChild(id, finalRect.topLeft - plotRect.topLeft)` 转为本层局部坐标。超宽标签经 `clampToPlot` 左对齐、超高顶对齐后被叠层的 `ClipRect`（即 `plotRect` 范围）截断。
  - `shouldRelayout(covariant ... oldDelegate)`：当 `plotRect` 或任一 placement（key、anchor、resolvedPosition、factor）变化、或子项增删时返回 true。
  - 动画 tick：`ListenableBuilder` 监听 `_repaint`（`_dataController` 与 `_visibilityController` 的合并），每个 tick 重建 `WidgetLabelLayer`：重新按可见标签项调用 builder、重新取得子项自然尺寸并重新布局定位（`_dataProgress.value` 与 `_visibility` 用于计算 `animatedValue`、锚定框与透明度）。纯 Canvas 文本标签仍由 `ChartPainter` 的 `repaint` 直接重绘，不重建 Widget 树。
  - 测试可通过 `ValueKey('fl_device_charts_widget_label_<seriesIndex>_<dataIndex>')` 定位 Widget 标签，并用 `tester.getTopLeft/getSize` 在动画中途与结束后断言位置变化与尺寸约束。

### 4.6 双 X 轴的十字线与 Tooltip

- 激活状态从单个 `activeIndex` 改为每个 X 轴一个激活索引。指针在绘图区水平范围内点击/拖动/长按时，对每条 X 轴分别调用 `layout.indexAtX(axisIndex, localPosition.dx)` 计算最近可见类目索引（取整、钳制与空轴返回 `null` 见 4.2）；指针在绘图区水平范围外时不更新。
- 十字线：对每条存在激活索引的 X 轴，在其 `xOf(轴索引, 激活索引)` 处画一条从 `plotRect.top` 到 `plotRect.bottom` 的竖向虚线（现有 4/4 虚线样式与 `crosshairColor`）。两条轴的激活类目中心不同则出现两条线，相同则重合成一条。
- 高亮点：遍历可见 `LineSeriesOption`；用该系列所绑 X 轴的激活索引取动画值，用所绑 Y 轴算 y；若值存在且点落在绘图区垂直范围内，按现有样式画 `surfaceColor` 外圈 + 系列色内点。
- Tooltip 数据：
  - 按 `xAxisIndex` 升序遍历每条 X 轴。若该轴有激活索引且在该轴可见窗口内，生成一个分组：`category = xAxes[axis].data[index]`；`items` **只包含 `series.xAxisIndex == axis` 的系列**（绑定到该 X 轴），再筛选未被图例隐藏、索引小于 `series.data.length`、值为有限非 null 的项，按 `series` 声明顺序排列。绑定到其它 X 轴的系列绝不出现在本分组，也不重复列出；`ChartTooltipItem` 字段不变（其 `series` 可读出 `xAxisIndex`），不新增轴索引字段。`formattedValue` 用系列所绑 Y 轴的 `formatter ?? formatAxisNumber`。
  - 没有数据项的分组不输出；所有分组都为空时不显示 Tooltip。
  - 内置卡片：每个分组先渲染类目标题，再渲染该组的行；单轴时视觉与现在一致。自定义 `TooltipOption.builder` 收到 `ChartTooltipData(groups: ...)`。
- Tooltip 锚点：取第一个输出分组在其 X 轴上的激活类目中心 x，与 `plotRect.center.dy`（沿用现在的居中策略）。
- **可见窗口按 build 时过滤**：每次 build 计算 layout 后，仅当某轴的激活索引满足 `layout.xAxes[axisIndex].isVisible(index)` 时，该轴才画十字线、画高亮点并进入 Tooltip 分组；索引越界或不在窗口内一律按无激活处理。dataZoom 平移只改窗口状态、不会触发 `didUpdateWidget`，所以必须在 build/布局结果上过滤，不能只在 `didUpdateWidget` 清理；平移回来后可重新生效（激活索引并未被清除）。
- **激活状态转移规则**（每轴独立保存；`_activeIndices` 恒为 `List<int?>` 且长度等于当前 `option.xAxes.length`，`null` 表示未激活；`initState` 初始化为全 `null`）：
  - **每次 `didUpdateWidget` 的第一步：按新 `xAxes.length` 迁移列表长度**（不管 `tooltip.show` 是否变化）——新建长度 `newCount` 的列表，对 `i < min(oldCount, newCount)` 复制旧 `_activeIndices[i]`（`null` 保持），对新增的轴索引（`oldCount <= i < newCount`）填 `null`，被移除的轴丢弃。例：2 条变 1 条 → 原索引 0 保留、原索引 1 丢弃；1 条变 2 条 → 原索引 0 保留、新索引 1 为 `null`。之后才执行下表其余规则。
  | 事件 | `_activeIndices` 处理 | 绘制/交互结果 |
  |---|---|---|
  | 指针在绘图区横向范围内点击/拖动/长按 | 每条 X 轴写为 `indexAtX(axis, dx)` 的结果（空轴为 `null`） | 按 4.6 过滤后画十字线/高亮点/Tooltip |
  | 指针在绘图区横向范围外 | 不变 | 不变 |
  | dataZoom 平移/滑块跳转 | **不清空** | build 时按当前窗口 `isVisible` 过滤；平移回来可重新显示原激活 |
  | `didUpdateWidget`：完成长度迁移后，新 option `tooltip.show == false`（含 true→false 切换） | **全部清空为 `null`**（与现状 `chart_view.dart:132-135` 关闭 tooltip 时清空一致） | 关闭期间不响应手势、不画十字线/高亮点/Tooltip；之后重新开启 `tooltip.show == true` **不恢复旧激活**，直到用户再次点击/拖动产生新的激活 |
  | `didUpdateWidget`：完成长度迁移后，`tooltip.show` 保持 `true` 或 false→true | 对每条轴 i：若当前值 `index != null && index >= 新 option.xAxes[i].data.length`（越界，含新轴类目为 0）则置 `null`，否则保留；新增轴保持 `null` | 若旧的激活索引在新数据下仍有效则继续生效（与现状仅清越界/关闭一致）；被移除的轴不再绘制 |
  | `tooltip.show == false` 期间 build | 不变（维持空） | 不读也不写激活状态；`rawActive` 恒按无激活处理 |
  - 实现上 `didUpdateWidget` 依次执行「长度迁移 → 若 `!option.tooltip.show` 全部置 `null`，否则剔除越界项」；build 里若 `!option.tooltip.show` 则不渲染任何十字线/高亮点/Tooltip、手势处理直接返回；读取激活索引前按 `_activeIndices.length` 做边界保护。

### 4.7 绘制层叠与 zIndex

- **系列排序器（唯一来源）**：`SeriesOption.zIndex` 为 int，默认 0。系列绘制顺序按 `(zIndex 升序, series 声明索引升序)` 稳定排序；后绘制者覆盖先绘制者；全部为默认 0 时与现有 `series` 声明顺序一致。
- **系列整体一层**：同一系列的柱体、面积、折线路径、symbol、Canvas 文本标签在该系列的同一遍绘制中完成，因此高 `zIndex` 系列的图形与文本都可盖住低 `zIndex` 系列的图形与文本。
- **完整绘制层级（自下而上，4.3 引用此处）**：横向网格线（按 Y 轴 `splitLine.show`）→ 按系列排序器排列的全部系列 → 各轴标签与轴名 → 十字线与高亮点。网格线始终在全部系列之下；轴标签/轴名/十字线/高亮点始终在全部系列之上；它们都不参与 `zIndex` 排序。图例与 Tooltip 是图表外组件，也不参与。
- **不影响顺序**：图例项、Tooltip 分组与条目仍按 `series` 声明顺序与 X 轴顺序，不按 `zIndex` 重排；柱状槽位与柱宽仍按声明顺序计算（4.3）。
- **复用**：Canvas 文本标签的 `hideOverlap` 优先级（4.5）与 Widget 标签之间的叠放顺序（4.5）都复用同一系列排序器；Widget 标签叠层位于全部 Canvas 内容之上，不受 `zIndex` 遮挡（维护者已确认）。

### 4.8 dataZoom

- `DataZoomOption` 与滑块交互不变；滑块仍只有一个，窗口比例 `[start, end]` 共享作用于全部 X 轴（按各轴类目数换算索引窗口），所有 X 轴同步平移。
- Y 轴自动范围继续基于全量数据，不随窗口重算；窗口外的数据不触发崩溃、不生成标签/点/柱。
- 平移后十字线、高亮点与 Tooltip 按各轴当前可见窗口过滤（4.6）；不依赖 `didUpdateWidget`。

## 5. 文档、版本与示例

- `pubspec.yaml` 版本 `0.1.0` → `0.2.0`。不打 tag、不发布 pub.dev（发布需另行确认）。

### 5.1 公开 API 变更清单与迁移说明（必须覆盖）

两端 CHANGELOG 的 0.2.0 记录严格按 AGENTS.md:96 规定的五组同步更新：英文 `Added` / `Changed` / `Fixed` / `Removed` / `Security`，中文「新增 / 变更 / 修复 / 移除 / 安全」；五组标题全部出现，无内容的组写 `None` /「无」。本节表格即各组的权威清单，每个公开符号（含新公开类与既有类上新增的公开字段）逐个归组，不得遗漏，也不得另立主题分组。`归属提交` 列为承载该变更的提交（简称：`axes!` = `feat(axes)!`、`labels!` = `feat(labels)!`、`symbol` = `feat(series): add line symbol shapes`、`zIndex` = `feat(series): add zIndex layering`）。

**归组原则**：只有向后兼容的新增（新公开类型、顶层函数，以及既有类上新增的可选字段/可选参数）才列入 `Added`；破坏性变更（删除/重命名既有公开 API，或给既有公开构造函数新增 `required` 参数）只列入 `Changed`。带 `!` 的功能提交可以同时包含 Added 项和 Changed 项，但该提交的 `BREAKING CHANGE:` 段、README 必改迁移示例与 PR 描述的迁移部分**只列 Changed 项**，不列 Added 项。

**Added（新增，向后兼容；两端 CHANGELOG 的 Added 组按此列出）**

| 公开符号 | 说明 | 归属提交 |
|---|---|---|
| `XAxisPosition`（`bottom`、`top`） | 新增枚举 | axes! |
| `YAxisPosition`（`left`、`right`） | 新增枚举 | axes! |
| `SplitLineOption`（`show = true`） | 新增类 | axes! |
| `XAxisLayout` | 新增公开类：单条 X 轴布局（`axisIndex`、`position`、`plotRect`、`totalCount`、`firstIndex`、`lastIndex`、`bandStep`、`windowStart`、`windowSpan`、`labels`、`visibleCount`、`isVisible`、`xOf`、`indexAtX`） | axes! |
| `YAxisLayout` | 新增公开类：单条 Y 轴布局（`axisIndex`、`position`、`plotRect`、`ticks`、`labels`、`showSplitLine`、`yOf`） | axes! |
| `ChartTooltipGroup` | 新增公开类：Tooltip 分组（`xAxisIndex`、`index`、`category`、`items`），作为 `ChartTooltipData.groups` 的元素类型 | axes! |
| `validateChartOption(ChartOption)` | 新增顶层校验函数 | axes! |
| `CategoryAxisOption.position` | 既有类新增可选字段 `XAxisPosition?`，默认按轴索引解析（索引 0 bottom，索引 1 取相反侧） | axes! |
| `ValueAxisOption.position`、`ValueAxisOption.splitLine` | 既有类新增可选字段：`YAxisPosition? position`（默认按索引解析：索引 0 left，索引 1 取相反侧）、`SplitLineOption splitLine = const SplitLineOption()`（仅数值 Y 轴） | axes! |
| `SeriesOption.xAxisIndex`、`SeriesOption.yAxisIndex` | 既有类新增可选字段 `int`，默认 `0`（系列绑定到的轴） | axes! |
| `LabelOption`、`LabelPosition`、`ChartLabelData`、`ChartLabelFormatter`、`ChartLabelBuilder` | 新增标签配置/类型 | labels! |
| `SeriesOption.label` | 新增可选字段，默认 `const LabelOption()`（默认关闭） | labels! |
| `LineSeriesOption.symbolShape` | 新增可选字段，默认 `null` 即圆 | symbol |
| `SeriesOption.zIndex` | 新增可选字段，默认 `0` | zIndex |

**Changed（全部破坏性变更；每项须出现在对应提交的 `BREAKING CHANGE:` 段、两端 CHANGELOG 的 Changed 组、PR 描述与 README 必改迁移示例）**

| 公开符号 | 变更与迁移 | 归属提交 |
|---|---|---|
| `ChartOption.xAxis`、`ChartOption.yAxis` | 删除单数字段，改为 `required List<CategoryAxisOption> xAxes`、`List<ValueAxisOption> yAxes`（各 1..2 条，非法抛 `ArgumentError`）。迁移：`xAxis: CategoryAxisOption(...)` → `xAxes: const [CategoryAxisOption(...)]`；`yAxis: ValueAxisOption(...)` → `yAxes: const [ValueAxisOption(...)]`（默认值已是单条 `ValueAxisOption()`，可省略） | axes! |
| `ChartTooltipData` | 删除 `index`、`category`、`items`，改为 `required List<ChartTooltipGroup> groups`（`ChartTooltipGroup` 本身列在 Added；每个分组只含 `series.xAxisIndex == xAxisIndex` 的系列）。迁移：自定义 `TooltipOption.builder` 由 `data.category/data.items` 改为 `data.groups.single.category/items`（单轴）或遍历 `data.groups`（双轴） | axes! |
| `ChartLayout`、`computeChartLayout` | 公开结构重构（签名见 3.5）：删除旧构造与 `ticks`、`yLabels`、`xLabels`、`totalCount`、`firstIndex`、`lastIndex`、`bandStep`、`windowStart`、`windowSpan`、`visibleCount`、`isVisible`、`xOfIndex(int index)`、`yForValue(double value)`、`indexAtX(double dx)`；新增 `List<XAxisLayout> xAxes`、`List<YAxisLayout> yAxes`（两个新公开类列在 Added，均带 `plotRect` 轴内映射方法）与转发方法 `xOf(xAxisIndex, dataIndex)`、`indexAtX(xAxisIndex, dx)`、`yOf(yAxisIndex, value)`。迁移：`xOfIndex(i)` → `xOf(xAxisIndex, i)`（或 `layout.xAxes[xAxisIndex].xOf(i)`）；`yForValue(v)` → `yOf(yAxisIndex, v)`（或 `layout.yAxes[yAxisIndex].yOf(v)`）；**`indexAtX(dx)` → `indexAtX(xAxisIndex, dx)`（或 `layout.xAxes[xAxisIndex].indexAtX(dx)`）**；`totalCount/firstIndex/lastIndex/bandStep/windowStart/windowSpan/visibleCount/isVisible` → `layout.xAxes[xAxisIndex]` 的同名字段/方法；`ticks/yLabels` → `layout.yAxes[yAxisIndex].ticks/labels`；`xLabels` → `layout.xAxes[xAxisIndex].labels`。`computeChartLayout` 参数列表不变、返回结构 breaking | axes! |
| `ChartPainter`（activeIndices） | 删除 `int? activeIndex` 字段与构造参数，改为 `List<int?> activeIndices = const <int?>[]`；`shouldRepaint` 增加比较 | axes! |
| `ChartPainter`（dataLabelBaseStyle） | 新增 `required TextStyle dataLabelBaseStyle` 构造参数；直接构造 `ChartPainter` 的调用方必须传入数据标签基底样式（`ChartView` 自行传入主题样式） | labels! |

**`BREAKING CHANGE:` 段与 README 必改迁移示例的范围**：`feat(axes)!` 只写 Changed 表中归属 `axes!` 的 4 条（`ChartOption.xAxis/yAxis`、`ChartTooltipData`、`ChartLayout/computeChartLayout`、`ChartPainter.activeIndices`）；`feat(labels)!` 只写归属 `labels!` 的 1 条（`ChartPainter.dataLabelBaseStyle`）。Added 项（含 `CategoryAxisOption.position`、`ValueAxisOption.position/splitLine`、`SeriesOption.xAxisIndex/yAxisIndex`、`XAxisLayout`、`YAxisLayout`、`ChartTooltipGroup` 等）出现在 CHANGELOG 的 Added 组和 README 的新特性 / API 一览中，不写进 `BREAKING CHANGE:` 段，也不要求出现在必改迁移示例里。

**Fixed**：本版本无缺陷修复，写 `None` /「无」。

**Removed**：上述迁移中被删除的旧字段/旧成员已并入 Changed 的对应条目，不重复列出；本组写 `None` /「无」。

**Security**：无，写 `None` /「无」。

### 5.2 README、CHANGELOG 与 AGENTS

- **CHANGELOG 分组**：不放宽 AGENTS.md:96。0.2.0 记录严格按 `Added` / `Changed` / `Fixed` / `Removed` / `Security` 五组同步更新；英文版使用这五个标题，中文版用「新增 / 变更 / 修复 / 移除 / 安全」；五组全部出现，无内容的组写 `None` /「无」，破坏性变更及其迁移说明按 5.1 表格归入 `Changed`。0.1.0 历史记录保持原主题分组与内容，英文版只做翻译，不改写已发布历史。两个版本的 0.2.0 都不写发布日期（未发布）。
- `CHANGELOG.md`：英文默认版。`CHANGELOG.zh-CN.md`：中文版。两版顶部互链、内容等价，均包含 5.1 的迁移清单与新增功能。
- `README.md`：英文默认版。翻译现有全部章节并更新到 0.2.0 API：安装、快速开始、交互说明、配置速查（含 `xAxes` / `yAxes` / `position` / `splitLine` / `label` / `symbolShape` / `zIndex` / 分组 Tooltip 数据）、高级示例（含 0.1→0.2 迁移）、颜色与主题、导出 API 一览、已知限制、常见问题、开发与验证、仓库结构。顶部语言切换：`English | [简体中文](README.zh-CN.md)`。
- `README.zh-CN.md`：中文版，与英文版章节一一对应、内容等价；顶部：`[English](README.md) | 简体中文`；沿用现有中文正文为基础更新。两版共用 `doc/images/` 图片。
- README 的「已知限制」必须写明 Widget 标签限制（永远在 Canvas 之上、不受 zIndex 遮挡、不参与 hideOverlap、不可交互）；「交互说明」写明双 X 分组 Tooltip；「配置速查」写明 symbol 各自独立覆盖与 splitLine 仅数值 Y 轴。
- **动画说明同步**：现有 README 中「动画由 repaint 驱动重绘，不会重建 Widget 树」改写为「纯 Canvas 图形与文本标签的动画由 `repaint` 驱动重绘、不重建 Widget 树；配置了 Widget 数据标签时，Widget 标签叠层会随动画 tick 重建/重排位置（见 4.5）」。AGENTS.md 的对应不变量同步更新。
- `AGENTS.md` 同步：双语文档维护约定（README 与 CHANGELOG 两版互为镜像）、CHANGELOG 分组规则、测试数量表述改为以实际输出为准、测试落点与 Key 的新增项、公开 API 新签名（validateChartOption / ChartLayout / ChartPainter）、关键不变量（双轴映射、Widget 标签限制、zIndex 仅绘制层叠、动画重建边界）保持精炼。

### 5.3 示例、截图与 dartdoc

- **example 与测试归属**：`example/` 迁移到新 API，并增加可交互演示与对应 widget 测试：双 Y 轴（左/右轴不同量级与 formatter）、双 X 轴（各自类目与常规/自定义 Tooltip 分组）、数据标签（字符串 formatter 与带图标的 Widget builder、位置、`hideOverlap`）、折线四种 `symbolShape` 与图例独立、`zIndex` 叠层、`smooth` 平滑曲线。它们按功能归属进入对应功能提交（见第 7 节），不放 `docs:` 提交。
- 重新生成 `doc/images/overview.png` 与 `doc/images/overview_dark.png`（浅色/深色各一张，覆盖新版 example 页面）；截图与 README 文本属于 docs 提交。
- 导出 API 一览以 `lib/fl_device_charts.dart` 为准并同步 README 中英文两版。
- dartdoc 全部中文；不翻译为英文。

## 6. 测试与验收

### 6.1 自动检查

仓库根与 `example/` 均：

- `flutter analyze` → `No issues found!`
- `flutter test` → 全部通过

CI 仍固定 Flutter `3.38.2`，不改 CI 配置。

### 6.2 测试矩阵

- **轴解析与校验**：默认位置（单轴 bottom/left；双轴 second 取相反侧）、显式位置、非法轴数量、重复位置、越界 `xAxisIndex` / `yAxisIndex` 由 `validateChartOption` 抛 `ArgumentError`；**空数据下非法配置仍抛错**（校验先于空态，`ChartView` 与 `computeChartLayout` 两条入口都测）。
- **布局**：双 Y 轴各自范围与刻度（含柱状绑定轴 include 0）、左/右 Y 标签与轴名位置（无右轴时右侧仅 `padding.right`，单轴布局与现状一致）、顶部/底部 X 标签与抽稀；双 X 独立 `data` 与不同长度的带宽/位置；dataZoom 比例分别作用于两轴；dataZoom 不改 Y 范围；**空类目 X 轴哨兵**：`totalCount = 0` 时 `windowStart = 0`、`windowSpan = 0`、`bandStep = 0`、`firstIndex = 0`、`lastIndex = -1`、`labels` 为空、`visibleCount = 0`、`isVisible` 恒 `false`、`XAxisLayout.xOf` 返回 `double.nan`、`XAxisLayout.indexAtX` 返回 `null`，不出现除零/Infinity；部分轴无类目时其它轴正常。
- **轴内映射与转发**：`XAxisLayout.xOf` / `indexAtX` 与 `YAxisLayout.yOf` 按 4.2 计算；`ChartLayout.xOf/indexAtX/yOf` 对越界轴索引与不可绘制布局返回哨兵，对有效索引与轴内方法结果一致。
- **zoom 归一化（直接调用 `computeChartLayout`）**：先判非有限——`NaN`、`+Infinity`、`-Infinity` 任一出现即回退 `0..1`（覆盖 `(0.5, Infinity)`、`(-Infinity, 0.8)`、`(NaN, 0.8)`）；两者都有限时越界值（如 `(-0.5, 1.5)`）各自 clamp 到 `[0, 1]`，clamp 后 `zoomEnd <= zoomStart`（如 `(0.8, 0.2)`、`(0.5, 0.5)`）回退 `0..1`；`ChartView` 经同一入口得到相同窗口。
- **不可绘制尺寸**：`plotRect` 宽高 ≤ 0 时 `isDrawable = false`、`xAxes`/`yAxes` 为空、映射走哨兵。
- **splitLine**：默认每数值 Y 轴 `true`；`SplitLineOption(show: false)` 只关闭该轴；两条 Y 轴的刻度网格都绘制；分类 X 轴无竖向网格线。
- **系列绑定**：折线/柱状使用各自 `xAxisIndex`、`yAxisIndex`；面积零基线用所绑 Y 轴；不同 X 轴的柱各自分组；同 X 轴不同 Y 轴柱同组且槽位/宽度按声明顺序固定。
- **symbol**：`symbolShape` 四值、默认 `null` 为圆；改图例形状不影响 symbol，改 symbol 不影响图例；`showSymbol: false` 仍可显示标签；保留单点兜底点（半径 = `lineWidth`，不受 `symbolShape` 影响）。
- **标签**：默认关闭；默认文本原始值；formatter 文本；builder Widget 与优先级；空字符串跳过；位置六种及边缘内移/裁剪；`hideOverlap` 关闭不隐藏、开启按 4.7 逆序优先级隐藏且不影响 Widget 标签；0 值柱仍出 `"0"` 标签；null/窗口外/隐藏系列不出标签；**调用边界**：`label.show == false` 或被图例隐藏（因子 ≤ 0.001）的系列不调用 `formatter` 与 `builder`，显隐动画因子升过 0.001 后才调用；动画期间值为最终值而位置变化（widget 测试在动画中途断言）；Widget 标签层随动画 tick 重建并更新位置，纯 Canvas 文本标签不重建 Widget 树。
- **LabelGeometry（内部单测，按 `package:fl_device_charts/src/render/label_geometry.dart` 导入）**：`animatedValue` 与现状 `_animatedValue` 公式一致（入场、切换、`progress >= 1`、`fromData` 缺项/短数组、非有限目标）；`candidateIndices` 与 `visibleLabelIndices` 正确区分几何候选与可见标签项（`label.show == false`、因子 `0`/`0.001`/`> 0.001`）；`resolvePosition` 的 auto 规则（折线、柱状正值/负值/0、显式位置原样）；`lineAnchorRect` 中心与边长；`barRect` 覆盖柱宽公式、槽位、显隐因子伸缩、0 值零高度、`bandStep <= 0` 返回 `Rect.zero`，且 `ChartPainter` 绘制柱体与标签锚定框使用同一矩形；`preferredRect` 只接收已解析位置与尺寸（无 isBar/rawValue）；`clampToPlot` 四边与超宽/超高；`resolveOverlap` 使用 `LabelKey` 值相等（`(0,1)` 与 `(1,0)` 不碰撞）。两条渲染路径对同一输入得到相同矩形。
- **Widget 标签层**：子项用 `ValueKey('fl_device_charts_widget_label_<seriesIndex>_<dataIndex>')` 定位；按实际布局尺寸摆放（超宽左对齐、`ClipRect` 只裁剪到 `plotRect`，不画到坐标轴/图例/内边距区域）；叠放顺序复用系列排序；`IgnorePointer` 不拦截手势；位于 Canvas 之上、Tooltip 之下（激活 Tooltip 时 Tooltip 视觉在上层）。**挂载与生命周期**：挂载只看结构条件（任一 `label.show && label.builder != null` 的系列）——图例先隐藏再显示，隐藏期间层保持挂载且不调用 builder，重新显示瞬间因子为 0 不产生子项，随后动画 tick 驱动 `ListenableBuilder` 重建、因子升过 0.001 后标签重新出现并跟随位置；无 builder 或 `show == false` 时不挂载；`WidgetLabelLayer` 可从 `src/widget/label_layer.dart` 导入但不在 barrel 导出。delegate 用 `performLayout(Size size)` 且 `layoutChild` 使用无约束（自然尺寸）。
- **Tooltip 与十字线**：单轴行为不回退（分组内数据、formatter、隐藏系列跳过、`tooltip.show = false`）；双 X 各自吸附、分组、锚点与高亮点；**分组归属**：每条 X 轴只列出 `series.xAxisIndex == xAxisIndex` 的系列，不会串入其它轴的系列、也不重复；自定义 builder 收到分组数据；dataZoom 平移后窗口外的激活索引不画十字线、不画高亮点、不进入 Tooltip（在 build 的 layout 上过滤，不依赖 `didUpdateWidget`），平移回来原激活可重新显示；**状态转移**：每次 `didUpdateWidget` 先按新 `xAxes.length` 迁移 `_activeIndices`（2→1 丢弃被移除轴、1→2 新轴补 `null`、共同索引保留），再做 `tooltip.show` 清空/越界剔除；`tooltip.show` 由 true 变 false 时全部清空，重新开启不恢复旧激活；数据更新只清越界索引，仍有效的索引保留；`tooltip.show == false` 时手势无响应。
- **zIndex**：排序稳定；同值保持声明顺序；柱宽/槽位不变；图例与 Tooltip 顺序不变；Canvas 标签随系列层；`hideOverlap` 与 Widget 标签排序复用同一排序器；网格线在全部系列之下、轴标签/轴名/十字线在全部系列之上。
- **公开签名**：`validateChartOption`、`XAxisLayout`、`YAxisLayout`、`ChartLayout`、`ChartPainter` 可按 3.1 / 3.5 / 3.6 的冻结签名从 barrel 导入；旧字段不再存在（迁移后的测试与 example 编译通过）。
- **空态**：完全无类目/无非有限值回退占位；部分轴无类目仍绘制其它轴；空态不绕过校验。
- **纯文字文档项不在本矩阵做自动测试**（避免与提交顺序冲突），由 6.3 人工验收。

### 6.3 人工验收（PR 检查清单，不写入 `test/`）

以下为纯文档/元数据项，由维护者或评审在合并前人工核对，不写成 `flutter test` 用例：

- README 中英文文件存在且顶部互相链接，章节一一对应；CHANGELOG 中英文文件存在且互链。
- CHANGELOG 0.2.0 严格按 `Added` / `Changed` / `Fixed` / `Removed` / `Security`（中文五组）分组且无内容组写「无」，并逐个包含 5.1 表格列出的公开符号与迁移说明。
- `pubspec.yaml` 版本为 `0.2.0`（由最后的 `chore(release)` 提交写入）；各提交标题/正文中的版本与 CHANGELOG 目标版本一致。
- README 的导出 API 一览与 `lib/fl_device_charts.dart` 的 barrel 导出逐项对齐。
- README「交互说明」「配置速查」「已知限制」及 AGENTS.md 已按 5.2 更新（动画重建边界、Widget 标签限制、双 X 分组 Tooltip、symbol 独立覆盖、splitLine 仅数值 Y 轴）。

## 7. 交付方式

- 分支：`feat/dual-axes-labels-zindex`，从最新 `main` 切出，单个 PR 面向 `main`。
- **规则豁免记录**：维护者明确选择「一个大 PR 一次交付」，因此本分支在本 PR 内承载 6 项需求。这是对 AGENTS.md「一个分支只做一件事」的一次性豁免；不修改 AGENTS.md 的通用规则，豁免记录在本规格与 PR 描述中。
- PR 标题（Squash 后作为 `main` 提交标题）：`feat(charts)!: add dual axes, data labels, zIndex and bilingual docs`。
- PR 先以 Draft 形式提交本设计文档供审阅；评审修订提交后仍为 Draft；设计获维护者批准后再推实现与文档。
- PR 描述必须包含：改动内容与动机、关联需求、维护者确认记录（第 2 节 4 条）、规则豁免说明、验证命令与结果、风险与未覆盖部分、5.1 迁移说明。
- 提交拆分：每个提交只做一类事、每个提交前都通过仓库根与 `example/` 的完整 analyze/test；功能提交自带对应测试与 example 演示，不得塞进 `docs:` 提交：
  1. `docs: add design spec for chart features 0.2.0`（本规格；后续评审修订为独立 `docs: revise spec after design review` 提交）
  2. `feat(axes)!: switch to axis lists with dual x and y support` — 轴模型与配置（`xAxes`/`yAxes`、`XAxisPosition`/`YAxisPosition`、`position`、`splitLine`、`xAxisIndex`/`yAxisIndex`）、`validateChartOption`、布局（`XAxisLayout`/`YAxisLayout`/`computeChartLayout`）、绘制与交互/分组 Tooltip（`ChartTooltipData`/`ChartTooltipGroup`、`ChartPainter.activeIndices`）、现有测试与 example 迁移到新 API，以及双轴的布局/widget/example 测试；**不含**任何数据标签 API（`dataLabelBaseStyle` 不在此提交）。正文含 `BREAKING CHANGE:` 段，逐条列出 5.1 Changed 表中归属 `axes!` 的破坏性条目（`ChartOption.xAxis/yAxis`、`ChartTooltipData` 分组、`ChartLayout`、`ChartPainter.activeIndices`）。
  3. `feat(labels)!: add data labels for line and bar series` — `LabelOption` / `LabelPosition` / `ChartLabelData` / 回调类型、`SeriesOption.label`、内部 `LabelGeometry`（共享数据动画插值、柱体矩形、锚定框、auto 解析与标签几何；`ChartPainter` 的柱体绘制与两条标签路径都改为调用它）与内部 `WidgetLabelLayer`、`ChartPainter.dataLabelBaseStyle`（required，本提交引入）、对应测试、example 标签演示（文本 formatter + Widget builder、位置、hideOverlap）。因 `ChartPainter` 新增 required 参数，本提交也带 `!`，正文 `BREAKING CHANGE:` 只写 `ChartPainter` 新增 `required TextStyle dataLabelBaseStyle`（其余标签 API 为向后兼容新增，不写入 BREAKING CHANGE 段）。
  4. `feat(series): add line symbol shapes` — `symbolShape`、对应测试、example symbol 演示（含与图例独立）。
  5. `feat(series): add zIndex layering` — `zIndex`、对应测试、example 叠层演示。
  6. `docs: add bilingual readme and changelog for 0.2.0` — README 中英文、CHANGELOG 中英文、AGENTS.md、截图；不含代码、测试或 example 逻辑改动。
  7. `chore(release): bump version to 0.2.0` — 只改 `pubspec.yaml` 的版本号一行。docs 提交时 `pubspec.yaml` 仍为 `0.1.0` 属预期（CHANGELOG 写的是目标版本，版本号由本提交对齐）；纯文档项按 6.3 人工验收，不作为自动测试。
- 合并：CI `test` 全绿、diff 自查后，等维护者明确同意；只能 Squash and merge，合并后自动删除来源分支。代理不自行批准或合并。

## 8. 明确不做

- 不改平滑曲线算法、不新增平滑张力或单调样条、不改变 `smooth` 默认值。
- 不提供数据点自定义 Canvas 绘制回调，不复用图例的 Widget builder 画数据点。
- Widget 标签不参与 `hideOverlap`、不可交互、不被 Canvas 系列按 `zIndex` 遮挡。
- 不新增 X 轴名称、`offset`、超过 2 条的轴、堆叠柱、双轴刻度强制对齐、`barGap` 配置。
- `zIndex` 不重排图例/Tooltip，不改变柱状槽位与柱宽，不参与坐标轴/网格/十字线排序。
- 不把 dartdoc 翻译成英文；不改 CI 固定版本；不打 tag、不发布 pub.dev。
