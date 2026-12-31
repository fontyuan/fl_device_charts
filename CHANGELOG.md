# Changelog

English | [简体中文](CHANGELOG.zh-CN.md)

## 0.3.0

### Added

- Stacked line and bar series via `SeriesOption.stack` (`String?`, default `null`; `null` / empty string does not stack): same-kind series sharing `xAxisIndex`, `yAxisIndex` and a non-empty `stack` id form a group in declaration order; line and bar series never stack together
  - Positive and negative values accumulate separately (ECharts `samesign`); `null` / non-finite points stay gaps and contribute 0 to later series
  - Stacked lines with `area: true` fill between their cumulative line and the previous same-sign cumulative line (first series down to 0), including smooth curves
  - Stacked bars share one bar slot per group on an X axis and use the minimum non-null `barWidth` among group members; only the outermost segment per category is rounded using its own `barRadius`
  - Y axis ranges use cumulative positive/negative totals across all categories for visible series (`dataZoom` does not rescale Y axes); Tooltip, data labels and `ChartLabelData.value` keep raw series values
- Stacked bar and stacked line + area demos in the example app
- Tooltip dismiss behavior: `TooltipDismissMode` (`tapOutside` / `alwaysShow`) and `TooltipOption.dismissMode`, default `TooltipDismissMode.tapOutside`
  - `tapOutside` wraps the Tooltip card in a `TapRegion`: tapping the card keeps the Tooltip; any pointer-down outside the card (plot margins, legend, slider, other widgets, app bar) hides it and clears the crosshair and highlights. Tapping another plot point closes the old Tooltip and opens a new one for that hit
  - `alwaysShow` keeps the Tooltip displayed until the next plot tap or `TooltipOption.show` becomes false; panning and slider interactions keep the active selection. The card still absorbs taps on itself in both modes
- `computeChartLayout(..., hiddenSeries: ...)`: optional set of hidden series indices (default empty); when the chart has a single Y axis it computes Y axis ticks and labels from visible series (dual-Y-axis charts keep ranges fixed from all bound series)
- Public `AxisTransition` (exported): encapsulates the Y-axis transition with `from` / `to` layouts, eased `progress`, `immediateAxisIndices`, `instantRangeChangeThreshold`, `isActive`, `currentLayout`, `hasDifferentYAxisRanges`, captured `visualFrom` layers, `hasCapturedVisual`, `visualLayers`, `captureVisualState()` and the public `AxisTickLayer` (labels, layout, opacity); shared by `ChartView` and `ChartPainter.axisTransition`

### Changed

- **Dual-axis selection is now single-axis per tap**: tapping a line point or bar activates only that series' X axis; tapping a blank plot area selects the X axis whose nearest category center is closest (ties pick the lower axis index). Only one axisPointer line, one set of axis highlights and one Tooltip group are produced; the other `activeIndices` slots remain `null`. Migration: previously tapping selected every X axis and emitted two Tooltip groups; now tap a series on the other axis to switch
- **Dual Y axes keep fixed ticks; single Y axis rescales adaptively on legend toggles**: with two Y axes, both ranges are always computed from all bound series, so hiding/showing series does not move ticks or gridlines (matching ECharts dual-axis behavior); series still fade/stretch normally. With one Y axis, hidden series are excluded, Canvas/Widget data labels follow the new layout, and only when every bound series is hidden does the axis fall back to the full range of all bound series (an axis with no bound series, or whose visible series contain no finite values, keeps `0..1`). Single-axis rescaling is adaptive:
  - **Auto value axes include zero by default**: `buildValueAxisTicks(..., includeZero = true)` and `computeChartLayout` now include the zero baseline for line-only and dual-Y axes as well (matching ECharts' default `scale: false`); positive charts no longer start at 50/80/100. Explicit `min` / `max` still override the respective side, and explicit bounds are not padded;
  - **Zero baseline is kept when a bar series is hidden**: an axis with any bar series bound (even hidden by the legend) still includes zero, so hiding a bar no longer moves the minimum to 100 in combo charts;
  - **Small range change (≤ 30%)**: Y range and series/label positions interpolate on a separate axis controller over **2× `legendAnimationDuration`** with **easeInOutCubic**, while old/new tick labels and gridlines crossfade through `ChartPainter.axisTransition` (`AxisTransition.from` / `to` / `progress`); transitional tick labels are clamped to the plot's vertical bounds so an entering minimum label (e.g. 100→50) fades in at the plot bottom rather than disappearing under the X-axis labels;
  - **Large range change (> 30%, e.g. 600→120)**: tick labels and gridlines switch immediately to their final positions (`AxisTransition.immediateAxisIndices` / `AxisTransition.to`) with no sliding or ghost overlap; series and data labels still glide smoothly to the new scale over 2× `legendAnimationDuration`;
  - Legend visibility still fades over `legendAnimationDuration` with easeOutCubic; `Duration.zero` applies changes immediately
- **`BarSeriesOption.barRadius` default changed from `4` to `0`**: bars are square-cornered by default. Migration: set `barRadius` explicitly (for example `barRadius: 4`) to restore rounded positive tops / negative bottoms
- **`LegendOption.iconShape` is now nullable and defaults to `null`**: legend icons follow the line series' `symbolShape` by default (bars and unset symbols use `circle`); explicit `LegendOption.iconShape` or `SeriesOption.legendIconShape` still override it. Migration: pass `iconShape: LegendIconShape.circle` (or a per-series override) to force the previous circular legend
- **Auto headroom and stable tick selection**: when `min` / `max` are omitted and data lands exactly on an auto tick bound, that side is extended by one tick interval so line symbols, data labels and bars are not cut off at the plot edge; this now also applies to combo/bar axes that include zero (data up to 200 yields ticks `0..250`), while the zero-inclusive positive floor stays at `0`. The tick step is chosen from `{1, 2, 5, 10} × 10^n` so the tick count stays closest to `splitNumber + 1` (ties keep the smaller step), preventing label density from doubling or odd steps like 25/75/125 after hiding a series. Explicit bounds are not padded
- Example descriptions updated for single-axis Tooltip, legend-driven Y rescaling, square bar corners, symbol-following legends and Tooltip dismissal

### Fixed

- Stacked pointer hit-testing now uses the cumulative geometry at the current animation progress and visibility, so tapping a stacked bar segment or stacked line point on dual X axes selects the correct axis and Tooltip group
- Stacked group members with different explicit `barWidth` values now share the minimum non-null width, keeping segments, hit areas and data-label anchors aligned in one slot
- Stacked animation channels and outermost-corner flags now follow the sign of the current animated contribution; a series targeting 0 keeps its previous `fromData` sign chain so negative/positive stacks no longer jump at the final frame (`10 → -10` values round the correct outer end)
- Stacked outer-corner flags now ignore later group members whose visibility factor is at or below the drawing threshold (`labelVisibilityEpsilon`), so rounded ends no longer flicker as a series finishes fading in or out through the cutoff
- Stacked legend hide/show no longer makes upper lines shoot outside the plot: charts containing stacked series synchronize the visibility animation (2× `legendAnimationDuration`, `easeInOutCubic`) with the Y-axis range transition, so stacked geometry and axis range interpolate on the same curve
- Rapid consecutive legend toggles no longer make the Y-axis transition jump: a new transition starts from the currently rendered interpolated layout and captures the currently visible tick/grid layers (including immediate-switch ticks pinned at target positions and the crossfade opacities), fading those layers out from their current positions while the new target fades in
- Tapping the Tooltip card in `TooltipDismissMode.alwaysShow` no longer passes through to the chart and selects another data point; the card absorbs taps in both dismiss modes
- Single-Y-axis fallback to all bound series now happens only when every bound series is hidden; a visible series with no finite values keeps the empty axis range `0..1` instead of borrowing hidden series data
- Axis pointer highlight points now use the line series' `symbolShape` (circle / square / triangle / diamond) and scale with `symbolSize` instead of always drawing circles
- On single-Y-axis charts, Y axis tick labels/ranges and series data-label positions now update when a legend series is hidden or restored; dual-Y-axis charts intentionally keep ticks fixed

### Removed

None

### Security

None

## 0.2.0

### Added

- Dual Y axes and dual X axes: `XAxisPosition` (`bottom` / `top`), `YAxisPosition` (`left` / `right`), `SplitLineOption` (`show = true`), top-level `validateChartOption(ChartOption)` validator
- Public layout objects: `XAxisLayout` (one X axis layout with `xOf` / `indexAtX` etc.), `YAxisLayout` (one Y axis layout with `yOf`)
- `ChartTooltipGroup` (`xAxisIndex` / `index` / `category` / `items`) as the element type of `ChartTooltipData.groups`
- New optional axis fields: `CategoryAxisOption.position`, `ValueAxisOption.position`, `ValueAxisOption.splitLine` (defaults to `SplitLineOption()`, value Y axes only)
- New optional series fields: `SeriesOption.xAxisIndex`, `SeriesOption.yAxisIndex` (default `0`)
- Data labels: `LabelOption` (`show` defaults to `false`, `position`, `formatter`, `builder`, `hideOverlap`, `color`, `fontSize`, `fontWeight`), `LabelPosition` (`auto` / `top` / `inside` / `bottom` / `left` / `right`), `ChartLabelData`, `ChartLabelFormatter`, `ChartLabelBuilder`; `SeriesOption.label` is off by default
  - Canvas plain-text labels: default text is the raw value string, customizable with `formatter`; six positions, edge shifting and `hideOverlap` (off by default; greedy priority `zIndex` descending → declaration index descending → data index descending)
  - Widget labels: `builder` takes priority over `formatter` and may return any custom Widget such as text + icon; positioned by actual laid-out size, clipped to the plot, and pointer-transparent
- Line point shapes: `LineSeriesOption.symbolShape` (`circle` / `square` / `triangle` / `diamond`; `null` always means circle and never follows legend shapes)
- Series layering: `SeriesOption.zIndex` (default `0`; larger draws later and on top; affects painting order only)
- Example app gains dual-axis, data-label, point-shape and layering demos; bilingual English / Chinese README and changelog

### Changed

The following are breaking changes and their migrations:

- **`ChartOption.xAxis`, `ChartOption.yAxis`**: removed in favor of `required List<CategoryAxisOption> xAxes` and `List<ValueAxisOption> yAxes` (1–2 axes each; invalid input throws `ArgumentError`). Migration: `xAxis: CategoryAxisOption(...)` → `xAxes: const [CategoryAxisOption(...)]`; `yAxis: ValueAxisOption(...)` → `yAxes: const [ValueAxisOption(...)]` (the default is already one `ValueAxisOption()`, so it may be omitted). Series bind axes with `xAxisIndex` / `yAxisIndex`; axes choose sides with `position` (index 0 defaults to bottom / left, index 1 to top / right)
- **`ChartTooltipData`**: removed `index`, `category`, `items` in favor of `required List<ChartTooltipGroup> groups` (ascending `xAxisIndex`; each group contains only visible series whose `series.xAxisIndex` equals that axis). Migration: in a custom `TooltipOption.builder`, replace `data.category` / `data.items` with `data.groups.single.category` / `data.groups.single.items` for one axis, or iterate `data.groups` with two axes
- **`ChartLayout`, `computeChartLayout`**: public structure restructured; the old constructor and `ticks`, `yLabels`, `xLabels`, `totalCount`, `firstIndex`, `lastIndex`, `bandStep`, `windowStart`, `windowSpan`, `visibleCount`, `isVisible`, `xOfIndex(int index)`, `yForValue(double value)` and `indexAtX(double dx)` are removed; added `List<XAxisLayout> xAxes`, `List<YAxisLayout> yAxes` and forwarding methods `xOf(xAxisIndex, dataIndex)`, `indexAtX(xAxisIndex, dx)`, `yOf(yAxisIndex, value)`. Migration: `xOfIndex(i)` → `xOf(xAxisIndex, i)` (or `layout.xAxes[xAxisIndex].xOf(i)`); `yForValue(v)` → `yOf(yAxisIndex, v)` (or `layout.yAxes[yAxisIndex].yOf(v)`); **`indexAtX(dx)` → `indexAtX(xAxisIndex, dx)` (or `layout.xAxes[xAxisIndex].indexAtX(dx)`)**; `totalCount` / `firstIndex` / `lastIndex` / `bandStep` / `windowStart` / `windowSpan` / `visibleCount` / `isVisible` → the same fields or methods on `layout.xAxes[xAxisIndex]`; `ticks` / `yLabels` → `layout.yAxes[yAxisIndex].ticks` / `labels`; `xLabels` → `layout.xAxes[xAxisIndex].labels`. `computeChartLayout` keeps the same parameters but its returned structure is breaking
- **`ChartPainter` (`activeIndex` → `activeIndices`)**: removed the `int? activeIndex` field and constructor parameter in favor of `List<int?> activeIndices = const <int?>[]` (one active category index per X axis, ordered by `xAxisIndex`). Migration: `activeIndex: i` → `activeIndices: [i]` (fill one slot per axis)
- **`ChartPainter` (new required parameter)**: added `required TextStyle dataLabelBaseStyle`, the base text style for data labels (`ChartView` passes the theme's `textTheme.labelSmall` fallback itself); callers constructing `ChartPainter` directly must pass it
- Behavior changes: `computeChartLayout` validates the configuration on entry, then normalizes the zoom window (NaN / ±Infinity fall back first, then clamping, then reversed / equal windows fall back); `ChartView` calls `validateChartOption` before its empty-state check; turning `tooltip.show` off clears all per-axis active indices and re-enabling does not restore the old selection; with two X axes crosshairs and Tooltip groups are produced per axis

### Fixed

None

### Removed

None (legacy fields and members removed by the migrations above are listed with their replacements under Changed and are not duplicated here)

### Security

None

## 0.1.0

First usable release.

### Charts and data

- Line, bar and combination charts (pure Flutter `CustomPainter`, no third-party dependencies)
- Multiple series, smooth curves (Catmull-Rom), area fill, symbol visibility toggle, `null` line breaks
- Bars automatically include the zero baseline, group by series, rounded top for positive values / rounded bottom for negative values
- Y axis automatic nice ticks (`{1, 2, 2.5, 5, 10} × 10^n`), `min` / `max` / `splitNumber`, custom `formatter`
- Default number formatting `formatAxisNumber`: `1.25万` / `1.23亿` / thousands separators
- Automatic category X label thinning based on band width

### Animation

- Entry animation: all series values grow from 0
- Data-change animation: point-by-point interpolation from old to new values (`easeOutCubic`)
- Legend animation: bars stretch from the baseline + series fade in / out
- Configurable `animationDuration` / `legendAnimationDuration`; set `Duration.zero` to disable

### dataZoom

- Horizontal panning window: drag the plot or the bottom slider; tap the slider track to jump the window center
- Only data inside the visible window is drawn (data outside is neither computed nor drawn)
- Slider styling: `height`, `trackHeight`, `trackRadius`, `trackColor`, `windowRadius`, `selectedColor`, `borderColor`, `borderWidth`, `padding`
- `sliderBuilder` for a fully custom slider

### Legend and Tooltip

- Legend icons: `circle` / `square` / `triangle` / `diamond`, with custom `legendIconBuilder`; configurable globally and per series
- Tooltip: built-in card + crosshair highlight; `TooltipOption.builder` can fully customize content from hit data
- Tap / horizontal drag / long-press drag all trigger the crosshair Tooltip

### Other

- Follows `Theme` (axis text, grid, Tooltip, slider, crosshair); supports dark mode, RTL and system text scaling
- Empty-state placeholder (customizable via `emptyBuilder`)
- Runnable `example/` app plus 27 unit / widget tests
