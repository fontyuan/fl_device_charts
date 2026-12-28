import 'dart:math' as math;

import 'package:fl_device_charts/src/model/chart_option.dart';
import 'package:flutter/painting.dart';

/// 在 [bounds] 内用 [paint] 实心填充一个内置形状（圆 / 方 / 三角 / 菱形）。
///
/// 供图例图标与折线数据点标记共用；[squareCornerRatio] 为方形圆角占边长的比例
/// （图例方形沿用 12% 圆角，数据点方形为直角）。
void paintShapeInRect(
  Canvas canvas,
  Rect bounds,
  LegendIconShape shape,
  Paint paint, {
  double squareCornerRatio = 0,
}) {
  final double side = math.min(bounds.width, bounds.height);
  final Offset center = bounds.center;
  switch (shape) {
    case LegendIconShape.circle:
      canvas.drawCircle(center, side / 2, paint);
    case LegendIconShape.square:
      if (squareCornerRatio > 0) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(bounds, Radius.circular(side * squareCornerRatio)),
          paint,
        );
      } else {
        canvas.drawRect(bounds, paint);
      }
    case LegendIconShape.triangle:
      final Path path = Path()
        ..moveTo(bounds.center.dx, bounds.top)
        ..lineTo(bounds.right, bounds.bottom)
        ..lineTo(bounds.left, bounds.bottom)
        ..close();
      canvas.drawPath(path, paint);
    case LegendIconShape.diamond:
      final Path path = Path()
        ..moveTo(center.dx, bounds.top)
        ..lineTo(bounds.right, center.dy)
        ..lineTo(center.dx, bounds.bottom)
        ..lineTo(bounds.left, center.dy)
        ..close();
      canvas.drawPath(path, paint);
  }
}
