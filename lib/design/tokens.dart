import 'package:material_ui/material_ui.dart';

/// The colors of one Wakemix theme, dark or light ("Vinyl"): with [ArtColors],
/// the only color values of the app (ADR-001). Widgets read them with
/// [WakemixColors.of].
///
/// `test/design/contrast_test.dart` checks every pair of text and background,
/// and of control and background, against WCAG AA.
@immutable
class WakemixColors extends ThemeExtension<WakemixColors> {
  const WakemixColors({
    required this.brightness,
    required this.background,
    required this.surface,
    required this.surfaceHigh,
    required this.tint,
    required this.tintAlt,
    required this.outline,
    required this.text,
    required this.textMuted,
    required this.textDisabled,
    required this.accent,
    required this.onAccent,
    required this.accentText,
    required this.danger,
    required this.gentle,
    required this.medium,
    required this.strong,
    required this.gotUp,
    required this.snoozed,
    required this.missed,
    required this.coverStart,
    required this.coverEnd,
    required this.coverGlow,
    required this.glow,
  });

  /// The reference design: alarms are set at night.
  static const dark = WakemixColors(
    brightness: Brightness.dark,
    background: Color(0xFF19131F),
    surface: Color(0xFF2A1E31),
    surfaceHigh: Color(0xFF3B2B44),
    tint: Color(0xFF452638),
    tintAlt: Color(0xFF3D2B51),
    outline: Color(0xFF4B344C),
    text: Color(0xFFFFF6F4),
    textMuted: Color(0xFFD6BED2),
    textDisabled: Color(0xFF8F7B8D),
    accent: Color(0xFFFF8366),
    onAccent: Color(0xFF291122),
    accentText: Color(0xFFFF977D),
    danger: Color(0xFFFF80A9),
    gentle: Color(0xFFFF8366),
    medium: Color(0xFFCE9BFF),
    strong: Color(0xFFF998C1),
    gotUp: Color(0xFFD5ADFF),
    snoozed: Color(0xFFFFC574),
    missed: Color(0xFFFF80A9),
    coverStart: Color(0xFF372140),
    coverEnd: Color(0xFF6C2D45),
    coverGlow: Color(0xFFE5665A),
    glow: Color(0x3BFF5C8A),
  );

  /// For a device set to light mode.
  static const light = WakemixColors(
    brightness: Brightness.light,
    background: Color(0xFFFFF5F5),
    surface: Color(0xFFFFFFFF),
    surfaceHigh: Color(0xFFF6E6EA),
    tint: Color(0xFFFFE1DB),
    tintAlt: Color(0xFFEFDEFF),
    outline: Color(0xFFEBD8DF),
    text: Color(0xFF261626),
    textMuted: Color(0xFF685364),
    textDisabled: Color(0xFF9C8A98),
    accent: Color(0xFFBE2E1D),
    onAccent: Color(0xFFFFFFFF),
    accentText: Color(0xFFB52617),
    danger: Color(0xFF9E1B4B),
    gentle: Color(0xFFDB3820),
    medium: Color(0xFF9252CE),
    strong: Color(0xFFEC5482),
    gotUp: Color(0xFF8340B8),
    snoozed: Color(0xFFB62717),
    missed: Color(0xFF723156),
    coverStart: Color(0xFFFFDBE8),
    coverEnd: Color(0xFFFFB4C6),
    coverGlow: Color(0xFFFF7D5F),
    glow: Color(0x5EFA968C),
  );

  /// The fill of a card of a gentle sound, with [onStrength] on it: the same
  /// in both themes, as a card is a thing of its own.
  static const gentleFill = Color(0xFFFF8366);

  /// The fill of a card of a medium sound.
  static const mediumFill = Color(0xFFCE9BFF);

  /// The fill of a card of a strong sound.
  static const strongFill = Color(0xFFF998C1);

  /// Text and icons on [gentleFill], [mediumFill] and [strongFill].
  static const onStrength = Color(0xFF291122);

  /// Meta text on them: [onStrength] at 80%.
  static const onStrengthMuted = Color(0xCC291122);

  /// The colors of the theme around [context].
  static WakemixColors of(BuildContext context) =>
      Theme.of(context).extension<WakemixColors>()!;

  final Brightness brightness;

  /// The page.
  final Color background;

  /// Panels, rows, dialogs and the side panel.
  final Color surface;

  /// Pressed states, and the tracks of switches that are off.
  final Color surfaceHigh;

  /// The fill of what stands out quietly: the chosen value of a wheel, the
  /// bedtime card, the open tab of the side panel, round buttons.
  final Color tint;

  /// A second quiet fill, purple, such as for the first figure of a period.
  final Color tintAlt;

  /// Hairlines. Decoration only: too faint to be the one thing that shows a
  /// control.
  final Color outline;

  /// Main text.
  final Color text;

  /// Meta text, and the borders and thumbs of controls.
  final Color textMuted;

  /// Alarms that are off, always together with the word "Off". Exempt from
  /// the contrast rule.
  final Color textDisabled;

  /// Fills and active states: the main button, the chosen key, a switch that
  /// is on.
  final Color accent;

  /// Text and icons on [accent], and on [danger].
  final Color onAccent;

  /// Text and icons in the accent color, and the outline of Snooze.
  final Color accentText;

  /// Errors.
  final Color danger;

  /// A gentle sound, as a mark on the page.
  final Color gentle;

  /// A medium sound, as a mark on the page.
  final Color medium;

  /// A strong sound, as a mark on the page.
  final Color strong;

  /// A morning that went well, in the calendar and the chart.
  final Color gotUp;

  /// A morning with a Snooze.
  final Color snoozed;

  /// A missed morning.
  final Color missed;

  /// The cover of the next alarm, from the left to the right: the text is on
  /// the first two.
  final Color coverStart;
  final Color coverEnd;
  final Color coverGlow;

  /// The light around the record of the ringing page, at its strongest.
  final Color glow;

  /// The color of a sound of [intensity], from 1 (gentle) to 3 (strong), as a
  /// mark on the page.
  Color strength(int intensity) => switch (intensity) {
    <= 1 => gentle,
    2 => medium,
    _ => strong,
  };

  /// The fill of a card of a sound of [intensity], from 1 to 3.
  static Color strengthFill(int intensity) => switch (intensity) {
    <= 1 => gentleFill,
    2 => mediumFill,
    _ => strongFill,
  };

  /// The color of a morning in the calendar and the chart.
  Color morning(MorningMark mark) => switch (mark) {
    MorningMark.gotUp => gotUp,
    MorningMark.snoozed => snoozed,
    MorningMark.missed => missed,
  };

  /// The fill behind a day with a [mark], over [surface].
  Color morningFill(MorningMark mark) => Color.alphaBlend(
    morning(mark).withValues(alpha: brightness == Brightness.dark ? 0.15 : 0.1),
    surface,
  );

  @override
  WakemixColors copyWith({
    Brightness? brightness,
    Color? background,
    Color? surface,
    Color? surfaceHigh,
    Color? tint,
    Color? tintAlt,
    Color? outline,
    Color? text,
    Color? textMuted,
    Color? textDisabled,
    Color? accent,
    Color? onAccent,
    Color? accentText,
    Color? danger,
    Color? gentle,
    Color? medium,
    Color? strong,
    Color? gotUp,
    Color? snoozed,
    Color? missed,
    Color? coverStart,
    Color? coverEnd,
    Color? coverGlow,
    Color? glow,
  }) => WakemixColors(
    brightness: brightness ?? this.brightness,
    background: background ?? this.background,
    surface: surface ?? this.surface,
    surfaceHigh: surfaceHigh ?? this.surfaceHigh,
    tint: tint ?? this.tint,
    tintAlt: tintAlt ?? this.tintAlt,
    outline: outline ?? this.outline,
    text: text ?? this.text,
    textMuted: textMuted ?? this.textMuted,
    textDisabled: textDisabled ?? this.textDisabled,
    accent: accent ?? this.accent,
    onAccent: onAccent ?? this.onAccent,
    accentText: accentText ?? this.accentText,
    danger: danger ?? this.danger,
    gentle: gentle ?? this.gentle,
    medium: medium ?? this.medium,
    strong: strong ?? this.strong,
    gotUp: gotUp ?? this.gotUp,
    snoozed: snoozed ?? this.snoozed,
    missed: missed ?? this.missed,
    coverStart: coverStart ?? this.coverStart,
    coverEnd: coverEnd ?? this.coverEnd,
    coverGlow: coverGlow ?? this.coverGlow,
    glow: glow ?? this.glow,
  );

  @override
  WakemixColors lerp(WakemixColors? other, double t) {
    if (other == null) return this;
    Color mix(Color a, Color b) => Color.lerp(a, b, t)!;
    return WakemixColors(
      brightness: t < 0.5 ? brightness : other.brightness,
      background: mix(background, other.background),
      surface: mix(surface, other.surface),
      surfaceHigh: mix(surfaceHigh, other.surfaceHigh),
      tint: mix(tint, other.tint),
      tintAlt: mix(tintAlt, other.tintAlt),
      outline: mix(outline, other.outline),
      text: mix(text, other.text),
      textMuted: mix(textMuted, other.textMuted),
      textDisabled: mix(textDisabled, other.textDisabled),
      accent: mix(accent, other.accent),
      onAccent: mix(onAccent, other.onAccent),
      accentText: mix(accentText, other.accentText),
      danger: mix(danger, other.danger),
      gentle: mix(gentle, other.gentle),
      medium: mix(medium, other.medium),
      strong: mix(strong, other.strong),
      gotUp: mix(gotUp, other.gotUp),
      snoozed: mix(snoozed, other.snoozed),
      missed: mix(missed, other.missed),
      coverStart: mix(coverStart, other.coverStart),
      coverEnd: mix(coverEnd, other.coverEnd),
      coverGlow: mix(coverGlow, other.coverGlow),
      glow: mix(glow, other.glow),
    );
  }
}

/// How a morning went, as a mark in the calendar and the chart.
enum MorningMark { gotUp, snoozed, missed }

/// The inks of the drawings: the record with the sun on its label, and the
/// covers of the genres. The same in both themes, as a printed cover is.
abstract final class ArtColors {
  /// The record, from its middle to its edge.
  static const vinyl = Color(0xFF0B0510);
  static const vinylEdge = Color(0xFF24102C);

  /// The label: rays of two colors, the sun and the waves.
  static const pink = Color(0xFFFF4F8B);
  static const peach = Color(0xFFFFB46B);
  static const sun = Color(0xFFFF4A00);
  static const plum = Color(0xFF4A1038);
  static const hole = Color(0xFFB23A63);

  /// The label of the record as the mark of the app.
  static const mark = Color(0xFFF2603A);

  /// The light on the grooves.
  static const lilac = Color(0xFFD09FFF);
  static const violet = Color(0xFF8A4DFF);
  static const orange = Color(0xFFFF8552);
  static const sky = Color(0xFF5CC4FF);

  /// The covers of the genres.
  static const blush = Color(0xFFFFAACD);
  static const cream = Color(0xFFFFE9E0);
  static const berry = Color(0xFF8C1537);
  static const grape = Color(0xFF74245F);
}

/// Spacing, on a 4-point grid.
abstract final class Space {
  static const s4 = 4.0;
  static const s8 = 8.0;
  static const s12 = 12.0;
  static const s16 = 16.0;
  static const s20 = 20.0;
  static const s24 = 24.0;
  static const s32 = 32.0;
  static const s48 = 48.0;
}

/// Corner radii: rounded rectangles, nothing fully round but switches and
/// small round buttons.
abstract final class Corners {
  /// The cover of the next alarm, and Stop.
  static const cover = 20.0;

  /// Panels, rows, dialogs and wide buttons.
  static const panel = 17.0;

  /// Inputs, day keys, chips and small buttons.
  static const key = 13.0;

  /// What lies inside a panel or a key, such as the cover of a genre.
  static const inner = 10.0;
}

/// Motion: short and ease-out, and none at all when the platform asks for
/// less motion ([reduceMotion]).
abstract final class Motion {
  static const fast = Duration(milliseconds: 150);
  static const medium = Duration(milliseconds: 200);
  static const slow = Duration(milliseconds: 250);
  static const Curve curve = Curves.easeOut;

  /// How far a new list item moves up as it fades in.
  static const enterOffset = 8.0;

  /// Whether the platform asks for less motion, such as with "Remove
  /// animations" on Android or "Reduce motion" on iOS.
  static bool reduceMotion(BuildContext context) =>
      MediaQuery.disableAnimationsOf(context);

  /// [duration], or no time at all when the platform asks for less motion.
  static Duration of(BuildContext context, Duration duration) =>
      reduceMotion(context) ? Duration.zero : duration;

  /// For dialogs and snack bars: no animation when the platform asks for
  /// less motion, else their own.
  static AnimationStyle? styleOf(BuildContext context) =>
      reduceMotion(context) ? AnimationStyle.noAnimation : null;
}

/// Font sizes, in logical pixels before the user's text scale.
abstract final class TypeScale {
  /// The clock on the ringing screen: read half asleep.
  static const ringClock = 130.0;

  /// The time on the cover of the next alarm, on a wide screen.
  static const heroWide = 154.0;

  /// The time on the cover of the next alarm, and the chosen value of a time
  /// wheel.
  static const hero = 78.0;

  /// The time in an alarm row.
  static const rowTime = 35.0;

  /// The title of a tab, and Stop.
  static const page = 34.0;

  /// The figures of a tile, and the sound that plays.
  static const figure = 30.0;

  /// The title of a page above the tabs.
  static const pageAbove = 26.0;

  /// The title of a section.
  static const title = 22.0;

  /// The title of a panel or a row.
  static const card = 17.0;
  static const body = 16.0;
  static const label = 14.0;

  /// The smallest size used.
  static const caption = 12.0;
}

/// Sizes of the layout.
abstract final class Layout {
  /// One column of content is at most this wide, and centered.
  static const maxContentWidth = 560.0;

  /// From this width on, a page is wide: the tabs sit in a side panel and the
  /// content can take two columns ([isWide]).
  static const wideBreakpoint = 1000.0;

  /// The content of a wide page is at most this wide, and centered.
  static const maxWideWidth = 1312.0;

  /// Whether the screen around [context] is wide: a laptop or a desktop, not
  /// a phone.
  static bool isWide(BuildContext context) =>
      MediaQuery.sizeOf(context).width >= wideBreakpoint;

  /// The space between content and the edges of the screen.
  static const double gutter = Space.s16;

  /// The smallest touch target: one thumb, half asleep.
  static const minTouchTarget = 48.0;

  /// The width of the side panel of a wide page.
  static const sidePanelWidth = 242.0;

  /// The space between the content of a wide page and its edges.
  static const wideGutter = 40.0;

  /// The height of a wide button.
  static const wideButtonHeight = 56.0;
}
