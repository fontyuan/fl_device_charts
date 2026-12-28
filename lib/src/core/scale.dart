/// 类目轴比例尺：把类目索引映射到等宽“带（band）”的中心像素位置。
class BandScale {
  const BandScale({required this.count, required this.start, required this.end});

  /// 类目数量。
  final int count;

  /// 起始像素（绘图区左边界）。
  final double start;

  /// 结束像素（绘图区右边界）。
  final double end;

  /// 每个类目占据的带宽。
  double get step => count <= 0 ? 0 : (end - start) / count;

  /// 第 [index] 个类目中心对应的像素 X。
  double center(int index) => start + step * (index + 0.5);

  /// 根据像素 X 找到最近的类目索引（超出范围时钳制到首尾）。
  int? nearestIndex(double dx) {
    if (count <= 0 || step <= 0) {
      return null;
    }
    final int index = ((dx - start) / step).floor();
    if (index < 0) {
      return 0;
    }
    if (index >= count) {
      return count - 1;
    }
    return index;
  }
}

/// 线性比例尺：把数值归一化到 `[0, 1]`。
class LinearScale {
  const LinearScale({required this.min, required this.max});

  /// 数值范围下界。
  final double min;

  /// 数值范围上界。
  final double max;

  /// 数值归一化；范围非法时返回 0.5，结果钳制在 `[0, 1]`。
  double normalize(double value) {
    final double range = max - min;
    if (range <= 0 || !range.isFinite) {
      return 0.5;
    }
    return ((value - min) / range).clamp(0.0, 1.0).toDouble();
  }
}
