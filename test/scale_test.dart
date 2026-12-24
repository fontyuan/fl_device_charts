import 'package:fl_device_charts/fl_device_charts.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('BandScale', () {
    const BandScale scale = BandScale(count: 3, start: 100, end: 400);

    test('computes step and centers', () {
      expect(scale.step, 100);
      expect(scale.center(0), 150);
      expect(scale.center(1), 250);
      expect(scale.center(2), 350);
    });

    test('maps pixel x to nearest category index with clamping', () {
      expect(scale.nearestIndex(100), 0);
      expect(scale.nearestIndex(199.9), 0);
      expect(scale.nearestIndex(200), 1);
      expect(scale.nearestIndex(300), 2);
      expect(scale.nearestIndex(399), 2);
      expect(scale.nearestIndex(50), 0);
      expect(scale.nearestIndex(500), 2);
    });

    test('returns null for empty scale', () {
      const BandScale empty = BandScale(count: 0, start: 0, end: 0);
      expect(empty.step, 0);
      expect(empty.nearestIndex(10), isNull);
    });
  });

  group('LinearScale', () {
    test('normalizes values and clamps to [0, 1]', () {
      const LinearScale scale = LinearScale(min: 0, max: 10);
      expect(scale.normalize(5), 0.5);
      expect(scale.normalize(-1), 0);
      expect(scale.normalize(11), 1);
    });

    test('returns 0.5 for invalid range', () {
      const LinearScale scale = LinearScale(min: 5, max: 5);
      expect(scale.normalize(5), 0.5);
    });
  });
}
