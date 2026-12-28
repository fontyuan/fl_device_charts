/// 归一化 dataZoom 窗口到合法的 `[start, end]` 比例范围（内部共享实现）。
///
/// 规则固定为：任一值非有限（NaN / ±Infinity）直接回退为 `0..1`；
/// 两个有限值各自 clamp 到 `[0, 1]`；clamp 后 `end <= start` 同样回退为 `0..1`。
/// `computeChartLayout` 与 `ChartView._syncZoomFromOption` 共用本函数，避免两处规则分叉。
({double start, double end}) normalizeZoomWindow(double start, double end) {
  if (!start.isFinite || !end.isFinite) {
    return (start: 0, end: 1);
  }
  double s = start.clamp(0.0, 1.0).toDouble();
  double e = end.clamp(0.0, 1.0).toDouble();
  if (e <= s) {
    s = 0;
    e = 1;
  }
  return (start: s, end: e);
}
