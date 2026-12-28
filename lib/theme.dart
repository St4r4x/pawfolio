import 'package:flutter/material.dart';

import 'reminders.dart';

/// Every color the app uses, for one brightness.
///
/// Kept private: widgets read them through [ColorScheme] and [StatusColors],
/// which is what makes dark mode work. Two rules come from the design plan
/// (docs/superpowers/plans/2026-12-24-pawfolio-design-v3.md): terracotta is
/// for the brand and the main action of a page, and red, amber and green only
/// ever mean late, due soon and on track. Red is also for an emergency. Every
/// other button is neutral: where everything is colored, nothing stands out.
class _Palette {
  const _Palette({
    required this.brightness,
    required this.background,
    required this.card,
    required this.field,
    required this.border,
    required this.grip,
    required this.edge,
    required this.ink,
    required this.muted,
    required this.primary,
    required this.onPrimary,
    required this.primarySoft,
    required this.onPrimarySoft,
    required this.status,
  });

  final Brightness brightness;
  final Color background;
  final Color card;
  final Color field;
  final Color border;
  final Color grip;

  /// Around a field: it lies on cards and pages of nearly the same color, and has to be found
  /// without looking for it. Three times the contrast of what is behind it.
  final Color edge;
  final Color ink;
  final Color muted;
  final Color primary;
  final Color onPrimary;
  final Color primarySoft;
  final Color onPrimarySoft;
  final StatusColors status;
}

/// The button to press when a pet is in danger, white on red. The same at night: the paler red
/// of dark mode would no longer say so.
const emergencyRed = Color(0xFFC62828);

/// Color of a health status: strong for text and dots, soft behind that text.
typedef StatusTone = ({Color strong, Color soft});

@immutable
class StatusColors extends ThemeExtension<StatusColors> {
  const StatusColors({required this.late, required this.soon, required this.onTrack});

  final StatusTone late;
  final StatusTone soon;
  final StatusTone onTrack;

  /// Falls back to the app's own colors when the theme doesn't carry them, as
  /// in a widget test pumped under a bare [MaterialApp].
  static StatusColors of(BuildContext context) {
    final theme = Theme.of(context);
    return theme.extension<StatusColors>() ??
        (theme.brightness == Brightness.dark ? _dark : _light).status;
  }

  StatusTone forUrgency(ReminderUrgency urgency) => switch (urgency) {
    ReminderUrgency.overdue => late,
    ReminderUrgency.today || ReminderUrgency.soon => soon,
    ReminderUrgency.later => onTrack,
  };

  @override
  StatusColors copyWith({StatusTone? late, StatusTone? soon, StatusTone? onTrack}) => StatusColors(
    late: late ?? this.late,
    soon: soon ?? this.soon,
    onTrack: onTrack ?? this.onTrack,
  );

  @override
  StatusColors lerp(StatusColors? other, double t) {
    if (other == null) return this;
    StatusTone mix(StatusTone a, StatusTone b) =>
        (strong: Color.lerp(a.strong, b.strong, t)!, soft: Color.lerp(a.soft, b.soft, t)!);
    return StatusColors(
      late: mix(late, other.late),
      soon: mix(soon, other.soon),
      onTrack: mix(onTrack, other.onTrack),
    );
  }
}

const _light = _Palette(
  brightness: Brightness.light,
  background: Color(0xFFF5F4F3),
  card: Color(0xFFFFFFFF),
  field: Color(0xFFF1EFED),
  border: Color(0xFFE8E4E2),
  grip: Color(0xFFCDC5C1),
  edge: Color(0xFF958A85),
  ink: Color(0xFF1A1412),
  muted: Color(0xFF665B56),
  primary: Color(0xFFA13D26),
  onPrimary: Color(0xFFFFFFFF),
  primarySoft: Color(0xFFF7E9E4),
  onPrimarySoft: Color(0xFFA13D26),
  status: StatusColors(
    late: (strong: Color(0xFFC62828), soft: Color(0xFFFCEAE9)),
    soon: (strong: Color(0xFF8A5407), soft: Color(0xFFFAF0DE)),
    onTrack: (strong: Color(0xFF1F7052), soft: Color(0xFFE4F1EB)),
  ),
);

const _dark = _Palette(
  brightness: Brightness.dark,
  background: Color(0xFF141110),
  card: Color(0xFF221D1B),
  field: Color(0xFF2F2825),
  border: Color(0xFF372F2C),
  grip: Color(0xFF6B5E59),
  edge: Color(0xFF7B6D68),
  ink: Color(0xFFF4EDEA),
  muted: Color(0xFFB9ACA6),
  primary: Color(0xFFE2836A),
  onPrimary: Color(0xFF2A0E07),
  primarySoft: Color(0xFF3B2822),
  onPrimarySoft: Color(0xFFEB9A84),
  status: StatusColors(
    late: (strong: Color(0xFFFFB4AB), soft: Color(0xFF47211D)),
    soon: (strong: Color(0xFFEDBB6E), soft: Color(0xFF3B2C14)),
    onTrack: (strong: Color(0xFF7FD3AA), soft: Color(0xFF18352A)),
  ),
);

final pawfolioTheme = _buildTheme(_light);
final pawfolioDarkTheme = _buildTheme(_dark);

/// Written out in full instead of using [ColorScheme.fromSeed], which tints
/// every surface it isn't told about: that is how cards, sheets and the
/// navigation bar had turned pink.
ColorScheme _buildColorScheme(_Palette p) => ColorScheme(
  brightness: p.brightness,
  primary: p.primary,
  onPrimary: p.onPrimary,
  primaryContainer: p.primarySoft,
  onPrimaryContainer: p.onPrimarySoft,
  secondary: p.primary,
  onSecondary: p.onPrimary,
  secondaryContainer: p.primarySoft,
  onSecondaryContainer: p.onPrimarySoft,
  tertiary: p.primary,
  onTertiary: p.onPrimary,
  tertiaryContainer: p.primarySoft,
  onTertiaryContainer: p.onPrimarySoft,
  error: p.status.late.strong,
  onError: p.brightness == Brightness.light ? p.card : p.status.late.soft,
  errorContainer: p.status.late.soft,
  onErrorContainer: p.status.late.strong,
  surface: p.background,
  onSurface: p.ink,
  onSurfaceVariant: p.muted,
  surfaceDim: p.background,
  surfaceBright: p.card,
  surfaceContainerLowest: p.card,
  surfaceContainerLow: p.card,
  surfaceContainer: p.card,
  surfaceContainerHigh: p.card,
  surfaceContainerHighest: p.field,
  outline: p.muted,
  outlineVariant: p.border,
  inverseSurface: p.ink,
  onInverseSurface: p.background,
  inversePrimary: p.brightness == Brightness.light ? _dark.primary : _light.primary,
  surfaceTint: Colors.transparent,
);

/// Four sizes only (28, 20, 16 and 13), so that the hierarchy stays readable.
TextTheme _buildTextTheme(_Palette p) {
  TextStyle style(double size, double lineHeight, FontWeight weight, {Color? color, double? spacing}) =>
      TextStyle(
        fontFamily: 'Manrope',
        fontSize: size,
        height: lineHeight / size,
        fontWeight: weight,
        letterSpacing: spacing ?? 0,
        color: color ?? p.ink,
      );

  final headline = style(28, 34, FontWeight.w800, spacing: -0.5);
  final title = style(20, 26, FontWeight.w700);
  final strong = style(16, 22, FontWeight.w700);
  final body = style(16, 22, FontWeight.w500);
  final small = style(13, 18, FontWeight.w500, color: p.muted);
  final smallStrong = style(13, 18, FontWeight.w700);
  return TextTheme(
    displayLarge: headline,
    displayMedium: headline,
    displaySmall: headline,
    headlineLarge: headline,
    headlineMedium: headline,
    headlineSmall: headline,
    titleLarge: title,
    titleMedium: strong,
    titleSmall: smallStrong,
    bodyLarge: body,
    bodyMedium: body,
    bodySmall: small,
    labelLarge: strong,
    labelMedium: smallStrong,
    labelSmall: small,
  );
}

ThemeData _buildTheme(_Palette p) {
  final colors = _buildColorScheme(p);
  final text = _buildTextTheme(p);
  OutlineInputBorder fieldBorder(BorderSide side) =>
      OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: side);

  return ThemeData(
    colorScheme: colors,
    textTheme: text,
    fontFamily: 'Manrope',
    scaffoldBackgroundColor: colors.surface,
    extensions: [p.status],
    // What is left of it would hardly be seen otherwise.
    sliderTheme: SliderThemeData(inactiveTrackColor: p.edge),
    dividerTheme: DividerThemeData(color: p.border, thickness: 1, space: 1),
    appBarTheme: AppBarTheme(
      backgroundColor: colors.surface,
      foregroundColor: p.ink,
      titleTextStyle: text.titleLarge,
      // Lined up with the content below.
      titleSpacing: 20,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
    ),
    navigationBarTheme: NavigationBarThemeData(
      height: 68,
      backgroundColor: p.card,
      elevation: 0,
      indicatorColor: Colors.transparent,
      iconTheme: WidgetStateProperty.resolveWith(
        (states) => IconThemeData(
          color: states.contains(WidgetState.selected) ? p.onPrimarySoft : p.muted,
        ),
      ),
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => text.titleSmall!.copyWith(
          fontSize: 12,
          color: states.contains(WidgetState.selected) ? p.onPrimarySoft : p.muted,
        ),
      ),
    ),
    cardTheme: CardThemeData(
      color: p.card,
      margin: EdgeInsets.zero,
      // A dark card stands out by its color; a shadow there would be invisible.
      elevation: p.brightness == Brightness.light ? 2 : 0,
      shadowColor: p.ink.withValues(alpha: 0.25),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      clipBehavior: Clip.antiAlias,
    ),
    listTileTheme: ListTileThemeData(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16),
      titleTextStyle: text.titleMedium,
      subtitleTextStyle: text.bodySmall,
      iconColor: p.ink,
    ),
    inputDecorationTheme: InputDecorationThemeData(
      filled: true,
      fillColor: p.card,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
      border: fieldBorder(BorderSide(color: p.edge)),
      enabledBorder: fieldBorder(BorderSide(color: p.edge)),
      focusedBorder: fieldBorder(BorderSide(color: p.primary, width: 2)),
      errorBorder: fieldBorder(BorderSide(color: p.status.late.strong)),
      focusedErrorBorder: fieldBorder(BorderSide(color: p.status.late.strong, width: 2)),
      labelStyle: text.bodyLarge!.copyWith(color: p.muted),
      hintStyle: text.bodyLarge!.copyWith(color: p.muted),
      // A unit is part of the value, not a hint.
      suffixStyle: text.bodyLarge!.copyWith(color: p.ink),
      errorStyle: text.bodySmall!.copyWith(color: p.status.late.strong),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        // The main action of a screen, always as wide as its column. Inside a
        // Row, wrap it in an Expanded.
        minimumSize: const Size.fromHeight(52),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        textStyle: text.labelLarge,
      ),
    ),
    // Anything else to do, however many there are.
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        backgroundColor: p.card,
        foregroundColor: p.ink,
        side: BorderSide(color: p.grip, width: 1.5),
        minimumSize: const Size(48, 40),
        padding: const EdgeInsets.fromLTRB(12, 0, 16, 0),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        textStyle: text.labelLarge,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: p.onPrimarySoft,
        minimumSize: const Size(48, 48),
        textStyle: text.labelLarge,
      ),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: p.primary,
      foregroundColor: p.onPrimary,
      elevation: 2,
      highlightElevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: p.card,
      selectedColor: p.ink,
      labelStyle: text.labelLarge,
      secondaryLabelStyle: text.labelLarge!.copyWith(color: p.background),
      side: WidgetStateBorderSide.resolveWith(
        (states) => BorderSide(
          color: states.contains(WidgetState.selected) ? p.ink : p.grip,
          width: 1.5,
        ),
      ),
      shape: const StadiumBorder(),
      showCheckmark: false,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: p.card,
      showDragHandle: true,
      dragHandleColor: p.grip,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      clipBehavior: Clip.antiAlias,
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: p.card,
      titleTextStyle: text.titleLarge,
      contentTextStyle: text.bodyMedium,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
    ),
    popupMenuTheme: PopupMenuThemeData(
      // A menu lies on cards: in the dark, a shadow alone wouldn't set it apart.
      color: p.brightness == Brightness.light ? p.card : p.field,
      labelTextStyle: WidgetStatePropertyAll(text.bodyLarge),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: colors.inverseSurface,
      contentTextStyle: text.bodyMedium!.copyWith(color: colors.onInverseSurface),
      actionTextColor: colors.inversePrimary,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
  );
}
