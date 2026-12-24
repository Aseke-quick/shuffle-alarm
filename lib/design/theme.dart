import 'package:material_ui/material_ui.dart';

import 'package:shuffle_alarm/design/fonts.dart';
import 'package:shuffle_alarm/design/tokens.dart';

/// The Wakemix themes: Material 3 from the tokens, dark and light. The app
/// follows the system setting; dark is the reference design.
abstract final class WakemixTheme {
  static final ThemeData dark = _theme(WakemixColors.dark);
  static final ThemeData light = _theme(WakemixColors.light);
}

/// The text styles Material's [TextTheme] has no place for: small counters
/// and captions. Widgets read them with [WakemixType.of].
@immutable
class WakemixType extends ThemeExtension<WakemixType> {
  const WakemixType({required this.meta, required this.caption});

  /// Small counters and meta text, such as "in 7 h 20 min" and "Bed by
  /// 22:30 for 8 h of sleep".
  final TextStyle meta;

  /// Captions, such as the name of a figure.
  final TextStyle caption;

  static WakemixType of(BuildContext context) =>
      Theme.of(context).extension<WakemixType>()!;

  @override
  WakemixType copyWith({TextStyle? meta, TextStyle? caption}) =>
      WakemixType(meta: meta ?? this.meta, caption: caption ?? this.caption);

  @override
  WakemixType lerp(WakemixType? other, double t) {
    if (other == null) return this;
    return WakemixType(
      meta: TextStyle.lerp(meta, other.meta, t)!,
      caption: TextStyle.lerp(caption, other.caption, t)!,
    );
  }
}

/// The type scale of the tokens on Material's text roles: the numerals of
/// Roboto Flex for times, its heading cut for titles and buttons, and Geist
/// for the rest.
TextTheme _textTheme() {
  TextStyle text(double size, FontWeight weight, {double height = 1.4}) =>
      WakemixFonts.style(size: size, weight: weight, height: height);
  return TextTheme(
    displayLarge: WakemixFonts.numeralsStyle(size: TypeScale.hero),
    displayMedium: WakemixFonts.numeralsStyle(size: 60),
    displaySmall: WakemixFonts.numeralsStyle(size: 48),
    headlineLarge: WakemixFonts.headingStyle(size: TypeScale.page),
    headlineMedium: WakemixFonts.headingStyle(size: TypeScale.figure),
    headlineSmall: WakemixFonts.numeralsStyle(size: TypeScale.rowTime),
    titleLarge: WakemixFonts.headingStyle(size: TypeScale.title),
    titleMedium: WakemixFonts.headingStyle(size: TypeScale.card, height: 1.3),
    titleSmall: WakemixFonts.headingStyle(size: TypeScale.label, height: 1.3),
    bodyLarge: text(TypeScale.body, FontWeight.w400),
    bodyMedium: text(TypeScale.body, FontWeight.w400),
    bodySmall: text(TypeScale.label, FontWeight.w400),
    labelLarge: WakemixFonts.headingStyle(size: TypeScale.body),
    labelMedium: text(TypeScale.label, FontWeight.w500, height: 1.2),
    labelSmall: text(TypeScale.caption, FontWeight.w500, height: 1.2),
  );
}

ThemeData _theme(WakemixColors c) {
  final textTheme = _textTheme().apply(bodyColor: c.text, displayColor: c.text);
  final type = WakemixType(
    meta: WakemixFonts.style(
      size: TypeScale.label,
      height: 1.4,
      color: c.textMuted,
    ),
    caption: WakemixFonts.style(
      size: TypeScale.label,
      weight: FontWeight.w500,
      height: 1.3,
      color: c.textMuted,
    ),
  );
  final scheme = ColorScheme(
    brightness: c.brightness,
    primary: c.accent,
    onPrimary: c.onAccent,
    primaryContainer: c.tint,
    onPrimaryContainer: c.text,
    secondary: c.accent,
    onSecondary: c.onAccent,
    secondaryContainer: c.tint,
    onSecondaryContainer: c.text,
    tertiary: c.accent,
    onTertiary: c.onAccent,
    error: c.danger,
    onError: c.onAccent,
    surface: c.background,
    onSurface: c.text,
    onSurfaceVariant: c.textMuted,
    surfaceDim: c.background,
    surfaceBright: c.surfaceHigh,
    surfaceContainerLowest: c.background,
    surfaceContainerLow: c.surface,
    surfaceContainer: c.surface,
    surfaceContainerHigh: c.surface,
    surfaceContainerHighest: c.surfaceHigh,
    // Material draws the borders of text fields, chips and switches in
    // `outline`, which must show the control (3:1); hairlines use
    // `outlineVariant`.
    outline: c.textMuted,
    outlineVariant: c.outline,
    inverseSurface: c.text,
    onInverseSurface: c.background,
    inversePrimary: c.accent,
    surfaceTint: Colors.transparent,
  );
  const cardShape = RoundedRectangleBorder(
    borderRadius: BorderRadius.all(Radius.circular(Corners.panel)),
  );
  const keyRadius = BorderRadius.all(Radius.circular(Corners.key));
  const buttonShape = RoundedRectangleBorder(borderRadius: keyRadius);
  final buttonText = textTheme.labelLarge!;
  final fieldBorder = OutlineInputBorder(
    borderRadius: keyRadius,
    borderSide: BorderSide(color: c.textMuted),
  );
  return ThemeData(
    useMaterial3: true,
    brightness: c.brightness,
    colorScheme: scheme,
    textTheme: textTheme,
    fontFamily: WakemixFonts.text,
    scaffoldBackgroundColor: c.background,
    canvasColor: c.background,
    dividerColor: c.outline,
    disabledColor: c.textDisabled,
    // Touch targets of 48 dp on every platform, the web and desktop too,
    // where Material would make them smaller.
    visualDensity: VisualDensity.standard,
    materialTapTargetSize: MaterialTapTargetSize.padded,
    extensions: [c, type],
    appBarTheme: AppBarThemeData(
      // The page shows through, and the light of the ringing page.
      backgroundColor: Colors.transparent,
      foregroundColor: c.text,
      elevation: 0,
      scrolledUnderElevation: 0,
      surfaceTintColor: Colors.transparent,
      centerTitle: false,
      titleSpacing: Layout.gutter,
      titleTextStyle: WakemixFonts.headingStyle(
        size: TypeScale.pageAbove,
        color: c.text,
      ),
      iconTheme: IconThemeData(color: c.text),
      actionsIconTheme: IconThemeData(color: c.text),
    ),
    iconTheme: IconThemeData(color: c.text),
    dividerTheme: DividerThemeData(color: c.outline, thickness: 1, space: 1),
    progressIndicatorTheme: ProgressIndicatorThemeData(color: c.accent),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: c.accent,
        foregroundColor: c.onAccent,
        disabledBackgroundColor: c.surfaceHigh,
        disabledForegroundColor: c.textDisabled,
        textStyle: buttonText,
        minimumSize: const Size(64, Layout.minTouchTarget),
        shape: buttonShape,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: c.text,
        disabledForegroundColor: c.textDisabled,
        backgroundColor: c.surface,
        side: BorderSide(color: c.accentText, width: 2),
        textStyle: buttonText,
        minimumSize: const Size(64, Layout.minTouchTarget),
        shape: buttonShape,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: c.accentText,
        textStyle: buttonText,
        minimumSize: const Size(64, Layout.minTouchTarget),
        shape: buttonShape,
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(
        foregroundColor: c.text,
        minimumSize: const Size.square(Layout.minTouchTarget),
      ),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (states) => switch (states) {
          _ when states.contains(WidgetState.disabled) => c.textDisabled,
          _ when states.contains(WidgetState.selected) => c.onAccent,
          _ => c.textMuted,
        },
      ),
      trackColor: WidgetStateProperty.resolveWith(
        (states) =>
            states.contains(WidgetState.selected) ? c.accent : c.surfaceHigh,
      ),
      trackOutlineColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? Colors.transparent
            : c.textMuted,
      ),
    ),
    chipTheme: ChipThemeData(
      color: WidgetStateProperty.resolveWith(
        (states) =>
            states.contains(WidgetState.selected) ? c.accent : c.surface,
      ),
      side: WidgetStateBorderSide.resolveWith(
        (states) => BorderSide(
          color: states.contains(WidgetState.selected)
              ? Colors.transparent
              : c.outline,
        ),
      ),
      shape: buttonShape,
      // A filter chip takes this label style in every state, so its color
      // follows the fill: the text on the accent when it is selected.
      labelStyle: textTheme.labelLarge!.copyWith(
        color: WidgetStateColor.resolveWith(
          (states) =>
              states.contains(WidgetState.selected) ? c.onAccent : c.text,
        ),
      ),
      secondaryLabelStyle: textTheme.labelLarge!.copyWith(color: c.onAccent),
      checkmarkColor: c.onAccent,
      showCheckmark: true,
      padding: const EdgeInsets.symmetric(
        horizontal: Space.s8,
        vertical: Space.s8,
      ),
    ),
    inputDecorationTheme: InputDecorationThemeData(
      filled: true,
      fillColor: c.surface,
      contentPadding: const EdgeInsets.all(Space.s16),
      border: fieldBorder,
      enabledBorder: fieldBorder,
      focusedBorder: fieldBorder.copyWith(
        borderSide: BorderSide(color: c.accent, width: 2),
      ),
      errorBorder: fieldBorder.copyWith(
        borderSide: BorderSide(color: c.danger),
      ),
      labelStyle: textTheme.bodyLarge!.copyWith(color: c.textMuted),
      // The accent only while the field has the focus.
      floatingLabelStyle: WidgetStateTextStyle.resolveWith(
        (states) => textTheme.bodyLarge!.copyWith(
          color: states.contains(WidgetState.focused)
              ? c.accentText
              : c.textMuted,
        ),
      ),
      hintStyle: textTheme.bodyLarge!.copyWith(color: c.textMuted),
      helperStyle: textTheme.bodySmall!.copyWith(color: c.textMuted),
      errorStyle: textTheme.bodySmall!.copyWith(color: c.danger),
    ),
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: c.accent,
      selectionColor: c.accent.withValues(alpha: 0.32),
      selectionHandleColor: c.accent,
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: c.surface,
      surfaceTintColor: Colors.transparent,
      shape: cardShape,
      titleTextStyle: textTheme.titleLarge,
      contentTextStyle: textTheme.bodyMedium!.copyWith(color: c.textMuted),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: c.text,
      contentTextStyle: textTheme.bodyMedium!.copyWith(color: c.background),
      behavior: SnackBarBehavior.floating,
      shape: cardShape,
      elevation: 0,
    ),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(
        color: c.text,
        borderRadius: const BorderRadius.all(Radius.circular(Space.s8)),
      ),
      textStyle: textTheme.bodySmall!.copyWith(color: c.background),
    ),
    timePickerTheme: TimePickerThemeData(
      backgroundColor: c.surface,
      shape: cardShape,
      helpTextStyle: type.caption,
      hourMinuteShape: buttonShape,
      hourMinuteColor: c.tint,
      hourMinuteTextColor: c.text,
      hourMinuteTextStyle: WakemixFonts.numeralsStyle(size: 44),
      dayPeriodShape: buttonShape,
      dayPeriodBorderSide: BorderSide(color: c.textMuted),
      dayPeriodColor: WidgetStateColor.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? c.accent
            : Colors.transparent,
      ),
      dayPeriodTextColor: WidgetStateColor.resolveWith(
        (states) =>
            states.contains(WidgetState.selected) ? c.onAccent : c.textMuted,
      ),
      dayPeriodTextStyle: textTheme.titleMedium,
      entryModeIconColor: c.textMuted,
      cancelButtonStyle: TextButton.styleFrom(
        foregroundColor: c.accentText,
        textStyle: buttonText,
      ),
      confirmButtonStyle: TextButton.styleFrom(
        foregroundColor: c.accentText,
        textStyle: buttonText,
      ),
      inputDecorationTheme: InputDecorationThemeData(
        filled: true,
        fillColor: c.tint,
        contentPadding: EdgeInsets.zero,
        border: fieldBorder.copyWith(borderSide: BorderSide.none),
        enabledBorder: fieldBorder.copyWith(borderSide: BorderSide.none),
        focusedBorder: fieldBorder.copyWith(
          borderSide: BorderSide(color: c.accent, width: 2),
        ),
        errorBorder: fieldBorder.copyWith(
          borderSide: BorderSide(color: c.danger, width: 2),
        ),
        focusedErrorBorder: fieldBorder.copyWith(
          borderSide: BorderSide(color: c.danger, width: 2),
        ),
        hintStyle: TextStyle(color: c.textMuted),
        errorStyle: const TextStyle(fontSize: 0, height: 0),
      ),
    ),
  );
}
