import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'package:shuffle_alarm/design/components/record.dart';
import 'package:shuffle_alarm/design/tokens.dart';

/// The pictures of the [GenreCover]s.
enum CoverArt {
  /// Waves with a flash, such as for electronic music.
  waves,

  /// The record itself, such as for lo-fi.
  record,

  /// The strings of a guitar, such as for acoustic music.
  strings,

  /// The sunrise of the record's label, such as for nature.
  sunrise,
}

/// The small square cover of a genre. Decoration: its name is next to it.
class GenreCover extends StatelessWidget {
  const GenreCover(this.art, {super.key});

  final CoverArt art;

  static const dimension = 48.0;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: ClipRRect(
        borderRadius: const BorderRadius.all(Radius.circular(Corners.inner)),
        child: SizedBox.square(
          dimension: dimension,
          child: switch (art) {
            CoverArt.record => const ColoredBox(
              color: ArtColors.lilac,
              child: Center(child: Record(size: dimension * 0.84)),
            ),
            CoverArt.waves => const CustomPaint(
              painter: _WavesPainter(),
              child: Icon(Icons.bolt, size: 20, color: ArtColors.berry),
            ),
            CoverArt.strings => const CustomPaint(painter: _StringsPainter()),
            CoverArt.sunrise => const CustomPaint(painter: _SunrisePainter()),
          },
        ),
      ),
    );
  }
}

class _WavesPainter extends CustomPainter {
  const _WavesPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final side = size.shortestSide;
    canvas.drawRect(Offset.zero & size, Paint()..color = ArtColors.orange);
    final wave = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = side * 0.056
      ..color = ArtColors.grape;
    for (var row = -1; row < 10; row++) {
      final path = Path();
      for (var x = 0.0; x <= 1.001; x += 0.04) {
        // Lowest in the middle, under the flash.
        final y =
            0.115 * row + 0.11 + 0.13 * math.cos(2 * math.pi * (x - 0.5) / 0.8);
        x == 0 ? path.moveTo(0, y * side) : path.lineTo(x * side, y * side);
      }
      canvas.drawPath(path, wave);
    }
    canvas.drawCircle(
      size.center(Offset.zero),
      side * 0.27,
      Paint()..color = ArtColors.cream,
    );
  }

  @override
  bool shouldRepaint(_WavesPainter oldDelegate) => false;
}

class _StringsPainter extends CustomPainter {
  const _StringsPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final side = size.shortestSide;
    canvas
      ..drawRect(Offset.zero & size, Paint()..color = ArtColors.blush)
      ..drawCircle(
        Offset(side * 0.12, side * 1.02),
        side * 0.6,
        Paint()..color = ArtColors.sun,
      )
      ..drawCircle(
        Offset(side * 0.57, side * 0.5),
        side * 0.285,
        Paint()..color = ArtColors.plum,
      );
    final string = Paint()
      ..strokeWidth = side * 0.024
      ..color = ArtColors.cream;
    for (var i = 0; i < 6; i++) {
      final x = side * (0.05 + 0.082 * i);
      canvas.drawLine(
        Offset(x, side * 1.02),
        Offset(x + side * 0.64, -side * 0.02),
        string,
      );
    }
  }

  @override
  bool shouldRepaint(_StringsPainter oldDelegate) => false;
}

class _SunrisePainter extends CustomPainter {
  const _SunrisePainter();

  @override
  void paint(Canvas canvas, Size size) =>
      paintSunrise(canvas, size.center(Offset.zero), size.shortestSide * 0.6);

  @override
  bool shouldRepaint(_SunrisePainter oldDelegate) => false;
}
