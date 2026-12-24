import 'package:fl_device_charts/fl_device_charts.dart';
import 'package:fl_device_charts_example/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('example app renders charts, toggles legend and theme without exceptions',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(480, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(const FlDeviceChartsExampleApp());
    await tester.pumpAndSettle();

    expect(find.byType(ChartView), findsNWidgets(2));
    expect(tester.takeException(), isNull);

    // 点击图例切换系列（带显隐动画）；两张图都有 legend_0，取第一张
    await tester.tap(find.byKey(const ValueKey<String>('fl_device_charts_legend_0')).first);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    // 切换深色主题
    await tester.tap(find.byIcon(Icons.dark_mode_outlined));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.light_mode_outlined), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
