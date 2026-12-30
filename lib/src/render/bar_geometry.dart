import 'dart:math' as math;
import 'dart:ui' show Path, Radius, Rect, RRect;

/// 柱宽小于该逻辑像素值时自动改用直角矩形，跳过圆角绘制。
const double barSquareWidthThreshold = 2.0;

/// 根据柱体矩形计算实际生效的圆角半径：柱宽小于 [barSquareWidthThreshold] 时强制为 0，
/// 否则将 [requestedRadius] 限制在矩形宽高的一半以内。
double effectiveBarCornerRadius({required Rect rect, required double requestedRadius}) {
  if (rect.width < barSquareWidthThreshold || requestedRadius <= 0) {
    return 0;
  }
  return math.min(requestedRadius, math.min(rect.width, rect.height) / 2);
}

/// 把一根柱体追加到批量 [path] 中：正值的圆角在顶部、负值在底部，半径为 0 时追加直角矩形。
///
/// `ChartPainter` 每系列只调用一次 `canvas.drawPath`，避免每根柱单独构造 Paint 与 drawRect。
void addBarToPath(
  Path path, {
  required Rect rect,
  required double radius,
  required bool positive,
}) {
  if (radius <= 0) {
    path.addRect(rect);
    return;
  }
  final Radius corner = Radius.circular(radius);
  path.addRRect(
    RRect.fromRectAndCorners(
      rect,
      topLeft: positive ? corner : Radius.zero,
      topRight: positive ? corner : Radius.zero,
      bottomLeft: positive ? Radius.zero : corner,
      bottomRight: positive ? Radius.zero : corner,
    ),
  );
}
