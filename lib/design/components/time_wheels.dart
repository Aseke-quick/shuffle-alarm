import 'dart:async';
import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'package:shuffle_alarm/design/components/segmented_keys.dart';
import 'package:shuffle_alarm/design/tokens.dart';

/// The time wheels: one wheel for the hours and one for the minutes, with the
/// chosen [time] big in a band in the middle.
///
/// - Dragging or scrolling a wheel turns it, and it settles on a value. Each
///   wheel goes round: after 59 comes 00.
/// - On a device that shows 12-hour time, AM and PM are two keys next to the
///   wheels.
/// - "Type the time" opens keyboard entry: the time picker in input mode.
/// - The arrow keys change the time by 1 minute, Page Up and Page Down by
///   1 hour.
/// - Screen readers get one adjustable value, such as "6:45 AM", with
///   increase and decrease.
/// - On phones, a light haptic tick marks each value that passes.
class TimeWheels extends StatefulWidget {
  const TimeWheels({
    required this.time,
    required this.onChanged,
    this.label = 'Alarm time',
    this.typeLabel = 'Type the time',
    super.key,
  });

  final TimeOfDay time;
  final ValueChanged<TimeOfDay> onChanged;

  /// What screen readers call the wheels.
  final String label;

  /// The text of the button that opens keyboard entry.
  final String typeLabel;

  /// The height of one value of a wheel.
  static const itemExtent = 66.0;

  /// The font size of the values above and below the chosen one, which is at
  /// [TypeScale.hero].
  static const otherSize = 26.0;

  /// The height of the band of the chosen value.
  static const bandHeight = 82.0;

  /// The height of the wheels: the chosen value and one above and below.
  static const double height = itemExtent * 2.8;

  @override
  State<TimeWheels> createState() => _TimeWheelsState();
}

class _TimeWheelsState extends State<TimeWheels> {
  late FixedExtentScrollController _hours;
  late FixedExtentScrollController _minutes;
  var _showFocus = false;

  /// Whether a change of the wheels comes from the widget moving them to a
  /// new [TimeWheels.time], not from a finger.
  var _syncing = false;

  /// The time it reported last, in minutes after midnight, until the parent
  /// builds it again: two changes in one frame, such as two key presses,
  /// then add up.
  int? _reported;

  int get _minuteOfDay =>
      _reported ??
      widget.time.hour * TimeOfDay.minutesPerHour + widget.time.minute;

  @override
  void initState() {
    super.initState();
    _hours = FixedExtentScrollController(initialItem: widget.time.hour);
    _minutes = FixedExtentScrollController(initialItem: widget.time.minute);
  }

  @override
  void didUpdateWidget(TimeWheels oldWidget) {
    super.didUpdateWidget(oldWidget);
    _reported = null;
    if (oldWidget.time == widget.time) return;
    // After the frame: a wheel cannot move while it is laid out.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _syncing = true;
      _turnTo(_hours, widget.time.hour, TimeOfDay.hoursPerDay);
      _turnTo(_minutes, widget.time.minute, TimeOfDay.minutesPerHour);
      _syncing = false;
    });
  }

  @override
  void dispose() {
    _hours.dispose();
    _minutes.dispose();
    super.dispose();
  }

  /// Turns the wheel of [controller] the short way round to [value], one of
  /// [count] values.
  void _turnTo(FixedExtentScrollController controller, int value, int count) {
    if (!controller.hasClients) return;
    final item = controller.selectedItem;
    final step =
        (value - item % count + count + count ~/ 2) % count - count ~/ 2;
    if (step != 0) controller.jumpToItem(item + step);
  }

  /// Changes the time to [minutes] after midnight, any number of days before
  /// or after.
  void _moveTo(int minutes) {
    final time = minutes % Duration.minutesPerDay;
    if (time == _minuteOfDay) return;
    _reported = time;
    widget.onChanged(
      TimeOfDay(
        hour: time ~/ TimeOfDay.minutesPerHour,
        minute: time % TimeOfDay.minutesPerHour,
      ),
    );
  }

  void _step(int minutes) => _moveTo(_minuteOfDay + minutes);

  void _hourTurned(int item) {
    if (_syncing) return;
    _tick();
    _moveTo(
      item % TimeOfDay.hoursPerDay * TimeOfDay.minutesPerHour +
          _minuteOfDay % TimeOfDay.minutesPerHour,
    );
  }

  void _minuteTurned(int item) {
    if (_syncing) return;
    _tick();
    _moveTo(
      _minuteOfDay -
          _minuteOfDay % TimeOfDay.minutesPerHour +
          item % TimeOfDay.minutesPerHour,
    );
  }

  String _format(int minutes) {
    final time = minutes % Duration.minutesPerDay;
    return TimeOfDay(
      hour: time ~/ TimeOfDay.minutesPerHour,
      minute: time % TimeOfDay.minutesPerHour,
    ).format(context);
  }

  /// A light haptic tick, on phones only.
  void _tick() {
    if (defaultTargetPlatform
        case TargetPlatform.android || TargetPlatform.iOS) {
      unawaited(HapticFeedback.selectionClick());
    }
  }

  Future<void> _type() async {
    final typed = await showDialog<TimeOfDay>(
      context: context,
      animationStyle: Motion.styleOf(context),
      builder: (context) => TimePickerDialog(
        initialTime: widget.time,
        initialEntryMode: TimePickerEntryMode.inputOnly,
      ),
    );
    if (typed == null || !mounted) return;
    _moveTo(typed.hour * TimeOfDay.minutesPerHour + typed.minute);
  }

  @override
  Widget build(BuildContext context) {
    final c = WakemixColors.of(context);
    // As the device shows a time: with AM and PM, or 24 hours.
    final twelveHour =
        !MediaQuery.alwaysUse24HourFormatOf(context) &&
        MaterialLocalizations.of(context).timeOfDayFormat() ==
            TimeOfDayFormat.h_colon_mm_space_a;
    final localizations = MaterialLocalizations.of(context);
    final digits = Theme.of(context).textTheme.displayLarge!;
    String hourText(int hour) {
      if (!twelveHour) return hour.toString().padLeft(2, '0');
      final ofPeriod = hour % TimeOfDay.hoursPerPeriod;
      return '${ofPeriod == 0 ? TimeOfDay.hoursPerPeriod : ofPeriod}';
    }

    Widget wheel({
      required FixedExtentScrollController controller,
      required int count,
      required String Function(int value) text,
      required ValueChanged<int> onTurned,
    }) => SizedBox(
      width: 112,
      child: ListWheelScrollView.useDelegate(
        controller: controller,
        itemExtent: TimeWheels.itemExtent,
        physics: const FixedExtentScrollPhysics(),
        // Nearly flat: the size of a value says how far it is.
        diameterRatio: 6,
        perspective: 0.0001,
        onSelectedItemChanged: onTurned,
        // No child count: it goes round, below zero too.
        childDelegate: ListWheelChildBuilderDelegate(
          builder: (context, index) => _WheelValue(
            text: text(index % count),
            style: digits,
            index: index,
            controller: controller,
          ),
        ),
      ),
    );

    final wheels = SizedBox(
      height: TimeWheels.height,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // The band of the chosen value.
          Container(
            height: TimeWheels.bandHeight,
            padding: const EdgeInsets.symmetric(horizontal: Space.s12),
            decoration: BoxDecoration(
              color: c.tint,
              border: Border.all(
                color: _showFocus ? c.accent : c.tint,
                width: 2,
              ),
              borderRadius: const BorderRadius.all(
                Radius.circular(Corners.key),
              ),
            ),
            child: const Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [_SoundMark(), _SoundMark()],
            ),
          ),
          ExcludeSemantics(
            child: ScrollConfiguration(
              // A mouse drags a wheel too, as a finger does.
              behavior: ScrollConfiguration.of(context).copyWith(
                dragDevices: PointerDeviceKind.values.toSet(),
                scrollbars: false,
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  wheel(
                    controller: _hours,
                    count: TimeOfDay.hoursPerDay,
                    text: hourText,
                    onTurned: _hourTurned,
                  ),
                  Text(
                    ':',
                    style: digits.copyWith(color: c.accentText),
                    textScaler: TextScaler.noScaling,
                  ),
                  wheel(
                    controller: _minutes,
                    count: TimeOfDay.minutesPerHour,
                    text: (minute) => minute.toString().padLeft(2, '0'),
                    onTurned: _minuteTurned,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Semantics(
          container: true,
          label: widget.label,
          value: _format(_minuteOfDay),
          increasedValue: _format(_minuteOfDay + 1),
          decreasedValue: _format(_minuteOfDay - 1),
          onIncrease: () => _step(1),
          onDecrease: () => _step(-1),
          child: FocusableActionDetector(
            onShowFocusHighlight: (show) => setState(() => _showFocus = show),
            shortcuts: const {
              SingleActivator(LogicalKeyboardKey.arrowUp): _StepIntent(1),
              SingleActivator(LogicalKeyboardKey.arrowRight): _StepIntent(1),
              SingleActivator(LogicalKeyboardKey.arrowDown): _StepIntent(-1),
              SingleActivator(LogicalKeyboardKey.arrowLeft): _StepIntent(-1),
              SingleActivator(LogicalKeyboardKey.pageUp): _StepIntent(
                TimeOfDay.minutesPerHour,
              ),
              SingleActivator(LogicalKeyboardKey.pageDown): _StepIntent(
                -TimeOfDay.minutesPerHour,
              ),
            },
            actions: {
              _StepIntent: CallbackAction<_StepIntent>(
                onInvoke: (intent) => _step(intent.minutes),
              ),
            },
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: wheels,
            ),
          ),
        ),
        const SizedBox(height: Space.s8),
        SizedBox(
          width: double.infinity,
          child: Wrap(
            alignment: twelveHour
                ? WrapAlignment.spaceBetween
                : WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: Space.s8,
            runSpacing: Space.s8,
            children: [
              if (twelveHour)
                SegmentedKeys<DayPeriod>(
                  keys: {
                    DayPeriod.am: localizations.anteMeridiemAbbreviation,
                    DayPeriod.pm: localizations.postMeridiemAbbreviation,
                  },
                  selected: widget.time.period,
                  onSelected: (period) {
                    if (period == widget.time.period) return;
                    _step(
                      period == DayPeriod.pm
                          ? TimeOfDay.hoursPerPeriod * TimeOfDay.minutesPerHour
                          : -TimeOfDay.hoursPerPeriod *
                                TimeOfDay.minutesPerHour,
                    );
                  },
                ),
              TextButton.icon(
                onPressed: _type,
                icon: const Icon(Icons.keyboard_outlined, size: 22),
                label: Text(widget.typeLabel),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// One value of a wheel: big and bright in the band, small and quiet away
/// from it, and in between while the wheel turns.
class _WheelValue extends StatelessWidget {
  const _WheelValue({
    required this.text,
    required this.style,
    required this.index,
    required this.controller,
  });

  final String text;
  final TextStyle style;
  final int index;
  final FixedExtentScrollController controller;

  @override
  Widget build(BuildContext context) {
    final c = WakemixColors.of(context);
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final place = controller.offset / TimeWheels.itemExtent;
        final near = (1 - (place - index).abs()).clamp(0.0, 1.0);
        const small = TimeWheels.otherSize / TypeScale.hero;
        // The big value is taller than its place on the wheel.
        return OverflowBox(
          maxHeight: TimeWheels.bandHeight,
          child: Transform.scale(
            scale: small + (1 - small) * near,
            child: Center(
              child: Text(
                text,
                style: style.copyWith(
                  color: Color.lerp(c.textMuted, c.text, near),
                ),
                // Big already: they do not grow with the text scale.
                textScaler: TextScaler.noScaling,
              ),
            ),
          ),
        );
      },
    );
  }
}

/// A small sound wave at each end of the band. Decoration.
class _SoundMark extends StatelessWidget {
  const _SoundMark();

  @override
  Widget build(BuildContext context) {
    final color = WakemixColors.of(context).accentText;
    return ExcludeSemantics(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (index, height) in const [12.0, 25.0, 10.0].indexed)
            Container(
              width: 2.5,
              height: height,
              margin: EdgeInsets.only(left: index == 0 ? 0 : 4),
              decoration: BoxDecoration(
                color: color,
                borderRadius: const BorderRadius.all(Radius.circular(2)),
              ),
            ),
        ],
      ),
    );
  }
}

class _StepIntent extends Intent {
  const _StepIntent(this.minutes);

  final int minutes;
}
