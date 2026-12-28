import 'package:fl_device_charts/fl_device_charts.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _RecordingCanvas implements Canvas {
  final List<Invocation> calls = <Invocation>[];

  @override
  dynamic noSuchMethod(Invocation invocation) {
    calls.add(invocation);
    return null;
  }
}

void main() {
  group('LegendIconPainter non-square geometry', () {
    test('circle stays centered with radius = min(w, h) / 2', () {
      final _RecordingCanvas canvas = _RecordingCanvas();
      const LegendIconPainter(shape: LegendIconShape.circle, color: Color(0xFF112233))
          .paint(canvas, const Size(30, 10));
      final Invocation call = canvas.calls.singleWhere((Invocation c) => c.memberName == #drawCircle);
      expect(call.positionalArguments[0], const Offset(15, 5));
      expect(call.positionalArguments[1], 5.0);
    });

    test('square stays a centered rounded square of side min(w, h)', () {
      final _RecordingCanvas canvas = _RecordingCanvas();
      const LegendIconPainter(shape: LegendIconShape.square, color: Color(0xFF112233))
          .paint(canvas, const Size(30, 10));
      final Invocation call = canvas.calls.singleWhere((Invocation c) => c.memberName == #drawRRect);
      final RRect rrect = call.positionalArguments[0] as RRect;
      expect(rrect.outerRect, const Rect.fromLTWH(10, 0, 10, 10));
      expect(rrect.tlRadiusX, closeTo(1.2, 1e-9));
    });

    test('triangle and diamond keep using the full w x h bounds', () {
      for (final LegendIconShape shape in <LegendIconShape>[
        LegendIconShape.triangle,
        LegendIconShape.diamond,
      ]) {
        final _RecordingCanvas canvas = _RecordingCanvas();
        LegendIconPainter(shape: shape, color: const Color(0xFF112233))
            .paint(canvas, const Size(30, 10));
        final Invocation call = canvas.calls.singleWhere((Invocation c) => c.memberName == #drawPath);
        final Path path = call.positionalArguments[0] as Path;
        expect(path.getBounds(), const Rect.fromLTWH(0, 0, 30, 10), reason: '$shape');
      }
    });
  });
}
