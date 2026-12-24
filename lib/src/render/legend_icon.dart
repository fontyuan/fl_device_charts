import 'dart:math' as math;

import 'package:fl_device_charts/src/model/chart_option.dart';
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

  final LegendIconShape shape;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final double w = size.width;
    final double h = size.height;
    final double side = math.min(w, h);
    final Paint paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;
    switch (shape) {
      case LegendIconShape.circle:
        canvas.drawCircle(Offset(w / 2, h / 2), side / 2, paint);
      case LegendIconShape.square:
        final Rect rect = Rect.fromCenter(center: Offset(w / 2, h / 2), width: side, height: side);
        canvas.drawRRect(RRect.fromRectAndRadius(rect, Radius.circular(side * 0.12)), paint);
      case LegendIconShape.triangle:
        final Path path = Path()
          ..moveTo(w / 2, 0)
          ..lineTo(w, h)
          ..lineTo(0, h)
          ..close();
        canvas.drawPath(path, paint);
      case LegendIconShape.diamond:
        final Path path = Path()
          ..moveTo(w / 2, 0)
          ..lineTo(w, h / 2)
          ..lineTo(w / 2, h)
          ..lineTo(0, h / 2)
          ..close();
        canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(covariant LegendIconPainter oldDelegate) {
    return oldDelegate.shape != shape || oldDelegate.color != color;
  }
}
