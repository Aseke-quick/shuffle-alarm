import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shuffle_alarm/core/ring_sequence.dart';
import 'package:shuffle_alarm/core/snooze.dart';
import 'package:shuffle_alarm/core/stop_place.dart';
import 'package:shuffle_alarm/design/components/hold_button.dart';
import 'package:shuffle_alarm/design/components/layout.dart';
import 'package:shuffle_alarm/design/components/mix_bars.dart';
import 'package:shuffle_alarm/design/components/record.dart';
import 'package:shuffle_alarm/design/components/time_text.dart';
import 'package:shuffle_alarm/design/components/wide_button.dart';
import 'package:shuffle_alarm/design/tokens.dart';
import 'package:shuffle_alarm/features/alarms/alarm_texts.dart';
import 'package:shuffle_alarm/features/alarms/alarms_screen.dart';
import 'package:shuffle_alarm/features/alarms/clock.dart';
import 'package:shuffle_alarm/features/alarms/tonight_mix.dart';
import 'package:shuffle_alarm/features/ringing/morning_card.dart';
import 'package:shuffle_alarm/features/ringing/morning_card_screen.dart';
import 'package:shuffle_alarm/features/ringing/ringing_controller.dart';
import 'package:shuffle_alarm/features/ringing/stop_moves.dart';
import 'package:shuffle_alarm/l10n/texts.dart';

/// The ringing screen (task 2.5), above everything else: a very big clock, the
/// record, which turns while a sound plays, the mix as bars with that sound
/// lit, and Snooze and Stop as two wide buttons, Stop the bigger. The app
/// opens it when a ring starts.
class RingingScreen extends ConsumerStatefulWidget {
  const RingingScreen({super.key});

  static const path = '/ringing';

  @override
  ConsumerState<RingingScreen> createState() => _RingingScreenState();
}

class _RingingScreenState extends ConsumerState<RingingScreen> {
  /// The ring it shows: the last one, so nothing jumps while the page closes.
  Ringing? _shown;

  /// Where Stop sits at this ring when "Stop moves" is on.
  late final StopPlace _stopPlace = ref.read(stopPlaceKeeperProvider).next();

  /// Runs a tap on Stop, Snooze or Close, then leaves the page: for the Morning
  /// card that a Stop left, or else for the page below.
  Future<void> _thenLeave(Future<void> Function() tap) async {
    await tap();
    if (!mounted) return;
    final card = ref.read(morningCardProvider) != null;
    if (context.canPop()) {
      if (card) {
        context.pushReplacement(MorningCardScreen.path);
      } else {
        context.pop();
      }
    } else {
      context.go(card ? MorningCardScreen.path : AlarmsScreen.path);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ringing = ref.watch(ringingProvider);
    // A new frame at each minute, for the clock.
    ref.watch(clockProvider);
    final now = ref.read(nowProvider)();
    final shown = _shown = ringing ?? _shown;
    final controller = ref.read(ringingProvider.notifier);
    final over = shown?.over ?? false;
    final playing = shown != null && shown.audible && !over;
    return PopScope(
      // Only Stop or Snooze ends a ring: Back would leave it ringing out of
      // sight.
      canPop: ringing == null,
      child: PageScaffold(
        glow: true,
        body: SafeArea(
          bottom: false,
          child: ContentWidth(
            child: LayoutBuilder(
              builder: (context, box) => SingleChildScrollView(
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: box.maxHeight),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: Layout.gutter,
                      vertical: Space.s16,
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        if (shown != null) _Alarm(shown),
                        _Clock(TimeOfDay.fromDateTime(now)),
                        if (_recordSize(context, box.maxHeight, shown)
                            case final size?)
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              vertical: Space.s16,
                            ),
                            child: Record(size: size, playing: playing),
                          )
                        else
                          const SizedBox(height: Space.s16),
                        _Mix(
                          round: controller.round,
                          playing: playing ? shown.sound?.id : null,
                        ),
                        const SizedBox(height: Space.s12),
                        if (shown != null)
                          _Sound(
                            ringing: shown,
                            onPlaySound: () =>
                                unawaited(controller.playSound()),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        bottomNavigationBar: BottomAction(
          child: Builder(
            builder: (context) {
              final moves = ref.watch(stopMovesProvider) && !over;
              // On a low screen, such as a phone on its side, the page needs
              // the room more than the buttons do.
              final low = MediaQuery.sizeOf(context).height < 600;
              final stopSize = low ? WideButtonSize.large : WideButtonSize.huge;
              final snooze = over
                  ? null
                  : WideButton.secondary(
                      label: tr.snoozeMinutes(defaultSnooze.inMinutes),
                      icon: Icons.bedtime_outlined,
                      size: low ? WideButtonSize.normal : WideButtonSize.large,
                      onPressed: ringing == null
                          ? null
                          : () => unawaited(_thenLeave(controller.snooze)),
                    );
              final hold = shown?.due.alarm.holdToStop ?? false;
              final stop = hold && !over
                  ? HoldButton(
                      label: tr.stop,
                      hint: tr.holdToStopHint,
                      size: stopSize,
                      onHeld: ringing == null
                          ? null
                          : () => unawaited(_thenLeave(controller.stop)),
                    )
                  : WideButton(
                      label: over ? tr.close : tr.stop,
                      leading: over ? null : const StopSquare(),
                      size: stopSize,
                      onPressed: ringing == null
                          ? null
                          : () => unawaited(_thenLeave(controller.stop)),
                    );
              final above = moves && _stopPlace.aboveSnooze;
              return Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (above) ...[
                    _placed(stop, moves ? _stopPlace.side : null),
                    const SizedBox(height: Space.s12),
                  ],
                  if (snooze != null) ...[
                    snooze,
                    const SizedBox(height: Space.s12),
                  ],
                  if (!above) _placed(stop, moves ? _stopPlace.side : null),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  /// How big the record is: at its best where the page is tall enough, smaller
  /// on a lower one, and none where it would be too small to enjoy. [height]
  /// is that of the page above the buttons, the rest a guess at what the
  /// texts take; a wrong one only makes the page scroll.
  static double? _recordSize(
    BuildContext context,
    double height,
    Ringing? shown,
  ) {
    final scale = MediaQuery.textScalerOf(context).scale(1);
    final named = shown?.due.alarm.label.isNotEmpty ?? false;
    final left = height - 264 - (110 + (named ? 36 : 0)) * scale;
    if (left < 120) return null;
    return left.clamp(120, Layout.isWide(context) ? 260 : 212);
  }

  /// Stop at full width, or, when it moves, a big button on [side].
  Widget _placed(Widget stop, StopSide? side) => side == null
      ? stop
      : Align(
          alignment: switch (side) {
            StopSide.left => Alignment.centerLeft,
            StopSide.center => Alignment.center,
            StopSide.right => Alignment.centerRight,
          },
          child: FractionallySizedBox(widthFactor: 0.62, child: stop),
        );
}

/// Above the clock: the alarm that rings, its time and its label.
class _Alarm extends StatelessWidget {
  const _Alarm(this.ringing);

  final Ringing ringing;

  @override
  Widget build(BuildContext context) {
    final alarm = ringing.due.alarm;
    final time = TimeOfDay(
      hour: alarm.time.hour,
      minute: alarm.time.minute,
    ).format(context);
    final theme = Theme.of(context).textTheme;
    return Column(
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const ExcludeSemantics(
              child: Icon(Icons.notifications_active_outlined, size: 22),
            ),
            const SizedBox(width: Space.s8 + 2),
            Flexible(
              child: Text(
                tr.alarmPill(time),
                style: theme.titleMedium,
                textAlign: TextAlign.center,
              ),
            ),
          ],
        ),
        if (alarm.label.isNotEmpty) ...[
          const SizedBox(height: Space.s4),
          Text(
            alarm.label,
            style: theme.titleLarge,
            textAlign: TextAlign.center,
          ),
        ],
      ],
    );
  }
}

/// The sounds of the ring as bars, in play order, with the one that plays
/// lit. Nothing before the ring has its sounds.
class _Mix extends StatelessWidget {
  const _Mix({required this.round, required this.playing});

  final List<RingClip> round;

  /// The id of the sound that plays, or null while none does.
  final String? playing;

  static const _height = 44.0;

  @override
  Widget build(BuildContext context) {
    final index = round.indexWhere((clip) => clip.sound.id == playing);
    return SizedBox(
      width: 320,
      // As tall without a lit bar, so nothing jumps between two sounds.
      height: _height + MixBars.dotSpace,
      child: round.isEmpty
          ? null
          : Align(
              alignment: Alignment.topCenter,
              child: MixBars(
                segments: mixSegmentsOf(round),
                active: index < 0 ? null : index,
                height: _height,
              ),
            ),
    );
  }
}

/// The time now, large, with the AM or PM after it. Screen readers hear it
/// whole.
class _Clock extends StatelessWidget {
  const _Clock(this.time);

  final TimeOfDay time;

  @override
  Widget build(BuildContext context) {
    final (clock, period) = timeParts(context, time);
    final theme = Theme.of(context).textTheme;
    return Semantics(
      container: true,
      label: time.format(context),
      excludeSemantics: true,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Text(
              clock,
              style: theme.displayLarge!.copyWith(
                fontSize: Layout.isWide(context)
                    ? TypeScale.heroWide
                    : TypeScale.ringClock,
              ),
            ),
            if (period != null) ...[
              const SizedBox(width: Space.s8),
              Text(period, style: theme.titleLarge!.copyWith(fontSize: 25)),
            ],
          ],
        ),
      ),
    );
  }
}

/// Below the clock: the sound that plays, or why none does.
class _Sound extends StatelessWidget {
  const _Sound({required this.ringing, required this.onPlaySound});

  final Ringing ringing;
  final VoidCallback onPlaySound;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = WakemixColors.of(context);
    final sound = ringing.sound;
    if (ringing.over) {
      return Text(
        tr.rangNobodyStopped(defaultRingCap.inMinutes),
        style: theme.textTheme.bodyLarge,
        textAlign: TextAlign.center,
      );
    }
    if (!ringing.audible) {
      return Column(
        children: [
          Text(
            tr.soundDidNotPlay,
            style: theme.textTheme.bodyLarge,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: Space.s12),
          WideButton.secondary(
            label: tr.playSound,
            icon: Icons.volume_up_outlined,
            onPressed: onPlaySound,
          ),
        ],
      );
    }
    if (sound == null) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          tr.nowPlaying,
          style: theme.textTheme.bodyMedium!.copyWith(color: c.textMuted),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 2),
        AnimatedSwitcher(
          duration: Motion.of(context, Motion.medium),
          child: Text(
            soundTitle(sound),
            key: ValueKey(sound.id),
            style: theme.textTheme.headlineMedium,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}
