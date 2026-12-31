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

  /// 当前正值链最外层（最接近顶部的可见贡献段）用于圆角。
  final bool isOuterPositive;

  /// 当前负值链最外层（最接近底部的可见贡献段）用于圆角。
  final bool isOuterNegative;
}

/// 堆叠正/负通道的唯一累加器：图表 Y 轴范围与 [SeriesStackResolver] 共用，
/// 避免两处各自实现正负分别累计的规则。
class StackAccumulator {
  /// 正值通道累计值。
  double positive = 0;

  /// 负值通道累计值（始终 <= 0）。
  double negative = 0;

  /// 把当前贡献累加到对应符号的通道，返回加入后的基线与累计值。
  ///
  /// 贡献 > 0 走正链、< 0 走负链；贡献 == 0 默认归正链，调用方可通过
  /// [preferNegativeWhenZero] 让目标为 0 的过渡保持在上一帧所在的负链，
  /// 避免链切换导致基线/折线点跳变。
  StackedValue add(double contribution, {bool preferNegativeWhenZero = false}) {
    final bool positiveChain = contribution > 0 || (contribution == 0 && !preferNegativeWhenZero);
    final double base = positiveChain ? positive : negative;
    if (contribution > 0) {
      positive += contribution;
    } else if (contribution < 0) {
      negative += contribution;
    }
    final double top = positiveChain ? positive : negative;
    return StackedValue(base: base, top: top);
  }
}

/// 把动画后的原始值按 `stack` 分组累加：正值、负值各自累计（ECharts samesign 语义）。
///
/// 每个系列的贡献为其当前动画值乘以显隐因子；通道与最外层标记按当前贡献的正负决定，
/// 目标为 0 时保持上一数据动画起点符号所在的通道，避免过渡到 0 时链切换跳变。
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

  double _contributionAt(int memberIndex, int dataIndex) {
    final SeriesOption member = option.series[memberIndex];
    final double? animated = LabelGeometry.animatedValue(
      fromData: fromData,
      series: member,
      seriesIndex: memberIndex,
      dataIndex: dataIndex,
      progress: progress,
    );
    final double factor = LabelGeometry.visibilityFactor(visibility: visibility, seriesIndex: memberIndex);
    return (animated ?? 0) * factor;
  }

  bool _hasLaterSameSign(List<int> members, int start, int dataIndex, {required bool positive}) {
    for (int k = start; k < members.length; k++) {
      final double laterVisibility =
          LabelGeometry.visibilityFactor(visibility: visibility, seriesIndex: members[k]);
      // 绘制层会跳过显隐因子 <= labelVisibilityEpsilon 的系列；不可见的后序段不应挡住外层圆角。
      if (laterVisibility <= labelVisibilityEpsilon) {
        continue;
      }
      final double contribution = _contributionAt(members[k], dataIndex);
      if (positive ? contribution > 0 : contribution < 0) {
        return true;
      }
    }
    return false;
  }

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

    final StackAccumulator totals = StackAccumulator();
    StackedValue? result;
    for (int memberOrder = 0; memberOrder < members.length; memberOrder++) {
      final int memberIndex = members[memberOrder];
      final SeriesOption member = option.series[memberIndex];
      final num? rawTarget = dataIndex < member.data.length ? member.data[dataIndex] : null;
      final bool finiteTarget = rawTarget != null && rawTarget.isFinite;
      final double contribution = _contributionAt(memberIndex, dataIndex);
      bool preferNegativeWhenZero = false;
      if (contribution == 0 && finiteTarget) {
        final num value = rawTarget;
        if (value < 0) {
          preferNegativeWhenZero = true;
        } else if (value == 0) {
          final num? previous = memberIndex < fromData.length &&
                  dataIndex < fromData[memberIndex].length
              ? fromData[memberIndex][dataIndex]
              : null;
          preferNegativeWhenZero = previous != null && previous.isFinite && previous < 0;
        }
      }
      final StackedValue stacked = totals.add(
        contribution,
        preferNegativeWhenZero: preferNegativeWhenZero,
      );

      if (memberIndex == seriesIndex) {
        bool outerPositive = false;
        bool outerNegative = false;
        if (contribution > 0) {
          outerPositive = !_hasLaterSameSign(members, memberOrder + 1, dataIndex, positive: true);
        } else if (contribution < 0) {
          outerNegative = !_hasLaterSameSign(members, memberOrder + 1, dataIndex, positive: false);
        }
        result = StackedValue(
          base: stacked.base,
          top: stacked.top,
          isOuterPositive: outerPositive,
          isOuterNegative: outerNegative,
        );
      }
    }
    return result ?? const StackedValue(base: 0, top: 0);
  }
}
