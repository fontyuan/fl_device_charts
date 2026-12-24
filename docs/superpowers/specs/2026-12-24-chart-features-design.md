# fl_device_charts 0.2.0 设计规格

- 日期：2026-12-24
- 状态：待维护者评审
- 分支：`feat/dual-axes-labels-zindex`
- 目标版本：`0.2.0`（破坏性变更：`xAxis` / `yAxis` 改为 `xAxes` / `yAxes`）

## 1. 目标

在一个 PR 内交付 6 项需求（README 双语、折线 symbol 与图例规则、平滑曲线、数据标签、双 X/Y 轴、系列层级），并同步更新示例、测试与截图。

平滑曲线经确认已由现有 `LineSeriesOption(smooth: true)`（Catmull-Rom 三次贝塞尔）满足，本次不修改平滑算法，也不新增张力或其它曲线算法，只在文档与示例中体现。

## 2. 已确认决策

| 主题 | 决策 |
|---|---|
| README | `README.md` 为英文（默认）；`README.zh-CN.md` 为中文；两版顶部互相链接（`English \| 简体中文`），章节、表格、截图说明一一对应，改一版必须同步另一版 |
| CHANGELOG | 同样双语：`CHANGELOG.md` 英文（默认）+ `CHANGELOG.zh-CN.md` 中文，顶部互链；dartdoc 与 AGENTS.md 保持中文 |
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
| 双 X 交互 | 每个 X 轴按指针横向位置各自吸附最近可见类目；十字线各画在各自类目中心；Tooltip 按 X 轴分组列出所有可见系列 |
| 双 Y 网格线 | 参考 ECharts：每个数值轴默认都画自己的 `splitLine`，可用每轴 `splitLine.show: false` 关闭；不强制两轴刻度对齐 |
| 柱状分组 | 参考 ECharts：同一 X 轴上的柱状系列（无论绑左轴还是右轴）共享一组槽位并排；不同 X 轴各自计算槽位 |
| 层级 | 系列新增 `zIndex`（int，默认 0），值越大越在上层；参考 ECharts 以系列为单位，面积/折线/symbol/Canvas 文本标签作为一层一起排序；同值按 `series` 声明顺序；只影响绘制层叠，不影响图例/Tooltip 顺序；不改变柱状槽位与柱宽 |
| Widget 标签限制 | 作为 Canvas 之上的 Flutter 叠层渲染：不拦截手势、不参与 `hideOverlap`、不会被其它系列的 Canvas 图形按 zIndex 遮挡；位置仍按 `label.position` 与边缘内移规则跟随动画 |
| 交付 | 单个分支 `feat/dual-axes-labels-zindex`、单个 PR，标题 `feat(charts)!: add dual axes, data labels, zIndex and bilingual docs`，Squash 合并；版本升 `0.2.0`；示例与测试更新并更新 README 截图 |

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
```

- 旧的 `ChartOption.xAxis`、`ChartOption.yAxis` 字段删除；不提供弃用别名。
- 不新增 X 轴 `name`。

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

### 3.5 布局对象

`ChartLayout` 去掉单轴假设，改为持有每条轴的布局并把坐标映射改为带轴索引：

- `ChartLayout.size`、`plotRect` 保留；提供按轴索引的 X/Y 坐标映射（如 `xOf(xAxisIndex, dataIndex)`、`yOf(yAxisIndex, value)`）与各轴可见窗口查询。
- 每条 X 轴对应一个 `XAxisLayout`：位置、该轴的 `XAxisLabelLayout` 列表（已完成抽稀）、`totalCount`、`firstIndex`、`lastIndex`、`bandStep`、`windowStart`、`windowSpan`。
- 每条 Y 轴对应一个 `YAxisLayout`：位置、`ValueAxisTicks`、`YAxisLabelLayout` 列表、是否绘制 `splitLine`。
- `YAxisLabelLayout`、`XAxisLabelLayout` 保留；旧单轴字段（单数 `ticks`、`yLabels`、`xLabels`、`bandStep`、`windowStart`、`windowSpan` 等）迁移到各轴布局对象，不保留兼容别名。

## 4. 行为规格

### 4.1 轴解析与校验

- `xAxes`、`yAxes` 长度必须为 1 或 2；`series` 中每个 `xAxisIndex` / `yAxisIndex` 必须落在对应列表范围内；否则 `computeChartLayout` 抛出 `ArgumentError`。
- 位置默认值与 ECharts 一致：
  - X 轴：索引 0 未指定时为 `bottom`；存在索引 1 时，未指定则取与索引 0 已解析位置相反的一侧。
  - Y 轴：索引 0 未指定时为 `left`；存在索引 1 时，未指定则取与索引 0 已解析位置相反的一侧。
- 两条轴最终落在同一侧（例如两条都显式 `bottom`）时抛出 `ArgumentError`。
- 空状态：`series` 为空、或所有 X 轴都没有类目、或所有系列都没有任何有限数值时，沿用现有空态占位（`emptyBuilder` / “暂无数据”）。仅部分 X 轴没有类目时，该轴没有点与标签，图表照常绘制其它轴。

### 4.2 布局

- 所有轴共享同一个 `plotRect`（同一 grid）。
- 绘图区留白：
  - 左：`padding.left` + 左 Y 轴标签最大宽度 + `chartYLabelGap`（无左轴时仅 `padding.left`）。
  - 右：`padding.right` + 右 Y 轴标签最大宽度 + `chartYLabelGap`。
  - 上：`padding.top` 起，若任一 Y 轴有名称则留一行轴名高度 + `chartAxisNameGap`；若有顶部 X 轴再留一行标签高度 + `chartXLabelGap`；顺序为自上而下「Y 轴名 → 顶部 X 轴标签 → 绘图区」。
  - 下：`padding.bottom` + 底部 X 轴存在时一行标签高度 + `chartXLabelGap`。
- 每条 Y 轴独立计算：
  - 绑定到该轴的系列为所有 `yAxisIndex == i` 的系列；收集其全部有限数值（不按 dataZoom 窗口过滤）。
  - 若其中有 `BarSeriesOption`，该轴 `includeZero` 为 `true`；无任何有效值时也沿用现有 `values.isEmpty` 处理。
  - `buildValueAxisTicks(data, min: axis.min, max: axis.max, splitNumber: axis.splitNumber, includeZero: ...)`；标签文本用 `axis.formatter ?? formatAxisNumber`。
  - `yOf(i, value)` 用该轴 ticks 把数值线性映射到 `plotRect`；范围非法时返回 `plotRect.center.dy`；不钳制（绘制处裁剪）。
  - 未绑定任何系列的轴仍然绘制（刻度按空数据与自身 `min` / `max` 规则生成）。
- 每条 X 轴独立计算：
  - 可见窗口比例 `[zoomStart, zoomEnd]` 对所有 X 轴共享，分别作用到各自的 `totalCount`：`windowStart = zoomStart * totalCount`、`windowSpan = (zoomEnd - zoomStart) * totalCount`、`bandStep = plotRect.width / windowSpan`；`firstIndex` / `lastIndex` 用与现有相同的类目中心含边界算法，按各自 `totalCount` 计算。
  - `xOf(i, index) = plotRect.left + (index + 0.5 - windowStart) * bandStep`。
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
- 绘制顺序：先横向网格线（按 Y 轴），再按 `zIndex` 排好序的系列，再各轴标签/轴名，最后十字线；Widget 标签叠层见 4.5。

### 4.4 折线 symbol 形状与图例

- `LineSeriesOption.symbolShape` 为 `null` 时数据点形状恒为 `circle`；不读取 `LegendOption.iconShape` 或 `SeriesOption.legendIconShape`。
- 显式设置 `symbolShape` 只影响该系列数据点标记，不影响图例图标；显式设置图例（全局或系列级）只影响图例，不影响数据点；两边都设置时各自生效。两边都不设置时都是圆（形状一致）。
- 四种形状都用系列最终颜色实心绘制，外接正方形为 `symbolSize × symbolSize`，中心在数据点：
  - `circle`：直径 `symbolSize` 的圆（与现状一致）。
  - `square`：边长 `symbolSize` 的正方形。
  - `triangle`：正向等腰三角形，顶点在方框上边中点，底边为方框下边。
  - `diamond`：菱形，四个顶点在方框四边中点。
- `showSymbol: false` 只隐藏数据点标记；图例 `iconBuilder` 仍只作用于图例，不复用为数据点绘制；不提供自定义 Canvas symbol 回调。
- 柱状系列与柱状图例行为不变。

### 4.5 数据标签

**可见范围**

- 仅当 `label.show == true` 时绘制。
- 仅对“候选数据项”绘制：数据索引同时小于 `series.data.length` 与该系列所绑 X 轴的类目数，值为非 null 的有限数，且索引落在该 X 轴当前 dataZoom 可见窗口内。
- 系列被图例隐藏（显隐因子 ≤ 0.001）时不绘制；显隐动画中跟随系列因子变化（文本透明度乘以因子，Widget 用 `Opacity`）。
- 折线 `showSymbol: false` 不影响标签。
- 值为 0 的柱状项：柱体仍不画，但开启标签时在零基线位置显示 `"0"`（ECharts 行为）。

**文本、回调与优先级**

- 优先级：`label.builder != null` → 渲染 Widget 标签；否则文本 = `label.formatter?.call(data) ?? data.value.toString()`。
- 文本为空的字符串则不绘制该标签。
- `ChartLabelData.value` 始终是系列配置里的最终目标值（不是动画中间值）；`defaultText = value.toString()`；`category` 取系列所绑 X 轴在该索引处的类目（候选数据项已保证索引有效）。
- Canvas 文本样式：以主题 `textTheme.labelSmall` 为基底；`color` 未设时取系列最终颜色，`fontSize` / `fontWeight` 未设时沿用基底；设置后分别覆盖。使用传入 painter 的 `TextScaler` 与 `TextDirection`（支持系统字体缩放与 RTL），单行不换行。
- Widget 标签：对每个候选数据点调用一次 `builder(context, data)`（`data` 同最终值），返回的 Widget 原样使用，样式由 builder 自己决定。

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
- 开启时按绘制层优先级从高到低贪心保留：先按系列 `zIndex` 降序，其次同 `zIndex` 下 `series` 声明索引降序，再次同系列数据索引降序。依次检查每个候选标签矩形，与已保留标签矩形有正面积重叠则隐藏，否则保留；最终保留的标签仍按正常绘制顺序绘制。
- 关闭时不做任何隐藏（标签可以重叠）。

**动画**

- 入场与数据切换：标签文本/Widget 数据始终是最终目标值；位置按当前动画的插值数值计算，因此从基线移动到终点。文本标签绘制在入场动画期间就可见（随系列因子生效）；Widget 标签同样在动画期间按帧更新位置（Widget 标签层监听动画 `Listenable` 重建位置）。
- 图例显隐动画：柱体与系列按现有显隐因子伸缩/淡出，标签位置跟随伸缩后的几何；因子 ≤ 0.001 时移除/不画。
- 关闭动画（`Duration.zero`）时直接显示在最终位置。

**Widget 标签叠层**

- 渲染在 `CustomPaint` 之上的独立叠层，与 Canvas 图形不能交错。因此 Widget 标签永远在全部 Canvas 内容（包括更高 `zIndex` 系列的图形与文本）之上，不会被它们遮挡，也不参与系列层级的遮挡关系；Widget 标签彼此之间的叠放顺序按系列绘制顺序（`zIndex` 升序、声明顺序升序）与数据索引升序排列，后绘制的在上。
- 整个叠层包在 `IgnorePointer` 中，不拦截点击/拖动/长按手势，Tooltip 与 dataZoom 手势保持可用；标签本身不可交互。
- 只有候选数据项才调用 builder；Widget 数量可能很多，性能由使用方控制。

### 4.6 双 X 轴的十字线与 Tooltip

- 激活状态从单个 `activeIndex` 改为每个 X 轴一个激活索引。指针在绘图区水平范围内点击/拖动/长按时，对每条 X 轴分别按自己的 `bandStep`、`windowStart` 计算最近可见类目索引（沿用现有 `indexAtX` 的取整与钳制规则）；指针在绘图区水平范围外时不更新。
- 十字线：对每条存在激活索引的 X 轴，在其 `xOf(轴索引, 激活索引)` 处画一条从 `plotRect.top` 到 `plotRect.bottom` 的竖向虚线（现有 4/4 虚线样式与 `crosshairColor`）。两条轴的激活类目中心不同则出现两条线，相同则重合成一条。
- 高亮点：遍历可见 `LineSeriesOption`；用该系列所绑 X 轴的激活索引取动画值，用所绑 Y 轴算 y；若值存在且点落在绘图区垂直范围内，按现有样式画 `surfaceColor` 外圈 + 系列色内点。
- Tooltip 数据：
  - 按 `xAxisIndex` 升序遍历每条 X 轴。若该轴有激活索引且在该轴可见窗口内，生成一个分组：`category = xAxes[axis].data[index]`，`items` 为该轴下所有未被图例隐藏、索引小于 `series.data.length`、值为有限非 null 的系列（按 `series` 声明顺序）；`formattedValue` 用系列所绑 Y 轴的 `formatter ?? formatAxisNumber`。
  - 没有数据项的分组不输出；所有分组都为空时不显示 Tooltip。
  - 内置卡片：每个分组先渲染类目标题，再渲染该组的行；单轴时视觉与现在一致。自定义 `TooltipOption.builder` 收到 `ChartTooltipData(groups: ...)`。
- Tooltip 锚点：取第一个输出分组在其 X 轴上的激活类目中心 x，与 `plotRect.center.dy`（沿用现在的居中策略）。
- 数据更新后（`didUpdateWidget`）清理每条轴越界或不再可见的激活索引；`tooltip.show == false` 时不响应手势、不显示 Tooltip 与十字线。

### 4.7 zIndex

- `SeriesOption.zIndex` 为 int，默认 0。系列绘制顺序按 `(zIndex 升序, series 声明索引升序)` 稳定排序；后绘制者覆盖先绘制者。全部为默认 0 时顺序与现有 `series` 顺序一致。
- “系列整体一层”：同一系列的柱体、面积、折线路径、symbol、Canvas 文本标签都在该系列的这一遍绘制中完成，因此高 `zIndex` 系列的点与文本可盖住低 `zIndex` 系列的图形与文本。
- 仅影响系列层叠：图例项顺序、Tooltip 分组与条目顺序仍按 `series` 声明顺序与 X 轴顺序，不按 `zIndex` 重排；柱状槽位与柱宽按声明顺序计算不变。
- 网格、坐标轴标签与轴名、十字线与高亮点、图例都绘制在全部系列之上/之外，不参与 `zIndex`。Widget 标签叠层规则见 4.5（永远在 Canvas 之上）。

### 4.8 dataZoom

- `DataZoomOption` 与滑块交互不变；滑块仍只有一个，窗口比例 `[start, end]` 共享作用于全部 X 轴（按各轴类目数换算索引窗口），所有 X 轴同步平移。
- Y 轴自动范围继续基于全量数据，不随窗口重算；窗口外的数据不触发崩溃、不生成标签/点/柱。

## 5. 文档、版本与示例

- `pubspec.yaml` 版本 `0.1.0` → `0.2.0`。不打 tag、不发布 pub.dev（发布需另行确认）。
- `README.md`：英文默认版。翻译现有全部章节并更新到 0.2.0 API：安装、快速开始、交互说明、配置速查（含 `xAxes` / `yAxes` / `position` / `splitLine` / `label` / `symbolShape` / `zIndex` / 分组 Tooltip 数据）、高级示例、颜色与主题、导出 API 一览、已知限制、常见问题、开发与验证、仓库结构。顶部语言切换：`English | [简体中文](README.zh-CN.md)`。
- `README.zh-CN.md`：中文版，与英文版章节一一对应、内容等价；顶部：`[English](README.md) | 简体中文`；沿用现有中文正文为基础更新。两版共用 `doc/images/` 图片。
- `CHANGELOG.md`：英文默认版。`CHANGELOG.zh-CN.md`：中文版。两版顶部互链，内容等价：保留 0.1.0 记录（英文版翻译），新增 0.2.0 记录，包含破坏性变更与迁移说明（`xAxis`/`yAxis` → `xAxes`/`yAxes`、Tooltip 数据分组）、新增功能、文档与示例更新。两者的 `0.2.0` 都不写发布日期（未发布）。
- `AGENTS.md` 同步：双语文档维护约定（README 与 CHANGELOG 两版互为镜像）、测试数量表述更新为以实际输出为准、测试落点与 Key 的新增项、关键不变量（双轴映射、标签层级限制、zIndex 仅绘制层叠）保持精炼。
- 更新 `example/` 到新 API，并增加可交互演示与对应 widget 测试：双 Y 轴（左/右轴不同量级与 formatter）、双 X 轴（各自类目与常规/自定义 Tooltip 分组）、数据标签（字符串 formatter 与带图标的 Widget builder、位置、`hideOverlap`）、折线四种 `symbolShape` 与图例独立、`zIndex` 叠层、`smooth` 平滑曲线。
- 重新生成 `doc/images/overview.png` 与 `doc/images/overview_dark.png`（浅色/深色各一张，覆盖新版 example 页面）。
- 导出 API 一览以 `lib/fl_device_charts.dart` 为准并同步 README 中英文两版。
- dartdoc 全部中文；不翻译为英文。

## 6. 测试与验收

### 6.1 自动检查

仓库根与 `example/` 均：

- `flutter analyze` → `No issues found!`
- `flutter test` → 全部通过

CI 仍固定 Flutter `3.38.2`，不改 CI 配置。

### 6.2 测试矩阵

- **轴解析**：默认位置（单轴 bottom/left；双轴 second 取相反侧）、显式位置、非法轴数量、重复位置、越界 `xAxisIndex` / `yAxisIndex` 抛 `ArgumentError`。
- **布局**：双 Y 轴各自范围与刻度（含柱状绑定轴 include 0）、左/右 Y 标签与轴名位置、顶部/底部 X 标签与抽稀；双 X 独立 `data` 与不同长度的带宽/位置；dataZoom 比例分别作用于两轴；dataZoom 不改 Y 范围。
- **splitLine**：默认每轴 true；`SplitLineOption(show: false)` 只关闭该轴；两轴刻度都绘制。
- **系列绑定**：折线/柱状使用各自 `xAxisIndex`、`yAxisIndex`；面积零基线用所绑 Y 轴；不同 X 轴的柱各自分组；同 X 轴不同 Y 轴柱同组且槽位/宽度按声明顺序固定。
- **symbol**：`symbolShape` 四值、默认 null 为圆；改图例形状不影响 symbol，改 symbol 不影响图例；`showSymbol: false` 仍可显示标签。
- **标签**：默认关闭；默认文本原始值；formatter 文本；builder Widget 与优先级；空字符串跳过；位置六种及边缘内移/裁剪；`hideOverlap` 关闭不隐藏、开启按优先级隐藏且不影响 Widget 标签；0 值柱仍出 `"0"` 标签；null/窗口外/隐藏系列不出标签；动画期间值为最终值而位置变化（widget 测试在动画中途断言）。
- **Tooltip 与十字线**：单轴行为不回退（分组内数据、formatter、隐藏系列跳过、tooltip.show=false）；双 X 各自吸附、分组、锚点与高亮点；自定义 builder 收到分组数据。
- **zIndex**：排序稳定；同值保持声明顺序；柱宽/槽位不变；图例与 Tooltip 顺序不变；Canvas 标签随系列层。
- **空态**：完全无类目/无非有限值回退占位；部分轴无类目仍绘制其它轴。
- **文档**：README/CHANGELOG 中英文文件存在且包含互链；版本 `0.2.0`；导出 API 与 barrel 对齐。

## 7. 交付方式

- 分支：`feat/dual-axes-labels-zindex`，从最新 `main` 切出，单个 PR 面向 `main`。
- PR 标题（Squash 后作为 `main` 提交标题）：`feat(charts)!: add dual axes, data labels, zIndex and bilingual docs`。
- PR 先以 Draft 形式提交本设计文档供审阅；设计通过后再推实现与文档。
- 提交按逻辑拆分，且每个提交前通过仓库根与 `example/` 的完整门禁，例如：
  1. `docs: add design spec for chart features 0.2.0`
  2. `feat(axes)!: switch to axis lists with dual x and y support`（模型、布局、绘制、交互、测试与 example 迁移）
  3. `feat(labels): add data labels for line and bar series`
  4. `feat(series): add line symbol shapes`
  5. `feat(series): add zIndex layering`
  6. `docs: add bilingual readme and changelog for 0.2.0`（含 AGENTS、example 演示与截图）
  7. `chore(release): bump version to 0.2.0`
  实际提交拆分在不违反“每个提交门禁通过、一次只做一件事”的前提下可微调。
- PR 描述按规范写清：改动内容与动机、关联需求、验证命令与结果、风险与未覆盖部分、迁移说明。
- 合并：CI `test` 全绿、diff 自查后，等维护者明确同意；只能 Squash and merge，合并后自动删除来源分支。代理不自行批准或合并。

## 8. 明确不做

- 不改平滑曲线算法、不新增平滑张力或单调样条、不改变 `smooth` 默认值。
- 不提供数据点自定义 Canvas 绘制回调，不复用图例的 Widget builder 画数据点。
- Widget 标签不参与 `hideOverlap`、不可交互、不被 Canvas 系列按 `zIndex` 遮挡。
- 不新增 X 轴名称、`offset`、超过 2 条的轴、堆叠柱、双轴刻度强制对齐、`barGap` 配置。
- `zIndex` 不重排图例/Tooltip，不改变柱状槽位与柱宽，不参与坐标轴/网格/十字线排序。
- 不把 dartdoc 翻译成英文；不改 CI 固定版本；不打 tag、不发布 pub.dev。
