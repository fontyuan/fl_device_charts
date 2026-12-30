# fl_device_charts

English | [简体中文](README.zh-CN.md)

<img src="https://img.shields.io/badge/license-MIT-blue.svg" alt="license" /> <img src="https://img.shields.io/badge/Flutter-%3E%3D3.27-02569B?logo=flutter" alt="flutter" /> <img src="https://img.shields.io/badge/version-0.3.0-5470C6" alt="version" />

A lightweight, dependency-free chart package for Flutter with an ECharts-like declarative API, drawn purely on a `CustomPainter` Canvas.

<p align="center">
  <img src="doc/images/overview.png" width="360" alt="fl_device_charts light example" />
  &nbsp;&nbsp;
  <img src="doc/images/overview_dark.png" width="360" alt="fl_device_charts dark example" />
</p>

**What's new in 0.3.0:**

- Line, bar and combination charts
- **Dual Y axes (left / right) and dual X axes (bottom / top)**: every Y axis has its own ticks, range and `splitLine`; every X axis can have its own categories and band width; series bind to axes through `xAxisIndex` / `yAxisIndex`; a tap selects a single X axis, so only one axisPointer and one Tooltip group appear; dual Y axes keep their tick ranges fixed when legend toggles series (ECharts style), while a single Y axis rescales from its visible series
- **Data labels** for lines and bars, off by default; default text is the raw value string, with series-level `formatter` (plain text) and `builder` (custom Widget such as text + icon); positions, styles and `hideOverlap` are configurable
- **Line point shapes via `symbolShape`**: circle / square / triangle / diamond; defaults to circle; the legend and axisPointer highlight follow the series symbol by default, while `legendIconShape` / `LegendOption.iconShape` explicitly override the legend
- **Series layering via `zIndex`**: higher values draw later and sit on top; only painting order changes — legend / Tooltip order and bar slots stay untouched
- **Bar corners default to square** (`BarSeriesOption.barRadius = 0`); set `barRadius` to round positive tops / negative bottoms
- **Tooltip dismiss behavior**: `TooltipOption.dismissMode` — `TooltipDismissMode.tapOutside` (default) hides the Tooltip and its crosshair/highlight when tapping anywhere outside the card; `TooltipDismissMode.alwaysShow` keeps it shown
- Entry animation, data-change transition and legend visibility animation
- `dataZoom`: pan a horizontal window by dragging the plot or the bottom slider; data outside the window is not drawn; slider styling is configurable or fully custom; all X axes share the same window ratio
- Legend: built-in circle / square / triangle / diamond plus a custom icon builder; line series follow their `symbolShape` by default, overridable globally or per series
- Tooltip and crosshair: built-in card plus a custom content builder; one X axis is active per tap, and its group contains only the series bound to that axis; tap-outside dismiss by default
- Automatic "nice ticks", number formatting (`万` / `亿` / thousands separators), automatic X label thinning, theme awareness, RTL and system text scaling
- **Large data support**: `LineSeriesOption.sampling` (`LineSampling.auto` by default, with `none` / `auto` / `lttb` / `average` / `min` / `max` / `minMax`), high-density auto-skipping of symbols/data labels, batched bar drawing (one `drawRawPoints` for square/thin bars, one `Path` for rounded bars) and sampled/cached X label measurement
- Runs on Android / iOS / Web / Windows / macOS / Linux (pure Dart painting, no native channels)

---

## Requirements

| Item | Requirement |
|---|---|
| Flutter | `>= 3.27.0` (uses `Color.withValues`, `Color.a`) |
| Dart SDK | `>= 3.1.0 < 4.0.0` |
| Third-party dependencies | None (Flutter SDK only) |
| CI-verified version | Flutter `3.38.2` (pinned in `.github/workflows/ci.yml`) |

---

## Installation

### Option 1: Git dependency (recommended)

```yaml
dependencies:
  fl_device_charts:
    git:
      url: https://github.com/fontyuan/fl_device_charts.git
      ref: main # a tag or commit also works, e.g. v0.3.0
```

### Option 2: Local path dependency (parallel development on one machine)

Keep `fl_device_charts` next to your app project:

```text
workspace/
├── fl_device_charts/        # this repository
└── my_app/                  # your app
```

```yaml
dependencies:
  fl_device_charts:
    path: ../fl_device_charts
```

### Option 3: Copy the package directory

Copy the repository into your app (e.g. `third_party/fl_device_charts/`) and use `path` as in option 2.

Then run `flutter pub get`. If your local mirror requires authentication, try `flutter pub get --offline`.

### Migrating from 0.1.0

0.2.0 contains breaking API changes. See the 0.2.0 section of [CHANGELOG.md](CHANGELOG.md) for the complete list and replacements; the main changes are:

- `ChartOption(xAxis: …, yAxis: …)` → `ChartOption(xAxes: [CategoryAxisOption(…)], yAxes: [ValueAxisOption(…)])`
- Custom Tooltip: `data.category` / `data.items` → `data.groups` (`data.groups.single` for a single axis)
- Code reading `ChartLayout` / `ChartPainter` directly: use `layout.xAxes[i]` / `layout.yAxes[i]` and `activeIndices`, and pass `dataLabelBaseStyle` to `ChartPainter`

---

## Quick Start

```dart
import 'package:fl_device_charts/fl_device_charts.dart';
import 'package:flutter/material.dart';

class SalesChart extends StatelessWidget {
  const SalesChart({super.key});

  @override
  Widget build(BuildContext context) {
    return ChartView(
      height: 280, // a bounded height is required
      option: ChartOption(
        xAxes: const [CategoryAxisOption(data: ['Jan', 'Feb', 'Mar', 'Apr'])],
        yAxes: const [ValueAxisOption(name: 'Sales (10k)')],
        series: [
          const LineSeriesOption(name: 'This year', data: [120, 132, 101, 134], smooth: true, area: true),
          const BarSeriesOption(name: 'Target', data: [100, 110, 120, 130]),
        ],
      ),
    );
  }
}
```

Three rules of thumb:

1. **`ChartView` needs a bounded height** (`height` defaults to 240). Do not place it directly in a vertically unbounded container (for example a `ListView` child without a height).
2. **Pass a new `ChartOption` instance when data/configuration changes.** Changing data plays the transition animation; identical data does not replay it.
3. Width fills the parent by default; pass `width` for a fixed width. Axis counts (`xAxes` / `yAxes`: 1–2 each), position conflicts and series axis indices are validated during build and throw `ArgumentError` when invalid — even when the chart has no data.

---

## Interaction

| Gesture / action | Behavior |
|---|---|
| Tap a line point or bar, long-press drag | Activates only the tapped series' X axis: one axisPointer line, highlight symbols on that axis' line series, and one Tooltip group containing only series bound to that axis. Hit testing follows painting order (highest `zIndex` first); hidden series are skipped |
| Tap a blank plot area (no series hit) | Selects the X axis whose nearest category center is closest to the tap (ties pick the lower axis index); still only one axisPointer, highlight and Tooltip group |
| Horizontal drag on the plot | Without a pannable dataZoom: move the crosshair; with one (`dataZoom != null` and `end - start < 1`): pan the window of all X axes |
| Horizontal drag on the bottom slider | Pan the window (drag right to see later data) |
| Tap the slider track | Jump the window center to the tapped position |
| Tap a legend item | Toggle that series (with animation); hidden series are excluded from Tooltips and data labels. With one Y axis, its range is recomputed from visible series; with two Y axes both axes keep their ticks fixed. Legend order always follows declaration order |
| Tap inside the Tooltip card | Keeps the Tooltip and current selection (the card absorbs the tap) |
| Tap outside the Tooltip card | With the default `TooltipDismissMode.tapOutside`, hides the Tooltip and clears the crosshair/highlight — this includes plot margins, legend items, slider, other cards and app bars. Tapping another plot point replaces the selection with a new Tooltip. With `TooltipDismissMode.alwaysShow`, outside taps keep the Tooltip |

Notes:

- `dataZoom.showSlider = false` only hides the slider; you can still **drag the plot** to pan.
- With two X axes, both category axes remain independent in width/position, but a tap activates **only one** X axis: the axis of the series you tapped, or the axis with the nearest category center when no series is hit. The Tooltip card therefore normally contains a single group (the active axis's category and matching series rows). Tapping the other axis's series switches both the axisPointer and the Tooltip to that axis.
- When a series is hidden or restored through the legend on a single Y axis, the axis range is recomputed from the remaining visible series with the adaptive transition described under [Animation notes](#chartview) (Canvas/Widget data labels follow the new layout). If every series bound to that axis is hidden, that axis falls back to the full range of all its bound series; an axis with no bound series, or whose visible series contain no finite values, keeps `0..1`. With two Y axes, both axes keep the ticks computed from all their bound series (matching ECharts), and legend toggles only affect series visibility.
- When `tooltip.show = false` gestures stop responding; re-enabling does not restore the previous selection.

---

## Configuration Reference

### ChartOption (top level)

| Field | Type | Default | Description |
|---|---|---|---|
| `xAxes` | `List<CategoryAxisOption>` | required | 1–2 category X axes (index 0 defaults to bottom, index 1 to top) |
| `series` | `List<SeriesOption>` | required | Series list; painting order is `zIndex` ascending, then declaration order (later declared wins on ties) |
| `yAxes` | `List<ValueAxisOption>` | one default axis | 1–2 value Y axes (index 0 defaults to left, index 1 to right) |
| `legend` | `LegendOption` | defaults | Legend |
| `tooltip` | `TooltipOption` | defaults | Tooltip and crosshair |
| `dataZoom` | `DataZoomOption?` | `null` | Horizontal pan window; null shows all categories and disables panning |
| `padding` | `EdgeInsets` | `(8, 8, 12, 6)` | Outer padding |
| `gridColor` | `Color?` | theme `outlineVariant` | Grid line color |
| `axisLabelStyle` | `TextStyle?` | theme `labelSmall` + `onSurfaceVariant` | Axis text style (merged over the theme style) |
| `colorOf(int index)` | `Color` | — | Color of series `index`: its own `color` if set, otherwise the default palette |

The exported top-level `validateChartOption(ChartOption option)` can be called directly: it checks that axis counts are 1–2, that resolved axis positions do not conflict, and that series `xAxisIndex` / `yAxisIndex` are in range, throwing `ArgumentError` otherwise. `ChartView` calls it before its empty-state check; `computeChartLayout` also calls it on entry.

### CategoryAxisOption / ValueAxisOption

```dart
const CategoryAxisOption(
  data: ['Jan', 'Feb', 'Mar'],
  position: XAxisPosition.bottom, // optional; index 0 defaults to bottom, index 1 to the opposite top side
);

const ValueAxisOption(
  name: 'Sales (10k)', // drawn above the plot (left axis left-aligned, right axis right-aligned)
  min: 0,              // omitted: rounded from data
  max: 300,            // omitted: rounded outward from data
  splitNumber: 5,      // desired tick segments (nice ticks may adjust slightly)
  formatter: null,     // defaults to formatAxisNumber; also used as reference formatting for Tooltip and labels
  position: YAxisPosition.left, // optional; index 0 defaults to left, index 1 to right
  splitLine: SplitLineOption(show: true), // horizontal grid lines; value Y axes only
);
```

Axis rules:

- `xAxes` and `yAxes` must each contain 1 or 2 axes; if both resolve to the same side (for example both explicitly `bottom`) an `ArgumentError` is thrown.
- When `position` is omitted, index 0 is `bottom` for X / `left` for Y, and index 1 takes the opposite side of the resolved index-0 position.
- Each Y axis computes ticks and range from the series bound to it (`yAxisIndex`). **Auto value ranges include the zero baseline by default** (like ECharts' default `scale: false`): positive line and bar data start at `0` instead of 50/80/100; explicit `min` / `max` still override that side. **With one Y axis**, visible series determine the non-zero extent, so ticks/labels rescale on legend toggles; if every bound series is hidden, the axis falls back to the full range of all bound series instead of `0..1` (an axis with no bound series keeps `0..1`). Hiding a bar/line series never drops a zero-inclusive positive axis to a non-zero minimum. **With two Y axes**, both axes always use all their bound series regardless of legend visibility, so ticks/ranges stay fixed while series fade. The two Y axes are not forced to align ticks.
- **Auto headroom**: whenever an auto bound (`min` / `max` omitted) lands exactly on a data extremum, that side is extended outward by one tick interval so the highest/lowest line, symbols, data labels and bars are not cut off at the plot edge. This also applies to zero-inclusive axes (e.g. data up to 200 gets ticks `0..250`, keeping the peak symbol inside the plot). The zero-inclusive positive floor stays at `0` (it is never extended below zero). Explicit `min` / `max` bounds are not padded.
- Every value Y axis draws its own `splitLine` by default and can opt out with `SplitLineOption(show: false)`. Category X axes have no `splitLine` and draw no vertical grid lines.
- Every X axis has its own `data` and band width; all X axes share the same `dataZoom` ratio, converted to each axis's category count. An X axis with empty `data` is valid and draws no points, bars, labels or highlights.

`formatAxisNumber` rules: `|v| >= 1e8` → `1.23亿`; `>= 1e4` → `1.25万`; otherwise thousands separators with up to 4 decimals and trailing zeros trimmed (e.g. `1,200`, `12.5`). Tick intervals use `{1, 2, 5, 10} × 10^n`; among candidates the step whose tick count is closest to `splitNumber + 1` wins (ties keep the smaller step), so hiding/restoring a series neither doubles label density nor introduces steps such as 25/75/125.

### Series

`SeriesOption` is a sealed base class with two implementations: `LineSeriesOption` and `BarSeriesOption`.

| Common field | Type | Default | Description |
|---|---|---|---|
| `name` | `String` | required | Legend and Tooltip name |
| `data` | `List<num?>` | required | `null` / non-finite values are treated as gaps |
| `color` | `Color?` | palette | Series color |
| `legendIconShape` | `LegendIconShape?` | global legend shape | Per-series legend icon shape override |
| `legendIconBuilder` | `ChartLegendIconBuilder?` | global legend builder | Per-series custom legend icon override |
| `xAxisIndex` | `int` | `0` | Index of the bound X axis in `xAxes` |
| `yAxisIndex` | `int` | `0` | Index of the bound Y axis in `yAxes` |
| `zIndex` | `int` | `0` | Series painting layer; larger draws on top; ties use declaration order |
| `label` | `LabelOption` | off | Data label configuration (see below) |

```dart
const LineSeriesOption(
  name: 'This year',
  data: [120, 132, 101, 134],
  xAxisIndex: 0,
  yAxisIndex: 0,
  lineWidth: 2,
  smooth: true,      // Catmull-Rom smooth curves
  showSymbol: true,  // draw data points
  symbolSize: 6,
  symbolShape: LegendIconShape.diamond, // point shape; null means circle; legend follows this unless overridden
  area: false,       // area fill (14% opacity)
  sampling: LineSampling.auto, // large-data downsampling; auto/none/lttb/average/min/max/minMax
  zIndex: 0,
);

const BarSeriesOption(
  name: 'Target',
  data: [100, 110, 120, 130],
  xAxisIndex: 0,
  yAxisIndex: 0,
  barWidth: null,    // defaults to bound X axis band width and the bar series count on that axis
  barRadius: 0,      // default 0 (square corners); set e.g. 4 for rounded positive tops / negative bottoms
  zIndex: 0,
);
```

Data and drawing rules:

- A series data index must be smaller than both `series.data.length` and the bound X axis category count; extra data is ignored and missing positions are treated as empty.
- Lines break at `null` / non-finite values; a segment with a single valid point draws no line (`showSymbol: true` draws the point; with `showSymbol: false` a fallback dot of radius `lineWidth` is kept and is unaffected by `symbolShape`).
- Line points are circles by default (`symbolShape: null`); setting `symbolShape` changes both the points and — unless overridden — the legend icon and the axisPointer highlight shape. Legend icon precedence is `SeriesOption.legendIconBuilder` → `LegendOption.iconBuilder` (custom icon builders) and `SeriesOption.legendIconShape` → `LegendOption.iconShape` → line `symbolShape` → circle (for bars and other series without a symbol).
- Bar slots are grouped **per X axis**: all bar series with the same `xAxisIndex` (whether bound to the left or right Y axis) sit side by side in declaration order; different X axes compute their own slots. Slots and widths never change when a series is hidden or when `zIndex` changes.
- Auto Y axis ranges include the zero baseline by default for both line and bar series (unless an explicit `min` / `max` replaces that side).
- Bars have square corners by default (`barRadius` defaults to `0`); set `barRadius` on the series to round positive bar tops and negative bar bottoms.
- Multiple series take colors from `kDefaultSeriesColors` (ECharts nine-color palette).
- `zIndex` only affects series painting layers (a series' area, line, symbols and Canvas text labels are painted together as one layer). It does not affect legend or Tooltip order, bar slots or widths, and does not order axes, grid lines or the crosshair.

### Large data

- **Line sampling (`LineSeriesOption.sampling = LineSampling.auto`)**: only the current `dataZoom` visible window is considered. With `auto`, when the visible finite raw point count exceeds `2 × plotRect.width` (logical pixels), points are grouped into 1-logical-pixel buckets by X and each bucket keeps its first, minimum, maximum and last point in original index order (deduplicated, at most 4 points per bucket), so a 360 px-wide mobile plot draws about 1440 points instead of 100k while preserving peaks, valleys and segment ends. Zooming/panning into a sparse window (≤ `2 × plotRect.width`) returns to raw exact points.
- **Explicit line algorithms**: `LineSampling.lttb` (Largest-Triangle-Three-Buckets, target about `2 × plotRect.width` points), `average` / `min` / `max` (one point per logical-pixel bucket using the mean / minimum / maximum), `minMax` (forced min-max envelope), and `none` (exact raw drawing).
- **Gaps and indices**: sampling works after `null` / non-finite gaps are split into separate segments and never connects across a gap; sampled output keeps original data indices, so Tooltip, axisPointer highlights and tap hit-testing still use the original data and indices. During value animations sampling uses the current animated values.
- **High-density auto skip (always on)**: for a line series, when visible finite raw points exceed `2 × plotRect.width`, its symbols and data labels are automatically skipped (`formatter` and `builder` are not called), even with `sampling: none`; for a bar series, when the average category band width is below 2 logical pixels (visible categories > `plotRect.width / 2`), its data labels are skipped. Both restore automatically when the window becomes sparse (for example after zooming in or narrowing `dataZoom`).
- **Bars stay exact**: categories are never merged or aggregated. Bars with square corners (including every bar narrower than 2 logical pixels, which automatically drops rounded corners) are batched into a single `canvas.drawRawPoints` call per series (vertical lines with `strokeWidth = bar width` and butt caps, exactly equivalent to filled rectangles); bars that keep a positive `barRadius` (width ≥ 2 px) are batched into one `Path` per series and drawn with one `canvas.drawPath`. This avoids both per-bar `drawRRect` calls and the extreme rasterization cost of a 10,000-subpath `Path`. Only visible categories are traversed.
- **Extreme-density note**: when thousands of bar categories are squeezed into a few hundred logical pixels, each bar becomes far narrower than one pixel; antialiased rasterization then shows fine vertical stripes / moiré even though every category is drawn with its exact value. This is a sub-pixel rendering artifact, not a data error — use `dataZoom` to inspect a narrower window (the example shows a 100-category window with a slider/pan).
- **Layout hot paths**: when an X axis shows more than 64 categories, label thinning estimates the interval from 24 evenly spaced samples, then measures and caches only the labels actually drawn (avoiding a `TextPainter` measurement for every visible category on every frame); text measurement results are cached with a bounded cache. Series data passed by identical list references skips the per-point equality scan. `ChartView` reuses the target `ChartLayout` when only the active pointer/selection changes (same option, size, style, zoom and hidden set), and `ChartPainter` caches line sampling geometry and line/area `Path`s per option/layout/animation progress, so pointer dragging over a 100k-point line does not resample or rebuild the line each frame.
- **Interaction unchanged**: Tooltip, tap selection, crosshair and dataZoom always operate on original category indices, never on sampled points.

### Data labels (LabelOption)

| Field | Type | Default | Description |
|---|---|---|---|
| `show` | `bool` | `false` | Show labels |
| `position` | `LabelPosition` | `auto` | `auto` / `top` / `inside` / `bottom` / `left` / `right` |
| `formatter` | `String Function(ChartLabelData)?` | `null` | Returns plain single-line text; an empty string skips that label |
| `builder` | `Widget Function(BuildContext, ChartLabelData)?` | `null` | Returns any Widget (e.g. text + icon); takes priority over `formatter` |
| `hideOverlap` | `bool` | `false` | Canvas plain-text labels only: hide lower-priority labels that overlap (Widget labels never participate) |
| `color` | `Color?` | series color | Plain-text label color |
| `fontSize` | `double?` | base size | Plain-text label font size (base is theme `labelSmall`, fallback `TextStyle(fontSize: 11, height: 1.2)`) |
| `fontWeight` | `FontWeight?` | base weight | Plain-text label font weight |

`ChartLabelData` fields: `seriesIndex`, `dataIndex`, `series` (original series config), `seriesName`, `value` (the final target value, even during animation), `defaultText` (`value.toString()`), `category` (text of the bound X axis at this index), `xAxisIndex`, `yAxisIndex`, `color` (final series color).

```dart
LineSeriesOption(
  name: 'Sales',
  data: const [120, 132, 101],
  label: LabelOption(
    show: true,
    position: LabelPosition.top,
    formatter: (ChartLabelData data) => '${data.value}k',
    hideOverlap: true,
  ),
)

BarSeriesOption(
  name: 'Orders',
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

Label behavior:

- The default text is the **raw value string** (`value.toString()`, so `12000` shows as `12000`), not the axis-formatted `1.2万`; use `formatter` for other formats.
- `auto` position: lines place labels above the point; bars place positive values above the bar top, negative values below the bar bottom, and zero values above the zero baseline. Every position is shifted inside the plot edges when needed and finally clipped to the plot. The gap between anchor and label is fixed at 2 logical pixels.
- Only points whose index is within both the series data and bound X axis, whose value is finite non-null, and that fall in the current visible window of that X axis get labels. When a series is hidden by the legend (visibility factor ≤ 0.001) neither `formatter` nor `builder` is called and nothing is drawn.
- `showSymbol: false` does not affect label visibility; zero-value bar items draw no bar body but still show `"0"` above the zero baseline when labels are enabled.
- During entry / data-change / visibility animations `ChartLabelData.value` is always the final target value while label positions follow the animated geometry.
- **Widget label limits**: they are rendered by a Flutter Widget overlay above all Canvas content, so they are never covered by higher-`zIndex` Canvas shapes or text; they do not participate in `hideOverlap`, are not interactive (tap / drag / long-press pass through) and call `builder` once per visible label item per build or animation tick (builders must be idempotent). They are always clipped to the plot and positioned inside `plotRect` using their actual laid-out size. The Widget label layer sits below the Tooltip layer.
- With `hideOverlap` enabled, Canvas text labels that enabled it are kept greedily "topmost first" (`zIndex` descending → declaration index descending → data index descending): a label whose rect has positive-area overlap with already kept labels is hidden. Labels that did not enable `hideOverlap` are always kept and are not obstacles in this check.

### LegendOption

| Field | Type | Default | Description |
|---|---|---|---|
| `show` | `bool` | `true` | Show the legend |
| `spacing` | `double` | `16` | Horizontal spacing between items |
| `iconShape` | `LegendIconShape?` | `null` (follows series) | `circle` / `square` / `triangle` / `diamond`; `null` means line series follow their `symbolShape` and bars use `circle` |
| `iconSize` | `double` | `10` | Icon side length |
| `iconBuilder` | `ChartLegendIconBuilder?` | `null` | Custom legend icon, takes priority over `iconShape`; not reused for data points |

```dart
LegendOption(
  iconShape: LegendIconShape.triangle,
  iconSize: 12,
  // fully custom (highest priority)
  iconBuilder: (Color color, double size) =>
      Icon(Icons.bar_chart_rounded, size: size, color: color),
);
```

Shape precedence for an item: `SeriesOption.legendIconShape` → `LegendOption.iconShape` → `LineSeriesOption.symbolShape` (for lines) → `circle`. Custom icon builders take priority over shapes (`SeriesOption.legendIconBuilder` → `LegendOption.iconBuilder`). Hidden series use a muted color for icon and text. Passing an explicit `iconShape` or per-series `legendIconShape` still lets you force e.g. a circle legend for a square-symbol series.

### TooltipOption

| Field | Type | Default | Description |
|---|---|---|---|
| `show` | `bool` | `true` | When off, taps/drags no longer trigger crosshair or Tooltip; re-enabling does not restore the previous selection |
| `builder` | `Widget Function(BuildContext, ChartTooltipData)?` | `null` | Custom Tooltip content; null uses the built-in card |
| `dismissMode` | `TooltipDismissMode` | `tapOutside` | `tapOutside`: any tap outside the Tooltip card hides it and clears the crosshair/highlights. `alwaysShow`: the Tooltip persists until the next plot tap or `show: false` |

`ChartTooltipData`:

- `groups`: `List<ChartTooltipGroup>`, ordered by `xAxisIndex` ascending; only X axes with an active selection and at least one visible data item are present. A tap activates only one X axis, so this normally contains a single group.
- `ChartTooltipGroup`: `xAxisIndex`, `index` (hit category index on that axis), `category` (that axis's category text), `items` (`List<ChartTooltipItem>` containing only series whose `xAxisIndex` equals this axis, not hidden by the legend, and with a finite non-null value at `index`, in declaration order).
- `ChartTooltipItem`: `seriesIndex`, `series` (original `SeriesOption`), `name`, `value` (raw `num`), `color`, `formattedValue` (formatted with the bound Y axis's `formatter ?? formatAxisNumber`).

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

The builder owns background, radius and layout; positioning is handled by the chart (anchored to the category center of the first emitted group's X axis and the vertical center of the plot, kept inside the four canvas edges). With one active X axis, `data.groups.single` is normally the only group.

`dismissMode` details:

- `TooltipDismissMode.tapOutside` (default) wraps the card in a tap region: tapping anywhere on the card keeps it (the card absorbs that tap); any pointer-down outside it — plot margins, legend, slider, other cards or app bar — clears the active selection, crosshair and highlight. Tapping another plot point dismisses the old Tooltip and opens a new one for that hit (if it is outside the old card).
- `TooltipDismissMode.alwaysShow` has no outside-tap dismissal: the Tooltip stays until the next plot tap updates it or `show` becomes false. Panning/dragging the plot or slider also leaves the selection intact in this mode.

### DataZoomOption

| Field | Type | Default | Description |
|---|---|---|---|
| `start` / `end` | `double` | `0` / `1` | Visible window, normalized to 0..1; needs `end > start` (non-finite values fall back first, then values are clamped, then reversed/equal windows fall back to the full range) |
| `showSlider` | `bool` | `true` | Show the bottom slider (dragging the plot still pans when hidden) |
| `height` | `double` | `22` | Slider area height |
| `trackHeight` | `double` | `4` | Track height |
| `trackRadius` | `double` | `2` | Track corner radius |
| `trackColor` | `Color?` | theme `surfaceContainerHighest` | Track color |
| `windowRadius` | `double` | `8` | Selected window corner radius |
| `selectedColor` | `Color?` | theme `primary` at 28% opacity | Selected window fill |
| `borderColor` | `Color?` | theme `primary` at 70% opacity | Selected window border color |
| `borderWidth` | `double` | `1` | Border width; `0` draws no border |
| `padding` | `EdgeInsets` | `EdgeInsets.only(top: 6)` | Slider padding |
| `sliderBuilder` | `Widget Function(BuildContext, ChartDataZoomSliderData)?` | `null` | Fully custom slider; when set, the built-in style fields above are ignored |

Styling example:

```dart
const DataZoomOption(
  end: 7 / 12, // show 7 of 12 categories
  height: 24,
  trackHeight: 6,
  trackRadius: 3,
  trackColor: Color(0xFFE6ECF7),
  selectedColor: Color(0x555470C6),
  borderColor: Color(0xFF5470C6),
  windowRadius: 10,
);
```

Custom slider builder:

```dart
DataZoomOption(
  end: 7 / 12,
  sliderBuilder: (BuildContext context, ChartDataZoomSliderData data) {
    // data.start / data.end: current window, 0..1
    // data.panByFraction(dx / trackWidth): right is positive, clamped internally
    // data.jumpTo(tapX / trackWidth): jump the window center to that fraction
    return MyZoomSlider(
      start: data.start,
      end: data.end,
      onDrag: data.panByFraction,
      onTap: data.jumpTo,
    );
  },
);
```

Behavior:

- The window uses continuous coordinates so category positions move smoothly while panning; boundary categories are clipped with `clipRect`.
- **Only data in the visible window is drawn**: each series walks its bound X axis's window; lines / areas take visible points only (at most one extra neighbor per side for continuity, clipped away); empty-category axes use zero sentinels and never divide by zero.
- All X axes share the same `[start, end]` ratio, converted to each axis's category count.
- While panning, every Y axis keeps its ticks computed from its full bound data and does not jump with the window.
- Panning and track taps are clamped to `0..1`. With `TooltipOption.dismissMode: TooltipDismissMode.alwaysShow`, panning and track taps keep active category indices; crosshairs and Tooltips whose index falls outside the current window are hidden and reappear when panned back into view. With the default `tapOutside`, a pointer-down on the plot or slider outside the Tooltip card dismisses the Tooltip and clears active indices.

### ChartView

| Parameter | Type | Default | Description |
|---|---|---|---|
| `option` | `ChartOption` | required | Chart configuration |
| `height` | `double` | `240` | Total height (including legend and slider) |
| `width` | `double?` | `null` (fills parent) | Width |
| `animationDuration` | `Duration` | `450ms` | Entry / data-change animation; `Duration.zero` disables |
| `legendAnimationDuration` | `Duration` | `250ms` | Legend visibility animation; `Duration.zero` disables. Single-Y-axis legend rescaling is adaptive (see animation notes); data motion uses 2× this duration |
| `emptyBuilder` | `WidgetBuilder?` | `null` (`暂无数据`) | Empty-state widget (checked only after validation passes) |

Animation notes:

- **Entry**: all values grow from 0 to their target (bars from the baseline, lines rising from the bottom).
- **Data change**: point-by-point interpolation from old to new values (`easeOutCubic`); positions without old data start from 0.
- **Legend toggle**: bars stretch from the zero baseline and fade; lines / areas / symbols fade (both use `legendAnimationDuration` with easeOutCubic). Dual-Y-axis charts keep their Y ticks fixed, so there is no axis transition. For a **single Y axis**, when visibility changes its range:
  - **Small range change (≤ 30%)**: data positions and the axis range interpolate over **2× `legendAnimationDuration`** with **easeInOutCubic** (gentle start/end), while old and new tick labels/gridlines crossfade through the interpolated mapping; transitional tick labels are clamped to the plot's vertical range so an entering minimum tick (for example 100→50) fades in at the plot bottom instead of sliding under the X-axis labels;
  - **Large range change (> 30%, e.g. 600→120)**: tick labels and gridlines switch immediately to their **final fixed positions** (no slide, no crossfade ghosting); only series, bars and data labels smoothly glide to the new scale over 2× `legendAnimationDuration`.
  - **Consecutive toggles**: if the legend is toggled again while an axis transition is still running, the new transition starts from the currently rendered interpolated layout **and captures the visible tick/grid layers** (including ticks pinned by an immediate switch and the old/new crossfade opacities). Those layers fade out at their current positions while the new target fades in, so neither the data mapping nor the painted ticks/gridlines jump on the first frame.
  - `legendAnimationDuration: Duration.zero` applies the new range immediately.
- **Repaint model**: pure Canvas graphics and Canvas text labels are animated by `AnimationController` driving `CustomPainter` repaint (`repaint` Listenable) without rebuilding the Widget tree. When Widget data labels are configured (`label.show == true && label.builder != null`), the internal `WidgetLabelLayer` listens to the same `repaint` Listenable and rebuilds / repositions labels on every animation tick (values stay final). The layer's mount condition is this structural check only and ignores visibility factors, so labels reappear after a legend hide/show cycle.

---

## Advanced Examples

### Combination chart + dataZoom + legend icons + custom Tooltip

```dart
ChartView(
  height: 320,
  option: ChartOption(
    xAxes: const [CategoryAxisOption(data: ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug'])],
    yAxes: const [ValueAxisOption(name: 'Sales (10k)')],
    dataZoom: const DataZoomOption(end: 0.75),
    legend: const LegendOption(iconShape: LegendIconShape.circle),
    tooltip: TooltipOption(
      builder: (BuildContext context, ChartTooltipData data) => MyTooltip(data),
    ),
    series: [
      LineSeriesOption(
        name: 'This year',
        data: const [128, 142, 135, 168, 172, 190, 205, 188],
        smooth: true,
        area: true,
      ),
      const LineSeriesOption(
        name: 'Last year',
        data: [110, 118, 126, 140, 138, 152, 160, 158],
        legendIconShape: LegendIconShape.diamond,
      ),
      const BarSeriesOption(
        name: 'Target',
        data: [180, 180, 180, 190, 190, 200, 200, 210],
        legendIconShape: LegendIconShape.square,
      ),
    ],
  ),
)
```

### Dual Y axes + dual X axes

```dart
ChartOption(
  xAxes: const [
    CategoryAxisOption(data: ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun']),
    CategoryAxisOption(
      data: ['Q1', 'Q2'],
      position: XAxisPosition.top,
    ),
  ],
  yAxes: const [
    ValueAxisOption(name: 'Sales (10k)'),
    ValueAxisOption(
      name: 'Margin (%)',
      formatter: _percentFormatter,
      splitLine: SplitLineOption(show: false),
    ),
  ],
  series: const [
    LineSeriesOption(name: 'Monthly sales', data: [120, 140, 135, 160, 180, 170]),
    LineSeriesOption(
      name: 'Margin',
      data: [12.5, 14.0, 13.2, 15.1, 14.8, 15.5],
      yAxisIndex: 1,
    ),
    BarSeriesOption(
      name: 'Quarterly sales',
      data: [300, 380],
      xAxisIndex: 1,
      color: Color(0x335470C6),
    ),
  ],
)
```

### Data labels (text formatter + Widget builder)

```dart
ChartOption(
  xAxes: const [CategoryAxisOption(data: ['Jan', 'Feb', 'Mar'])],
  series: [
    LineSeriesOption(
      name: 'Sales',
      data: const [120, 132, 101],
      label: LabelOption(
        show: true,
        position: LabelPosition.top,
        formatter: (ChartLabelData data) => '${data.value}',
        hideOverlap: true,
      ),
    ),
    BarSeriesOption(
      name: 'Orders',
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

### Custom empty state / disable animations

```dart
ChartView(
  height: 240,
  animationDuration: Duration.zero,
  legendAnimationDuration: Duration.zero,
  emptyBuilder: (context) => const Center(child: Text('No data')),
  option: option,
)
```

---

## Colors and Theming

- Default series colors: `kDefaultSeriesColors` (ECharts nine colors: `#5470C6`, `#91CC75`, `#FAC858`, `#EE6666`, `#73C0DE`, `#3BA272`, `#FC8452`, `#9A60B4`, `#EA7CCC`); every series can also set `color`.
- Theme-following defaults:
  - Axis text: `textTheme.labelSmall` + `colorScheme.onSurfaceVariant` (overridden/merged by `ChartOption.axisLabelStyle`)
  - Grid lines: `colorScheme.outlineVariant` (overridden by `ChartOption.gridColor`); all Y axes share that color, each toggled by its own `splitLine.show`
  - Tooltip card: `surface` background + `outlineVariant` border + `onSurface` / `onSurfaceVariant` text
  - dataZoom slider: `surfaceContainerHighest` track, semi-transparent `primary` selected window
  - Crosshair: `colorScheme.outline`; highlight dot outline uses `surface`
  - Canvas text labels: base style `textTheme.labelSmall` (fallback `TextStyle(fontSize: 11, height: 1.2)`), color follows the series by default and can be overridden by `LabelOption.color / fontSize / fontWeight`; Widget labels are fully styled by the builder
- Data labels respect `TextScaler` and `TextDirection` like axis text (single line, no wrapping).

`ChartOption` itself does not depend on `BuildContext`; it can be constructed and unit-tested anywhere.

---

## Exported API Reference

```dart
// Configuration models
ChartOption, CategoryAxisOption, ValueAxisOption, XAxisPosition, YAxisPosition,
SplitLineOption, SeriesOption, LineSeriesOption, BarSeriesOption,
LegendOption, LegendIconShape, ChartLegendIconBuilder,
LabelOption, LabelPosition, ChartLabelData, ChartLabelFormatter, ChartLabelBuilder,
TooltipOption, TooltipDismissMode, ChartTooltipBuilder, ChartTooltipData, ChartTooltipGroup, ChartTooltipItem,
DataZoomOption, ChartDataZoomSliderBuilder, ChartDataZoomSliderData

// Widgets and painting
ChartView, ChartLegendIcon, LegendIconPainter, ChartPainter, ChartLayout,
XAxisLayout, YAxisLayout, computeChartLayout, validateChartOption,
YAxisLabelLayout, XAxisLabelLayout, AxisTickLayer, AxisTransition

// Algorithms, constants and utilities
ValueAxisTicks, buildValueAxisTicks, LineSampling, formatAxisNumber, BandScale, LinearScale,
kDefaultSeriesColors, chartYLabelGap, chartXLabelGap, chartAxisNameGap
```

> Internal modules such as `label_geometry.dart`, `series_order.dart` and `label_layer.dart` are not exported from `lib/fl_device_charts.dart` and are not public API.

Every public class and field has Chinese dartdoc comments visible on hover in your IDE; run `dart doc` at the repository root for a web API reference.

---

## Known Limitations

- Chart types: line / bar / combination only — no pie, radar, scatter, candlestick, etc.
- No stacked bars, stacked areas, `markLine` or `markPoint`.
- Axis count: at most 2 X axes (bottom / top) and 2 Y axes (left / right); no further axes, axis `offset` or X axis names; conflicting positions throw `ArgumentError`.
- The two Y axes are not forced to align ticks: each value axis draws its own `splitLine` (can be turned off per axis), with no automatic grid alignment. Auto headroom extends auto bounds that land exactly on extrema (including zero-inclusive axes at the top); explicit min/max bounds are not padded.
- The two X axes are independent category axes: when their category counts differ, data points do not align; there is no shared-position dual-label axis mode. A tap selects only one X axis at a time (the hit series' axis, otherwise the axis with the nearest category center), so only one axisPointer and Tooltip group are shown.
- No series tap callbacks (`onTap` etc.) and no image export.
- The entry animation grows values from 0; it is not a left-to-right line tracing animation.
- dataZoom only **pans** the window; pinch zoom / dragging window handles to resize are not supported (the window is defined by `start` / `end`); Y ranges do not recompute with the window; all X axes share one window ratio.
- X axis labels are thinned automatically but never truncated with an ellipsis (long labels are clamped inside the canvas).
- Custom Tooltip anchor is (category center X of the first emitted group's X axis, vertical center of the plot), not the finger Y coordinate. In both dismiss modes the Tooltip card absorbs taps on itself; in the default `tapOutside` mode a pointer-down outside it dismisses the Tooltip.
- Data labels are off by default; default text is the raw value string; `hideOverlap` defaults to off and handles Canvas plain-text labels only; there is no pixel-measured Widget label overlap hiding.
- **Widget label limits**: always rendered above all Canvas content (including higher-`zIndex` shapes and text) and never occluded by them; do not participate in `hideOverlap`; not interactive; rebuilt and repositioned on every animation tick; `builder` may be called many times and must be idempotent.
- Line symbols support only the four built-in shapes `circle` / `square` / `triangle` / `diamond`; the legend `iconBuilder` is for custom legend icons only and is not reused for data points.
- Performance tips: line sampling is automatic (`sampling: LineSampling.auto`) and high-density series skip symbols/labels automatically; `showSymbol: false` still saves work when slightly below the density threshold; pair many bar categories with `dataZoom` to limit the visible window; every `ChartView` already contains a `RepaintBoundary` so dashboards can place many charts side by side; many Widget labels add per-frame build cost — enable selectively or use Canvas text labels instead.

---

## Troubleshooting

| Symptom | Cause and fix |
|---|---|
| Chart missing / unbounded height error | `ChartView` has no bounded height: pass `height` or put it in a height-bounded container |
| `ArgumentError` (axis count / position conflict / axis index out of range) | Check `xAxes` / `yAxes` each contain 1–2 axes, both axes do not resolve to the same side, and series `xAxisIndex` / `yAxisIndex` are within range; validation runs even with empty data |
| Dual Y grid lines look cluttered | Both value axes draw their own `splitLine` by default: set `splitLine: SplitLineOption(show: false)` on the secondary axis |
| Dual X axes do not align | Expected for independent category axes; to share one category index, bind the series to the same X axis |
| Data changed but the chart stayed the same | You mutated an existing `ChartOption` / list in place; construct a new `ChartOption` instance |
| Data changed but no animation played | Old and new values are identical point by point, or `animationDuration` is `Duration.zero` |
| Disable entry animation | `animationDuration: Duration.zero`; for legend animation only use `legendAnimationDuration: Duration.zero` |
| Data labels do not show | `label.show` defaults to false; check `show: true`, finite non-null value, index within data and bound X axis categories and the current dataZoom window, series not hidden by legend, and `formatter` not returning an empty string; `builder` takes priority over `formatter` |
| Widget labels block the Tooltip or gestures | The Widget label layer is wrapped in `IgnorePointer` and does not intercept gestures; the Tooltip layer always sits above Widget labels. If label content is large, make the Widget smaller |
| Legend shape differs from line points | Expected: `legendIconShape` / `iconShape` override only the legend icon; points use `symbolShape` (circle by default). Without an explicit override the legend follows `symbolShape` |
| A zero-value bar has no bar body but shows a "0" label | Expected: the bar body is skipped; with labels enabled a zero value shows `"0"` at the zero baseline |
| dataZoom will not drag | Check `dataZoom != null` and `end - start < 1`; `end == start` and other invalid ranges fall back to the full window |
| Too many legend items crowd together | The legend uses `Wrap`; reduce `LegendOption.spacing` / `iconSize` or set `show: false` |

---

## Development and Verification

```bash
flutter pub get             # use flutter pub get --offline if your mirror is restricted
flutter analyze             # expected: No issues found!
flutter test                # currently 120 tests: algorithms, layout, dual axes, labels, symbols, zIndex, interaction, large data

cd example
flutter pub get
flutter analyze
flutter test                # example smoke test: 8 charts render, legend toggle, theme toggle
```

`example/` is a runnable demo project (`flutter run -d chrome` / `flutter run -d windows`) containing:

- Line + bar combination (animations, dataZoom, legend icons, default Tooltip, smooth curve)
- Positive / negative bars (custom legend icon, custom Tooltip, default square corners)
- Dual Y axes + dual X axes (left/right value axes, single selected axisPointer/Tooltip group, fixed Y ticks on legend toggle)
- Data labels (text `formatter` + Widget `builder` with icon, positions, `hideOverlap`, labels follow legend visibility)
- Line point shapes (`symbolShape`, four built-in shapes; legend and axisPointer highlight follow the series symbol)
- Series layering (`zIndex`, legend and Tooltip order unchanged)
- Large data (`LineSampling` dropdown with `auto`/`lttb`/`average`/`min`/`max`/`minMax`/`none` on a 100,000-point line with a 5% dataZoom window; 10,000-category bars with a 100-category dataZoom window and batched drawing)

Large-data benchmark (not part of CI):

```bash
flutter test benchmark/large_data_benchmark.dart --reporter expanded
```

The README screenshots at the top are rendered from `example` (`doc/images/overview.png`, `overview_dark.png`).

GitHub Actions CI (`.github/workflows/ci.yml`) runs `flutter analyze` and `flutter test` for both the package and `example` on every push / pull request, pinned to Flutter `3.38.2`.

## Repository Layout

```text
fl_device_charts/
├── lib/
│   ├── fl_device_charts.dart                 # single public barrel; apps import only this
│   └── src/
│       ├── model/chart_option.dart           # configuration models (ChartOption / series / axes / legend / labels / Tooltip / dataZoom)
│       ├── model/chart_validation.dart       # validateChartOption + axis position resolution
│       ├── core/nice_ticks.dart              # nice ticks + number formatting
│       ├── core/scale.dart                   # BandScale / LinearScale utilities
│       ├── render/chart_layout.dart          # computeChartLayout: shared plotRect + per-axis X/Y layouts and windows
│       ├── render/axis_transition.dart       # AxisTransition: Y-axis range interpolation, instant-switch detection and crossfade state
│       ├── render/large_data.dart            # internal: line sampling algorithms (auto/minMax/LTTB/average/min/max) and density / auto-skip helpers
│       ├── render/bar_geometry.dart          # internal: bar corner radius / batch Path helper
│       ├── render/zoom_window.dart           # internal: shared dataZoom normalization used by layout and ChartView (not exported)
│       ├── render/label_geometry.dart        # internal: animation interpolation / label geometry / bar rect / hideOverlap (not exported)
│       ├── render/label_assembly.dart        # internal: shared visible-label item assembly for Canvas text and Widget labels (not exported)
│       ├── render/series_order.dart          # internal: stable zIndex sorter + bar slot layout (not exported)
│       ├── render/shape_geometry.dart        # internal: shared built-in shape painter for legend icons and line symbols (not exported)
│       ├── render/chart_painter.dart         # ChartPainter: grid / axes / series / bars / Canvas labels / crosshair
│       ├── render/legend_icon.dart           # ChartLegendIcon + LegendIconPainter
│       ├── widget/chart_view.dart            # ChartView: legend, gestures, Tooltip, slider, animation controllers, Widget label orchestration
│       └── widget/label_layer.dart           # internal: WidgetLabelLayer (not exported)
├── test/                                     # unit + widget tests
├── example/                                  # runnable example app
├── doc/images/                               # README screenshots
├── docs/superpowers/specs/                   # design and specification documents
├── .github/workflows/ci.yml                  # GitHub Actions CI
├── CHANGELOG.md / CHANGELOG.zh-CN.md         # English / Chinese changelog
├── README.md / README.zh-CN.md               # English / Chinese README
├── AGENTS.md
├── LICENSE                                   # MIT
├── analysis_options.yaml
└── pubspec.yaml
```
