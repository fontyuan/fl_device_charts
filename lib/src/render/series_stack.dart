import 'package:fl_device_charts/src/model/chart_option.dart';
import 'package:fl_device_charts/src/render/label_geometry.dart';

/// 内部堆叠分组键：同类型、同 X/Y 轴、同非空 `stack` 值。
typedef StackGroupKey = ({bool isBar, int xAxisIndex, int yAxisIndex, String stack});

/// 该系列是否启用了堆叠（`stack` 非 null 且非空字符串）。
bool isStackedSeries(SeriesOption series) {
  final String? stack = series.stack;
  return stack != null && stack.isNotEmpty;
}

/// 返回该系列的堆叠分组键；未启用堆叠时返回 null。
StackGroupKey? stackGroupKeyOf(SeriesOption series) {
  if (!isStackedSeries(series)) {
    return null;
  }
  return (
    isBar: series is BarSeriesOption,
    xAxisIndex: series.xAxisIndex,
    yAxisIndex: series.yAxisIndex,
    stack: series.stack!,
  );
}

/// 按声明顺序收集所有堆叠分组，每个分组保存成员系列索引列表。
Map<StackGroupKey, List<int>> buildStackGroups(ChartOption option) {
  final Map<StackGroupKey, List<int>> groups = <StackGroupKey, List<int>>{};
  for (int i = 0; i < option.series.length; i++) {
    final StackGroupKey? key = stackGroupKeyOf(option.series[i]);
    if (key != null) {
      groups.putIfAbsent(key, () => <int>[]).add(i);
    }
  }
  return groups;
}

/// 单个数据点在当前动画状态下的堆叠结果。
class StackedValue {
  const StackedValue({
    required this.base,
    required this.top,
    this.isOuterPositive = false,
    this.isOuterNegative = false,
  });

  /// 堆叠基线值（同号链中前序累计值；折线面积的下边界）。
  final double base;

  /// 堆叠后的值（包含自身贡献；折线/柱体的上边界）。
  final double top;

  /// 正值堆叠中外层（最接近顶部的可见贡献段）用于圆角。
  final bool isOuterPositive;

  /// 负值堆叠中外层（最接近底部的可见贡献段）用于圆角。
  final bool isOuterNegative;
}

/// 把动画后的原始值按 `stack` 分组累加：正值、负值各自累计（ECharts samesign 语义）。
///
/// 每个系列的贡献为其当前动画值乘以显隐因子，因此图例显隐动画中其它堆叠段会平滑重排。
class SeriesStackResolver {
  SeriesStackResolver({
    required this.option,
    required this.fromData,
    required this.progress,
    required this.visibility,
  }) {
    for (final MapEntry<StackGroupKey, List<int>> entry in buildStackGroups(option).entries) {
      for (final int seriesIndex in entry.value) {
        _membersOfSeries[seriesIndex] = entry.value;
      }
    }
  }

  final ChartOption option;

  /// 数据切换动画起点（与 [ChartPainter.fromData] 相同）。
  final List<List<num?>> fromData;

  /// 当前数据动画进度 0..1（已缓动）。
  final double progress;

  /// 各系列显隐因子；为 null 时全部按 1。
  final List<double>? visibility;

  final Map<int, List<int>> _membersOfSeries = <int, List<int>>{};

  /// 该系列是否属于某个堆叠分组。
  bool isStacked(int seriesIndex) => _membersOfSeries.containsKey(seriesIndex);

  /// 解析第 [seriesIndex] 个系列在 [dataIndex] 处的堆叠基线与累计值。
  ///
  /// 未启用堆叠的系列返回 `base = 0`、`top = 当前动画值`（不乘显隐因子，保持既有行为）。
  StackedValue resolve(int seriesIndex, int dataIndex) {
    final SeriesOption series = option.series[seriesIndex];
    final List<int>? members = _membersOfSeries[seriesIndex];
    if (members == null) {
      final double? animated = LabelGeometry.animatedValue(
        fromData: fromData,
        series: series,
        seriesIndex: seriesIndex,
        dataIndex: dataIndex,
        progress: progress,
      );
      return StackedValue(base: 0, top: animated ?? 0);
    }

    double positive = 0;
    double negative = 0;
    StackedValue? result;
    for (int memberOrder = 0; memberOrder < members.length; memberOrder++) {
      final int memberIndex = members[memberOrder];
      final SeriesOption member = option.series[memberIndex];
      final num? rawTarget = dataIndex < member.data.length ? member.data[dataIndex] : null;
      final bool finiteTarget = rawTarget != null && rawTarget.isFinite;
      final double? animated = LabelGeometry.animatedValue(
        fromData: fromData,
        series: member,
        seriesIndex: memberIndex,
        dataIndex: dataIndex,
        progress: progress,
      );
      final double factor = LabelGeometry.visibilityFactor(visibility: visibility, seriesIndex: memberIndex);
      final double contribution = (animated ?? 0) * factor;
      final double base;
      final double top;
      if (finiteTarget && rawTarget > 0) {
        base = positive;
        positive += contribution;
        top = positive;
      } else if (finiteTarget && rawTarget < 0) {
        base = negative;
        negative += contribution;
        top = negative;
      } else if (finiteTarget) {
        // 目标值为 0：动画过渡期仍按当前插值正负参与累计，最终收敛为当前正值链顶端。
        if (contribution > 0) {
          base = positive;
          positive += contribution;
          top = positive;
        } else if (contribution < 0) {
          base = negative;
          negative += contribution;
          top = negative;
        } else {
          base = positive;
          top = positive;
        }
      } else {
        base = positive;
        top = positive;
      }

      if (memberIndex == seriesIndex) {
        bool outerPositive = false;
        bool outerNegative = false;
        if (finiteTarget && rawTarget > 0) {
          outerPositive = true;
          for (int k = memberOrder + 1; k < members.length; k++) {
            final int laterIndex = members[k];
            final SeriesOption later = option.series[laterIndex];
            final num? laterRaw = dataIndex < later.data.length ? later.data[dataIndex] : null;
            final double laterFactor = LabelGeometry.visibilityFactor(visibility: visibility, seriesIndex: laterIndex);
            if (laterRaw != null &&
                laterRaw.isFinite &&
                laterRaw > 0 &&
                laterFactor > labelVisibilityEpsilon) {
              outerPositive = false;
              break;
            }
          }
        } else if (finiteTarget && rawTarget < 0) {
          outerNegative = true;
          for (int k = memberOrder + 1; k < members.length; k++) {
            final int laterIndex = members[k];
            final SeriesOption later = option.series[laterIndex];
            final num? laterRaw = dataIndex < later.data.length ? later.data[dataIndex] : null;
            final double laterFactor = LabelGeometry.visibilityFactor(visibility: visibility, seriesIndex: laterIndex);
            if (laterRaw != null &&
                laterRaw.isFinite &&
                laterRaw < 0 &&
                laterFactor > labelVisibilityEpsilon) {
              outerNegative = false;
              break;
            }
          }
        }
        result = StackedValue(
          base: base,
          top: top,
          isOuterPositive: outerPositive,
          isOuterNegative: outerNegative,
        );
      }
    }
    return result ?? const StackedValue(base: 0, top: 0);
  }
}
