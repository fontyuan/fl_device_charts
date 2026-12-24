# AGENTS.md

`fl_device_charts` 是一个轻量、零第三方运行时依赖的 Flutter 图表包：ECharts 风格声明式 API，`CustomPainter` 纯 Canvas 绘制，支持折线 / 柱状 / 组合图、动画、`dataZoom`、图例图标与 Tooltip。功能范围与用法见 [README.md](README.md)；对外 API 以 [lib/fl_device_charts.dart](lib/fl_device_charts.dart) 的导出为准。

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

- 期望：两处 analyze 均为 `No issues found!`，测试全部通过（当前根目录 27 项、example 1 项，以实际输出为准）。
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
| `lib/src/render/chart_layout.dart` | `computeChartLayout` 统一计算绘图区、可见窗口索引、刻度与标签位置 |
| `lib/src/render/chart_painter.dart` | `ChartPainter` 按布局绘制网格、轴、系列、十字线；不处理手势 |
| `lib/src/render/legend_icon.dart` | 图例图形 widget 与 painter |
| `lib/src/widget/chart_view.dart` | `ChartView` 状态：手势命中、图例切换、Tooltip、dataZoom 滑块、动画控制器 |

行为不变量（涉及这些行为时保持约定，并同步更新文档与测试）：

- **零第三方运行时依赖**、纯 Canvas 绘制、无原生通道；`dependencies` 只有 Flutter SDK。
- **数据变化传新实例**：`_ChartViewState.didUpdateWidget` 用 `_sameSeriesData` 比对系列数据来启动过渡动画，原地修改旧 option 不会触发重绘动画。
- **跟随主题、RTL 与字体缩放**：颜色与文字取 `Theme`（`gridColor`、`axisLabelStyle` 等仅作覆盖）；painter 已接收 `TextScaler` 与 `TextDirection`，新增绘制要继续尊重它们，不硬编码白色 / 黑色。
- **dataZoom**：只遍历 `layout.firstIndex..lastIndex` 的可见类目，窗口外数据不参与计算与绘制（折线可为衔接多读至多 1 个相邻锚点，由 `clipRect` 裁剪）；仅支持平移，窗口宽度由 `start` / `end` 决定，Y 轴不随窗口重算；`start` / `end` 钳制到 0..1，`end <= start` 时回退为全量窗口。
- **高度**：`ChartView` 需要确定高度（默认 240，宽度默认撑满），内部已带 `RepaintBoundary`。
- **测试依赖的 Key**：`fl_device_charts_data_zoom_slider`、`fl_device_charts_legend_$i`、`fl_device_charts_tooltip`；改名或调整结构时同步更新 `test/chart_view_test.dart` 与 `example/test/widget_test.dart`。

## 代码与文档

- 静态规则以 [analysis_options.yaml](analysis_options.yaml) 为准（`flutter_lints` + `strict-casts`，另有包内导入、指令排序、`prefer_const_*` / `prefer_final_*`、`avoid_print` 等规则）。按规则写，不改规则。
- 注释与公开 dartdoc 用中文；新增或修改的公开类、字段、方法都要写 dartdoc，风格参照 `lib/src/model/chart_option.dart`。
- 用户可见的变化同步更新 [README.md](README.md) 对应章节（交互说明、配置速查、已知限制、导出 API 一览）与 [CHANGELOG.md](CHANGELOG.md)。README 的 API 一览可能滞后于 barrel，改公开 API 时以 barrel 为准并补齐。

## 测试落点

- 刻度、比例尺、数值格式化等纯算法 → `test/nice_ticks_test.dart`、`test/scale_test.dart`。
- 组件行为（渲染、动画、dataZoom、图例、Tooltip、空态、主题）→ `test/chart_view_test.dart`：用 `MaterialApp` + 固定 `SizedBox` 包裹 `ChartView`，通过 `find.byWidgetPredicate` 取 `painter is ChartPainter` 的 `CustomPaint` 断言，用 `tester.pumpAndSettle()` 推进动画。
- 示例冒烟 → `example/test/widget_test.dart`（渲染两张图、点图例、切换暗色主题）。
- 修 bug 先补能复现的失败测试；新功能在其归属层补测试。

## Git 与发布

- `main` 是唯一长期分支，改动小步直接提交到 `main`；一次提交只做一件事，信息格式 `<type>: <summary>`（`feat` / `fix` / `refactor` / `test` / `docs` / `chore` / `ci`），正文说明动机。
- 提交前用 `git status` 与 `git diff --staged` 复核。`.gitignore` 已覆盖 `**/build/`、`example/build/`、`.dart_tool/`、`*.lock`；不提交构建产物、`.env`、密钥或凭据。
- 当前版本 `0.1.0`，没有 tag 与发布记录。发版（改版本号、打 tag、推送、发布 pub.dev）前先得到维护者确认，并同步 `pubspec.yaml`、`CHANGELOG.md` 与 tag。
