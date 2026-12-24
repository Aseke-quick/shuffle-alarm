import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'package:shuffle_alarm/design/components/month_calendar.dart';
import 'package:shuffle_alarm/design/tokens.dart';

/// One bar of a [BarChart].
@immutable
class ChartBar {
  const ChartBar({
    this.value,
    this.label = '',
    this.mark = MorningMark.gotUp,
    this.missed = false,
  });

  /// How tall the bar is, in the unit of the lines. Null for no bar.
  final double? value;

  /// Under the bar, such as "M" or "15". Empty for none.
  final String label;

  /// How the morning went, for the color of the bar.
  final MorningMark mark;

  /// Whether to put the sign of a missed morning over the bar, or on the base
  /// line without a bar.
  final bool missed;
}

/// A line across a [BarChart] at [value], such as "3 min".
@immutable
class ChartLine {
  const ChartLine(this.value, this.label);

  final double value;
  final String label;
}

/// A row of bars over a base line, with dashed [lines] to read them by.
/// Decoration for screen readers, which get [semanticsLabel]: what the chart
/// says, in words.
class BarChart extends StatelessWidget {
  const BarChart({
    required this.bars,
    required this.semanticsLabel,
    this.lines = const [],
    this.height = 104,
    super.key,
  });

  final List<ChartBar> bars;
  final String semanticsLabel;

  /// From the lowest to the highest, without the base line. The highest value,
  /// of a line or a bar, is at the top of the chart.
  final List<ChartLine> lines;

  /// The height from the base line to the top.
  final double height;

  @override
  Widget build(BuildContext context) {
    final c = WakemixColors.of(context);
    final labels = Theme.of(context).textTheme.labelSmall!
        .copyWith(color: c.textMuted);
    // The bars do not grow with the text, so their labels cannot either.
    Widget label(String text, TextAlign align) => Text(
      text,
      textAlign: align,
      maxLines: 1,
      softWrap: false,
      overflow: TextOverflow.visible,
      style: labels,
      textScaler: TextScaler.noScaling,
    );
    final top = [
      for (final bar in bars) bar.value ?? 0,
      for (final line in lines) line.value,
    ].fold<double>(0, math.max);
    double up(double value) => top == 0 ? 0 : height * value / top;
    final gap = bars.length > 14 ? 2.0 : 12.0;
    // Half a label above the highest line.
    const head = 10.0;
    final marks = [const ChartLine(0, '0'), ...lines];
    return Semantics(
      container: true,
      image: true,
      label: semanticsLabel,
      child: ExcludeSemantics(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (lines.isNotEmpty) ...[
              SizedBox(
                width: 42,
                height: head + height + head,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    for (final line in marks)
                      Positioned(
                        right: 0,
                        bottom: head + up(line.value) - 7,
                        child: label(line.label, TextAlign.end),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: Space.s8),
            ],
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CustomPaint(
                    painter: _LinesPainter(
                      heights: [for (final line in lines) up(line.value)],
                      color: c.outline,
                    ),
                    child: SizedBox(
                      height: head + height,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          for (final bar in bars)
                            Expanded(
                              child: Padding(
                                padding: EdgeInsets.symmetric(
                                  horizontal: gap / 2,
                                ),
                                child: _Bar(
                                  bar: bar,
                                  height: bar.value == null
                                      ? 0
                                      : math.max(3, up(bar.value!)),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: Space.s8),
                  Row(
                    children: [
                      for (final bar in bars)
                        Expanded(child: label(bar.label, TextAlign.center)),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Bar extends StatelessWidget {
  const _Bar({required this.bar, required this.height});

  final ChartBar bar;
  final double height;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        if (bar.missed) ...[
          const MorningSign(MorningMark.missed, size: 7),
          const SizedBox(height: Space.s4),
        ],
        if (bar.value != null)
          Container(
            constraints: const BoxConstraints(maxWidth: 28),
            height: height,
            decoration: BoxDecoration(
              color: WakemixColors.of(context).morning(bar.mark),
              borderRadius: const BorderRadius.all(Radius.circular(4)),
            ),
          ),
      ],
    );
  }
}

/// The base line, and a dashed line at each of the [heights] above it.
class _LinesPainter extends CustomPainter {
  const _LinesPainter({required this.heights, required this.color});

  final List<double> heights;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1;
    canvas.drawLine(
      size.bottomLeft(Offset.zero),
      Offset(size.width, size.height),
      paint,
    );
    for (final height in heights) {
      final y = size.height - height;
      for (var x = 0.0; x < size.width; x += 8) {
        canvas.drawLine(
          Offset(x, y),
          Offset(math.min(x + 4, size.width), y),
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_LinesPainter old) =>
      old.color != color || old.heights.toString() != heights.toString();
}
