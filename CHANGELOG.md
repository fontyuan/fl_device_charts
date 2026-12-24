# Changelog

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
