import 'package:fl_device_charts/src/model/chart_option.dart';

/// 校验图表配置：轴数量、轴位置冲突与系列的轴索引。
///
/// 以下任一情况抛出 [ArgumentError]（消息指出冲突的轴或索引）：
/// - `xAxes` 或 `yAxes` 长度不在 1..2；
/// - 按默认规则解析位置后，两条轴落在同一侧；
/// - 任一系列的 `xAxisIndex` / `yAxisIndex` 超出对应轴列表范围。
///
/// [ChartView] 在判断空态之前调用本函数；[computeChartLayout] 入口也会调用。
void validateChartOption(ChartOption option) {
  final int xCount = option.xAxes.length;
  final int yCount = option.yAxes.length;
  if (xCount < 1 || xCount > 2) {
    throw ArgumentError('ChartOption.xAxes must contain 1 or 2 axes, got $xCount.');
  }
  if (yCount < 1 || yCount > 2) {
    throw ArgumentError('ChartOption.yAxes must contain 1 or 2 axes, got $yCount.');
  }

  final List<XAxisPosition> xPositions = resolveXAxisPositions(option.xAxes);
  if (xPositions.length == 2 && xPositions[0] == xPositions[1]) {
    throw ArgumentError(
      'ChartOption.xAxes positions conflict: both axes resolve to ${xPositions[0].name}. '
      'Use one bottom axis and one top axis.',
    );
  }
  final List<YAxisPosition> yPositions = resolveYAxisPositions(option.yAxes);
  if (yPositions.length == 2 && yPositions[0] == yPositions[1]) {
    throw ArgumentError(
      'ChartOption.yAxes positions conflict: both axes resolve to ${yPositions[0].name}. '
      'Use one left axis and one right axis.',
    );
  }

  for (int i = 0; i < option.series.length; i++) {
    final SeriesOption series = option.series[i];
    if (series.xAxisIndex < 0 || series.xAxisIndex >= xCount) {
      throw ArgumentError(
        'Series $i ("${series.name}") xAxisIndex ${series.xAxisIndex} is out of range 0..${xCount - 1}.',
      );
    }
    if (series.yAxisIndex < 0 || series.yAxisIndex >= yCount) {
      throw ArgumentError(
        'Series $i ("${series.name}") yAxisIndex ${series.yAxisIndex} is out of range 0..${yCount - 1}.',
      );
    }
  }
}

/// 按索引解析 X 轴位置（索引 0 默认 bottom，索引 1 未指定时取索引 0 的相反侧）。
///
/// 调用方需保证轴数量合法（见 [validateChartOption]）。
List<XAxisPosition> resolveXAxisPositions(List<CategoryAxisOption> axes) {
  final List<XAxisPosition> result = <XAxisPosition>[];
  for (int i = 0; i < axes.length; i++) {
    final XAxisPosition? explicit = axes[i].position;
    if (explicit != null) {
      result.add(explicit);
    } else if (i == 0) {
      result.add(XAxisPosition.bottom);
    } else {
      result.add(
        result[0] == XAxisPosition.bottom ? XAxisPosition.top : XAxisPosition.bottom,
      );
    }
  }
  return result;
}

/// 按索引解析 Y 轴位置（索引 0 默认 left，索引 1 未指定时取索引 0 的相反侧）。
///
/// 调用方需保证轴数量合法（见 [validateChartOption]）。
List<YAxisPosition> resolveYAxisPositions(List<ValueAxisOption> axes) {
  final List<YAxisPosition> result = <YAxisPosition>[];
  for (int i = 0; i < axes.length; i++) {
    final YAxisPosition? explicit = axes[i].position;
    if (explicit != null) {
      result.add(explicit);
    } else if (i == 0) {
      result.add(YAxisPosition.left);
    } else {
      result.add(
        result[0] == YAxisPosition.left ? YAxisPosition.right : YAxisPosition.left,
      );
    }
  }
  return result;
}
