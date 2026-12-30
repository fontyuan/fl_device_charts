# fl_device_charts

[English](README.md) | 简体中文

<img src="https://img.shields.io/badge/license-MIT-blue.svg" alt="license" /> <img src="https://img.shields.io/badge/Flutter-%3E%3D3.27-02569B?logo=flutter" alt="flutter" /> <img src="https://img.shields.io/badge/version-0.3.0-5470C6" alt="version" />

轻量、零第三方依赖的 Flutter 图表包，采用 ECharts 风格声明式配置，基于 `CustomPainter` 纯 Canvas 绘制。

<p align="center">
  <img src="doc/images/overview.png" width="360" alt="fl_device_charts 浅色示例" />
  &nbsp;&nbsp;
  <img src="doc/images/overview_dark.png" width="360" alt="fl_device_charts 深色示例" />
</p>

**0.3.0 新增：**

- 折线图、柱状图及二者组合图
- **双 Y 轴（左 / 右）与双 X 轴（底 / 顶）**：每条 Y 轴独立刻度、独立范围与独立 `splitLine`；每条 X 轴可拥有独立类目与带宽；系列通过 `xAxisIndex` / `yAxisIndex` 绑定到轴；点击时只选中一条 X 轴，因此只出现一条 axisPointer 与一个 Tooltip 分组；双 Y 轴时切换图例不改变刻度范围（与 ECharts 一致），单 Y 轴时按可见系列重算
- **数据标签**：折线与柱状均可显示标签，默认关闭；默认文本为原始数值字符串，支持系列级 `formatter`（纯文本）与 `builder`（带图标等自定义 Widget）；支持位置、样式、`hideOverlap`
- **折线数据点形状 `symbolShape`**：圆 / 方 / 三角 / 菱形，默认圆形；图例与 axisPointer 高亮点默认跟随系列的 symbol，可用 `legendIconShape` / `LegendOption.iconShape` 显式覆盖图例
- **系列层级 `zIndex`**：数值越大越在上层，仅影响绘制层叠，不改变图例 / Tooltip 顺序与柱状槽位
- **柱体默认直角**（`BarSeriesOption.barRadius = 0`）；需要圆角时显式设置 `barRadius`（正值圆顶部、负值圆底部）
- **Tooltip 关闭行为**：`TooltipOption.dismissMode` 支持 `TooltipDismissMode.tapOutside`（默认：点击卡片外任意位置隐藏 Tooltip 并清除十字线 / 高亮点）与 `TooltipDismissMode.alwaysShow`（一直展示）
- 入场动画、数据切换过渡动画、图例切换系列显隐动画
- `dataZoom`：横向平移窗口（拖动绘图区 / 底部滑块），窗口外数据不绘制，滑块样式可配置或完全自定义；所有 X 轴共享窗口比例
- 图例：内置圆 / 方 / 三角 / 菱形 + 自定义图形 builder；折线默认跟随自身 `symbolShape`，支持全局或系列级覆盖
- Tooltip 与十字线：内置卡片 + 自定义内容 builder；每次点击只激活一条 X 轴，其分组只包含绑定到该轴的系列；默认点击卡片外隐藏
- 自动“漂亮刻度”、数值格式化（`万` / `亿` / 千分位）、类目标签自动抽稀、跟随主题、支持 RTL 与系统字体缩放
- **大数据量支持**：`LineSeriesOption.sampling`（默认 `LineSampling.auto`，支持 `none` / `auto` / `lttb` / `average` / `min` / `max` / `minMax`）、高密度自动跳过 symbol 与数据标签、柱状批量绘制（直角/细柱一次 `drawRawPoints`，圆角宽柱每系列一个 `Path`）、X 轴标签抽样测宽与缓存
- 支持 Android / iOS / Web / Windows / macOS / Linux（纯 Dart 绘制，不涉及原生通道）

---

## 环境要求

| 项 | 要求 |
|---|---|
| Flutter | `>= 3.27.0`（用到 `Color.withValues`、`Color.a`） |
| Dart SDK | `>= 3.1.0 < 4.0.0` |
| 第三方依赖 | 无（仅依赖 Flutter SDK） |
| CI 验证版本 | Flutter `3.38.2`（固定版本，见 `.github/workflows/ci.yml`） |

---

## 安装

### 方式一：Git 依赖（推荐）

```yaml
dependencies:
  fl_device_charts:
    git:
      url: https://github.com/fontyuan/fl_device_charts.git
      ref: main # 也可写 tag / commit，例如 v0.3.0
```

### 方式二：本地 path 依赖（同机并行开发）

把 `fl_device_charts` 与业务项目放在同一级目录：

```text
workspace/
├── fl_device_charts/        # 本仓库
└── my_app/                  # 业务项目
```

```yaml
dependencies:
  fl_device_charts:
    path: ../fl_device_charts
```

### 方式三：复制包目录

把整个仓库拷到业务项目（如 `third_party/fl_device_charts/`），再按方式二写 `path`。

之后执行 `flutter pub get`。若本机镜像源鉴权失败，可用 `flutter pub get --offline`。

### 从 0.1.0 迁移

0.2.0 有公开 API 破坏性变更，完整清单与替换方式见 [CHANGELOG.zh-CN.md](CHANGELOG.zh-CN.md) 的 0.2.0 段；主要变化：

- `ChartOption(xAxis: …, yAxis: …)` → `ChartOption(xAxes: [CategoryAxisOption(…)], yAxes: [ValueAxisOption(…)])`
- 自定义 Tooltip：`data.category` / `data.items` → `data.groups`（单轴可用 `data.groups.single`）
- 直接读取 `ChartLayout` / `ChartPainter` 的代码：改为 `layout.xAxes[i]` / `layout.yAxes[i]`、`activeIndices`，并给 `ChartPainter` 传入 `dataLabelBaseStyle`

---

## 快速开始

```dart
import 'package:fl_device_charts/fl_device_charts.dart';
import 'package:flutter/material.dart';

class SalesChart extends StatelessWidget {
  const SalesChart({super.key});

  @override
  Widget build(BuildContext context) {
    return ChartView(
      height: 280, // 必须给确定高度
      option: ChartOption(
        xAxes: const [CategoryAxisOption(data: ['1月', '2月', '3月', '4月'])],
        yAxes: const [ValueAxisOption(name: '销售额（万元）')],
        series: [
          const LineSeriesOption(name: '本年', data: [120, 132, 101, 134], smooth: true, area: true),
          const BarSeriesOption(name: '目标', data: [100, 110, 120, 130]),
        ],
      ),
    );
  }
}
```

三条使用约定：

1. **`ChartView` 必须有确定高度**（`height` 默认 240）。不要直接放进高度无界的容器（例如未定高的 `ListView` 子项）。
2. **数据/配置变化时传入新的 `ChartOption` 实例**。数据内容变化会自动播放数据切换动画；数据完全一致时不会重播。
3. 宽度默认撑满父容器；需要固定宽度可传 `width`。`ChartOption` 的轴数量（`xAxes` / `yAxes` 各 1～2 条）、位置冲突与系列轴索引会在构建时校验，非法时抛出 `ArgumentError`（空数据时同样校验）。

---

## 交互说明

| 手势 / 操作 | 行为 |
|---|---|
| 点击折线点 / 柱体、长按拖动 | 只激活被点击系列所在的 X 轴：只画一条 axisPointer 竖线，只在该轴折线系列上显示高亮点，Tooltip 只包含绑定到该轴的一个分组。命中按绘制顺序从上到下（`zIndex` 高者优先），跳过隐藏系列 |
| 点击绘图区空白处（未命中系列） | 选择类目中心离点击位置最近的 X 轴（距离相同取轴索引较小者）；仍然只显示一条 axisPointer、高亮点与单个 Tooltip 分组 |
| 横向拖动绘图区 | 未启用可平移 dataZoom 时：移动十字线；已启用（`dataZoom != null` 且 `end - start < 1`）时：平移所有 X 轴的窗口 |
| 横向拖动底部滑块 | 平移窗口（向右拖动看更晚的数据） |
| 点击滑块轨道 | 把窗口中心跳到点击位置 |
| 点击图例项 | 切换对应系列显隐（带显隐动画）；隐藏系列不参与 Tooltip 与数据标签。单 Y 轴时 Y 轴范围按可见系列重算；双 Y 轴时两条轴刻度保持固定。图例顺序始终按系列声明顺序 |
| 点击 Tooltip 卡片内部 | 保持 Tooltip 与当前选中（卡片会吸收该次点击） |
| 点击 Tooltip 卡片以外 | 默认 `TooltipDismissMode.tapOutside` 下隐藏 Tooltip 并清除十字线 / 高亮点——包括绘图区留白、图例、滑块、其它卡片与 AppBar；点击另一绘图区数据点会关闭旧 Tooltip 并为新命中打开新 Tooltip。`TooltipDismissMode.alwaysShow` 下点击外部不会隐藏 |

补充：

- `dataZoom.showSlider = false` 只是隐藏滑块，依然可以**拖动绘图区**平移窗口。
- 双 X 轴时，两条类目轴的带宽与位置仍各自独立，但一次点击**只激活一条 X 轴**：优先取被点击系列所属轴，没有命中系列时取类目中心最近的轴。因此 Tooltip 卡片通常只包含一个分组（当前激活轴的类目标题与对应系列）；点击另一条轴的系列会同时切换 axisPointer 与 Tooltip 到那一条轴。
- 单 Y 轴图表在通过图例隐藏或恢复系列后，会按剩余可见系列重算该轴刻度与标签，并采用[动画说明](#chartview)中的自适应过渡（Canvas / Widget 数据标签同步重排）。若全部绑定系列都被隐藏，则回退到全部绑定系列的完整范围；没有任何绑定系列、或可见系列都没有有限值的轴仍保持 `0..1`。双 Y 轴图表的两条轴始终保持全部绑定系列算出的刻度（与 ECharts 一致），图例显隐只影响系列本身。
- `tooltip.show = false` 时手势不再响应；重新开启不会恢复关闭前的选中状态。

---

## 配置速查

### ChartOption（顶层）

| 字段 | 类型 | 默认 | 说明 |
|---|---|---|---|
| `xAxes` | `List<CategoryAxisOption>` | 必填 | 1～2 条类目 X 轴（索引 0 默认底部，索引 1 默认顶部） |
| `series` | `List<SeriesOption>` | 必填 | 系列列表；绘制层叠按 `zIndex` 升序、再按声明顺序（同值后声明者在上） |
| `yAxes` | `List<ValueAxisOption>` | 1 条默认轴 | 1～2 条数值 Y 轴（索引 0 默认左侧，索引 1 默认右侧） |
| `legend` | `LegendOption` | 默认值 | 图例 |
| `tooltip` | `TooltipOption` | 默认值 | Tooltip 与十字线 |
| `dataZoom` | `DataZoomOption?` | `null` | 横向窗口平移；为 null 展示全部类目且不可平移 |
| `padding` | `EdgeInsets` | `(8, 8, 12, 6)` | 图表内边距 |
| `gridColor` | `Color?` | 主题 `outlineVariant` | 网格线颜色 |
| `axisLabelStyle` | `TextStyle?` | 主题 `labelSmall` + `onSurfaceVariant` | 轴文字样式（会与主题样式 merge） |
| `colorOf(int index)` | `Color` | — | 第 index 个系列颜色：系列自身 `color` 优先，否则默认调色板 |

顶层校验函数 `validateChartOption(ChartOption option)`（已导出）可单独调用：检查轴数量 1～2、默认解析后位置是否冲突、系列 `xAxisIndex` / `yAxisIndex` 是否越界，非法时抛 `ArgumentError`。`ChartView` 在判空之前调用它，`computeChartLayout` 入口也会调用。

### CategoryAxisOption / ValueAxisOption

```dart
const CategoryAxisOption(
  data: ['1月', '2月', '3月'],
  position: XAxisPosition.bottom, // 可选；不传时索引 0 为 bottom，索引 1 取相反侧 top
);

const ValueAxisOption(
  name: '销售额（万元）', // 绘制在绘图区上方（左轴左对齐、右轴右对齐）
  min: 0,               // 不传则按数据自动取整
  max: 300,             // 不传则按数据自动向外取整
  splitNumber: 5,       // 期望刻度分段数（实际会按漂亮刻度微调）
  formatter: null,      // 默认 formatAxisNumber；同时用于 Tooltip 与数据标签的默认格式参考
  position: YAxisPosition.left, // 可选；索引 0 默认 left，索引 1 默认 right
  splitLine: SplitLineOption(show: true), // 横向网格线；仅数值 Y 轴支持
);
```

轴与双轴规则：

- `xAxes`、`yAxes` 长度必须为 1 或 2；两条轴最终落在同一侧（例如都显式 `bottom`）会抛 `ArgumentError`。
- 索引 0 未指定位置时 X 默认 `bottom`、Y 默认 `left`；索引 1 未指定时取索引 0 已解析位置的相反侧。
- 每条 Y 轴按绑定到它（`yAxisIndex`）的系列自动计算刻度和范围。**自动数值范围默认包含 0 基线**（与 ECharts 默认 `scale: false` 一致）：正值的折线与柱状轴都从 `0` 开始，不再出现 50 / 80 / 100 这类默认最小值；显式 `min` / `max` 仍覆盖对应侧。**只有一条 Y 轴时**，由可见系列决定非零范围，因此切换图例会重算刻度与标签；全部绑定系列都被隐藏时回退到全部绑定系列的完整范围而不是 `0..1`（无绑定系列的空轴仍为 `0..1`）。隐藏柱状或折线系列都不会让包含 0 的正向轴最小值跳出非零值。**有两条 Y 轴时**，两条轴始终使用各自全部绑定系列（不受图例显隐影响），切换图例只改变系列显隐，刻度范围保持固定。两条 Y 轴不强制刻度对齐。
- **自动留白**：未显式指定 `min` / `max` 时，自动刻度边界若恰好落在数据极值上，该侧向外再扩一个刻度间隔，避免最高/最低的折线、数据点 symbol、数据标签或柱体被绘图区边缘裁切。包含 0 基线的轴同样适用（例如数据最大 200 时刻度为 `0..250`，最高点 symbol 不会贴顶）；包含 0 的非负轴下界保持 `0`，不向负方向扩展。显式 `min` / `max` 不额外扩展。
- 每个数值 Y 轴默认都绘制自己的 `splitLine`；可分别用 `SplitLineOption(show: false)` 关闭。分类 X 轴没有 `splitLine`，不画竖向网格线。
- 每条 X 轴有自己独立的 `data` 与带宽；共享同一个 `dataZoom` 窗口比例，按各自类目数换算可见范围。空类目的 X 轴合法，但不画点、柱、标签或高亮点。

`formatAxisNumber` 默认规则：`|v| >= 1e8` → `1.23亿`；`>= 1e4` → `1.25万`；其余千分位 + 最多 4 位小数去尾零（如 `1,200`、`12.5`）。刻度间隔从 `{1, 2, 5, 10} × 10^n` 候选中选择使刻度数量最接近 `splitNumber + 1` 的步长（数量相同时保留较小步长），避免隐藏 / 恢复系列时标签突然变密或出现 25 / 75 / 125 这类不直观步长。

### 系列

`SeriesOption` 为 sealed 基类，只有两种实现：`LineSeriesOption`、`BarSeriesOption`。

| 公共字段 | 类型 | 默认 | 说明 |
|---|---|---|---|
| `name` | `String` | 必填 | 图例与 Tooltip 名称 |
| `data` | `List<num?>` | 必填 | `null` / 非有限数视为断点或缺失 |
| `color` | `Color?` | 调色板 | 系列颜色 |
| `legendIconShape` | `LegendIconShape?` | 跟随全局 / symbol | 单独覆盖该系列图例图形 |
| `legendIconBuilder` | `ChartLegendIconBuilder?` | 全局图例 builder | 单独覆盖该系列自定义图例图形 |
| `xAxisIndex` | `int` | `0` | 绑定的 X 轴索引（`xAxes` 中的位置） |
| `yAxisIndex` | `int` | `0` | 绑定的 Y 轴索引（`yAxes` 中的位置） |
| `zIndex` | `int` | `0` | 系列绘制层级，值越大越在上层；同值按声明顺序 |
| `label` | `LabelOption` | 关闭 | 数据标签配置（见下节） |

```dart
const LineSeriesOption(
  name: '本年',
  data: [120, 132, 101, 134],
  xAxisIndex: 0,
  yAxisIndex: 0,
  lineWidth: 2,
  smooth: true,      // Catmull-Rom 平滑曲线
  showSymbol: true,  // 是否画数据点
  symbolSize: 6,
  symbolShape: LegendIconShape.diamond, // 数据点形状；null 为圆；图例默认跟随该形状，可显式覆盖
  area: false,       // 面积填充（14% 透明度）
  sampling: LineSampling.auto, // 大数据量采样；auto/none/lttb/average/min/max/minMax
  zIndex: 0,
);

const BarSeriesOption(
  name: '目标',
  data: [100, 110, 120, 130],
  xAxisIndex: 0,
  yAxisIndex: 0,
  barWidth: null,    // 默认按所绑 X 轴带宽与该轴柱状系列数量自动计算
  barRadius: 0,      // 默认 0（直角）；设置如 4 则正值圆顶部、负值圆底部
  zIndex: 0,
);
```

数据与绘制规则：

- 系列数据索引必须同时小于 `series.data.length` 与所绑 X 轴的类目数；多余的数据忽略，缺失位置按空处理。
- 折线遇到 `null` / 非有限数会断开；只有单个有效点的段不连线（`showSymbol: true` 时绘制点；`showSymbol: false` 时保留半径等于 `lineWidth` 的兜底圆点，不受 `symbolShape` 影响）。
- 折线的数据点形状默认是圆形（`symbolShape: null`）；设置 `symbolShape` 会同时改变数据点，并默认同步到图例图标与 axisPointer 高亮点形状。图例形状优先级：系列 `legendIconShape` → 全局 `LegendOption.iconShape` → 折线 `symbolShape` → 圆形（柱状等无 symbol 系列回退为圆形）；自定义图标 builder 优先于形状（系列 `legendIconBuilder` → 全局 `LegendOption.iconBuilder`）。
- 柱状槽位按 **X 轴**分组：同一 `xAxisIndex` 的所有柱状系列（无论绑定左轴还是右轴）按系列声明顺序并排占槽位；不同 X 轴各自计算槽位。槽位与柱宽不随图例隐藏或 `zIndex` 重排而变化。
- 折线与柱状的自动 Y 轴范围默认包含 0 基线（除非该侧被显式 `min` / `max` 覆盖）。
- 柱体默认直角（`barRadius` 默认 `0`）；需要圆角时请显式设置 `barRadius`，正值圆顶部、负值圆底部。
- 多系列默认按 `kDefaultSeriesColors`（ECharts 九色调色板）依次取色。
- `zIndex` 只影响系列绘制层叠（同一系列的面积、折线、数据点与 Canvas 文本标签作为一层一起绘制）；不影响图例、Tooltip 顺序、柱状槽位与柱宽，也不参与坐标轴 / 网格 / 十字线排序。

### 大数据量

- **折线采样（`LineSeriesOption.sampling = LineSampling.auto`）**：只考虑当前 `dataZoom` 可见窗口。`auto` 下，可见有限原始点数超过 `2 × plotRect.width`（逻辑像素）时触发：按 X 每 1 个逻辑像素分桶，每桶按原始索引顺序保留首、最小、最大、末点（去重，最多 4 点/桶）；360px 宽手机下约最多绘制 1440 个点而不是 10 万个，同时保留峰谷与段首尾。平移/缩放到稀疏窗口（可见点数 ≤ `2 × plotRect.width`）时自动恢复原始点精确绘制。
- **显式折线算法**：`LineSampling.lttb`（Largest-Triangle-Three-Buckets，目标约 `2 × plotRect.width` 个点）、`average` / `min` / `max`（每个逻辑像素桶取均值 / 最小值 / 最大值 1 个点）、`minMax`（强制 min-max 包络）、`none`（完全按原始点绘制）。
- **断点与索引**：`null` / 非有限值会把数据拆成独立段，采样分段处理、绝不跨断点连线；采样结果保留原始数据索引，Tooltip、axisPointer 高亮点与点击命中始终使用原始数据及其索引。数值动画期间按当前动画值采样。
- **高密度自动跳过（始终生效）**：折线系列可见有限原始点数超过 `2 × plotRect.width` 时，自动跳过该系列 symbol 与数据标签（`formatter` / `builder` 都不调用），即使 `sampling: none` 也生效；柱状系列平均类目带宽小于 2 逻辑像素（可见类目数 > `plotRect.width / 2`）时自动跳过数据标签。窗口变稀疏（例如放大或收窄 `dataZoom` 窗口）后自动恢复。
- **柱状保持精确**：不合并类目、不聚合数值。直角柱（包括全部柱宽小于 2 逻辑像素、自动使用直角/跳过圆角的细柱）每个系列合并为一次 `canvas.drawRawPoints` 调用（竖向线段，`strokeWidth = 柱宽` 且 butt cap，与填充矩形等价）；保留正圆角（柱宽 ≥ 2px）的柱每个系列合并为单个 `Path` 并只调用一次 `canvas.drawPath`。这样既避免逐根 `drawRRect`，也避免 1 万个子路径 `Path` 带来的极端栅格化卡顿。只遍历可见类目。
- **极高密度说明**：当 1 万个柱状类目被压缩到几百逻辑像素时，每根柱远窄于 1 像素，抗锯齿栅格化会呈现细密竖条纹 / 摩尔纹，但每个类目仍按原始数值精确绘制，这不是数据错误；使用 `dataZoom` 查看更窄窗口即可（示例默认显示 100 个类目窗口，可拖动滑块/绘图区平移）。
- **布局热点优化**：X 轴可见类目超过 64 个时，先均匀抽样 24 个标签估算抽稀间隔，再只测量并缓存实际绘制的标签（避免每帧对每个可见类目做 TextPainter 测量）；文本测量结果使用有上限的缓存。传入相同引用数据列表的系列跳过逐点比较扫描。仅选中/十字线变化时（option、尺寸、样式、zoom 与隐藏集合未变）`ChartView` 复用目标 `ChartLayout`；`ChartPainter` 按 option/layout/动画进度缓存折线采样几何与折线/面积 `Path`，因此 10 万点折线上拖动指针不会每帧重新采样或重建路径。
- **交互不变**：Tooltip、点击选中、十字线与 dataZoom 始终基于原始类目索引，不基于采样点。

### 数据标签（LabelOption）

| 字段 | 类型 | 默认 | 说明 |
|---|---|---|---|
| `show` | `bool` | `false` | 是否显示标签 |
| `position` | `LabelPosition` | `auto` | `auto` / `top` / `inside` / `bottom` / `left` / `right` |
| `formatter` | `String Function(ChartLabelData)?` | `null` | 返回纯文本（单行）；返回空字符串不绘制该标签 |
| `builder` | `Widget Function(BuildContext, ChartLabelData)?` | `null` | 返回任意 Widget（如文本 + 图标）；非空时优先于 `formatter` |
| `hideOverlap` | `bool` | `false` | 仅对 Canvas 纯文本标签生效：重叠时按优先级隐藏较低层标签（Widget 标签不参与） |
| `color` | `Color?` | 系列颜色 | 纯文本标签颜色 |
| `fontSize` | `double?` | 基底字号 | 纯文本标签字号（基底为主题 `labelSmall`，缺省回退 `TextStyle(fontSize: 11, height: 1.2)`） |
| `fontWeight` | `FontWeight?` | 基底字重 | 纯文本标签字重 |

`ChartLabelData` 字段：`seriesIndex`、`dataIndex`、`series`（原始系列配置）、`seriesName`、`value`（最终目标值，动画期间不变）、`defaultText`（`value.toString()`）、`category`（所绑 X 轴类目文本）、`xAxisIndex`、`yAxisIndex`、`color`（系列最终颜色）。

```dart
LineSeriesOption(
  name: '销售额',
  data: const [120, 132, 101],
  label: LabelOption(
    show: true,
    position: LabelPosition.top,
    formatter: (ChartLabelData data) => '${data.value}万',
    hideOverlap: true,
  ),
)

BarSeriesOption(
  name: '订单量',
  data: const [80, 110, 100],
  label: LabelOption(
    show: true,
    builder: (BuildContext context, ChartLabelData data) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(Icons.shopping_cart_outlined, size: 10),
        const SizedBox(width: 2),
        Text('${data.value}', style: const TextStyle(fontSize: 10)),
      ],
    ),
  ),
)
```

标签行为说明：

- 默认文本是**原始数值字符串**（`value.toString()`，如 `12000` 显示 `12000`），不是轴格式化后的 `1.2万`；需要其它格式时用 `formatter`。
- `auto` 位置规则：折线默认在点上方；柱状正值在柱顶上方、负值在柱底下方、0 值在零基线上方。所有位置都会做边缘内移，最终裁剪到绘图区内。锚定框与标签间隔固定 2 逻辑像素。
- 仅索引在数据与所绑 X 轴长度内、值为有限非 null、且落在该 X 轴当前可见窗口内的点才有标签；图例隐藏（显隐因子 ≤ 0.001）时不调用 `formatter` / `builder` 也不绘制。
- `showSymbol: false` 不影响标签显示；值为 0 的柱状项不画柱体，但开启标签时仍会在零基线处显示 `"0"`。
- 显隐 / 入场 / 数据切换动画期间，`ChartLabelData.value` 始终是最终目标值，标签位置跟随动画插值移动。
- **Widget 标签限制**：由 Flutter Widget 叠层渲染在全部 Canvas 内容之上，永远不会被更高 `zIndex` 的 Canvas 图形或文本遮挡；不参与 `hideOverlap`、不可交互（不拦截点击/拖动/长按）；按构建 / 每个动画 tick 对每个可见标签项调用一次 `builder`（需幂等）；始终裁剪到绘图区，按实际布局尺寸摆放在 `plotRect` 内。Widget 标签叠层固定位于 Tooltip 层之下。
- `hideOverlap` 开启时，在开启该开关的 Canvas 文本标签之间按「最上层优先」贪心保留（`zIndex` 降序 → 声明索引降序 → 同系列数据索引降序）；与已保留标签矩形正面积重叠者隐藏。未开启 `hideOverlap` 的标签始终保留，也不作为障碍参与判定。

### LegendOption

| 字段 | 类型 | 默认 | 说明 |
|---|---|---|---|
| `show` | `bool` | `true` | 是否显示图例 |
| `spacing` | `double` | `16` | 图例项水平间距 |
| `iconShape` | `LegendIconShape?` | `null`（跟随系列） | 图形类型：`circle` / `square` / `triangle` / `diamond`；为 null 时折线跟随 `symbolShape`，柱状使用 `circle` |
| `iconSize` | `double` | `10` | 图形边长 |
| `iconBuilder` | `ChartLegendIconBuilder?` | `null` | 自定义图例图形，优先于 `iconShape`；不复用为数据点 |

```dart
LegendOption(
  iconShape: LegendIconShape.triangle,
  iconSize: 12,
  // 完全自定义（优先级最高）
  iconBuilder: (Color color, double size) =>
      Icon(Icons.bar_chart_rounded, size: size, color: color),
);
```

图例形状优先级：系列 `legendIconShape` → 全局 `LegendOption.iconShape` → 折线 `LineSeriesOption.symbolShape` → `circle`；自定义图标 builder 优先于形状（系列 `legendIconBuilder` → 全局 `LegendOption.iconBuilder`）。隐藏系列时图标与文字自动使用弱化色。仍可通过显式 `iconShape` 或系列级 `legendIconShape` 强制图例保持圆形等形状。

### TooltipOption

| 字段 | 类型 | 默认 | 说明 |
|---|---|---|---|
| `show` | `bool` | `true` | 关闭后点击/拖动不再触发十字线与 Tooltip；重新开启不恢复旧选中 |
| `builder` | `Widget Function(BuildContext, ChartTooltipData)?` | `null` | 自定义整个 Tooltip 内容；不传使用内置卡片 |
| `dismissMode` | `TooltipDismissMode` | `tapOutside` | `tapOutside`：点击 Tooltip 卡片外任意位置隐藏并清空十字线 / 高亮点；`alwaysShow`：一直展示，直到下一次点击绘图区更新或 `show: false` |

`ChartTooltipData`：

- `groups`：`List<ChartTooltipGroup>`，按 `xAxisIndex` 升序，只包含当前被选中且至少有一条可见数据项的 X 轴。一次点击只激活一条 X 轴，因此通常只有一个分组。
- `ChartTooltipGroup`：`xAxisIndex`（所属 X 轴）、`index`（该轴命中的类目索引）、`category`（该轴类目文本）、`items`（`List<ChartTooltipItem>`，只包含 `xAxisIndex` 等于该轴、未被图例隐藏、值有限非 null 的系列，按声明顺序）。
- `ChartTooltipItem`：`seriesIndex`、`series`（原始 `SeriesOption`）、`name`、`value`（原始 `num`）、`color`、`formattedValue`（按该系列所绑 Y 轴的 `formatter ?? formatAxisNumber` 格式化）。

```dart
TooltipOption(
  builder: (BuildContext context, ChartTooltipData data) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.inverseSurface,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final ChartTooltipGroup group in data.groups) ...[
              Text(group.category, style: TextStyle(color: scheme.onInverseSurface, fontSize: 11)),
              for (final ChartTooltipItem item in group.items)
                Text(
                  '${item.name}: ${item.formattedValue}',
                  style: TextStyle(color: scheme.onInverseSurface),
                ),
            ],
          ],
        ),
      ),
    );
  },
)
```

自定义 Tooltip 的背景、圆角、排版全部由 builder 负责；定位统一由组件处理（锚定第一个输出分组所在 X 轴的类目中心与绘图区中心，自动避让四边）。只有一条激活 X 轴时，`data.groups.single` 通常就是唯一分组。

`dismissMode` 说明：

- `TooltipDismissMode.tapOutside`（默认）用 TapRegion 包住卡片：点击卡片内部保持显示（卡片吸收该次点击）；卡片外任意位置按下指针（绘图区留白、图例、滑块、其它卡片或 AppBar）都会清空激活索引、十字线与高亮点。点击另一绘图区数据点会关闭旧 Tooltip 并按新命中显示新 Tooltip（新点在旧卡片外时）。
- `TooltipDismissMode.alwaysShow` 不响应外部点击：Tooltip 保持到下一次点击绘图区更新或 `show` 变为 false；此模式下平移绘图区 / 拖动滑块也不会清除激活索引。

### DataZoomOption

| 字段 | 类型 | 默认 | 说明 |
|---|---|---|---|
| `start` / `end` | `double` | `0` / `1` | 可见窗口，0..1 归一化；需 `end > start`（先判非有限，再 clamp，clamp 后反向/相等则回退全量） |
| `showSlider` | `bool` | `true` | 是否显示底部滑块（关闭后仍可拖动绘图区平移） |
| `height` | `double` | `22` | 滑块区域高度 |
| `trackHeight` | `double` | `4` | 轨道高度 |
| `trackRadius` | `double` | `2` | 轨道圆角 |
| `trackColor` | `Color?` | 主题 `surfaceContainerHighest` | 轨道颜色 |
| `windowRadius` | `double` | `8` | 选中窗口圆角 |
| `selectedColor` | `Color?` | 主题 `primary` 28% 透明 | 选中窗口填充色 |
| `borderColor` | `Color?` | 主题 `primary` 70% 透明 | 选中窗口边框色 |
| `borderWidth` | `double` | `1` | 边框宽度；`0` 不画边框 |
| `padding` | `EdgeInsets` | `EdgeInsets.only(top: 6)` | 滑块外边距 |
| `sliderBuilder` | `Widget Function(BuildContext, ChartDataZoomSliderData)?` | `null` | 完全自定义滑块；非空时忽略上面的内置样式字段 |

样式示例：

```dart
const DataZoomOption(
  end: 7 / 12, // 12 个类目里显示 7 个
  height: 24,
  trackHeight: 6,
  trackRadius: 3,
  trackColor: Color(0xFFE6ECF7),
  selectedColor: Color(0x555470C6),
  borderColor: Color(0xFF5470C6),
  windowRadius: 10,
);
```

自定义滑块 builder：

```dart
DataZoomOption(
  end: 7 / 12,
  sliderBuilder: (BuildContext context, ChartDataZoomSliderData data) {
    // data.start / data.end：当前窗口 0..1
    // data.panByFraction(dx / 轨道宽度)：向右为正，内部自动钳制
    // data.jumpTo(tapX / 轨道宽度)：窗口中心跳到该比例
    return MyZoomSlider(
      start: data.start,
      end: data.end,
      onDrag: data.panByFraction,
      onTap: data.jumpTo,
    );
  },
);
```

行为说明：

- 窗口用连续坐标描述，平移时类目位置连续移动；边界类目被 `clipRect` 裁剪。
- **只绘制可见窗口内的数据**：每条系列按其绑定的 X 轴窗口遍历；折线/面积只取可见点（为衔接边缘最多多读 1 个相邻锚点，且被裁剪不可见）；空类目轴使用零哨兵不除零。
- 所有 X 轴共享同一个 `[start, end]` 比例，按各自类目数换算索引窗口。
- 平移时各 Y 轴刻度保持按全量绑定数据计算，不会随窗口跳动。
- 平移/点击均自动钳制在 `0..1` 内，拖到两端会停在首/尾窗口。`TooltipOption.dismissMode: TooltipDismissMode.alwaysShow` 时平移与点击轨道不会清空激活索引，窗口外的索引不绘制十字线 / Tooltip，平移回来后若仍在可见窗口内可重新显示；默认 `tapOutside` 下在 Tooltip 卡片外按下指针（包括拖动绘图区或点击滑块）会隐藏 Tooltip 并清空激活索引。

### ChartView

| 参数 | 类型 | 默认 | 说明 |
|---|---|---|---|
| `option` | `ChartOption` | 必填 | 图表配置 |
| `height` | `double` | `240` | 总高度（含图例与滑块） |
| `width` | `double?` | `null`（撑满父容器） | 宽度 |
| `animationDuration` | `Duration` | `450ms` | 入场/数据切换动画；`Duration.zero` 关闭 |
| `legendAnimationDuration` | `Duration` | `250ms` | 图例显隐动画；`Duration.zero` 关闭。单 Y 轴图例重算采用自适应方案（见动画说明），数据位置过渡使用该时长的 2 倍 |
| `emptyBuilder` | `WidgetBuilder?` | `null`（显示“暂无数据”） | 无数据占位（校验通过后才判断空态） |

动画说明：

- **入场**：所有系列数值从 0 生长到目标值（柱体从基线长出、折线从底部升起）。
- **数据切换**：按旧值 → 新值逐点插值（`easeOutCubic`）；旧数据缺失的位置从 0 开始。
- **图例显隐**：柱状系列从 0 基线伸缩 + 整体淡入淡出；折线/面积/数据点淡入淡出（均使用 `legendAnimationDuration` 与 easeOutCubic）。双 Y 轴图表不改变 Y 轴刻度，因此没有刻度过渡。**单 Y 轴**图表在图例切换导致范围变化时采用自适应方案：
  - **小范围变化（≤ 30%）**：数据位置与轴范围在 **2 倍 `legendAnimationDuration`** 内按对称缓和的 **easeInOutCubic** 平滑插值，同时新旧刻度标签/网格线随插值映射交叉淡入淡出；过渡中的刻度标签会被钳制在绘图区竖直范围内，使新进入的最小刻度（如 100→50）在绘图区底边原位淡入，而不是滑到 X 轴标签区域里；
  - **大范围变化（> 30%，如 600→120）**：刻度标签与网格线**立即切换到最终固定位置**（不滑动、不交叉淡化叠影）；仅系列、柱体与数据标签在 2 倍 `legendAnimationDuration` 内平滑移动到新比例；
  - **连续切换**：刻度过渡尚未结束时再次点击图例，新过渡会从当前实际渲染的插值布局续接，并**捕获当前可见的刻度/网格层**（包括大跨度即时切换已固定在目标位置的刻度，以及旧/新刻度的交叉淡化透明度）；这些层在原位置淡出，新目标刻度淡入，因此首帧的数据映射与实际绘制的刻度/网格都不会跳变；
  - `legendAnimationDuration: Duration.zero` 时立即应用新范围。
- **重绘方式**：纯 Canvas 图形与 Canvas 文本标签的动画由 `AnimationController` 驱动 `CustomPainter` 重绘（`repaint` Listenable），不重建 Widget 树；当配置了 Widget 数据标签（`label.show == true && label.builder != null`）时，内部 `WidgetLabelLayer` 叠层会监听同一 `repaint` 并在每个动画 tick 重建 / 重排标签位置（数据值仍保持最终值）。Widget 标签层是否挂载只取决于这一结构条件，与显隐因子无关，因此图例隐藏后再显示时标签能重新出现。

---

## 高级示例

### 组合图 + dataZoom + 图例图形 + Tooltip 自定义

```dart
ChartView(
  height: 320,
  option: ChartOption(
    xAxes: const [CategoryAxisOption(data: ['1月', '2月', '3月', '4月', '5月', '6月', '7月', '8月'])],
    yAxes: const [ValueAxisOption(name: '销售额（万元）')],
    dataZoom: const DataZoomOption(end: 0.75),
    legend: const LegendOption(iconShape: LegendIconShape.circle),
    tooltip: TooltipOption(
      builder: (BuildContext context, ChartTooltipData data) => MyTooltip(data),
    ),
    series: [
      LineSeriesOption(
        name: '本年销售额',
        data: const [128, 142, 135, 168, 172, 190, 205, 188],
        smooth: true,
        area: true,
      ),
      const LineSeriesOption(
        name: '去年同期',
        data: [110, 118, 126, 140, 138, 152, 160, 158],
        legendIconShape: LegendIconShape.diamond,
      ),
      const BarSeriesOption(
        name: '月度目标',
        data: [180, 180, 180, 190, 190, 200, 200, 210],
        legendIconShape: LegendIconShape.square,
      ),
    ],
  ),
)
```

### 双 Y 轴 + 双 X 轴

```dart
ChartOption(
  xAxes: const [
    CategoryAxisOption(data: ['1月', '2月', '3月', '4月', '5月', '6月']),
    CategoryAxisOption(
      data: ['Q1', 'Q2'],
      position: XAxisPosition.top,
    ),
  ],
  yAxes: const [
    ValueAxisOption(name: '销售额（万元）'),
    ValueAxisOption(
      name: '利润率（%）',
      formatter: _percentFormatter,
      splitLine: SplitLineOption(show: false),
    ),
  ],
  series: const [
    LineSeriesOption(name: '月度销售额', data: [120, 140, 135, 160, 180, 170]),
    LineSeriesOption(
      name: '利润率',
      data: [12.5, 14.0, 13.2, 15.1, 14.8, 15.5],
      yAxisIndex: 1,
    ),
    BarSeriesOption(
      name: '季度销售额',
      data: [300, 380],
      xAxisIndex: 1,
      color: Color(0x335470C6),
    ),
  ],
)
```

### 数据标签（文本 formatter + Widget builder）

```dart
ChartOption(
  xAxes: const [CategoryAxisOption(data: ['1月', '2月', '3月'])],
  series: [
    LineSeriesOption(
      name: '销售额',
      data: const [120, 132, 101],
      label: LabelOption(
        show: true,
        position: LabelPosition.top,
        formatter: (ChartLabelData data) => '${data.value}万',
        hideOverlap: true,
      ),
    ),
    BarSeriesOption(
      name: '订单量',
      data: const [80, 110, 100],
      label: LabelOption(
        show: true,
        builder: (BuildContext context, ChartLabelData data) => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.shopping_cart_outlined, size: 10),
            const SizedBox(width: 2),
            Text('${data.value}', style: const TextStyle(fontSize: 10)),
          ],
        ),
      ),
    ),
  ],
)
```

### 自定义空态 / 关闭动画

```dart
ChartView(
  height: 240,
  animationDuration: Duration.zero,
  legendAnimationDuration: Duration.zero,
  emptyBuilder: (context) => const Center(child: Text('暂无数据')),
  option: option,
)
```

---

## 颜色与主题

- 系列默认色：`kDefaultSeriesColors`（ECharts 九色：`#5470C6`、`#91CC75`、`#FAC858`、`#EE6666`、`#73C0DE`、`#3BA272`、`#FC8452`、`#9A60B4`、`#EA7CCC`），也可在每个系列上指定 `color`。
- 默认跟随 `Theme`：
  - 轴文字：`textTheme.labelSmall` + `colorScheme.onSurfaceVariant`（可被 `ChartOption.axisLabelStyle` 覆盖/合并）
  - 网格线：`colorScheme.outlineVariant`（可用 `ChartOption.gridColor` 覆盖）；多条 Y 轴的网格线颜色一致，各自按 `splitLine.show` 决定是否绘制
  - Tooltip 卡片：`surface` 背景 + `outlineVariant` 边框 + `onSurface` / `onSurfaceVariant` 文字
  - dataZoom 滑块：`surfaceContainerHighest` 轨道、`primary` 半透明选中窗口
  - 十字线：`colorScheme.outline`；高亮点描边取 `surface`
  - Canvas 文本标签：基底为 `textTheme.labelSmall`（回退 `TextStyle(fontSize: 11, height: 1.2)`），颜色默认跟随系列色，可被 `LabelOption.color / fontSize / fontWeight` 覆盖；Widget 标签样式完全由 builder 决定
- 数据标签支持 `TextScaler` 与 `TextDirection`（与轴文字一致，单行不换行）。

`ChartOption` 本身不依赖 `BuildContext`，可在任意位置构造与单测。

---

## 导出 API 一览

```dart
// 配置模型
ChartOption, CategoryAxisOption, ValueAxisOption, XAxisPosition, YAxisPosition,
SplitLineOption, SeriesOption, LineSeriesOption, BarSeriesOption,
LegendOption, LegendIconShape, ChartLegendIconBuilder,
LabelOption, LabelPosition, ChartLabelData, ChartLabelFormatter, ChartLabelBuilder,
TooltipOption, TooltipDismissMode, ChartTooltipBuilder, ChartTooltipData, ChartTooltipGroup, ChartTooltipItem,
DataZoomOption, ChartDataZoomSliderBuilder, ChartDataZoomSliderData

// 组件与图形
ChartView, ChartLegendIcon, LegendIconPainter, ChartPainter, ChartLayout,
XAxisLayout, YAxisLayout, computeChartLayout, validateChartOption,
YAxisLabelLayout, XAxisLabelLayout, AxisTickLayer, AxisTransition

// 算法、常量与工具
ValueAxisTicks, buildValueAxisTicks, LineSampling, formatAxisNumber, BandScale, LinearScale,
kDefaultSeriesColors, chartYLabelGap, chartXLabelGap, chartAxisNameGap
```

> 内部实现模块 `label_geometry.dart`、`series_order.dart`、`label_layer.dart` 等不通过 `lib/fl_device_charts.dart` 导出，不属于公开 API。

包内每个公开类与字段都有中文 dartdoc 注释，IDE 悬停即可看到；需要网页版 API 手册可在仓库根目录执行 `dart doc`。

---

## 已知限制

- 图表类型：仅折线 / 柱状 / 组合；不含饼图、雷达、散点、K 线等。
- 不支持堆叠柱、堆叠面积、`markLine` / `markPoint`。
- 轴数量：最多 2 条 X（底 / 顶各一）与 2 条 Y（左 / 右各一）；不支持更多轴、轴 `offset` 或 X 轴名称；两条轴位置冲突会抛 `ArgumentError`。
- 双 Y 轴不强制刻度对齐：每条 Y 轴各自绘制自己的 `splitLine`（可单独关闭），不做自动对齐两轴网格线。自动留白会扩展恰好落在极值上的自动边界（包含 0 的轴同样在顶部留白）；显式 `min` / `max` 不额外扩展。
- 双 X 轴为各自独立的类目轴：两条轴类目数不同时数据点位置不对齐；没有共享类目位置的双标签轴模式。一次点击只选中一条 X 轴（命中系列所在轴，否则为类目中心最近的轴），只显示一条 axisPointer 与一个 Tooltip 分组。
- 无系列点击事件回调（`onTap` 等）与图片导出。
- 入场动画为“数值从 0 生长”，不是从左到右描线。
- dataZoom 仅支持**平移**窗口，不支持双指缩放/拖手柄改窗口宽度（窗口范围由 `start` / `end` 决定）；各 Y 轴范围不随窗口重算；所有 X 轴共享同一个窗口比例。
- X 轴标签会自动抽稀，但**不做省略号截断**（超长标签会被钳制在画布内）。
- 自定义 Tooltip 定位锚点是（第一个输出分组所在 X 轴的类目中心 X，绘图区中心 Y），不跟随手指 Y 坐标。两种 `dismissMode` 下 Tooltip 卡片都会吸收落在自身的点击；默认 `tapOutside` 模式下在卡片外按下指针即隐藏。
- 数据标签默认关闭；默认文本是原始数值字符串；`hideOverlap` 默认关闭且只处理 Canvas 纯文本标签；不存在按像素测量 Widget 标签后隐藏重叠的机制。
- **Widget 标签限制**：永远渲染在全部 Canvas 内容（包括更高 `zIndex` 的图形与文本）之上，不会被它们遮挡；不参与 `hideOverlap`；不可交互；随每个动画 tick 重建并重排位置；`builder` 可能被多次调用，需保持幂等。
- 折线 symbol 只支持 `circle` / `square` / `triangle` / `diamond` 四种内置形状；图例的 `iconBuilder` 用于自定义图例，不复用为数据点。
- 性能建议：折线默认已启用自动采样（`sampling: LineSampling.auto`），高密度时自动跳过 symbol / 数据标签；在略低于高密度阈值时 `showSymbol: false` 仍可进一步省开销；柱状类目很多时配合 `dataZoom` 限制可见范围；每个 `ChartView` 已内置 `RepaintBoundary`，大屏多图可直接并列放置；配置大量 Widget 标签会增加每帧构建开销，请按需开启或使用 Canvas 文本标签。

---

## 常见问题排查

| 现象 | 原因与处理 |
|---|---|
| 图表不显示 / 报高度无界错误 | `ChartView` 未给定高度：传 `height` 或放在有界高度容器中 |
| 报 `ArgumentError`（轴数量 / 位置冲突 / 轴索引越界） | 检查 `xAxes` / `yAxes` 均为 1～2 条、两条轴不要落在同一侧、系列 `xAxisIndex` / `yAxisIndex` 在范围内；空数据时也会先校验 |
| 双 Y 轴网格线看起来杂乱 | 两条数值轴默认各画自己的 `splitLine`：给次要轴设置 `splitLine: SplitLineOption(show: false)` |
| 双 X 轴位置不对齐 | 这是独立类目轴的预期行为；如需按同一组类目索引绘制，请让系列绑定同一条 X 轴 |
| 改了数据但画面没变 | 传入了被原地修改的旧 `ChartOption` / 旧 `List`；请构造新的 `ChartOption` 实例 |
| 数据变了但没播动画 | 新旧数据逐点完全相等；或 `animationDuration` 设为 `Duration.zero` |
| 想关闭入场动画 | `animationDuration: Duration.zero`；只想关闭图例动画设 `legendAnimationDuration: Duration.zero` |
| 数据标签不显示 | `label.show` 默认关闭；检查是否 `show: true`、值非 null 有限、索引在数据与所绑 X 轴类目内且在当前 dataZoom 可见窗口、系列未被图例隐藏、`formatter` 未返回空字符串；`builder` 非空时优先于 `formatter` |
| Widget 标签挡住了 Tooltip 或点击 | Widget 标签叠层已 `IgnorePointer` 不拦截手势；Tooltip 层固定位于 Widget 标签层之上。若标签内容很大，可自行缩小 Widget |
| 图例形状与折线数据点不同 | 预期行为：`legendIconShape` / `iconShape` 只覆盖图例图标；数据点形状由 `symbolShape` 控制（默认圆形）。未显式覆盖图例时，图例默认跟随 `symbolShape` |
| 值是 0 的柱没有柱子但有 “0” 标签 | 预期行为：柱体不绘制；开启数据标签后零值在零基线处显示 `"0"` |
| dataZoom 拖不动 | 检查 `dataZoom != null` 且 `end - start < 1`；`end == start` 等非法范围会回退为全量窗口 |
| 图例项太多挤在一起 | 图例使用 `Wrap` 自动换行；可调小 `LegendOption.spacing` / `iconSize` 或设置 `show: false` |

---

## 开发与验证

```bash
flutter pub get             # 若本机镜像源受限，改用 flutter pub get --offline
flutter analyze             # 期望：No issues found!
flutter test                # 当前 120 项测试：算法、布局、双轴、数据标签、symbol、zIndex、交互、大数据

cd example
flutter pub get
flutter analyze
flutter test                # example 冒烟测试：8 张图渲染、图例切换、主题切换
```

`example/` 是可直接运行的示例工程（如 `flutter run -d chrome` / `flutter run -d windows`），包含：

- 折线 + 柱状组合图（动画、dataZoom、图例图形、默认 Tooltip、平滑曲线）
- 正负柱状图（自定义图例图标、自定义 Tooltip、默认直角柱体）
- 双 Y 轴 + 双 X 轴（左右不同量级轴、单条选中 X 轴的 axisPointer / Tooltip、图例切换时 Y 轴刻度保持固定）
- 数据标签（文本 `formatter` + 带图标 Widget `builder`、位置、`hideOverlap`、标签随图例显隐更新）
- 折线数据点形状（`symbolShape` 四种内置形状；图例与 axisPointer 高亮点默认跟随系列 symbol）
- 系列层级（`zIndex` 叠层，图例与 Tooltip 顺序不变）
- 大数据量（10 万点折线 + `LineSampling` 下拉切换 `auto`/`lttb`/`average`/`min`/`max`/`minMax`/`none`，默认 5% dataZoom 窗口；1 万类目柱状 + 100 类目 dataZoom 窗口与批量绘制）

大数据量本地 benchmark（不进入 CI 门禁）：

```bash
flutter test benchmark/large_data_benchmark.dart --reporter expanded
```

README 顶部截图由 `example` 页面渲染生成（`doc/images/overview.png`、`overview_dark.png`）。

GitHub Actions 已配置 CI（`.github/workflows/ci.yml`）：push / PR 时自动执行包与 example 的 `flutter analyze` 与 `flutter test`，Flutter 版本固定为 `3.38.2`。

## 仓库结构

```text
fl_device_charts/
├── lib/
│   ├── fl_device_charts.dart                 # 唯一对外 barrel，业务只 import 这个
│   └── src/
│       ├── model/chart_option.dart           # 配置模型（ChartOption / 系列 / 轴 / 图例 / 标签 / Tooltip / dataZoom）
│       ├── model/chart_validation.dart       # validateChartOption + 轴位置解析
│       ├── core/nice_ticks.dart              # 漂亮刻度 + 数值格式化
│       ├── core/scale.dart                   # BandScale / LinearScale 数学工具
│       ├── render/chart_layout.dart          # computeChartLayout：共享绘图区 + 各 X/Y 轴布局 + 可见窗口
│       ├── render/axis_transition.dart       # AxisTransition：Y 轴值域插值、刻度即时切换判定与交叉淡化状态
│       ├── render/large_data.dart            # 内部：折线采样算法（auto/minMax/LTTB/average/min/max）与高密度自动跳过判定
│       ├── render/bar_geometry.dart          # 内部：柱体圆角半径 / 批量 Path 辅助
│       ├── render/zoom_window.dart           # 内部：布局与 ChartView 共用的 dataZoom 归一化（不导出）
│       ├── render/label_geometry.dart        # 内部：动画插值 / 标签几何 / 柱体矩形 / hideOverlap（不导出）
│       ├── render/label_assembly.dart        # 内部：Canvas 文本与 Widget 标签共用的可见标签项装配（不导出）
│       ├── render/series_order.dart          # 内部：zIndex 稳定排序器 + 柱状槽位布局（不导出）
│       ├── render/shape_geometry.dart        # 内部：图例图标与折线数据点共用的内置形状绘制（不导出）
│       ├── render/chart_painter.dart         # ChartPainter：网格 / 各轴 / 系列 / 柱体 / Canvas 数据标签 / 十字线
│       ├── render/legend_icon.dart           # ChartLegendIcon + LegendIconPainter
│       ├── widget/chart_view.dart            # ChartView：图例、手势、Tooltip、滑块、动画控制器、Widget labels 编排
│       └── widget/label_layer.dart           # 内部：WidgetLabelLayer（不导出）
├── test/                                     # 单元测试 + widget 测试
├── example/                                  # 可运行示例工程
├── doc/images/                               # README 截图
├── docs/superpowers/specs/                   # 设计与规格文档
├── .github/workflows/ci.yml                  # GitHub Actions CI
├── CHANGELOG.md / CHANGELOG.zh-CN.md         # 英文 / 中文更新日志
├── README.md / README.zh-CN.md               # 英文 / 中文说明
├── AGENTS.md
├── LICENSE                                   # MIT
├── analysis_options.yaml
└── pubspec.yaml
```
