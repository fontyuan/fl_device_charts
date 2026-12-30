# 更新日志

[English](CHANGELOG.md) | 简体中文

## 0.3.0

### 新增

- Tooltip 关闭行为：`TooltipDismissMode`（`tapOutside` / `alwaysShow`）与 `TooltipOption.dismissMode`，默认 `TooltipDismissMode.tapOutside`
  - `tapOutside` 用 `TapRegion` 包住 Tooltip 卡片：点击卡片内部保持显示；在卡片外任意位置按下指针（绘图区留白、图例、滑块、其它组件、AppBar）都会隐藏 Tooltip 并清空十字线与高亮点。点击另一绘图区数据点会关闭旧 Tooltip 并为新命中打开新 Tooltip
  - `alwaysShow` 保持 Tooltip 显示，直到下一次点击绘图区或 `TooltipOption.show` 变为 false；平移与滑块操作不会清空激活选中。两种模式下卡片都会吸收落在自身的点击
- `computeChartLayout(..., hiddenSeries: ...)`：新增可选隐藏系列索引集合（默认空）；单 Y 轴时 Y 轴刻度与标签按可见系列计算（双 Y 轴图表保持全部绑定系列的固定范围）
- 公开导出 `AxisTransition`：封装 Y 轴过渡的 `from` / `to` 布局、缓动后的 `progress`、`immediateAxisIndices`、`instantRangeChangeThreshold`、`isActive`、`currentLayout`、`hasDifferentYAxisRanges`、捕获的 `visualFrom` 层、`hasCapturedVisual`、`visualLayers`、`captureVisualState()` 及公开的 `AxisTickLayer`（标签、布局映射、不透明度），由 `ChartView` 与 `ChartPainter.axisTransition` 共用
- 大规模折线采样：公开 `LineSampling` 枚举（`none`、`auto`、`lttb`、`average`、`min`、`max`、`minMax`）与 `LineSeriesOption.sampling`（默认 `LineSampling.auto`）。`auto` 仅在 `dataZoom` 可见窗口的有限原始点数超过 `2 × plotRect.width` 逻辑像素时触发，按 1 逻辑像素分桶保留每桶首 / 最小 / 最大 / 末点（按原始索引顺序去重，最多 4 点/桶），稀疏窗口自动恢复原始点；`lttb` 目标约 `2 × width` 个点，`average` / `min` / `max` 每像素桶输出 1 个点，`minMax` 强制包络，`none` 绘制原始点。断点分段处理、绝不跨段连线；采样点保留原始数据索引，Tooltip、点击与 axisPointer 高亮点仍对应原始数据

### 变更

- **双轴每次点击只选中一条 X 轴**：点击折线点或柱体只激活该系列所在的 X 轴；点击绘图区空白处选择类目中心离点击位置最近的 X 轴（距离相同取轴索引较小者）。只生成一条 axisPointer 竖线、一组高亮点与一个 Tooltip 分组，其余 `activeIndices` 槽位保持 `null`。迁移：此前点击会同时选中全部 X 轴并输出两个 Tooltip 分组；现在点击另一条轴上的系列即可切换
- **双 Y 轴刻度固定；单 Y 轴图例切换自适应重算**：有两条 Y 轴时，两条轴始终按各自全部绑定系列计算范围，隐藏/显示系列不改变刻度与网格线（与 ECharts 双轴行为一致），系列本身仍正常淡入淡出/伸缩。只有一条 Y 轴时，隐藏系列不参与计算，Canvas/Widget 数据标签按新布局重排；仅当全部绑定系列都被隐藏时才回退到全部绑定系列的完整范围（无绑定系列、或可见系列都没有有限值的轴仍为 `0..1`）。单轴重算采用自适应方案：
  - **自动数值轴默认包含 0 基线**：`buildValueAxisTicks(..., includeZero = true)` 与 `computeChartLayout` 现在对纯折线和双 Y 轴同样默认包含 0（与 ECharts 默认 `scale: false` 一致），正向数据图表不再从 50 / 80 / 100 开始；显式 `min` / `max` 仍覆盖对应侧，显式边界不额外留白；
  - **隐藏柱状系列仍保留 0 基线**：只要该 Y 轴绑定了任意柱状系列（即使当前被图例隐藏），自动范围仍包含 0，避免组合图隐藏柱状后最小值跳到 100；
  - **小范围变化（≤ 30%）**：Y 轴值域与系列/标签位置由独立刻度控制器在 **2 倍 `legendAnimationDuration`** 内按 **easeInOutCubic** 插值，新旧刻度标签/网格线通过 `ChartPainter.axisTransition`（`AxisTransition.from` / `to` / `progress`）交叉淡入淡出；过渡中的刻度标签被钳制在绘图区竖直范围内，使新进入的最小刻度标签（如 100→50）在绘图区底边原位淡入，而不会滑入 X 轴标签区域而看似没有动画；
  - **大范围变化（> 30%，如 600→120）**：刻度标签与网格线立即切换到最终固定位置（`AxisTransition.immediateAxisIndices` / `AxisTransition.to`），不滑动、不产生新旧刻度叠影；系列与数据标签仍在 2 倍 `legendAnimationDuration` 内平滑移动到新比例；
  - 图例显隐仍按 `legendAnimationDuration` 与 easeOutCubic 淡入淡出；`Duration.zero` 时立即应用变化
- **`BarSeriesOption.barRadius` 默认值从 `4` 改为 `0`**：柱体默认直角。迁移：需要圆角时请显式设置 `barRadius`（如 `barRadius: 4`）
- **`LegendOption.iconShape` 改为可空且默认 `null`**：图例默认跟随折线系列的 `symbolShape`（柱状或未设置 symbol 的系列用 `circle`）；显式设置 `LegendOption.iconShape` 或 `SeriesOption.legendIconShape` 仍可覆盖。迁移：需要强制圆形图例时传 `iconShape: LegendIconShape.circle`（或系列级覆盖）
- **自动刻度留白与稳定步长**：未指定 `min` / `max` 且数据极值恰好落在自动刻度边界时，该侧向外扩一个刻度间隔，避免折线 symbol、数据标签与柱体被绘图区边缘裁切；组合图/包含 0 的轴同样适用（数据最大 200 时刻度为 `0..250`），包含 0 的非负轴下界保持 `0`。刻度步长从 `{1, 2, 5, 10} × 10^n` 候选中选择使刻度数量最接近 `splitNumber + 1` 的步长（相同时保留较小步长），避免隐藏系列后标签密度翻倍或出现 25 / 75 / 125 这类不直观步长。显式边界不额外扩展
- **高密度自动跳过与柱状批量绘制**：折线系列可见有限原始点数超过 `2 × plotRect.width` 时自动跳过 symbol 与数据标签（`formatter` / `builder` 都不调用），即使 `sampling: none` 也生效；柱状系列平均类目带宽小于 2 逻辑像素（可见类目数 > `plotRect.width / 2`）时自动跳过数据标签；窗口变稀疏后均自动恢复。柱宽小于 2 逻辑像素时自动改用直角。同一系列的直角柱合并为一次 `drawRawPoints` 调用（竖向线段，butt cap、线宽等于柱宽，与填充矩形等价）；保留正圆角（柱宽 ≥ 2px）的柱合并为单个 `Path` 并只调用一次 `drawPath`。这样既避免逐根 `drawRRect`，也避免 1 万个子路径 `Path` 在 CanvasKit 上极端缓慢的栅格化。X 轴可见类目超过 64 个时抽样 24 个标签估算抽稀间隔，只测量并缓存实际绘制标签；相同数据列表引用跳过逐点比较扫描
- **大数据交互缓存**：仅激活指针/选中变化时 `ChartView` 复用目标 `ChartLayout` 缓存；`ChartPainter` 按 option/layout/动画进度缓存折线采样几何与折线/面积 `Path`；可见有限点数按数据列表与轴窗口缓存。因此 10 万点折线上拖动指针保持流畅，不会每帧重新采样或重建折线路径
- 示例说明同步更新：单轴 Tooltip、图例联动 Y 轴重算、柱体默认直角、图例跟随 symbol 与 Tooltip 外部点击隐藏；新增 10 万点折线与 1 万类目柱状演示（均带 dataZoom 窗口）并刷新 README 截图

### 修复

- 快速连续切换图例时 Y 轴过渡不再跳变：新的过渡从当前实际渲染的插值布局续接，并捕获当前可见的刻度/网格层（包括大跨度即时切换固定在目标位置的刻度与交叉淡化透明度），这些层在原位置淡出、新目标刻度淡入，首帧绘制结果与上一帧一致
- `TooltipDismissMode.alwaysShow` 下点击 Tooltip 卡片不再穿透到图表改选数据点；两种关闭模式下卡片都会吸收自身点击
- 单 Y 轴回退到全部绑定系列的条件改为“全部绑定系列都被隐藏”；可见系列只含空值 / 非有限值时保持空轴 `0..1`，不再借用隐藏系列的数据
- axisPointer 高亮点改为跟随折线系列的 `symbolShape`（圆 / 方 / 三角 / 菱形）并随 `symbolSize` 缩放，不再始终画圆点
- 单 Y 轴图表通过图例隐藏或恢复系列后，Y 轴刻度标签/范围与系列数据标签位置会同步更新；双 Y 轴图表按 ECharts 语义保持刻度固定

### 移除

无

### 安全

无

## 0.2.0

### 新增

- 双 Y 轴与双 X 轴：`XAxisPosition`（`bottom` / `top`）、`YAxisPosition`（`left` / `right`）、`SplitLineOption`（`show = true`）、`validateChartOption(ChartOption)` 顶层校验函数
- 公开布局对象：`XAxisLayout`（单条 X 轴布局，含 `xOf` / `indexAtX` 等轴内映射）、`YAxisLayout`（单条 Y 轴布局，含 `yOf`）
- `ChartTooltipGroup`（Tooltip 分组：`xAxisIndex` / `index` / `category` / `items`），作为 `ChartTooltipData.groups` 的元素类型
- 轴配置新增可选字段：`CategoryAxisOption.position`、`ValueAxisOption.position`、`ValueAxisOption.splitLine`（默认 `SplitLineOption()`，仅数值 Y 轴）
- 系列配置新增可选字段：`SeriesOption.xAxisIndex`、`SeriesOption.yAxisIndex`（默认 `0`）
- 数据标签：`LabelOption`（`show` 默认 `false`、`position`、`formatter`、`builder`、`hideOverlap`、`color`、`fontSize`、`fontWeight`）、`LabelPosition`（`auto` / `top` / `inside` / `bottom` / `left` / `right`）、`ChartLabelData`、`ChartLabelFormatter`、`ChartLabelBuilder`；`SeriesOption.label` 默认关闭
  - Canvas 纯文本标签：默认文本为原始数值字符串，可用 `formatter` 自定义；支持六种位置、边缘内移与 `hideOverlap`（默认关闭，按 `zIndex` 降序 → 声明索引降序 → 数据索引降序贪心保留）
  - Widget 标签：`builder` 优先于 `formatter`，可返回文本 + 图标等自定义 Widget；按实际布局尺寸定位并裁剪到绘图区，不拦截手势
- 折线数据点形状：`LineSeriesOption.symbolShape`（`circle` / `square` / `triangle` / `diamond`，默认 `null` 恒为圆，与图例形状互不影响）
- 系列层级：`SeriesOption.zIndex`（默认 `0`，大者后绘制、在上层；仅影响绘制层叠）
- 示例工程新增双轴、数据标签、数据点形状与层级演示；新增中英文 README 与中英文更新日志

### 变更

以下为破坏性变更与迁移方式：

- **`ChartOption.xAxis`、`ChartOption.yAxis`**：删除单数字段，改为 `required List<CategoryAxisOption> xAxes` 与 `List<ValueAxisOption> yAxes`（各 1～2 条，非法抛 `ArgumentError`）。迁移：`xAxis: CategoryAxisOption(...)` → `xAxes: const [CategoryAxisOption(...)]`；`yAxis: ValueAxisOption(...)` → `yAxes: const [ValueAxisOption(...)]`（默认值已是单条 `ValueAxisOption()`，可省略）。系列通过 `xAxisIndex` / `yAxisIndex` 绑定轴，轴通过 `position` 指定位置（索引 0 默认底 / 左，索引 1 默认顶 / 右）
- **`ChartTooltipData`**：删除 `index`、`category`、`items`，改为 `required List<ChartTooltipGroup> groups`（按 `xAxisIndex` 升序，每个分组只包含 `series.xAxisIndex` 等于该轴的可见系列）。迁移：自定义 `TooltipOption.builder` 由 `data.category` / `data.items` 改为 `data.groups.single.category` / `data.groups.single.items`（单轴）或遍历 `data.groups`（双轴）
- **`ChartLayout`、`computeChartLayout`**：公开结构重构，删除旧构造与 `ticks`、`yLabels`、`xLabels`、`totalCount`、`firstIndex`、`lastIndex`、`bandStep`、`windowStart`、`windowSpan`、`visibleCount`、`isVisible`、`xOfIndex(int index)`、`yForValue(double value)`、`indexAtX(double dx)`；新增 `List<XAxisLayout> xAxes`、`List<YAxisLayout> yAxes` 与转发方法 `xOf(xAxisIndex, dataIndex)`、`indexAtX(xAxisIndex, dx)`、`yOf(yAxisIndex, value)`。迁移：`xOfIndex(i)` → `xOf(xAxisIndex, i)`（或 `layout.xAxes[xAxisIndex].xOf(i)`）；`yForValue(v)` → `yOf(yAxisIndex, v)`（或 `layout.yAxes[yAxisIndex].yOf(v)`）；**`indexAtX(dx)` → `indexAtX(xAxisIndex, dx)`（或 `layout.xAxes[xAxisIndex].indexAtX(dx)`）**；`totalCount` / `firstIndex` / `lastIndex` / `bandStep` / `windowStart` / `windowSpan` / `visibleCount` / `isVisible` → `layout.xAxes[xAxisIndex]` 的同名字段或方法；`ticks` / `yLabels` → `layout.yAxes[yAxisIndex].ticks` / `labels`；`xLabels` → `layout.xAxes[xAxisIndex].labels`。`computeChartLayout` 参数列表不变，返回结构破坏性变更
- **`ChartPainter`（`activeIndex` → `activeIndices`）**：删除 `int? activeIndex` 字段与构造参数，改为 `List<int?> activeIndices = const <int?>[]`（按 `xAxisIndex` 排列每条 X 轴的激活类目索引）。迁移：`activeIndex: i` → `activeIndices: [i]`（双轴按轴填写）
- **`ChartPainter`（新增必填参数）**：新增 `required TextStyle dataLabelBaseStyle` 构造参数，作为数据标签的基底文字样式（`ChartView` 自行传入主题 `textTheme.labelSmall` 回退样式）；直接构造 `ChartPainter` 的调用方必须传入
- 行为变更：`computeChartLayout` 入口先校验配置，再归一化缩放窗口（先判 NaN / ±Infinity 回退，再 clamp，最后判反向 / 相等）；`ChartView` 在判空前先调用 `validateChartOption`；`tooltip.show` 关闭时清空所有轴的激活索引，重新开启不恢复旧选中；双 X 轴时十字线与 Tooltip 按轴分组

### 修复

无

### 移除

无（上述迁移中被删除的旧字段、旧成员及其替代已在「变更」对应条目说明，不重复列出）

### 安全

无

## 0.1.0

首个可用版本。

### 图表与数据

- 折线图、柱状图及二者组合图（纯 Flutter `CustomPainter` 绘制，无第三方依赖）
- 多系列、平滑曲线（Catmull-Rom）、面积填充、数据点显示开关、`null` 断线
- 柱状图自动包含 0 基线、多系列自动分组、正值圆顶 / 负值圆底
- Y 轴自动“漂亮刻度”（`{1, 2, 2.5, 5, 10} × 10^n`）、`min` / `max` / `splitNumber`、自定义 `formatter`
- 默认数值格式化 `formatAxisNumber`：`1.25万` / `1.23亿` / 千分位
- 类目 X 轴标签按带宽自动抽稀

### 动画

- 入场动画：所有系列数值从 0 生长
- 数据切换动画：旧值 → 新值逐点插值（`easeOutCubic`）
- 图例显隐动画：柱状系列从基线伸缩 + 系列淡入淡出
- `animationDuration` / `legendAnimationDuration` 可配置，设 `Duration.zero` 关闭

### dataZoom

- 横向平移窗口：拖动绘图区或底部滑块；点击滑块轨道跳转窗口中心
- 仅绘制可见窗口内数据（窗口外不参与计算与绘制）
- 滑块样式：`height`、`trackHeight`、`trackRadius`、`trackColor`、`windowRadius`、`selectedColor`、`borderColor`、`borderWidth`、`padding`
- `sliderBuilder` 可完全自定义滑块

### 图例与 Tooltip

- 图例图形：`circle` / `square` / `triangle` / `diamond`，支持 `legendIconBuilder` 自定义；全局与系列级均可配置
- Tooltip：内置卡片 + 十字线高亮；`TooltipOption.builder` 可根据命中数据完全自定义内容
- 点击 / 横向拖动 / 长按拖动均可触发十字线 Tooltip

### 其他

- 跟随 `Theme`（轴文字、网格、Tooltip、滑块、十字线），支持暗色模式、RTL 与系统字体缩放
- 空数据占位（`emptyBuilder` 可自定义）
- 附带可运行 `example/` 工程与 27 项单元 / Widget 测试
