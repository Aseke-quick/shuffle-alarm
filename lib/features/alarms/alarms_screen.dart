import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shuffle_alarm/core/bedtime.dart';
import 'package:shuffle_alarm/core/models/alarm.dart';
import 'package:shuffle_alarm/core/next_ring.dart';
import 'package:shuffle_alarm/data/providers.dart';
import 'package:shuffle_alarm/design/components/alarm_track_row.dart';
import 'package:shuffle_alarm/design/components/enter_motion.dart';
import 'package:shuffle_alarm/design/components/info_tile.dart';
import 'package:shuffle_alarm/design/components/layout.dart';
import 'package:shuffle_alarm/design/components/mix_bars.dart';
import 'package:shuffle_alarm/design/components/next_alarm_card.dart';
import 'package:shuffle_alarm/design/components/section_label.dart';
import 'package:shuffle_alarm/design/components/wide_button.dart';
import 'package:shuffle_alarm/design/components/wordmark.dart';
import 'package:shuffle_alarm/design/tokens.dart';
import 'package:shuffle_alarm/features/alarms/alarm_editor_screen.dart';
import 'package:shuffle_alarm/features/alarms/alarm_texts.dart';
import 'package:shuffle_alarm/features/alarms/alarm_writes.dart';
import 'package:shuffle_alarm/features/alarms/arm_card.dart';
import 'package:shuffle_alarm/features/alarms/clock.dart';
import 'package:shuffle_alarm/features/alarms/database_error_view.dart';
import 'package:shuffle_alarm/features/alarms/tonight_mix.dart';
import 'package:shuffle_alarm/features/alarms/tonight_mix_screen.dart';
import 'package:shuffle_alarm/features/ringing/snooze_cards.dart';
import 'package:shuffle_alarm/features/settings/permissions_card.dart';
import 'package:shuffle_alarm/features/settings/settings_button.dart';
import 'package:shuffle_alarm/l10n/texts.dart';

/// The Alarms tab: the cover of the next alarm with its mix and bedtime,
/// every alarm by time of day, and the New alarm button. Tapping an alarm
/// changes it. Two columns under the cover on a wide screen.
class AlarmsScreen extends ConsumerWidget {
  const AlarmsScreen({super.key});

  static const path = '/alarms';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final alarms = ref.watch(alarmsProvider);
    return TabPage(
      title: const Wordmark(),
      actions: const [SettingsButton()],
      body: switch (alarms) {
        // Also while Riverpod tries again, so the error stays in sight.
        AsyncValue(:final error?) => DatabaseErrorView(error: error),
        AsyncValue(value: final alarms?) => _Alarms(alarms: alarms),
        _ => const Center(child: CircularProgressIndicator()),
      },
    );
  }
}

class _Alarms extends StatelessWidget {
  const _Alarms({required this.alarms});

  final List<Alarm> alarms;

  @override
  Widget build(BuildContext context) {
    // Only once the alarms are there: without the database, a new alarm
    // could not be saved.
    void newAlarm() => unawaited(context.push(AlarmEditorScreen.newPath));
    // What asks for something comes first.
    final notices = [
      const SnoozeCards(),
      PermissionsCard(hasAlarms: alarms.isNotEmpty),
      ArmCard(alarms: alarms),
    ];
    if (Layout.isWide(context)) {
      return ContentWidth(
        wide: true,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            Layout.wideGutter - Layout.gutter,
            Layout.wideGutter,
            Layout.wideGutter - Layout.gutter,
            Space.s24,
          ),
          children: [
            _Cover(alarms: alarms),
            const SizedBox(height: Space.s20),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  flex: 2,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ...notices,
                      _Tonight(alarms: alarms),
                      KeepOpenNote(alarms: alarms),
                    ],
                  ),
                ),
                Expanded(
                  flex: 3,
                  child: _Tracklist(
                    alarms: alarms,
                    action: FilledButton.icon(
                      onPressed: newAlarm,
                      icon: const Icon(Icons.add, size: 20),
                      label: Text(tr.newAlarm),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    }
    return Column(
      children: [
        Expanded(
          child: ContentWidth(
            child: ListView(
              children: [
                ...notices,
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: Space.s4),
                  child: _Cover(alarms: alarms),
                ),
                _Tonight(alarms: alarms),
                KeepOpenNote(alarms: alarms),
                _Tracklist(alarms: alarms),
                const SizedBox(height: Space.s8),
              ],
            ),
          ),
        ),
        BottomAction(
          child: WideButton(
            label: tr.newAlarm,
            icon: Icons.add,
            onPressed: newAlarm,
          ),
        ),
      ],
    );
  }
}

/// The cover of the alarm that rings next, which opens its mix; one that says
/// so when no alarm is on.
class _Cover extends ConsumerWidget {
  const _Cover({required this.alarms});

  final List<Alarm> alarms;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.watch(clockProvider);
    final next = soonestRing(alarms, now);
    const gutter = EdgeInsets.symmetric(horizontal: Layout.gutter);
    if (next == null) {
      return Padding(
        padding: gutter,
        child: NextAlarmCard(
          tagLabel: tr.nextAlarm,
          title: tr.noAlarmSet,
          note: alarms.isEmpty ? tr.tapNewAlarm : null,
          semanticsLabel: alarms.isEmpty
              ? '${tr.noAlarmSet}\n${tr.tapNewAlarm}'
              : tr.noAlarmSet,
        ),
      );
    }
    final (:alarm, :ring) = next;
    final time = TimeOfDay(hour: alarm.time.hour, minute: alarm.time.minute);
    final countdown = countdownText(ring.difference(now));
    final sounds = _mixOf(ref, next)?.round.length;
    return Padding(
      padding: gutter,
      child: NextAlarmCard(
        tagLabel: tr.nextAlarm,
        time: time,
        countdown: countdown,
        details: alarmDetails(alarm),
        onTap: sounds == null ? null : () => _openMix(context),
        semanticsLabel: [
          tr.nextAlarmAt(time.format(context), countdown),
          if (sounds != null) tr.tonightsMixWith(soundCount(sounds)),
        ].join('. '),
      ),
    );
  }
}

/// Tonight's mix of the alarm that rings next, and when to go to bed for it;
/// nothing when no alarm is on.
class _Tonight extends ConsumerWidget {
  const _Tonight({required this.alarms});

  final List<Alarm> alarms;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.watch(clockProvider);
    final next = soonestRing(alarms, now);
    if (next == null) return const SizedBox.shrink();
    final mix = _mixOf(ref, next);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        Layout.gutter,
        Space.s4,
        Layout.gutter,
        Space.s4,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (mix != null) ...[
            // The cover says it all to a screen reader and a keyboard.
            ExcludeSemantics(
              child: InfoTile(
                label: mixCaption(mix.round.length),
                icon: Icons.arrow_outward,
                onTap: () => _openMix(context),
                child: MixBars(
                  segments: mixSegmentsOf(mix.round),
                  height: Layout.isWide(context) ? 48 : 20,
                ),
              ),
            ),
            const SizedBox(height: Space.s8 + 2),
          ],
          InfoTile(
            label: tr.bedtime,
            icon: Icons.bedtime_outlined,
            tinted: true,
            text: sleepText(
              sleepAdvice(ring: next.ring, now: now),
              now: now,
              clock: (time) => TimeOfDay.fromDateTime(time).format(context),
            ),
          ),
        ],
      ),
    );
  }
}

/// The mix of the [next] ring only: another one may still show for a moment.
TonightMix? _mixOf(WidgetRef ref, ({Alarm alarm, DateTime ring}) next) => ref
    .watch(tonightMixProvider)
    .value
    ?.takeIf(alarm: next.alarm, ring: next.ring);

void _openMix(BuildContext context) =>
    unawaited(context.push(TonightMixScreen.path));

/// "All alarms" and every alarm, by time of day; nothing without alarms,
/// unless it has an [action] to show. An alarm that comes in while the list
/// is open, such as one just added, moves in.
class _Tracklist extends StatefulWidget {
  const _Tracklist({required this.alarms, this.action});

  final List<Alarm> alarms;

  /// At the end of the title, such as the New alarm button of a wide page.
  final Widget? action;

  @override
  State<_Tracklist> createState() => _TracklistState();
}

class _TracklistState extends State<_Tracklist> {
  /// The ids of the alarms shown so far.
  late final Set<String> _shown;

  /// The ids of the alarms that came in after the list first showed.
  final _added = <String>{};

  @override
  void initState() {
    super.initState();
    _shown = {for (final alarm in widget.alarms) alarm.id};
  }

  @override
  void didUpdateWidget(_Tracklist oldWidget) {
    super.didUpdateWidget(oldWidget);
    for (final alarm in widget.alarms) {
      if (_shown.add(alarm.id)) _added.add(alarm.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final alarms = widget.alarms;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (alarms.isNotEmpty || widget.action != null)
          SectionLabel(
            tr.allAlarms,
            trailing: alarms.isEmpty ? null : '${alarms.length}',
            action: widget.action,
          ),
        for (final (index, alarm) in alarms.indexed)
          EnterMotion(
            key: ValueKey(alarm.id),
            animate: _added.contains(alarm.id),
            child: AlarmTile(alarm: alarm, tone: 1 + index % 3),
          ),
      ],
    );
  }
}

/// One alarm in the list: its time, label and repeat days, when it rings
/// next, and its switch.
class AlarmTile extends ConsumerWidget {
  const AlarmTile({required this.alarm, this.tone = 1, super.key});

  final Alarm alarm;

  /// The color of its small record, from 1 to 3.
  final int tone;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.watch(clockProvider);
    final ring = nextRing(alarm, now);
    final time = TimeOfDay(hour: alarm.time.hour, minute: alarm.time.minute);
    return AlarmTrackRow(
      time: time,
      details: alarmDetails(alarm),
      status: ring == null ? tr.off : ringsIn(ring.difference(now)),
      enabled: alarm.enabled,
      tone: tone,
      switchLabel: tr.alarmAt(time.format(context)),
      onTap: () => unawaited(context.push(AlarmEditorScreen.pathFor(alarm.id))),
      onEnabledChanged: (enabled) =>
          saveAlarm(context, ref, alarm.copyWith(enabled: enabled)),
    );
  }
}
