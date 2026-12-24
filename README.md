# fl_device_charts

<img src="https://img.shields.io/badge/license-MIT-blue.svg" alt="license" /> <img src="https://img.shields.io/badge/Flutter-%3E%3D3.27-02569B?logo=flutter" alt="flutter" />

轻量、零第三方依赖的 Flutter 图表包，采用 ECharts 风格声明式配置，基于 `CustomPainter` 纯 Canvas 绘制。

A lightweight, dependency-free chart package for Flutter with an ECharts-like declarative API.

<p align="center">
  <img src="doc/images/overview.png" width="360" alt="fl_device_charts 浅色示例" />
  &nbsp;&nbsp;
  <img src="doc/images/overview_dark.png" width="360" alt="fl_device_charts 深色示例" />
</p>

**当前版本（0.1.0 首期）能力：**

- 折线图、柱状图及二者组合图
- 入场动画、数据切换过渡动画、图例切换系列显隐动画
- `dataZoom`：横向平移窗口（拖动绘图区 / 底部滑块），窗口外数据不绘制，滑块样式可配置或完全自定义
- 图例：内置圆 / 方 / 三角 / 菱形 + 自定义图形 builder，支持系列级覆盖
- Tooltip 与十字线：内置卡片 + 自定义内容 builder
- 自动“漂亮刻度”、数值格式化（`万` / `亿` / 千分位）、类目标签自动抽稀、跟随主题、支持 RTL 与系统字体缩放
- 支持 Android / iOS / Web / Windows / macOS / Linux（纯 Dart 绘制，不涉及原生通道）

---

## 环境要求

| 项 | 要求 |
|---|---|
| Flutter | `>= 3.27.0`（用到 `Color.withValues`、`Color.a`） |
| Dart SDK | `>= 3.1.0 < 4.0.0` |
| 第三方依赖 | 无（仅依赖 Flutter SDK） |

---

## 安装

### 方式一：Git 依赖（独立仓库，推荐）

```yaml
dependencies:
  fl_device_charts:
    git:
      url: https://github.com/fontyuan/fl_device_charts.git
      ref: main # 也可写 tag / commit，例如 v0.1.0
```

### 方式二：本地 path 依赖（同机并行开发）

把 `fl_device_charts` 与业务项目放在同一级目录：

```text
workspace/
├── fl_device_charts/        # 本仓库
└── my_app/           # 业务项目
```

```yaml
dependencies:
  fl_device_charts:
    path: ../fl_device_charts
```

### 方式三：复制包目录

把整个仓库拷到业务项目（如 `third_party/fl_device_charts/`），再按方式二写 `path`。

之后执行 `flutter pub get`。若本机镜像源鉴权失败，可用 `flutter pub get --offline`。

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
        xAxis: const CategoryAxisOption(data: ['1月', '2月', '3月', '4月']),
        yAxis: const ValueAxisOption(name: '销售额（万元）'),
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
3. 宽度默认撑满父容器；需要固定宽度可传 `width`。

---

## 交互说明

| 手势 / 操作 | 行为 |
|---|---|
| 点击绘图区、长按拖动 | 十字线 + 数据点高亮 + Tooltip（左右需落在绘图区范围内） |
| 横向拖动绘图区 | 未启用可平移 dataZoom 时：移动十字线；已启用（`dataZoom != null` 且 `end - start < 1`）时：平移窗口 |
| 横向拖动底部滑块 | 平移窗口（向右拖动看更晚的数据） |
| 点击滑块轨道 | 把窗口中心跳到点击位置 |
| 点击图例项 | 切换对应系列显隐（带显隐动画），Tooltip 会跳过隐藏系列 |

补充：`dataZoom.showSlider = false` 只是隐藏滑块，依然可以**拖动绘图区**平移窗口。

---

## 配置速查

### ChartOption（顶层）

| 字段 | 类型 | 默认 | 说明 |
|---|---|---|---|
| `xAxis` | `CategoryAxisOption` | 必填 | 类目 X 轴 |
| `series` | `List<SeriesOption>` | 必填 | 系列列表，后绘制覆盖先绘制 |
| `yAxis` | `ValueAxisOption` | 默认值 | 数值 Y 轴 |
| `legend` | `LegendOption` | 默认值 | 图例 |
| `tooltip` | `TooltipOption` | 默认值 | Tooltip 与十字线 |
| `dataZoom` | `DataZoomOption?` | `null` | 横向窗口平移；为 null 展示全部类目且不可平移 |
| `padding` | `EdgeInsets` | `(8, 8, 12, 6)` | 图表内边距 |
| `gridColor` | `Color?` | 主题 `outlineVariant` | 网格线颜色 |
| `axisLabelStyle` | `TextStyle?` | 主题 `labelSmall` + `onSurfaceVariant` | 轴文字样式（会与主题样式 merge） |
| `colorOf(int index)` | `Color` | — | 第 index 个系列颜色：系列自身 `color` 优先，否则默认调色板 |

### CategoryAxisOption / ValueAxisOption

```dart
const CategoryAxisOption(data: ['1月', '2月', '3月']);

const ValueAxisOption(
  name: '销售额（万元）', // 绘制在绘图区左上方
  min: 0,               // 不传则按数据自动取整
  max: 300,             // 不传则按数据自动向外取整
  splitNumber: 5,       // 期望刻度分段数（实际会按漂亮刻度微调）
  formatter: null,      // 默认 formatAxisNumber；同时用于 Tooltip 的 formattedValue
);
```

`formatAxisNumber` 默认规则：`|v| >= 1e8` → `1.23亿`；`>= 1e4` → `1.25万`；其余千分位 + 最多 4 位小数去尾零（如 `1,200`、`12.5`）。刻度算法使用 `{1, 2, 2.5, 5, 10} × 10^n`。

### 系列

`SeriesOption` 为 sealed 基类，只有两种：

| 公共字段 | 类型 | 说明 |
|---|---|---|
| `name` | `String` | 必填，图例与 Tooltip 名称 |
| `data` | `List<num?>` | 必填，`null` / 非有限数视为断点或缺失 |
| `color` | `Color?` | 不传走默认调色板 |
| `legendIconShape` | `LegendIconShape?` | 覆盖全局图例图形 |
| `legendIconBuilder` | `ChartLegendIconBuilder?` | 覆盖全局自定义图例图形 |

```dart
const LineSeriesOption(
  name: '本年',
  data: [120, 132, 101, 134],
  lineWidth: 2,
  smooth: true,      // Catmull-Rom 平滑曲线
  showSymbol: true,  // 是否画数据点
  symbolSize: 6,
  area: false,       // 面积填充（14% 透明度）
);

const BarSeriesOption(
  name: '目标',
  data: [100, 110, 120, 130],
  barWidth: null,    // 默认按带宽与柱状系列数量自动计算
  barRadius: 4,      // 正值圆顶部，负值圆底部
);
```

数据规则：

- 系列数据长度不足 `xAxis.data` 时缺失位置按空处理；多出的部分忽略。
- 折线遇到 `null` / 非有限数会断开；只有单个有效点的段不连线（可用 `showSymbol` 显示点）。
- 只要存在柱状系列，Y 轴范围自动包含 0 基线；柱状系列自动按类目等宽分组；图例隐藏某柱状系列时其余柱子的槽位保持不变，不会跳宽。
- 多系列时默认按 `kDefaultSeriesColors`（ECharts 九色调色板）依次取色。

### LegendOption

| 字段 | 类型 | 默认 | 说明 |
|---|---|---|---|
| `show` | `bool` | `true` | 是否显示图例 |
| `spacing` | `double` | `16` | 图例项水平间距 |
| `iconShape` | `LegendIconShape` | `circle` | 图形类型：`circle` / `square` / `triangle` / `diamond` |
| `iconSize` | `double` | `10` | 图形边长 |
| `iconBuilder` | `Widget Function(Color color, double size)?` | `null` | 自定义图形，优先于 `iconShape` |

```dart
LegendOption(
  iconShape: LegendIconShape.triangle,
  iconSize: 12,
  // 完全自定义（优先级最高）
  iconBuilder: (Color color, double size) =>
      Icon(Icons.bar_chart_rounded, size: size, color: color),
);
```

系列可用 `legendIconShape: LegendIconShape.diamond` 或 `legendIconBuilder: ...` 单独覆盖；隐藏系列时图标与文字自动使用弱化色。

### TooltipOption

| 字段 | 类型 | 默认 | 说明 |
|---|---|---|---|
| `show` | `bool` | `true` | 关闭后点击/拖动不再触发十字线与 Tooltip |
| `builder` | `Widget Function(BuildContext, ChartTooltipData)?` | `null` | 自定义整个 Tooltip 内容；不传使用内置卡片 |

`ChartTooltipData`：

- `index`：命中的类目索引
- `category`：命中的类目文本
- `items`：`List<ChartTooltipItem>`，已跳过空值与隐藏系列

`ChartTooltipItem`：`seriesIndex`、`series`（原始 `SeriesOption`，可判断类型/读取自定义字段）、`name`、`value`（原始 `num`）、`color`、`formattedValue`（已按 `yAxis.formatter` 格式化）。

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
            Text(data.category, style: TextStyle(color: scheme.onInverseSurface, fontSize: 11)),
            for (final ChartTooltipItem item in data.items)
              Text(
                '${item.name}: ${item.formattedValue}',
                style: TextStyle(color: scheme.onInverseSurface),
              ),
          ],
        ),
      ),
    );
  },
)
```

自定义 Tooltip 的背景、圆角、排版全部由 builder 负责；定位统一由组件处理（锚定十字线，自动避让四边）。

### DataZoomOption

| 字段 | 类型 | 默认 | 说明 |
|---|---|---|---|
| `start` / `end` | `double` | `0` / `1` | 可见窗口，0..1 归一化；需 `end > start`，非法时回退全量 |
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
- **只绘制可见窗口内的数据**：柱状只遍历可见类目；折线/面积只取可见点（为衔接边缘最多多读 1 个相邻锚点，且被裁剪不可见）；X 轴标签只测可见类目。
- 平移时 **Y 轴刻度保持按全量数据计算**，不会随窗口跳动。
- 平移/点击均自动钳制在 `0..1` 内，拖到两端会停在首/尾窗口。

### ChartView

| 参数 | 类型 | 默认 | 说明 |
|---|---|---|---|
| `option` | `ChartOption` | 必填 | 图表配置 |
| `height` | `double` | `240` | 总高度（含图例与滑块） |
| `width` | `double?` | `null`（撑满父容器） | 宽度 |
| `animationDuration` | `Duration` | `450ms` | 入场/数据切换动画；`Duration.zero` 关闭 |
| `legendAnimationDuration` | `Duration` | `250ms` | 图例显隐动画；`Duration.zero` 关闭 |
| `emptyBuilder` | `WidgetBuilder?` | `null`（显示“暂无数据”） | 无数据占位 |

动画说明：

- **入场**：所有系列数值从 0 生长到目标值（柱体从基线长出、折线从底部升起）。
- **数据切换**：按旧值 → 新值逐点插值（`easeOutCubic`）；旧数据缺失的位置从 0 开始。
- **图例显隐**：柱状系列从 0 基线伸缩 + 整体淡入淡出；折线/面积/数据点淡入淡出。
- 动画由 `AnimationController` 驱动 `CustomPainter` 重绘（`repaint` Listenable），不会重建 Widget 树。

---

## 高级示例

### 组合图 + dataZoom + 图例图形 + Tooltip 自定义

```dart
ChartView(
  height: 320,
  option: ChartOption(
    xAxis: const CategoryAxisOption(data: ['1月', '2月', '3月', '4月', '5月', '6月', '7月', '8月']),
    yAxis: const ValueAxisOption(name: '销售额（万元）'),
    dataZoom: const DataZoomOption(end: 0.75),
    legend: const LegendOption(iconShape: LegendIconShape.circle),
    tooltip: TooltipOption(builder: (context, data) => MyTooltip(data)),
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
  - 网格线：`colorScheme.outlineVariant`（可用 `ChartOption.gridColor` 覆盖）
  - Tooltip 卡片：`surface` 背景 + `outlineVariant` 边框 + `onSurface` / `onSurfaceVariant` 文字
  - dataZoom 滑块：`surfaceContainerHighest` 轨道、`primary` 半透明选中窗口
  - 十字线：`colorScheme.outline`；高亮点描边取 `surface`

`ChartOption` 本身不依赖 `BuildContext`，可在任意位置构造与单测。

---

## 导出 API 一览

```dart
// 配置模型
ChartOption, CategoryAxisOption, ValueAxisOption, SeriesOption,
LineSeriesOption, BarSeriesOption, LegendOption, LegendIconShape, LegendIconBuilder,
TooltipOption, ChartTooltipBuilder, ChartTooltipData, ChartTooltipItem,
DataZoomOption, ChartDataZoomSliderBuilder, ChartDataZoomSliderData

// 组件与图形
ChartView, ChartLegendIcon, LegendIconPainter, ChartPainter, ChartLayout,
computeChartLayout, YAxisLabelLayout, XAxisLabelLayout

// 算法与工具
ValueAxisTicks, buildValueAxisTicks, formatAxisNumber, BandScale, LinearScale,
kDefaultSeriesColors
```

包内每个公开类与字段都有中文 dartdoc 注释，IDE 悬停即可看到；需要网页版 API 手册可在仓库根目录执行 `dart doc`。

---

## 已知限制（首期范围外）

- 图表类型：仅折线 / 柱状 / 组合；不含饼图、雷达、散点、K 线等。
- 不支持堆叠柱、堆叠面积、双 Y 轴、`markLine` / `markPoint`。
- 无系列点击事件回调（`onTap` 等）与图片导出。
- 入场动画为“数值从 0 生长”，不是从左到右描线。
- dataZoom 仅支持**平移**窗口，不支持双指缩放/拖手柄改窗口宽度（窗口范围由 `start` / `end` 决定）；Y 轴不随窗口重算。
- X 轴标签会自动抽稀，但**不做省略号截断**（超长标签会被钳制在画布内）。
- 自定义 Tooltip 定位锚点是（命中类目中心 X，绘图区中心 Y），不跟随手指 Y 坐标。
- 性能建议：点数很多时设 `showSymbol: false`；柱状类目很多时配合 `dataZoom` 限制可见范围；每个 `ChartView` 已内置 `RepaintBoundary`，大屏多图可直接并列放置。

---

## 常见问题排查

| 现象 | 原因与处理 |
|---|---|
| 图表不显示 / 报高度无界错误 | `ChartView` 未给定高度：传 `height` 或放在有界高度容器中 |
| 改了数据但画面没变 | 传入了被原地修改的旧 `ChartOption` / 旧 `List`；请构造新的 `ChartOption` 实例 |
| 数据变了但没播动画 | 新旧数据逐点完全相等；或 `animationDuration` 设为 `Duration.zero` |
| 想关闭入场动画 | `animationDuration: Duration.zero`；只想关闭图例动画设 `legendAnimationDuration: Duration.zero` |
| dataZoom 拖不动 | 检查 `dataZoom != null` 且 `end - start < 1`；`end == start` 等非法范围会回退为全量窗口 |
| 图例项太多挤在一起 | 图例使用 `Wrap` 自动换行；可调小 `LegendOption.spacing` / `iconSize` 或设置 `show: false` |

---

## 开发与验证

```bash
flutter pub get             # 若本机镜像源受限，改用 flutter pub get --offline
flutter analyze             # 期望：No issues found!
flutter test                # 27 项测试：算法 + 布局窗口 + 动画 + dataZoom + 图例 + Tooltip

cd example
flutter pub get
flutter analyze
flutter test                # example 冒烟测试：渲染、图例切换、主题切换
```

`example/` 是可直接运行的示例工程（如 `flutter run -d chrome` / `flutter run -d windows`），包含：

- 折线 + 柱状组合图（入场 / 切换动画、dataZoom 平移与自定义滑块样式、图例图形、默认 Tooltip）
- 正负柱状图（自定义图例图标、自定义 Tooltip）
- 浅色 / 深色主题切换与随机刷新数据（触发数据切换动画）

README 顶部截图由 `example` 页面渲染生成（`doc/images/overview.png`、`overview_dark.png`）。

GitHub Actions 已配置 CI（`.github/workflows/ci.yml`）：push / PR 时自动执行包与 example 的 `flutter analyze` 与 `flutter test`。

## 仓库结构

```
fl_device_charts/
├── lib/
│   ├── fl_device_charts.dart                 # 唯一对外 barrel，业务只 import 这个
│   └── src/
│       ├── model/chart_option.dart    # 配置模型（ChartOption / 系列 / 轴 / 图例 / Tooltip / dataZoom）
│       ├── core/nice_ticks.dart       # 漂亮刻度 + 数值格式化
│       ├── core/scale.dart            # BandScale / LinearScale 数学工具
│       ├── render/chart_layout.dart   # computeChartLayout：两遍布局 + 窗口/可见索引 + 标签抽稀
│       ├── render/chart_painter.dart  # ChartPainter：网格 / 轴 / 系列 / 十字线 / 动画插值
│       ├── render/legend_icon.dart    # ChartLegendIcon + LegendIconPainter
│       └── widget/chart_view.dart     # ChartView：图例、手势、Tooltip、滑块、动画控制器
├── test/                              # 单元测试 + widget 测试
├── example/                           # 可运行示例工程
├── doc/images/                        # README 截图
├── .github/workflows/ci.yml           # GitHub Actions CI
├── CHANGELOG.md
├── LICENSE                            # MIT
├── README.md
├── analysis_options.yaml
└── pubspec.yaml
```
