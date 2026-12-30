# AGENTS.md

`fl_device_charts` 是一个轻量、零第三方运行时依赖的 Flutter 图表包：ECharts 风格声明式 API，`CustomPainter` 纯 Canvas 绘制，支持折线 / 柱状 / 组合图、双 X / 双 Y 轴、数据标签（Canvas 文本与 Widget builder）、折线 symbol 形状、`zIndex` 层级、动画、`dataZoom`、图例图标与 Tooltip。功能范围与用法见 [README.md](README.md)（英文）与 [README.zh-CN.md](README.zh-CN.md)（中文）；对外 API 以 [lib/fl_device_charts.dart](lib/fl_device_charts.dart) 的导出为准。

## 改动的完成标准

任何改动完成前，在仓库根目录依次执行：

```bash
flutter pub get
flutter analyze
flutter test
cd example
flutter pub get
flutter analyze
flutter test
```

- 期望：两处 analyze 均为 `No issues found!`，测试全部通过（当前根目录 120 项、example 1 项，以实际输出为准）。
- 镜像源受限时可用 `flutter pub get --offline`。
- 不要通过放宽 lint、跳过断言或删除测试来让检查变绿；测试失败先修根因。
- 本地工具链为 Flutter 3.38.2 / Dart 3.10.0。`pubspec.yaml` 中的 `flutter: '>=3.27.0'` 是对外声明的最低支持版本，验证一律以 3.38.2 为准。
- Windows 下 git 提示 `LF will be replaced by CRLF` 只是换行警告，可忽略。

## CI 与 Flutter 版本

[.github/workflows/ci.yml](.github/workflows/ci.yml) 在 push 到 `main` 与 PR 时执行与上节相同的检查，Flutter 版本固定为 `3.38.2` 以保证可复现。

最新 stable（3.50.x）已将 `package:flutter/material.dart` 标记弃用并指向 `package:material_ui/material_ui.dart`，现有代码在其上 `flutter analyze` 会报 8 条 `deprecated_member_use`。**迁移到 `material_ui` 是独立待办**：需同时更新依赖、本地工具链与 CI，并在新 SDK 上跑通全部门禁后才解除版本固定；在此之前不要把 CI 改回 `channel: stable`。

## 分层与关键约定

依赖方向单向：`core` → `model` → `render` → `widget`，低层不反向 import 高层。内部与测试统一用 `package:fl_device_charts/...` 导入；只有 `lib/fl_device_charts.dart` 是对外 barrel。

| 位置 | 职责 |
|---|---|
| `lib/src/core/` | 纯 Dart 数学（不依赖 Flutter）：`nice_ticks.dart` 刻度与 `formatAxisNumber`，`scale.dart` 的 `BandScale` / `LinearScale` |
| `lib/src/model/chart_option.dart` | 不可变配置模型；不依赖 `BuildContext`，可 `const` 构造并独立单测 |
| `lib/src/model/chart_validation.dart` | 公开 `validateChartOption`（轴数量 1～2、位置冲突、系列轴索引）；`ChartView` 在判空前调用，`computeChartLayout` 入口也调用；轴位置解析辅助函数只从 src 导入 |
| `lib/src/render/chart_layout.dart` | `computeChartLayout` 统一计算共享绘图区、各 `XAxisLayout` / `YAxisLayout` 与坐标映射；入口校验并通过 `zoom_window.dart` 归一化 zoom |
| `lib/src/render/axis_transition.dart` | 公开导出的 `AxisTransition` / `AxisTickLayer`：保存 Y 轴过渡的旧/新布局、缓动进度、即时切换轴集合与续接的可见刻度层（标签、映射 layout、透明度），提供 `isActive`、`currentLayout`、`hasDifferentYAxisRanges`、`visualLayers`、`captureVisualState`；按 0.3 阈值（最大端点位移 / 新旧较大跨度）判定刻度即时切换，供 `ChartView` 与 `ChartPainter` 共用 |
| `lib/src/render/large_data.dart` | 内部：折线采样算法 `sampleLineSegments`（auto/minMax/LTTB/average/min/max）、`LineSamplePoint` 与密度判定 `isLineHighDensity` / `isBarLabelHighDensity`；不导出 barrel |
| `lib/src/render/bar_geometry.dart` | 内部：柱体生效圆角 `effectiveBarCornerRadius`（宽 < 2 逻辑像素强制直角）与 `addBarToPath` 批量 Path 追加；不导出 barrel |
| `lib/src/render/zoom_window.dart` | 内部 `normalizeZoomWindow`（不导出 barrel）：先判非有限回退 `0..1`，再 clamp，再判反向/相等；`computeChartLayout` 与 `ChartView._syncZoomFromOption` 共用，避免两处规则分叉 |
| `lib/src/render/label_geometry.dart` | 内部共享几何（不导出 barrel）：`animatedValue`、候选/可见标签项、auto 位置解析、折线锚定框、`barRect`、首选/裁剪矩形、`resolveOverlap`；柱体绘制与两条标签路径都用它 |
| `lib/src/render/label_assembly.dart` | 内部 `buildVisibleLabelItems`：按绘制顺序装配可见标签项（循环、显隐因子、锚定框、位置解析与 `ChartLabelData`），Canvas 文本与 Widget 标签共用，不导出 barrel |
| `lib/src/render/series_order.dart` | 内部 `seriesDrawOrder`（`(zIndex 升序, 声明索引升序)` 唯一排序器，绘制、`hideOverlap` 优先级、Widget 标签叠放共用）与 `computeBarSlotLayout`（柱状槽位，绘制与 Widget 标签定位共用） |
| `lib/src/render/shape_geometry.dart` | 内部 `paintShapeInRect`：图例图标与折线数据点共用的四种内置形状绘制，不导出 barrel |
| `lib/src/render/chart_painter.dart` | `ChartPainter` 按布局绘制网格、各轴、系列、柱体、Canvas 数据标签、十字线；不处理手势 |
| `lib/src/render/legend_icon.dart` | 图例图形 widget 与 painter |
| `lib/src/widget/chart_view.dart` | `ChartView` 状态：各轴手势命中、图例切换、分组 Tooltip、dataZoom 滑块、动画控制器、Widget 标签数据/叠层编排 |
| `lib/src/widget/label_layer.dart` | 内部 `WidgetLabelLayer`（不导出 barrel）：`CustomMultiChildLayout` + `MultiChildLayoutDelegate.performLayout(Size size)`，挂载在 `Positioned.fromRect(plotRect)` 内并转为局部坐标 |

行为不变量（涉及这些行为时保持约定，并同步更新文档与测试）：

- **零第三方运行时依赖**、纯 Canvas 绘制、无原生通道；`dependencies` 只有 Flutter SDK。
- **数据变化传新实例**：`_ChartViewState.didUpdateWidget` 用 `_sameSeriesData` 比对系列数据来启动过渡动画，原地修改旧 option 不会触发重绘动画。
- **跟随主题、RTL 与字体缩放**：颜色与文字取 `Theme`（`gridColor`、`axisLabelStyle` 等仅作覆盖）；painter 已接收 `TextScaler` 与 `TextDirection`，新增绘制要继续尊重它们，不硬编码白色 / 黑色。
- **双轴**：`xAxes`、`yAxes` 各 1～2 条；位置默认 0→bottom/left、1→相反侧，冲突抛 `ArgumentError`；每条 X 轴独立 `data` 与带宽并共享 dataZoom 比例，每条 Y 轴独立 ticks 与 `splitLine.show`（默认 true，只有数值 Y 轴有）。系列按 `xAxisIndex` / `yAxisIndex` 绑定；同一 X 轴的柱状系列（跨左右 Y 轴）共享槽位，不同 X 轴各自分组。空类目 X 轴使用零哨兵（`lastIndex = -1`、`bandStep = 0`、`xOf` 为 NaN、`indexAtX` 为 null），不得除零。**每次点击只激活一条 X 轴**（`_activeIndices` 其余槽位为 null）：按绘制顺序逆序命中折线点（距离 ≤ `max(symbolSize + 6, 14)`）或柱体矩形（容差 2px），命中即取其 `xAxisIndex`；未命中任何系列时取类目中心最近的轴，距离相同取较小轴索引；隐藏或显隐因子 ≤ 0.001 的系列跳过。只画一条 axisPointer、只在一个 Tooltip 分组中返回该轴系列。
- **Y 轴范围与留白**：`computeChartLayout` 的 `hiddenSeries` 可选集合仅在**单 Y 轴**（`option.yAxes.length == 1`）时把被图例隐藏的系列排除在 Y 轴数据外（`ChartView` 传 `_hiddenSeries`）；若该轴绑定的系列全部被图例隐藏，则回退收集该轴全部绑定系列（含隐藏）的有限值，仍为空（无绑定系列）才保持 `0..1`，避免全部隐藏时刻度跌落；若存在可见绑定系列但都没有有限值，则保持空轴 `0..1`，不借用隐藏系列的数据。**双 Y 轴**时（`yAxes.length == 2`）始终忽略 `hiddenSeries`，两条轴都按全部绑定系列计算固定刻度，切换图例不重算（对齐 ECharts 双轴行为）。`computeChartLayout` 对所有 Y 轴传给 `buildValueAxisTicks` 的 `includeZero` 均为 `true`（`buildValueAxisTicks` 默认值也是 `true`）：折线与柱状、单轴与双轴的自动范围默认都包含 0 基线（与 ECharts `scale: false` 一致）；显式 `min` / `max` 只覆盖对应侧，因此正值图表默认最小刻度为 0，不会出现 50 / 80 / 100。`buildValueAxisTicks` 从 `{1, 2, 5, 10} × 10^n` 候选中选择使刻度数量最接近 `splitNumber + 1` 的步长（严格按差值替换，差值相同保留较小步长；不使用 2.5 倍候选）；对每个候选步长：`max == null` 且 `dataMax` 落在 `candidateMax` 上时向外加一个步长，`min == null` 且 `dataMin` 落在 `candidateMin` 上且不是 `includeZero && candidateMin >= 0` 的零基线下界时向下加一个步长——因此所有自动轴顶部都有留白（数据最大 200 → 刻度 0..250），避免 symbol/数据标签/柱顶被裁切，而包含 0 的非负轴下界保持 0。显式边界不扩展。
- **图例切换的 Y 轴平滑过渡**：`_toggleSeries` 在 `legendAnimationDuration > Duration.zero` 时决定过渡起点：若 `_axisController.isAnimating` 且已有 `_lastVisualLayout`（上一帧实际渲染的插值 layout），使用 `_axisTransitionFromLayout = _lastVisualLayout` 从当前插值值域续接（`_axisTransitionFromHidden = null`），并通过 `_lastRenderedAxisTransition?.captureVisualState()` 捕获上一帧的可见刻度层（`_axisTransitionVisualFrom`，按 Y 轴保存标签、映射 layout 与透明度；包含大跨度即时切换固定在目标位置的刻度及平滑过渡的旧/新多层淡化状态），否则使用 `_axisTransitionFromHidden = _hiddenSeries`；同时启动 `_visibilityController`（显隐淡入淡出/柱体伸缩，`legendAnimationDuration`，easeOutCubic）并单独启动 `_axisController`（时长 `_axisTransitionDuration = 2 × legendAnimationDuration`，easeInOutCubic）。`LayoutBuilder` 同时计算旧/新布局，仅在 `AxisTransition.hasDifferentYAxisRanges` 为真（单 Y 轴）时于过渡期间用 `AnimatedBuilder` 监听 `_axisController`，创建 `AxisTransition(from: 旧布局, to: 目标布局, progress: easeInOutCubic 进度, visualFrom: 捕获的可见层)` 并取 `currentLayout` 插值各 Y 轴 ticks.min/max（X 轴与 plotRect 用目标布局）；所有系列/柱/数据标签与命中测试都使用插值后的 layout，`buildStack` 每帧把 layout 记入 `_lastVisualLayout`、当前过渡对象记入 `_lastRenderedAxisTransition`。`ChartPainter` 只接收一个 `axisTransition`：无过渡时按 `layout` 正常绘制；有 `visualFrom` 时 `AxisTransition.visualLayers` 让捕获的每层按 `opacity × (1-progress)` 在原位置淡出，同时目标层按 `progress` 淡入（新过渡本身为大跨度轴时目标层固定在 `to` 位置），首帧与上一帧绘制结果一致；无 `visualFrom` 时按 `immediateAxisIndices`（`delta/denominator > 0.3`，分母为 `max(旧跨度, 新跨度, 1e-9)`，`delta` 为两轴端点最大位移）对大跨度轴用 `to` 布局的固定位置与完整不透明度绘制网格线/刻度标签，其余轴按 `(1-progress)`/`progress` 在插值后的 y 映射上交叉淡化旧/新刻度集；过渡中的 Y 刻度标签中心被钳制在 `plotRect.top..plotRect.bottom`，保证范围扩大时新进入的最小刻度（如 100→50）在底边可见地淡入而非落到 X 轴标签区；大跨度轴的数据映射仍用插值 layout 平滑移动。`_axisController` 的状态监听只在 `AnimationStatus.completed` 清除 `_axisTransitionFromHidden`、`_axisTransitionFromLayout` 与 `_axisTransitionVisualFrom`（`forward(from: 0)` 会短暂报告 dismissed，不能当结束）；`legendAnimationDuration == Duration.zero` 清空续接状态并立即应用新布局；若旧/新值域相同（含双 Y 轴）则不创建过渡，仅保留原有显隐重绘。
- **dataZoom**：只遍历所绑 `XAxisLayout` 的可见类目（`firstIndex..lastIndex`），窗口外数据不参与计算与绘制（折线可为衔接多读至多 1 个相邻锚点，由 `clipRect` 裁剪）；仅支持平移，窗口宽度由 `start` / `end` 决定，各 Y 轴不随窗口重算；归一化顺序：非有限直接回退 `0..1`，有限值 clamp 到 `[0,1]` 后若 `end <= start` 再回退。`dismissMode == alwaysShow` 时平移/点击滑块不清空激活索引，但十字线 / 高亮点 / Tooltip 按当前窗口过滤；默认 `tapOutside` 下在 Tooltip 卡片外按下指针（含拖动绘图区 / 点击滑块）会清空激活索引并隐藏 Tooltip。
- **Tooltip 关闭行为**：`TooltipOption.dismissMode` 默认 `TooltipDismissMode.tapOutside`；可见时始终用 `TapRegion`（`HitTestBehavior.opaque`，内部 `IgnorePointer`）包住卡片，两种模式下卡片都吸收落在自身的点击、不穿透到图表；`onTapOutside` 仅在 `tapOutside` 模式注册，卡片外任意 pointer-down 通过 `_hideTooltip` 清空 `_activeIndices`。`TooltipDismissMode.alwaysShow` 保持到下一次绘图区点击或 `tooltip.show = false`。点击另一绘图区数据点时 TapRegion 先清空、随后 GestureDetector 的 `_handlePointer` 建立新命中（旧 Tooltip 被新 Tooltip 替换）。
- **系列视觉默认值**：`BarSeriesOption.barRadius` 默认 `0`（直角），显式设置才圆角（堆叠时仍只圆最外端）；折线 `symbolShape` 为 null 时画圆；图例形状优先级 `SeriesOption.legendIconShape` → `LegendOption.iconShape`（可空，默认 null）→ 折线 `symbolShape` → `circle`；图例 `legendIconBuilder` 优先于 `iconShape`。axisPointer 高亮点使用该系列 `symbolShape` 与 `symbolSize + 5`（surface 外圈）/ `symbolSize + 2`（系列色内点）两枚 `paintShapeInRect` 绘制，不再固定画圆。
- **数据标签**：默认关闭（`label.show = false`），默认文本为原始 `value.toString()`（不是轴格式）；只有「可见标签项」（几何候选 ∧ `label.show` ∧ 显隐因子 `> 0.001`）才调用 `formatter` / `builder`。`builder` 优先于 `formatter`；值为 0 的柱状项不画柱但在开启标签时显示 `"0"`。`hideOverlap` 只作用于开启它的 Canvas 纯文本标签，按排序器逆序贪心保留。
- **Widget 标签**：永远在全部 Canvas 内容之上，不受 `zIndex` 遮挡，不参与 `hideOverlap`，包在 `IgnorePointer` 中；叠层挂载只看结构条件（任一 `label.show && label.builder != null`），与显隐因子无关，监听 `_repaint` 每个动画 tick 重建（值保持最终值），纯 Canvas 动画不重建 Widget 树；`builder` 每次对可见标签项调用一次且需幂等。
- **大数据量**：`LineSeriesOption.sampling` 默认 `LineSampling.auto`（枚举 `none/auto/lttb/average/min/max/minMax`）。只处理当前 `dataZoom` 可见窗口：`auto` 在可见有限原始点数 > `2 × plotRect.width`（逻辑像素）时采样；按 X 每 1 逻辑像素分桶保留首 / 最小 / 最大 / 末点（原始索引顺序去重，最多 4 点/桶），稀疏窗口返回原始点；`lttb` 目标总点数约 `2 × width`（按段点数分配），`average/min/max` 每桶 1 点，`minMax` 强制包络，`none` 不采样。`null`/非有限断点在采样前拆分为独立段，绝不跨断点连线；采样结果使用原始数据索引，Tooltip / 点击 / axisPointer 仍按原始数据；动画期间使用当前插值值。高密度自动跳过始终生效：折线可见有限原始点数 > `2 × width` 时跳过该系列 symbol 与数据标签（`formatter`/`builder` 不调用），即使 `sampling: none`；柱状可见类目数 > `plotRect.width / 2`（平均带宽 < 2px）时跳过数据标签；缩到稀疏窗口恢复。柱状不聚合数据：柱宽 < 2 逻辑像素自动直角；直角柱（`effectiveBarCornerRadius == 0`，含所有细柱）每系列合并为一次 `canvas.drawRawPoints(PointMode.lines, ...)`（butt cap、`strokeWidth = 柱宽`，等价于矩形，避免大量子路径 `Path` 在 CanvasKit 栅格化卡死）；圆角宽柱每系列合并为单个 `Path` 一次 `drawPath`。X 轴可见类目 > 64 时抽样 24 个标签估算抽稀间隔，再只测量并缓存实际绘制标签（`_measureText` 有上限缓存）；`_sameSeriesData` 对相同数据列表引用先跳过逐点比较。`ChartView` 以 option 身份/尺寸/样式/zoom/隐藏集合为键缓存目标 `ChartLayout`（activeIndices 变化复用）；`ChartPainter` 通过 `Expando<...>` 按 option 缓存折线采样几何、symbols 与折线/面积 `Path`（键含 layout 身份、seriesIndex、动画进度、fromData 身份）；`visibleFinitePointCount` 按数据列表与轴窗口缓存。与堆叠合并时须先算累计值再采样并共享同组桶边界；benchmark 脚本 `benchmark/large_data_benchmark.dart` 不进 CI 门禁。
- **挂载与裁剪**：Widget 标签层是 `Positioned.fromRect(rect: plotRect)` 内包 `ClipRect`，本地原点即 `plotRect.topLeft`；几何函数一律画布坐标，`positionChild` 时才减去 `plotRect.topLeft`。delegate 使用真实签名 `performLayout(Size size)` 且子项用无约束布局取自然尺寸。
- **zIndex**：只影响系列绘制层叠（同一系列面积/折线/symbol/Canvas 标签同一层），不影响图例 / Tooltip 顺序与柱状槽位、柱宽；网格线始终在全部系列之下，轴标签/轴名、十字线/高亮点在全部系列之上。
- **高度**：`ChartView` 需要确定高度（默认 240，宽度默认撑满），内部已带 `RepaintBoundary`。
- **测试依赖的 Key**：`fl_device_charts_data_zoom_slider`、`fl_device_charts_legend_$i`、`fl_device_charts_tooltip`、`fl_device_charts_widget_label_<seriesIndex>_<dataIndex>`；改名或调整结构时同步更新相关测试与 `example/test/widget_test.dart`。

## 代码与文档

- 静态规则以 [analysis_options.yaml](analysis_options.yaml) 为准（`flutter_lints` + `strict-casts`，另有包内导入、指令排序、`prefer_const_*` / `prefer_final_*`、`avoid_print` 等规则）。按规则写，不改规则。
- 注释与公开 dartdoc 用中文；新增或修改的公开类、字段、方法都要写 dartdoc，风格参照 `lib/src/model/chart_option.dart`。
- **双语文档**：`README.md`（英文，默认）与 `README.zh-CN.md`（中文）章节一一对应、互链在顶部；`CHANGELOG.md`（英文，默认）与 `CHANGELOG.zh-CN.md`（中文）同样互链、内容等价。改一版必须同步另一版；dartdoc 保持中文。
- 用户可见的变化同步更新两版 README（交互说明、配置速查、已知限制、导出 API 一览）与两版 CHANGELOG。CHANGELOG 新版本严格按 `Added / Changed / Fixed / Removed / Security`（中文「新增 / 变更 / 修复 / 移除 / 安全」）分组，五组标题全部出现、无内容的组写 `None` /「无」；0.1.0 历史只翻译不改写。README 的 API 一览以 barrel 为准并补齐。

## 测试落点

- 刻度、比例尺、数值格式化等纯算法 → `test/nice_ticks_test.dart`、`test/scale_test.dart`。
- 组件行为（渲染、动画、dataZoom、图例、Tooltip、空态、主题）→ `test/chart_view_test.dart`：用 `MaterialApp` + 固定 `SizedBox` 包裹 `ChartView`，通过 `find.byWidgetPredicate` 取 `painter is ChartPainter` 的 `CustomPaint` 断言，用 `tester.pumpAndSettle()` 推进动画。
- 双轴布局/校验/单轴命中与分组 Tooltip/双轴刻度固定/单轴刻度自适应过渡（小变化平滑、大变化刻度即时切换与系列继续动画、快速连续切换从当前插值 layout 与可见刻度/网格层续接并断言绘制位置与透明度，涵盖平滑→平滑、即时→平滑→即时）/可见系列无有限值时保持 0..1 → `test/dual_axis_test.dart`；`ChartView` 的 dataZoom 归一化回归与 Tooltip `dismissMode`（卡片内外点击、`alwaysShow` 卡片吸收点击）→ `test/chart_view_test.dart`；`barRadius` 默认直角与显式圆角、批量 Path 与细柱直角 → `test/bar_style_test.dart`（helper 单测直接 import `src/render/bar_geometry.dart`）；刻度自动留白与步长选择 → `test/nice_ticks_test.dart`；标签几何单测 → `test/label_geometry_test.dart`（直接 import `src/render/label_geometry.dart`）；标签绘制/Widget 层/生命周期 → `test/label_test.dart`；symbol 数据点、图例跟随与 axisPointer 高亮点形状 → `test/symbol_test.dart`；zIndex → `test/z_index_test.dart`；图例图标几何 → `test/legend_icon_test.dart`；采样算法（auto/minMax/LTTB/average/min/max、阈值、断点分段、索引、密度工具）→ `test/sampling_test.dart`（直接 import `src/render/large_data.dart`）；大数据集成（高密度 symbol/标签自动跳过与稀疏恢复、Widget builder 不调用、柱状批量 Path 与标签跳过、原始索引 Tooltip、大 X 轴标签抽稀）→ `test/large_data_test.dart`。
- 示例冒烟 → `example/test/widget_test.dart`（渲染 8 张图、点图例、切换暗色主题）。
- 修 bug 先补能复现的失败测试；新功能在其归属层补测试。

## Git 规范

### 分支

- `main` 始终可发布，只接受经评审的 PR 合入。所有改动（包括文档与 CI 配置）都从最新 `main` 切出的短分支发起，不直接 push 到 `main`。
- 分支命名 `<type>/<kebab-case-描述>`，`<type>` 取提交类型之一（见下）：`feat/legend-hit-test`、`fix/negative-bar-radius`、`docs/git-workflow`。
- 一个分支只做一件事，尽量 1–3 天内合并；合并后删除来源分支。
- 规范建立前的直接提交 `7751fa7`、`2d0a0e6`、`cdab320` 保留不改写历史，也不作为后续直接推送的先例。

### 提交

- 格式 `<type>(<scope>): <summary>`，`scope` 可选，取受影响模块或领域（如 `painter`、`layout`、`view`、`ci`）。`<type>` 取值：`feat` 新功能、`fix` 修复、`refactor` 不改变行为的重构、`test` 测试、`docs` 文档、`chore` 工程杂务、`ci` CI、`revert` 回滚。
- `<summary>` 用英文、祈使句、小写开头、不超过 72 字符、结尾不加句号。正文用空行分隔，说明**为什么**与影响，可写中文或英文；关联 issue 用 `Closes #<编号>`。
- 破坏性变更在 type 后加 `!`（如 `feat(view)!: ...`），并在正文写 `BREAKING CHANGE:` 说明迁移方式。
- 每个提交只做一件事；提交前用 `git status` 与 `git diff --staged` 自查，不把无关重构或格式化混进功能提交。
- 提交前必须在仓库根与 `example/` 跑通「改动的完成标准」；不通过的改动留在工作区修复，不提交、不推送。
- 不提交构建产物、`.env`、密钥或凭据（`.gitignore` 已覆盖 `**/build/`、`example/build/`、`.dart_tool/`、`*.lock`）。怀疑泄露时立即告知维护者，不把敏感内容写进提交信息。
- 重写历史只允许在自己的未合并分支上 `rebase` 并用 `--force-with-lease`；`main` 永不 force push，已共享的历史用 `git revert` 或后续 PR 修正。

### Pull Request（变更请求）

- 每个分支都要开 PR 才能进入 `main`；PR 标题沿用提交标题格式，Squash 合并后它就是 `main` 上的提交标题。未完成时可开 Draft PR。
- PR 描述写清：改动内容与动机、关联 issue、验证方式（命令与结果）、风险与未覆盖部分。
- 合入条件：CI 全绿；diff 已自查且不含无关改动或敏感信息；维护者已评审并明确同意。
- 合入方式统一用 **Squash and merge**，保持 `main` 线性历史；合并后删除来源分支。
- 合并前若 `main` 已前进，先在来源分支 `rebase main`（或合并 `main`）解决冲突并复跑门禁。
- **AI 代理的边界**：代理可以切分支、提交、推送分支、开 PR、按评审反馈更新 PR，但不得自行批准或合并自己的 PR，也不得把改动直接推送到 `main`；必须等维护者在 PR 或对话中明确同意后才能合并。评审意见要逐条回应或修复后再请复评。

### 版本与发布

- 遵循语义化版本 `MAJOR.MINOR.PATCH`：`0.x` 阶段破坏性变更与新功能都升 `MINOR`，修复升 `PATCH`；`1.0.0` 之后按常规 SemVer。版本号以 `pubspec.yaml` 为准，两版 CHANGELOG 按 `Added / Changed / Fixed / Removed / Security` 分组同步更新。
- 发布用带注释的 tag `vX.Y.Z` 标记，只能从通过全部门禁的 `main` 提交打上，打上后不移动。当前版本 `0.3.0`，尚无 tag 或发布记录。
- 发版（改版本号、打 tag、推送 tag、发布 pub.dev）前必须先得到维护者确认。
