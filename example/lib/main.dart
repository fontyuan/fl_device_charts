import 'dart:math' as math;

import 'package:fl_device_charts/fl_device_charts.dart';
import 'package:flutter/material.dart';

void main() {
  runApp(const FlDeviceChartsExampleApp());
}

/// 柱状图示例的自定义图例图形。
Widget _barLegendIcon(Color color, double size) {
  return Icon(Icons.bar_chart_rounded, size: size + 2, color: color);
}

String _percentFormatter(num value) {
  final double number = value.toDouble();
  final String text = number == number.roundToDouble() ? number.toStringAsFixed(0) : number.toStringAsFixed(1);
  return '$text%';
}

String _wanLabelFormatter(ChartLabelData data) => '${data.value}万';

/// 带小图标的 Widget 数据标签。
Widget _buildOrderLabel(BuildContext context, ChartLabelData data) {
  final Color color = Theme.of(context).colorScheme.onSurfaceVariant;
  return Row(
    mainAxisSize: MainAxisSize.min,
    children: <Widget>[
      Icon(Icons.shopping_cart_outlined, size: 10, color: color),
      const SizedBox(width: 2),
      Text(
        '${data.value}',
        style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: color),
      ),
    ],
  );
}

/// 柱状图示例的自定义 Tooltip 内容。
Widget _buildBarTooltip(BuildContext context, ChartTooltipData data) {
  final ColorScheme colorScheme = Theme.of(context).colorScheme;
  final ChartTooltipGroup? group = data.groups.isEmpty ? null : data.groups.first;
  final ChartTooltipItem? item = group == null || group.items.isEmpty ? null : group.items.first;
  return DecoratedBox(
    decoration: BoxDecoration(
      color: colorScheme.inverseSurface,
      borderRadius: BorderRadius.circular(8),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            '${group?.category ?? ''} 同比增速',
            style: TextStyle(
              fontSize: 11,
              color: colorScheme.onInverseSurface.withValues(alpha: 0.8),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            item == null ? '--' : '${item.formattedValue}%',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: colorScheme.onInverseSurface,
            ),
          ),
        ],
      ),
    ),
  );
}

/// fl_device_charts 示例应用：支持浅色 / 深色主题切换与数据随机刷新。
class FlDeviceChartsExampleApp extends StatefulWidget {
  const FlDeviceChartsExampleApp({super.key, this.initialThemeMode = ThemeMode.light});

  /// 初始主题模式（示例测试与截图用）。
  final ThemeMode initialThemeMode;

  @override
  State<FlDeviceChartsExampleApp> createState() => _FlDeviceChartsExampleAppState();
}

class _FlDeviceChartsExampleAppState extends State<FlDeviceChartsExampleApp> {
  late ThemeMode _themeMode = widget.initialThemeMode;

  void _toggleTheme() {
    setState(() {
      _themeMode = _themeMode == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark;
    });
  }

  @override
  Widget build(BuildContext context) {
    const Color seed = Color(0xFF5470C6);
    return MaterialApp(
      title: 'fl_device_charts example',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(colorSchemeSeed: seed),
      darkTheme: ThemeData(colorSchemeSeed: seed, brightness: Brightness.dark),
      themeMode: _themeMode,
      home: DemoPage(
        isDark: _themeMode == ThemeMode.dark,
        onToggleTheme: _toggleTheme,
      ),
    );
  }
}

/// 演示页：折线 + 柱状组合图（动画 / dataZoom / 图例图形 / 默认 Tooltip）与
/// 正负柱状图（自定义图例图形与自定义 Tooltip）。
class DemoPage extends StatefulWidget {
  const DemoPage({super.key, required this.isDark, required this.onToggleTheme});

  final bool isDark;
  final VoidCallback onToggleTheme;

  @override
  State<DemoPage> createState() => _DemoPageState();
}

class _DemoPageState extends State<DemoPage> {
  static const List<String> _months = <String>[
    '1月',
    '2月',
    '3月',
    '4月',
    '5月',
    '6月',
    '7月',
    '8月',
    '9月',
    '10月',
    '11月',
    '12月',
  ];
  static const List<num?> _lastYear = <num?>[110, 118, 126, 140, 138, 152, 160, 158, 170, 182, 190, 205];
  static const List<num?> _target = <num?>[180, 180, 180, 190, 190, 200, 200, 210, 210, 220, 220, 240];
  static final List<num> _largeLineData = List<num>.generate(
    100000,
    (int i) => 50 + 30 * math.sin(i / 3000) + 15 * math.sin(i / 700) + 5 * math.sin(i / 130),
  );
  static final List<String> _largeLineCategories =
      List<String>.generate(100000, (int i) => '${i + 1}');
  static final List<num> _largeBarData = List<num>.generate(
    10000,
    (int i) => 40 + 25 * math.sin(i / 50 + 0.5) + 6 * math.cos(i / 18 + 0.3),
  );
  static final List<String> _largeBarCategories =
      List<String>.generate(10000, (int i) => '${i + 1}');

  final math.Random _random = math.Random();
  List<num?> _sales = <num?>[128, 142, 135, 168, 172, 190, 205, 188, 214, 236, 228, 260];

  void _refresh() {
    setState(() {
      _sales = <num?>[
        for (final num? value in _sales)
          if (value == null) null else (value * (0.9 + _random.nextDouble() * 0.2)).round(),
      ];
    });
  }

  ChartOption get _comboOption => ChartOption(
        xAxes: const <CategoryAxisOption>[CategoryAxisOption(data: _months)],
        yAxes: const <ValueAxisOption>[ValueAxisOption(name: '销售额（万元）')],
        // 窗口显示 7 个类目，可左右拖动平移；窗口外的数据不会被绘制。
        // 滑块样式可配置（轨道/选中窗口颜色、高度、圆角、边框等），也可用 sliderBuilder 完全自定义。
        dataZoom: const DataZoomOption(
          end: 7 / 12,
          height: 24,
          trackHeight: 6,
          trackColor: Color(0xFFE6ECF7),
          selectedColor: Color(0x555470C6),
          borderColor: Color(0xFF5470C6),
          windowRadius: 10,
        ),
        series: <SeriesOption>[
          LineSeriesOption(
            name: '本年销售额',
            data: _sales,
            smooth: true,
            area: true,
          ),
          const LineSeriesOption(
            name: '去年同期',
            data: _lastYear,
            legendIconShape: LegendIconShape.diamond,
          ),
          const BarSeriesOption(
            name: '月度目标',
            data: _target,
            legendIconShape: LegendIconShape.square,
          ),
        ],
      );

  static const ChartOption _barOption = ChartOption(
        xAxes: <CategoryAxisOption>[
          CategoryAxisOption(data: <String>['1月', '2月', '3月', '4月', '5月', '6月', '7月']),
        ],
        yAxes: <ValueAxisOption>[ValueAxisOption(name: '同比增速（%）')],
        legend: LegendOption(iconSize: 12, iconBuilder: _barLegendIcon),
        tooltip: TooltipOption(builder: _buildBarTooltip),
        series: <SeriesOption>[
          BarSeriesOption(name: '同比增速', data: <num>[45, 62, -18, 38, 54, -8, 70]),
        ],
      );

  static const ChartOption _dualAxisOption = ChartOption(
    xAxes: <CategoryAxisOption>[
      CategoryAxisOption(
        data: <String>['1月', '2月', '3月', '4月', '5月', '6月', '7月', '8月'],
      ),
      CategoryAxisOption(
        data: <String>['2025 Q1', '2025 Q2', '2025 Q3', '2025 Q4'],
        position: XAxisPosition.top,
      ),
    ],
    yAxes: <ValueAxisOption>[
      ValueAxisOption(name: '销售额（万元）'),
      ValueAxisOption(
        name: '利润率（%）',
        formatter: _percentFormatter,
        splitLine: SplitLineOption(show: false),
      ),
    ],
    series: <SeriesOption>[
      BarSeriesOption(
        name: '季度销售额（顶部轴）',
        data: <num>[360, 410, 450, 520],
        xAxisIndex: 1,
        color: Color(0x335470C6),
        barRadius: 2,
      ),
      LineSeriesOption(
        name: '月度销售额（左轴）',
        data: <num>[128, 142, 135, 168, 150, 160, 140, 165],
        smooth: true,
      ),
      LineSeriesOption(
        name: '利润率（右轴）',
        data: <num>[12.5, 14.0, 13.2, 15.1, 14.8, 16.0, 15.5, 14.2],
        yAxisIndex: 1,
        symbolSize: 5,
      ),
    ],
  );

  static final ChartOption _labelOption = ChartOption(
    xAxes: const <CategoryAxisOption>[
      CategoryAxisOption(data: <String>['1月', '2月', '3月', '4月', '5月', '6月']),
    ],
    series: <SeriesOption>[
      LineSeriesOption(
        name: '客流量（万）',
        data: const <num>[120, 150, 140, 180, 200, 170],
        smooth: true,
        label: LabelOption(
          show: true,
          position: LabelPosition.top,
          formatter: _wanLabelFormatter,
          hideOverlap: true,
        ),
      ),
      BarSeriesOption(
        name: '订单量（万单）',
        data: const <num>[80, 110, 100, 130, 150, 120],
        label: LabelOption(
          show: true,
          builder: _buildOrderLabel,
        ),
      ),
    ],
  );

  static const ChartOption _symbolOption = ChartOption(
    xAxes: <CategoryAxisOption>[
      CategoryAxisOption(data: <String>['1月', '2月', '3月', '4月', '5月', '6月']),
    ],
    series: <SeriesOption>[
      LineSeriesOption(
        name: '圆',
        data: <num>[60, 70, 65, 80, 75, 90],
        symbolShape: LegendIconShape.circle,
        symbolSize: 8,
        smooth: true,
      ),
      LineSeriesOption(
        name: '方',
        data: <num>[110, 130, 120, 150, 140, 160],
        symbolShape: LegendIconShape.square,
        symbolSize: 8,
        smooth: true,
      ),
      LineSeriesOption(
        name: '三角',
        data: <num>[170, 180, 175, 200, 190, 210],
        symbolShape: LegendIconShape.triangle,
        symbolSize: 8,
        smooth: true,
      ),
      LineSeriesOption(
        name: '菱形',
        data: <num>[230, 250, 240, 270, 260, 280],
        symbolShape: LegendIconShape.diamond,
        symbolSize: 8,
        smooth: true,
      ),
    ],
  );

  static const ChartOption _zIndexOption = ChartOption(
    xAxes: <CategoryAxisOption>[
      CategoryAxisOption(data: <String>['1月', '2月', '3月', '4月', '5月', '6月']),
    ],
    series: <SeriesOption>[
      LineSeriesOption(
        name: '高优先级（zIndex: 10）',
        data: <num>[120, 150, 110, 170, 140, 180],
        color: Color(0xFF5470C6),
        lineWidth: 4,
        zIndex: 10,
      ),
      LineSeriesOption(
        name: '低优先级（zIndex: 0）',
        data: <num>[100, 130, 150, 120, 180, 160],
        color: Color(0xFFEE6666),
        lineWidth: 4,
      ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('fl_device_charts'),
        actions: <Widget>[
          IconButton(
            onPressed: _refresh,
            tooltip: '随机刷新数据（触发数据切换动画）',
            icon: const Icon(Icons.refresh),
          ),
          IconButton(
            onPressed: widget.onToggleTheme,
            tooltip: widget.isDark ? '切换浅色主题' : '切换深色主题',
            icon: Icon(widget.isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          _ChartCard(
            title: '折线 + 柱状组合图',
            subtitle: '点击 / 长按查看十字线 Tooltip，点击空白处隐藏；左右拖动平移 dataZoom；点击图例切换系列（带显隐动画），刷新按钮触发数据切换动画',
            child: ChartView(option: _comboOption, height: 320),
          ),
          const SizedBox(height: 16),
          const _ChartCard(
            title: '正负柱状图',
            subtitle: '自定义图例图形（柱状图标）、自定义 Tooltip 内容；柱体默认直角（barRadius 默认 0），柱状图自动包含 0 基线',
            child: ChartView(option: _barOption, height: 280),
          ),
          const SizedBox(height: 16),
          const _ChartCard(
            title: '双 Y 轴 + 双 X 轴',
            subtitle: '左轴看销售额、右轴看利润率；点击系列只显示其所在 X 轴的一条 axisPointer 与单个分组 Tooltip；双 Y 轴图例切换时两条轴的刻度保持固定，仅显隐系列',
            child: ChartView(option: _dualAxisOption, height: 340),
          ),
          const SizedBox(height: 16),
          _ChartCard(
            title: '数据标签（文本 formatter + 带图标 Widget builder）',
            subtitle: '折线在点上方显示自定义文本（hideOverlap 开启，重叠时自动隐藏）；柱状用 Row + Icon 自定义 Widget 标签展示数值',
            child: ChartView(option: _labelOption, height: 340),
          ),
          const SizedBox(height: 16),
          const _ChartCard(
            title: '折线数据点形状（symbolShape）',
            subtitle: '各系列分别指定圆 / 方 / 三角 / 菱形；图例与 axisPointer 高亮点默认跟随对应 symbolShape，可用 legendIconShape 或 LegendOption.iconShape 单独覆盖',
            child: ChartView(option: _symbolOption, height: 340),
          ),
          const SizedBox(height: 16),
          const _ChartCard(
            title: '系列层级（zIndex）',
            subtitle: '高优先级系列虽然声明在前、zIndex 更大，因此后绘制并盖在低优先级折线上方；图例与 Tooltip 仍按声明顺序排列',
            child: ChartView(option: _zIndexOption, height: 320),
          ),
          const SizedBox(height: 16),
          const _LargeLineCard(),
          const SizedBox(height: 16),
          _ChartCard(
            title: '大数据量柱状图（1 万类目，带 dataZoom）',
            subtitle: '默认窗口显示 100 个类目，可左右拖动绘图区或滑块平移查看全量；不聚合数据：直角/细柱用一次 drawRawPoints 批量绘制，圆角宽柱合并为单个 Path；柱宽 < 2px 自动直角并跳过数据标签',
            child: ChartView(
              option: ChartOption(
                xAxes: <CategoryAxisOption>[
                  CategoryAxisOption(data: _largeBarCategories),
                ],
                dataZoom: const DataZoomOption(start: 0.4, end: 0.41),
                series: <SeriesOption>[
                  BarSeriesOption(
                    name: '1 万类目序列',
                    data: _largeBarData,
                  ),
                ],
              ),
              height: 300,
              animationDuration: Duration.zero,
            ),
          ),
        ],
      ),
    );
  }
}

String _largeValueLabel(ChartLabelData data) => data.value.round().toString();

class _LargeLineCard extends StatefulWidget {
  const _LargeLineCard();

  @override
  State<_LargeLineCard> createState() => _LargeLineCardState();
}

class _LargeLineCardState extends State<_LargeLineCard> {
  LineSampling _sampling = LineSampling.auto;

  @override
  Widget build(BuildContext context) {
    return _ChartCard(
      title: '大数据量折线（10 万点 · sampling: ${_sampling.name}）',
      subtitle: '移动端宽度下 auto 在可见点数 > 2×宽度时按逻辑像素桶做 min-max 包络；'
          '可切换 LTTB / average / min / max / minMax / none；高密度自动跳过 symbol 与数据标签，Tooltip 与点击仍对应原始索引；默认显示 5% 窗口（可拖动平移 dataZoom）',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Text('采样模式：'),
              DropdownButton<LineSampling>(
                key: const ValueKey<String>('large_line_sampling'),
                value: _sampling,
                onChanged: (LineSampling? value) {
                  if (value != null) {
                    setState(() {
                      _sampling = value;
                    });
                  }
                },
                items: <DropdownMenuItem<LineSampling>>[
                  for (final LineSampling mode in LineSampling.values)
                    DropdownMenuItem<LineSampling>(value: mode, child: Text(mode.name)),
                ],
              ),
            ],
          ),
          const SizedBox(height: 4),
          ChartView(
            option: ChartOption(
              xAxes: <CategoryAxisOption>[
                CategoryAxisOption(data: _DemoPageState._largeLineCategories),
              ],
              dataZoom: const DataZoomOption(start: 0, end: 0.05),
              series: <SeriesOption>[
                LineSeriesOption(
                  name: '10 万点序列',
                  data: _DemoPageState._largeLineData,
                  sampling: _sampling,
                  label: const LabelOption(show: true, formatter: _largeValueLabel),
                ),
              ],
            ),
            height: 300,
            animationDuration: Duration.zero,
          ),
        ],
      ),
    );
  }
}

class _ChartCard extends StatelessWidget {
  const _ChartCard({required this.title, required this.subtitle, required this.child});

  final String title;
  final String subtitle;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme colorScheme = theme.colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colorScheme.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colorScheme.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(title, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600)),
            const SizedBox(height: 2),
            Text(subtitle, style: theme.textTheme.bodySmall?.copyWith(color: colorScheme.onSurfaceVariant)),
            const SizedBox(height: 12),
            child,
          ],
        ),
      ),
    );
  }
}
