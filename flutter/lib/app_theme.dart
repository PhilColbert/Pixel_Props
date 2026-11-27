// Pixel Props look and feel: "Stage night" with orange.
// Near-black background so pattern colours glow like the real LEDs,
// orange for actions (buttons, action icons), cyan for what is selected or
// playing. Change the colours here and the whole app follows.

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class AppColors {
  // Backgrounds
  static const Color background = Color(0xFF0B0D10); // page
  static const Color surface = Color(0xFF151A21); // cards, rows, bars, dialogs
  static const Color surfaceRaised = Color(0xFF1C232D); // header strips
  static const Color border = Color(0xFF273140);

  // Text
  static const Color text = Color(0xFFE9EEF5);
  static const Color mutedText = Color(0xFF8A96A8);
  static const Color subtitleText = Color(0xFF79C7D6); // card second lines

  // Orange: actions
  static const Color orange = Color(0xFFFF8A3D);
  static const Color orangeDark = Color(0xFFFF8A3D);
  static const Color orangeLight = Color(0xFF2B1F16); // dim orange tint
  static const Color onAccent = Color(0xFF0B0D10); // text on orange/cyan

  // Cyan: selected / playing
  static const Color cyan = Color(0xFF40E0FF);
  static const Color cyanDim = Color(0xFF0E3A44); // highlighted row

  // Kept for older references
  static const Color charcoal = surfaceRaised;
  static const Color track = Color(0xFF3A4556); // inactive slider/switch
}

final ThemeData pixelPropsTheme = _buildTheme();

// Fonts: Exo 2 for headings, titles and buttons; Inter for everything else.
const String headingFont = 'Exo 2';
const String bodyFont = 'Inter';

TextStyle heading({double? size, FontWeight weight = FontWeight.w600, Color? colour}) =>
    GoogleFonts.getFont(headingFont,
        fontSize: size, fontWeight: weight, color: colour);

TextTheme _textTheme() {
  final base = GoogleFonts.getTextTheme(
      bodyFont, ThemeData(brightness: Brightness.dark).textTheme);
  TextStyle h(TextStyle? t, FontWeight w) =>
      GoogleFonts.getFont(headingFont, textStyle: t, fontWeight: w);
  return base
      .copyWith(
        displayLarge: h(base.displayLarge, FontWeight.w600),
        displayMedium: h(base.displayMedium, FontWeight.w600),
        displaySmall: h(base.displaySmall, FontWeight.w600),
        headlineLarge: h(base.headlineLarge, FontWeight.w600),
        headlineMedium: h(base.headlineMedium, FontWeight.w600),
        headlineSmall: h(base.headlineSmall, FontWeight.w600),
        titleLarge: h(base.titleLarge, FontWeight.w600),
        titleMedium: h(base.titleMedium, FontWeight.w500),
        labelLarge: h(base.labelLarge, FontWeight.w600),
      )
      .apply(bodyColor: AppColors.text, displayColor: AppColors.text);
}

ThemeData _buildTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: AppColors.orange,
    brightness: Brightness.dark,
    primary: AppColors.orange,
    onPrimary: AppColors.onAccent,
    secondary: AppColors.cyan,
    onSecondary: AppColors.onAccent,
    surface: AppColors.surface,
    onSurface: AppColors.text,
    outline: AppColors.border,
  );

  final rounded = RoundedRectangleBorder(borderRadius: BorderRadius.circular(8));

  final textTheme = _textTheme();

  return ThemeData(
    brightness: Brightness.dark,
    colorScheme: scheme,
    textTheme: textTheme,
    primaryTextTheme: textTheme,
    scaffoldBackgroundColor: AppColors.background,
    canvasColor: AppColors.surface, // dropdown menus
    dividerColor: AppColors.border,
    dividerTheme: const DividerThemeData(color: AppColors.border),
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.surface,
      foregroundColor: AppColors.text,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      centerTitle: false,
      // Orange line under the top bar.
      shape: Border(bottom: BorderSide(color: AppColors.orange, width: 2)),
      iconTheme: IconThemeData(color: AppColors.text),
      actionsIconTheme: IconThemeData(color: AppColors.orange),
    ).copyWith(
      titleTextStyle: heading(size: 20, colour: AppColors.text),
    ),
    bottomNavigationBarTheme: BottomNavigationBarThemeData(
      backgroundColor: AppColors.surface,
      selectedItemColor: AppColors.cyan,
      unselectedItemColor: AppColors.mutedText,
      elevation: 0,
      selectedLabelStyle: heading(size: 13),
      unselectedLabelStyle: heading(size: 12, weight: FontWeight.w500),
    ),
    cardTheme: CardThemeData(
      color: AppColors.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: const BorderSide(color: AppColors.border),
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: AppColors.orange,
        foregroundColor: AppColors.onAccent,
        shape: rounded,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(foregroundColor: AppColors.orange),
    ),
    floatingActionButtonTheme: const FloatingActionButtonThemeData(
      backgroundColor: AppColors.orange,
      foregroundColor: AppColors.onAccent,
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: AppColors.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: AppColors.border),
      ),
      titleTextStyle: heading(size: 20, colour: AppColors.orange),
      contentTextStyle: GoogleFonts.getFont(bodyFont,
          color: AppColors.text, fontSize: 15),
    ),
    snackBarTheme: const SnackBarThemeData(
      backgroundColor: AppColors.surfaceRaised,
      contentTextStyle: TextStyle(color: AppColors.text),
    ),
    listTileTheme: ListTileThemeData(
      iconColor: AppColors.orange,
      textColor: AppColors.text,
      titleTextStyle: GoogleFonts.getFont(bodyFont,
          color: AppColors.text, fontSize: 16, fontWeight: FontWeight.w500),
      // Second line on settings / colours cards: soft cyan so it stands apart.
      subtitleTextStyle: GoogleFonts.getFont(bodyFont,
          color: AppColors.subtitleText, fontSize: 13.5),
    ),
    iconTheme: const IconThemeData(color: AppColors.text),
    progressIndicatorTheme:
        const ProgressIndicatorThemeData(color: AppColors.cyan),
    sliderTheme: const SliderThemeData(
      activeTrackColor: AppColors.cyan,
      inactiveTrackColor: AppColors.track,
      thumbColor: AppColors.cyan,
      valueIndicatorColor: AppColors.surfaceRaised,
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((states) =>
          states.contains(WidgetState.selected)
              ? AppColors.cyan
              : AppColors.mutedText),
      trackColor: WidgetStateProperty.resolveWith((states) =>
          states.contains(WidgetState.selected)
              ? AppColors.cyanDim
              : AppColors.track),
      trackOutlineColor: WidgetStateProperty.all(AppColors.border),
    ),
    checkboxTheme: CheckboxThemeData(
      fillColor: WidgetStateProperty.resolveWith((states) =>
          states.contains(WidgetState.selected) ? AppColors.cyan : null),
      checkColor: WidgetStateProperty.all(AppColors.onAccent),
    ),
    radioTheme: RadioThemeData(
      fillColor: WidgetStateProperty.resolveWith((states) =>
          states.contains(WidgetState.selected)
              ? AppColors.cyan
              : AppColors.mutedText),
    ),
    inputDecorationTheme: const InputDecorationTheme(
      enabledBorder: UnderlineInputBorder(
          borderSide: BorderSide(color: AppColors.border)),
      focusedBorder: UnderlineInputBorder(
          borderSide: BorderSide(color: AppColors.cyan, width: 2)),
      floatingLabelStyle: TextStyle(color: AppColors.cyan),
      hintStyle: TextStyle(color: AppColors.mutedText),
      counterStyle: TextStyle(color: AppColors.mutedText),
    ),
    textSelectionTheme: const TextSelectionThemeData(
      cursorColor: AppColors.cyan,
      selectionHandleColor: AppColors.cyan,
    ),
  );
}
