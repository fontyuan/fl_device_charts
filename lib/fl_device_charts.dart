/// A lightweight, dependency-free chart package for Flutter with an
/// ECharts-like declarative API.
///
/// Phase 1 supports:
/// - [LineSeriesOption]: straight / smooth lines, optional area fill, symbols
/// - [BarSeriesOption]: grouped bars with rounded corners, positive / negative values
/// - Combination charts (line + bar on the same cartesian axes)
/// - Up to two X axes (bottom / top) and two Y axes (left / right)
/// - Axis crosshair tooltip, interactive legend, auto axis layout
library;

export 'package:fl_device_charts/src/core/nice_ticks.dart';
export 'package:fl_device_charts/src/core/scale.dart';
export 'package:fl_device_charts/src/model/chart_option.dart';
export 'package:fl_device_charts/src/model/chart_validation.dart' show validateChartOption;
export 'package:fl_device_charts/src/render/chart_layout.dart';
export 'package:fl_device_charts/src/render/chart_painter.dart';
export 'package:fl_device_charts/src/render/legend_icon.dart';
export 'package:fl_device_charts/src/widget/chart_view.dart';
