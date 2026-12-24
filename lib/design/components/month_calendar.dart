import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'package:shuffle_alarm/design/fonts.dart';
import 'package:shuffle_alarm/design/tokens.dart';

/// A month of the calendar, Monday first, with a mark on some of its days.
///
/// A marked day is a tile in the color of its mark, with the sign of the mark
/// under the number, so it is never told by color alone. The [selected] day
/// has a ring; the days after [today] are quiet. Every day is a button that
/// screen readers call by [dayLabel].
class MonthCalendar extends StatelessWidget {
  const MonthCalendar({
    required this.month,
    required this.marks,
    required this.dayLabel,
    required this.onDaySelected,
    required this.onPrevious,
    required this.onNext,
    this.selected,
    this.today,
    this.previousLabel = 'Previous month',
    this.nextLabel = 'Next month',
    super.key,
  });

  /// Any time in the month to show.
  final DateTime month;

  /// How the morning of a day of the month went. A day without one is plain.
  final Map<int, MorningMark> marks;

  /// What screen readers call a day, such as "Saturday, November 14, snoozed".
  final String Function(int day) dayLabel;
  final ValueChanged<int> onDaySelected;

  /// Goes to the month before. Null when there is none to go to.
  final VoidCallback? onPrevious;

  /// Goes to the month after. Null when there is none to go to.
  final VoidCallback? onNext;

  /// What the two arrows are called.
  final String previousLabel;
  final String nextLabel;

  /// The chosen day of the month, if it is in this month.
  final int? selected;

  /// Today's day of the month, if today is in this month.
  final int? today;

  /// The least height of a day: a touch target.
  static const dayHeight = 44.0;

  @override
  Widget build(BuildContext context) {
    final c = WakemixColors.of(context);
    final theme = Theme.of(context).textTheme;
    final localizations = MaterialLocalizations.of(context);
    final first = DateTime(month.year, month.month);
    final days = DateTime(month.year, month.month + 1, 0).day;
    // Empty places before the first day: Monday is the first column.
    final lead = first.weekday - DateTime.monday;
    final rows = ((lead + days) / DateTime.daysPerWeek).ceil();
    // "S", "M", …, from Sunday.
    final names = localizations.narrowWeekdays;

    Widget day(int number) {
      final mark = marks[number];
      final isSelected = number == selected;
      final later = today != null && number > today!;
      final color = mark != null
          ? c.morning(mark)
          : later
          ? c.textMuted
          : c.text;
      return Semantics(
        button: true,
        selected: isSelected,
        label: dayLabel(number),
        onTap: () => onDaySelected(number),
        excludeSemantics: true,
        child: InkResponse(
          onTap: () => onDaySelected(number),
          radius: dayHeight / 2,
          child: Center(
            child: Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: mark == null ? null : c.morningFill(mark),
                borderRadius: const BorderRadius.all(
                  Radius.circular(Corners.inner),
                ),
                border: isSelected ? Border.all(color: color, width: 2) : null,
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    '$number',
                    style: mark != null || isSelected || number == today
                        ? WakemixFonts.headingStyle(
                            size: TypeScale.label,
                            height: 1.15,
                            color: color,
                          )
                        : theme.labelMedium!.copyWith(color: color),
                    // A tile has no room for bigger text.
                    textScaler: TextScaler.noScaling,
                  ),
                  if (mark != null) ...[
                    const SizedBox(height: 3),
                    MorningSign(mark),
                  ],
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            const SizedBox(width: Space.s8),
            Expanded(
              child: Semantics(
                header: true,
                child: Text(
                  localizations.formatMonthYear(first),
                  style: theme.titleLarge!.copyWith(fontSize: 20),
                ),
              ),
            ),
            IconButton(
              onPressed: onPrevious,
              tooltip: previousLabel,
              icon: const Icon(Icons.chevron_left),
            ),
            IconButton(
              onPressed: onNext,
              tooltip: nextLabel,
              icon: const Icon(Icons.chevron_right),
            ),
          ],
        ),
        const SizedBox(height: Space.s4),
        ExcludeSemantics(
          child: Row(
            children: [
              for (var column = 0; column < DateTime.daysPerWeek; column++)
                Expanded(
                  child: Center(
                    child: Text(
                      names[(column + 1) % DateTime.daysPerWeek],
                      style: theme.labelMedium!.copyWith(color: c.textMuted),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: Space.s4),
        for (var row = 0; row < rows; row++)
          SizedBox(
            height: dayHeight,
            child: Row(
              children: [
                for (var column = 0; column < DateTime.daysPerWeek; column++)
                  Expanded(
                    child: switch (row * DateTime.daysPerWeek +
                        column -
                        lead +
                        1) {
                      final number when number >= 1 && number <= days => day(
                        number,
                      ),
                      _ => const SizedBox.shrink(),
                    },
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

/// The sign of a morning: a dot when it went well, a diamond with a Snooze,
/// a cross when it was missed.
class MorningSign extends StatelessWidget {
  const MorningSign(this.mark, {this.size = 5, super.key});

  final MorningMark mark;
  final double size;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size.square(size),
    painter: _SignPainter(mark, WakemixColors.of(context).morning(mark)),
  );
}

class _SignPainter extends CustomPainter {
  const _SignPainter(this.mark, this.color);

  final MorningMark mark;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final half = size.shortestSide / 2;
    final paint = Paint()..color = color;
    switch (mark) {
      case MorningMark.gotUp:
        canvas.drawCircle(center, half, paint);
      case MorningMark.snoozed:
        final side = half * math.sqrt2;
        canvas
          ..save()
          ..translate(center.dx, center.dy)
          ..rotate(math.pi / 4)
          ..drawRect(
            Rect.fromCenter(center: Offset.zero, width: side, height: side),
            paint,
          )
          ..restore();
      case MorningMark.missed:
        paint
          ..strokeWidth = math.max(1.6, half * 0.45)
          ..strokeCap = StrokeCap.round;
        canvas
          ..drawLine(
            center + Offset(-half, -half),
            center + Offset(half, half),
            paint,
          )
          ..drawLine(
            center + Offset(half, -half),
            center + Offset(-half, half),
            paint,
          );
    }
  }

  @override
  bool shouldRepaint(_SignPainter old) =>
      old.mark != mark || old.color != color;
}
