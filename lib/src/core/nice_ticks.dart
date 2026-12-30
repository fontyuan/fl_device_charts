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

/// 返回原始步长所在数量级的全部候选“漂亮步长” `{1, 2, 5, 10} × 10^n`。
List<double> _niceIntervals(double rawInterval) {
  if (rawInterval <= 0 || !rawInterval.isFinite) {
    return const <double>[1];
  }
  final int exponent = (math.log(rawInterval) / math.ln10).floor();
  final double power = math.pow(10, exponent).toDouble();
  return <double>[
    for (final double fraction in const <double>[1, 2, 5, 10]) fraction * power,
  ];
}

/// 根据数据与约束计算数值轴的“漂亮刻度”。
///
/// 从 `{1, 2, 5, 10} × 10^n` 候选中挑选使刻度数量最接近 `splitNumber + 1` 的步长
/// （数量相同时保留较小步长）；不选 2.5 倍步长，避免出现 25、75、125 这类不直观刻度；
/// - 未指定 [min]/[max] 时向两侧取整到刻度间隔的整数倍；
/// - 未指定 [min]/[max] 且数据恰好落在该侧自动刻度边界时，向外再扩一个刻度间隔，
///   避免折线与 symbol/标签贴住绘图区边缘被裁切；包含 0 的正向柱状轴不会把 0 基线继续向下扩；
///   显式指定的边界不额外扩展；
/// - [includeZero] 为 true 且对应边界未显式指定时，轴范围包含 0
///   （默认 true，数值轴默认包含 0 基线，与 ECharts 的 `scale: false` 默认一致）；
/// - 显式指定的 [min]/[max] 会被严格尊重，刻度从下界按间隔向上生成。
ValueAxisTicks buildValueAxisTicks({
  required Iterable<double> data,
  double? min,
  double? max,
  int splitNumber = 5,
  bool includeZero = true,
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
    final double tolerance = candidate.abs() * 1e-9;
    // 自动上界贴住最大值时补一个刻度间隔，最高点/柱顶/数据点 symbol 不再被绘图区顶边裁切。
    if (max == null && dataMax >= candidateMax - tolerance) {
      candidateMax += candidate;
    }
    // 自动下界贴住最小值时补一个刻度间隔；但包含 0 的非负轴保留 0 为底边，不向负方向扩展。
    if (min == null &&
        !(includeZero && candidateMin >= -tolerance) &&
        dataMin <= candidateMin + tolerance) {
      candidateMin -= candidate;
    }
    final int lastIndex = ((candidateMax - candidateMin) / candidate + 1e-6).floor();
    final int score = (lastIndex + 1 - (splits + 1)).abs();
    if (score < bestScore) {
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
