import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'package:shuffle_alarm/design/tokens.dart';

/// A record with a sunrise on its label: the picture of Wakemix. Drawn in
/// code, so it is sharp at every size.
///
/// While a sound plays ([playing]) it turns: only the label does, as the
/// light on the grooves of a real record stays where the lamp is. It keeps
/// still when the platform asks for less motion.
class Record extends StatefulWidget {
  const Record({required this.size, this.playing = false, super.key});

  /// Its diameter.
  final double size;
  final bool playing;

  /// How long one turn takes: calmer than the 1.8 s of a real record, for
  /// someone half asleep.
  static const turn = Duration(seconds: 6);

  /// Whether a record that plays turns at all. The tests switch it off
  /// (`test/flutter_test_config.dart`): an endless turn never settles.
  @visibleForTesting
  static bool turns = true;

  @override
  State<Record> createState() => _RecordState();
}

class _RecordState extends State<Record> with SingleTickerProviderStateMixin {
  late final _turn = AnimationController(vsync: this, duration: Record.turn);

  void _turnOrStop() {
    final turns =
        widget.playing && Record.turns && !Motion.reduceMotion(context);
    if (turns == _turn.isAnimating) return;
    turns ? _turn.repeat() : _turn.stop();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _turnOrStop();
  }

  @override
  void didUpdateWidget(Record oldWidget) {
    super.didUpdateWidget(oldWidget);
    _turnOrStop();
  }

  @override
  void dispose() {
    _turn.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: widget.size,
        child: Stack(
          fit: StackFit.expand,
          children: [
            const RepaintBoundary(child: CustomPaint(painter: _DiscPainter())),
            RotationTransition(
              turns: _turn,
              child: const RepaintBoundary(
                child: CustomPaint(painter: _LabelPainter()),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// How big the label is, of the whole record.
const _labelShare = 0.47;

/// The black disc: its grooves, and the light on them.
class _DiscPainter extends CustomPainter {
  const _DiscPainter();

  /// The light near the label and at the edge, by the angle in degrees,
  /// clockwise from the right. Between two lobes it is dark.
  static const _light = <(double, Color, Color, double)>[
    (0, ArtColors.violet, ArtColors.violet, 0.1),
    (6, ArtColors.sun, ArtColors.pink, 0.4),
    (12, ArtColors.pink, ArtColors.sky, 0.85),
    (20, ArtColors.violet, ArtColors.sky, 1),
    (27, ArtColors.violet, ArtColors.violet, 0.5),
    (35, ArtColors.sun, ArtColors.lilac, 0.85),
    (44, ArtColors.orange, ArtColors.sky, 1),
    (54, ArtColors.lilac, ArtColors.lilac, 0.85),
    (64, ArtColors.violet, ArtColors.orange, 0.45),
    (74, ArtColors.violet, ArtColors.violet, 0.12),
    (86, ArtColors.violet, ArtColors.violet, 0),
    (136, ArtColors.violet, ArtColors.violet, 0),
    (150, ArtColors.violet, ArtColors.lilac, 0.32),
    (164, ArtColors.violet, ArtColors.violet, 0),
    (182, ArtColors.violet, ArtColors.lilac, 0.3),
    (194, ArtColors.violet, ArtColors.violet, 0.12),
    (206, ArtColors.sky, ArtColors.orange, 0.65),
    (216, ArtColors.orange, ArtColors.lilac, 1),
    (228, ArtColors.pink, ArtColors.lilac, 1),
    (238, ArtColors.orange, ArtColors.lilac, 1),
    (247, ArtColors.peach, ArtColors.orange, 0.85),
    (256, ArtColors.sun, ArtColors.violet, 0.4),
    (264, ArtColors.violet, ArtColors.violet, 0.14),
    (276, ArtColors.violet, ArtColors.violet, 0),
    (306, ArtColors.violet, ArtColors.violet, 0),
    (320, ArtColors.lilac, ArtColors.lilac, 0.28),
    (334, ArtColors.violet, ArtColors.violet, 0),
    (350, ArtColors.violet, ArtColors.violet, 0),
    (360, ArtColors.violet, ArtColors.violet, 0.1),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final radius = size.shortestSide / 2;
    final center = size.center(Offset.zero);
    final disc = Rect.fromCircle(center: center, radius: radius);
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..shader = const RadialGradient(
          colors: [
            ArtColors.vinyl,
            ArtColors.vinyl,
            ArtColors.vinylEdge,
            ArtColors.vinyl,
          ],
          stops: [0, 0.78, 0.96, 1],
        ).createShader(disc),
    );

    // The light, ring by ring: its colors go from those near the label to
    // those at the edge.
    final stops = [for (final (angle, _, _, _) in _light) angle / 360];
    const inner = 0.53;
    const outer = 0.975;
    final rings = (radius / 6).clamp(5, 26).round();
    final width = radius * (outer - inner) / rings;
    for (var ring = 0; ring < rings; ring++) {
      final t = (ring + 0.5) / rings;
      // Rings of a song a little brighter than the next, as pressed.
      final shade = (0.86 + 0.14 * math.sin(ring * 2.4)) * _fade(t);
      canvas.drawCircle(
        center,
        radius * inner + width * (ring + 0.5),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = width + 0.6
          ..shader = SweepGradient(
            colors: [
              for (final (_, near, far, strength) in _light)
                Color.lerp(near, far, t)!.withValues(alpha: strength * shade),
            ],
            stops: stops,
          ).createShader(disc),
      );
    }

    // The grooves, and the gaps between the songs.
    final step = math.max(radius * 0.014, 1.6);
    final groove = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(0.5, step * 0.3)
      ..color = ArtColors.vinyl.withValues(alpha: 0.2);
    for (var r = radius * inner; r < radius * outer; r += step) {
      canvas.drawCircle(center, r, groove);
    }
    final gap = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(0.6, radius * 0.007)
      ..color = ArtColors.vinyl.withValues(alpha: 0.45);
    for (final r in const [0.61, 0.7, 0.79, 0.88]) {
      canvas.drawCircle(center, radius * r, gap);
    }

    // The edge catches the light where the grooves do.
    final edge = math.max(0.8, radius * 0.008);
    canvas.drawCircle(
      center,
      radius - edge / 2,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = edge
        ..shader = SweepGradient(
          colors: [
            for (final alpha in const [0.35, 0.6, 0.12, 0.1, 0.55, 0.2, 0.35])
              ArtColors.lilac.withValues(alpha: alpha),
          ],
          stops: const [0, 0.1, 0.25, 0.45, 0.62, 0.8, 1],
        ).createShader(disc),
    );
  }

  /// How bright the light is from the label (0) to the edge (1).
  static double _fade(double t) => t < 0.12
      ? t / 0.12
      : t > 0.94
      ? (1 - t) / 0.06 * 0.6 + 0.4
      : 1;

  @override
  bool shouldRepaint(_DiscPainter oldDelegate) => false;
}

/// The paper label in the middle: a sunrise over the sea.
class _LabelPainter extends CustomPainter {
  const _LabelPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.shortestSide / 2 * _labelShare;
    canvas
      ..save()
      ..clipPath(
        Path()..addOval(Rect.fromCircle(center: center, radius: radius)),
      );
    paintSunrise(canvas, center, radius);
    canvas
      ..restore()
      ..drawCircle(
        center,
        math.max(1, radius * 0.075),
        Paint()..color = ArtColors.hole,
      );
  }

  @override
  bool shouldRepaint(_LabelPainter oldDelegate) => false;
}

/// Draws the sunrise of the label around [center], for a round picture of
/// [radius], which clips it: rays of two colors, the sun, and three waves.
void paintSunrise(Canvas canvas, Offset center, double radius) {
  final l = radius;
  canvas.drawRect(
    Rect.fromCircle(center: center, radius: l * 1.5),
    Paint()..color = ArtColors.pink,
  );
  final sun = Offset(0, 0.167 * l);
  final rays = Path();
  for (final degrees in const [-184, -164, -141, -116, -90, -64, -39, -16, 4]) {
    final angle = degrees * math.pi / 180;
    final along = Offset(math.cos(angle), math.sin(angle));
    final across = Offset(-along.dy, along.dx);
    // To the edge of the label, from the sun, which sits below its middle.
    final down = sun.dy * along.dy;
    final end = -down + math.sqrt(down * down - sun.dy * sun.dy + l * l);
    final half = end * 0.124;
    Offset at(double far, double side) =>
        center + sun + along * far + across * side;
    final (a, b, c) = (
      at(end - half * 0.55, half),
      at(end, half * 0.95),
      at(end, half * 0.4),
    );
    final (d, e, f) = (
      at(end, -half * 0.4),
      at(end, -half * 0.95),
      at(end - half * 0.55, -half),
    );
    rays
      ..moveTo(center.dx + sun.dx, center.dy + sun.dy)
      ..lineTo(a.dx, a.dy)
      ..quadraticBezierTo(b.dx, b.dy, c.dx, c.dy)
      ..lineTo(d.dx, d.dy)
      ..quadraticBezierTo(e.dx, e.dy, f.dx, f.dy)
      ..close();
  }
  canvas
    ..drawPath(rays, Paint()..color = ArtColors.peach)
    ..drawCircle(center + sun, 0.53 * l, Paint()..color = ArtColors.sun);
  for (final (top, swing, color) in const [
    (0.255, 0.045, ArtColors.pink),
    (0.34, 0.05, ArtColors.plum),
    (0.505, 0.062, ArtColors.pink),
    (0.605, 0.062, ArtColors.plum),
    (0.77, 0.05, ArtColors.pink),
    (0.86, 0.045, ArtColors.plum),
  ]) {
    final wave = Path()..moveTo(center.dx - l * 1.5, center.dy + l * 1.5);
    for (var x = -1.5; x <= 1.5; x += 0.04) {
      wave.lineTo(
        center.dx + x * l,
        center.dy + (top + swing * math.cos(2 * math.pi * x / 0.88)) * l,
      );
    }
    wave
      ..lineTo(center.dx + l * 1.5, center.dy + l * 1.5)
      ..close();
    canvas.drawPath(wave, Paint()..color = color);
  }
}

/// The record as the mark of the app, next to its name: a plain disc in the
/// color of the text, with an orange label.
class RecordMark extends StatelessWidget {
  const RecordMark({super.key});

  static const dimension = 28.0;

  @override
  Widget build(BuildContext context) {
    final c = WakemixColors.of(context);
    return ExcludeSemantics(
      child: CustomPaint(
        size: const Size.square(dimension),
        painter: _MarkPainter(disc: c.text, page: c.background),
      ),
    );
  }
}

class _MarkPainter extends CustomPainter {
  const _MarkPainter({required this.disc, required this.page});

  final Color disc;
  final Color page;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.shortestSide / 2;
    canvas
      ..drawCircle(center, radius, Paint()..color = disc)
      ..drawCircle(center, radius * 0.57, Paint()..color = ArtColors.mark)
      ..drawCircle(center, radius * 0.21, Paint()..color = ArtColors.plum)
      // The light on it, at the upper left.
      ..drawLine(
        center + Offset(-radius * 0.58, -radius * 0.44),
        center + Offset(-radius * 0.36, -radius * 0.66),
        Paint()
          ..strokeWidth = radius * 0.12
          ..strokeCap = StrokeCap.round
          ..color = page,
      );
  }

  @override
  bool shouldRepaint(_MarkPainter old) => old.disc != disc || old.page != page;
}

/// The small flat record at the start of an alarm row, in the color of one of
/// the three strengths ([tone], from 1 to 3), or grey when not [active].
/// Decoration only: the row says in words whether the alarm is on.
class RecordTile extends StatelessWidget {
  const RecordTile({required this.tone, required this.active, super.key});

  final int tone;
  final bool active;

  static const dimension = 42.0;

  @override
  Widget build(BuildContext context) {
    final c = WakemixColors.of(context);
    return ExcludeSemantics(
      child: CustomPaint(
        size: const Size.square(dimension),
        painter: _TilePainter(
          disc: active ? c.strength(tone) : c.textDisabled,
          ink: active ? c.onAccent : c.surface,
        ),
      ),
    );
  }
}

class _TilePainter extends CustomPainter {
  const _TilePainter({required this.disc, required this.ink});

  final Color disc;
  final Color ink;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.shortestSide / 2;
    canvas
      ..drawCircle(center, radius, Paint()..color = disc.withValues(alpha: 0.2))
      ..drawCircle(center, radius * 0.83, Paint()..color = disc)
      ..drawCircle(
        center,
        radius * 0.61,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2
          ..color = ink,
      )
      ..drawCircle(center, radius * 0.27, Paint()..color = ink)
      ..drawCircle(center, radius * 0.09, Paint()..color = disc);
  }

  @override
  bool shouldRepaint(_TilePainter old) => old.disc != disc || old.ink != ink;
}
