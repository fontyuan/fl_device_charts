import 'package:fl_device_charts/src/model/chart_option.dart';
import 'package:fl_device_charts/src/render/label_geometry.dart';
import 'package:flutter/material.dart';

/// 单个 Widget 标签的定位数据（`anchor` 为画布坐标）。
class WidgetLabelPlacement {
  const WidgetLabelPlacement({
    required this.key,
    required this.anchor,
    required this.resolvedPosition,
    required this.factor,
  });

  /// 标签唯一标识（与子项 `LayoutId` 对应）。
  final LabelKey key;

  /// 锚定框（折线数据点方框 / 柱体矩形，画布坐标）。
  final Rect anchor;

  /// 已解析的位置（非 `auto`）。
  final LabelPosition resolvedPosition;

  /// 系列显隐因子 0..1（用于透明度与判断变化）。
  final double factor;
}

/// 内部 Widget 标签叠层：不是公开 API，不加入 barrel 导出，由 [ChartView] 直接使用。
///
/// 使用 `CustomMultiChildLayout` + 私有 `MultiChildLayoutDelegate` 按各标签的实测自然尺寸
/// 摆放；父级用 `Positioned.fromRect(rect: plotRect)` 把本层坐标系原点移到 `plotRect.topLeft`，
/// 因此 `positionChild` 使用画布坐标减去 `plotRect.topLeft` 后的局部坐标。
class WidgetLabelLayer extends StatelessWidget {
  const WidgetLabelLayer({
    super.key,
    required this.plotRect,
    required this.placements,
    required this.children,
  });

  /// 绘图区矩形（画布坐标）。
  final Rect plotRect;

  /// 每个可见标签项的定位数据，顺序即叠放顺序（后绘制的在上）。
  final List<WidgetLabelPlacement> placements;

  /// 与 [placements] 一一对应的标签 Widget。
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    assert(placements.length == children.length);
    return CustomMultiChildLayout(
      delegate: _WidgetLabelLayoutDelegate(
        plotRect: plotRect,
        placements: <LabelKey, WidgetLabelPlacement>{
          for (final WidgetLabelPlacement placement in placements) placement.key: placement,
        },
      ),
      children: <Widget>[
        for (int i = 0; i < placements.length; i++)
          LayoutId(id: placements[i].key, child: children[i]),
      ],
    );
  }
}

class _WidgetLabelLayoutDelegate extends MultiChildLayoutDelegate {
  _WidgetLabelLayoutDelegate({required this.plotRect, required this.placements});

  final Rect plotRect;
  final Map<LabelKey, WidgetLabelPlacement> placements;

  @override
  void performLayout(Size size) {
    // 子项以无约束布局取得自然尺寸，再用共享几何计算最终位置；坐标系为 plotRect 局部坐标。
    for (final WidgetLabelPlacement placement in placements.values) {
      final Size labelSize = layoutChild(placement.key, const BoxConstraints());
      final Rect preferred = LabelGeometry.preferredRect(
        anchor: placement.anchor,
        resolvedPosition: placement.resolvedPosition,
        labelSize: labelSize,
      );
      final Rect finalRect = LabelGeometry.clampToPlot(preferred, plotRect);
      positionChild(placement.key, finalRect.topLeft - plotRect.topLeft);
    }
  }

  @override
  bool shouldRelayout(covariant _WidgetLabelLayoutDelegate oldDelegate) {
    if (oldDelegate.plotRect != plotRect || oldDelegate.placements.length != placements.length) {
      return true;
    }
    for (final MapEntry<LabelKey, WidgetLabelPlacement> entry in placements.entries) {
      final WidgetLabelPlacement? other = oldDelegate.placements[entry.key];
      if (other == null) {
        return true;
      }
      if (other.anchor != entry.value.anchor ||
          other.resolvedPosition != entry.value.resolvedPosition ||
          other.factor != entry.value.factor) {
        return true;
      }
    }
    return false;
  }
}
