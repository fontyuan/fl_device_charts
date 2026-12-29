import 'dart:math' as math;

/// 数值轴刻度计算结果。
class ValueAxisTicks {
  const ValueAxisTicks({
    required this.min,
    required this.max,
    required this.interval,
    required this.values,
  });

  /// 轴下界。
  final double min;

  /// 轴上界。
  final double max;

  /// 相邻刻度间隔。
  final double interval;

  /// 从小到大排列的刻度值。
  final List<double> values;
}

double _clean(double value) => (value * 1e9).roundToDouble() / 1e9;

/// 返回原始步长所在数量级的全部候选“漂亮步长” `{1, 2, 2.5, 5, 10} × 10^n`。
List<double> _niceIntervals(double rawInterval) {
  if (rawInterval <= 0 || !rawInterval.isFinite) {
    return const <double>[1];
  }
  final int exponent = (math.log(rawInterval) / math.ln10).floor();
  final double power = math.pow(10, exponent).toDouble();
  return <double>[
    for (final double fraction in const <double>[1, 2, 2.5, 5, 10]) fraction * power,
  ];
}

/// 根据数据与约束计算数值轴的“漂亮刻度”。
///
/// 从 `{1, 2, 2.5, 5, 10} × 10^n` 候选中挑选使刻度数量最接近 `splitNumber + 1` 的步长
/// （数量相同时取较小步长），避免隐藏/恢复系列后刻度数量突然翻倍；
/// - 未指定 [min]/[max] 时向两侧取整到刻度间隔的整数倍；
/// - 未指定 [min]/[max]、[includeZero] 为 false 且数据恰好落在自动刻度边界时，
///   该侧再向外扩一个刻度间隔，避免折线及其数据点贴住绘图区边缘（ECharts 的默认留白效果）；
///   显式范围与柱状的 0 基线不额外扩展；
/// - [includeZero] 为 true 且对应边界未显式指定时，轴范围包含 0
///   （柱状图必须以 0 为基线）；
/// - 显式指定的 [min]/[max] 会被严格尊重，刻度从下界按间隔向上生成。
ValueAxisTicks buildValueAxisTicks({
  required Iterable<double> data,
  double? min,
  double? max,
  int splitNumber = 5,
  bool includeZero = false,
}) {
  final int splits = splitNumber < 1 ? 1 : splitNumber;

  double dataMin = double.infinity;
  double dataMax = double.negativeInfinity;
  for (final double value in data) {
    if (!value.isFinite) {
      continue;
    }
    dataMin = math.min(dataMin, value);
    dataMax = math.max(dataMax, value);
  }
  final bool hasData = dataMin <= dataMax;

  double domainMin = min ?? (hasData ? dataMin : 0.0);
  double domainMax = max ?? (hasData ? dataMax : 1.0);
  if (includeZero) {
    if (min == null) {
      domainMin = math.min(domainMin, 0.0);
    }
    if (max == null) {
      domainMax = math.max(domainMax, 0.0);
    }
  }

  if (domainMin == domainMax) {
    if (min == null && max == null && domainMin == 0) {
      domainMax = 1.0;
    } else {
      final double pad = domainMin == 0 ? 1.0 : domainMin.abs() * 0.5;
      if (min == null) {
        domainMin -= pad;
      }
      if (max == null) {
        domainMax += pad;
      }
      if (domainMin == domainMax) {
        domainMax = domainMin + 1.0;
      }
    }
  }

  final double rawInterval = (domainMax - domainMin) / splits;
  double interval = 1;
  double axisMin = domainMin;
  double axisMax = domainMax;
  int bestScore = 1 << 30;
  for (final double candidate in _niceIntervals(rawInterval)) {
    double candidateMin = min != null ? domainMin : (domainMin / candidate).floorToDouble() * candidate;
    double candidateMax = max != null
        ? domainMax
        : candidateMin + ((domainMax - candidateMin) / candidate - 1e-9).ceilToDouble() * candidate;
    if (!includeZero) {
      final double tolerance = candidate.abs() * 1e-9;
      if (min == null && dataMin <= candidateMin + tolerance) {
        candidateMin -= candidate;
      }
      if (max == null && dataMax >= candidateMax - tolerance) {
        candidateMax += candidate;
      }
    }
    final int lastIndex = ((candidateMax - candidateMin) / candidate + 1e-6).floor();
    final int score = (lastIndex + 1 - (splits + 1)).abs();
    // 候选项由小到大遍历：若刻度数只比当前最优多 1 个，保留更小的步长，
    // 避免为凑整刻度数而把 20 变成 25 这类更大的步长。
    if (bestScore == 1 << 30 || score < bestScore - 1) {
      bestScore = score;
      interval = candidate;
      axisMin = candidateMin;
      axisMax = candidateMax;
    }
  }

  final List<double> values = <double>[];
  final int lastIndex = ((axisMax - axisMin) / interval + 1e-6).floor();
  for (int i = 0; i <= lastIndex; i++) {
    final double value = _clean(axisMin + interval * i);
    if (value <= axisMax + interval * 1e-6) {
      values.add(value);
    }
  }
  if (values.isEmpty) {
    values.add(_clean(axisMin));
  }

  return ValueAxisTicks(min: axisMin, max: axisMax, interval: interval, values: values);
}

String _trimFixed(double value, int fractionDigits) {
  final String text = value.toStringAsFixed(fractionDigits);
  if (!text.contains('.')) {
    return text;
  }
  return text.replaceFirst(RegExp(r'0+$'), '').replaceFirst(RegExp(r'\.$'), '');
}

String _formatPlain(double value) {
  final bool negative = value < 0;
  final List<String> parts = value.abs().toStringAsFixed(4).split('.');
  final String intPart = parts[0];
  final String fracPart = parts[1].replaceFirst(RegExp(r'0+$'), '');
  final StringBuffer buffer = StringBuffer();
  for (int i = 0; i < intPart.length; i++) {
    if (i > 0 && (intPart.length - i) % 3 == 0) {
      buffer.write(',');
    }
    buffer.write(intPart[i]);
  }
  final String body = fracPart.isEmpty ? buffer.toString() : '$buffer.$fracPart';
  return negative ? '-$body' : body;
}

/// 默认的坐标轴 / Tooltip 数值格式化：
///
/// - `|v| >= 1e8` → `1.23亿`
/// - `|v| >= 1e4` → `1.25万`
/// - 其余 → 千分位 + 最多 4 位小数（去掉末尾 0），如 `1,200`、`12.5`
String formatAxisNumber(num value) {
  final double number = value.toDouble();
  if (!number.isFinite) {
    return '';
  }
  if (number == 0) {
    return '0';
  }
  final double abs = number.abs();
  if (abs >= 1e8) {
    return '${_trimFixed(number / 1e8, 2)}亿';
  }
  if (abs >= 1e4) {
    return '${_trimFixed(number / 1e4, 2)}万';
  }
  return _formatPlain(number);
}
