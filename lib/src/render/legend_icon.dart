import 'dart:math' as math;

import 'package:fl_device_charts/src/model/chart_option.dart';
import 'package:fl_device_charts/src/render/shape_geometry.dart';
import 'package:flutter/material.dart';

/// 图例图形组件：按 [shape] 绘制内置图形，或使用 [builder] 自定义图形。
class ChartLegendIcon extends StatelessWidget {
  const ChartLegendIcon({
    super.key,
    required this.shape,
    required this.color,
    this.size = 10,
    this.builder,
  });

  /// 内置图形类型；[builder] 非空时忽略。
  final LegendIconShape shape;

  /// 图形颜色（系列隐藏时会传入弱化色）。
  final Color color;

  /// 图形边长。
  final double size;

  /// 自定义图形构建器。
  final ChartLegendIconBuilder? builder;

  @override
  Widget build(BuildContext context) {
    final ChartLegendIconBuilder? custom = builder;
    if (custom != null) {
      return custom(color, size);
    }
    return CustomPaint(
      size: Size.square(size),
      painter: LegendIconPainter(shape: shape, color: color),
    );
  }
}

/// 内置图例图形绘制器：圆、方、三角、菱形。
class LegendIconPainter extends CustomPainter {
  const LegendIconPainter({required this.shape, required this.color});

  /// 要绘制的内置图形类型。
  final LegendIconShape shape;

  /// 图形填充颜色。
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final Paint paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;
    final double side = math.min(size.width, size.height);
    final Rect fullBounds = Offset.zero & size;
    final Rect centeredSquare = Rect.fromCenter(
      center: Offset(size.width / 2, size.height / 2),
      width: side,
      height: side,
    );
    switch (shape) {
      case LegendIconShape.circle:
        paintShapeInRect(canvas, fullBounds, shape, paint);
      case LegendIconShape.square:
        paintShapeInRect(canvas, centeredSquare, shape, paint, squareCornerRatio: 0.12);
      case LegendIconShape.triangle:
      case LegendIconShape.diamond:
        paintShapeInRect(canvas, fullBounds, shape, paint);
    }
  }

  @override
  bool shouldRepaint(covariant LegendIconPainter oldDelegate) {
    return oldDelegate.shape != shape || oldDelegate.color != color;
  }
}
