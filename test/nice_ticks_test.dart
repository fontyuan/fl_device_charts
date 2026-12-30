import 'package:fl_device_charts/fl_device_charts.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('formatAxisNumber', () {
    test('formats plain numbers with thousand separators', () {
      expect(formatAxisNumber(0), '0');
      expect(formatAxisNumber(980), '980');
      expect(formatAxisNumber(1200), '1,200');
      expect(formatAxisNumber(12.5), '12.5');
      expect(formatAxisNumber(-1500), '-1,500');
    });

    test('uses 万 and 亿 suffixes for large numbers', () {
      expect(formatAxisNumber(10000), '1万');
      expect(formatAxisNumber(12500), '1.25万');
      expect(formatAxisNumber(100000000), '1亿');
      expect(formatAxisNumber(123000000), '1.23亿');
      expect(formatAxisNumber(-25000), '-2.5万');
    });
  });

  group('buildValueAxisTicks', () {
    test('produces nice ticks for positive data', () {
      final ValueAxisTicks ticks = buildValueAxisTicks(
        data: <double>[820, 932, 901, 934, 1290, 1330, 1320],
        splitNumber: 5,
        includeZero: false,
      );
      expect(ticks.min, 800);
      expect(ticks.max, 1400);
      expect(ticks.interval, 100);
      expect(ticks.values, <double>[800, 900, 1000, 1100, 1200, 1300, 1400]);
    });

    test('includes zero baseline when includeZero is true', () {
      final ValueAxisTicks ticks = buildValueAxisTicks(
        data: <double>[120, 200, 150],
        splitNumber: 5,
        includeZero: true,
      );
      expect(ticks.min, 0);
      expect(ticks.max, 250);
      expect(ticks.interval, 50);
      expect(ticks.values, <double>[0, 50, 100, 150, 200, 250]);
    });

    test('falls back to 0..1 when all values are zero', () {
      final ValueAxisTicks ticks = buildValueAxisTicks(
        data: <double>[0],
        splitNumber: 5,
        includeZero: true,
      );
      expect(ticks.min, 0);
      expect(ticks.max, 1);
      expect(ticks.values, <double>[0, 0.2, 0.4, 0.6, 0.8, 1]);
    });

    test('pads range when all values are equal', () {
      final ValueAxisTicks ticks = buildValueAxisTicks(data: <double>[100], splitNumber: 5, includeZero: false);
      expect(ticks.min, 40);
      expect(ticks.max, 160);
      expect(ticks.interval, 20);
      expect(ticks.values.first, 40);
      expect(ticks.values.last, 160);
    });

    test('respects explicit min and max bounds', () {
      final ValueAxisTicks ticks = buildValueAxisTicks(
        data: <double>[10, 90],
        min: 0,
        max: 95,
        splitNumber: 5,
      );
      expect(ticks.min, 0);
      expect(ticks.max, 95);
      expect(ticks.interval, 20);
      expect(ticks.values, <double>[0, 20, 40, 60, 80]);
    });

    test('handles negative data', () {
      final ValueAxisTicks ticks = buildValueAxisTicks(
        data: <double>[-35, -5],
        splitNumber: 5,
      );
      expect(ticks.min, -40);
      expect(ticks.max, 0);
      expect(ticks.interval, 10);
      expect(ticks.values, <double>[-40, -30, -20, -10, 0]);
    });

    test('leaves headroom when auto line bounds land exactly on data extremes', () {
      final ValueAxisTicks ticks = buildValueAxisTicks(
        data: <double>[100, 130, 150, 120, 180, 160],
        splitNumber: 5,
      );
      expect(ticks.min, 0);
      expect(ticks.max, 200);
      expect(ticks.interval, 50);
      expect(ticks.values, <double>[0, 50, 100, 150, 200]);
    });

    test('keeps a stable tick interval when a hidden series leaves a narrower range', () {
      final ValueAxisTicks ticks = buildValueAxisTicks(
        data: <double>[120, 150, 110, 170, 140, 180],
        splitNumber: 5,
      );
      expect(ticks.min, 0);
      expect(ticks.max, 200);
      expect(ticks.interval, 50);
      expect(ticks.values, <double>[0, 50, 100, 150, 200]);
    });

    test('chooses a nice interval close to the requested tick count', () {
      final ValueAxisTicks percent = buildValueAxisTicks(
        data: <double>[12.5, 14.0, 13.2, 15.1, 14.8, 16.0, 15.5, 14.2],
        splitNumber: 5,
        includeZero: false,
      );
      expect(percent.interval, 1);
      expect(percent.min, 12);
      expect(percent.max, 17);
      expect(percent.values, <double>[12, 13, 14, 15, 16, 17]);
    });

    test('prefers 1 / 2 / 5 steps over 2.5 steps when series are hidden', () {
      final ValueAxisTicks ticks = buildValueAxisTicks(
        data: <double>[60, 70, 65, 80, 75, 90, 110, 130, 120, 150, 140, 160, 170, 180, 175, 200, 190, 210],
        splitNumber: 5,
      );
      expect(ticks.interval, 50);
      expect(ticks.min, 0);
      expect(ticks.max, 250);
      expect(ticks.values, <double>[0, 50, 100, 150, 200, 250]);
    });

    test('defaults to zero minimum for positive data', () {
      final ValueAxisTicks ticks = buildValueAxisTicks(
        data: <double>[100, 150, 200],
        splitNumber: 5,
      );
      expect(ticks.min, 0);
      expect(ticks.interval, 50);
      expect(ticks.values.first, 0);
    });

    test('explicit bounds do not gain headroom while zero-inclusive auto axes keep a zero floor and top headroom', () {
      final ValueAxisTicks explicit = buildValueAxisTicks(
        data: <double>[100, 180],
        min: 100,
        max: 180,
        splitNumber: 5,
      );
      expect(explicit.min, 100);
      expect(explicit.max, 180);
      final ValueAxisTicks zeroBaseline = buildValueAxisTicks(
        data: <double>[100, 200],
        splitNumber: 5,
        includeZero: true,
      );
      expect(zeroBaseline.min, 0);
      expect(zeroBaseline.max, 250);
      expect(zeroBaseline.values, <double>[0, 50, 100, 150, 200, 250]);
    });

    test('adds top headroom to combo axes so symbols and labels stay inside the plot', () {
      final ValueAxisTicks ticks = buildValueAxisTicks(
        data: <double>[80, 110, 100, 130, 150, 120, 120, 150, 140, 180, 200, 170],
        splitNumber: 5,
        includeZero: true,
      );
      expect(ticks.min, 0);
      expect(ticks.max, 250);
      expect(ticks.interval, 50);
      expect(ticks.values, <double>[0, 50, 100, 150, 200, 250]);
    });

    test('handles empty data', () {
      final ValueAxisTicks ticks = buildValueAxisTicks(
        data: const <double>[],
        splitNumber: 5,
        includeZero: true,
      );
      expect(ticks.min, 0);
      expect(ticks.max, 1);
    });
  });
}
