/// One theme, built for a phone held at a front door.
///
/// The font is the bundled Roboto under `fonts/`, licence beside it, declared
/// in the pubspec under that exact family name so the web engine does not fetch
/// its own copy. Nothing is fetched: `test/ascii_strings_test.dart` holds both
/// that and the rule that every UI string stays ASCII.
library;

import 'package:flutter/material.dart';

class AppTheme {
  const AppTheme._();

  /// A calm deep teal. Not a warning colour: the card is read by somebody
  /// deciding whether to open a door, and it should not look like an alarm.
  static const Color seed = Color(0xFF0F766E);

  /// For the states that are not a completed visit.
  static const Color warnLight = Color(0xFFB45309);
  static const Color warnDark = Color(0xFFFBBF24);

  static ThemeData light() => _base(Brightness.light);

  static ThemeData dark() => _base(Brightness.dark);

  static ThemeData _base(Brightness brightness) {
    final scheme = ColorScheme.fromSeed(
      seedColor: seed,
      brightness: brightness,
    );
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      fontFamily: 'Roboto',
      visualDensity: VisualDensity.standard,
      appBarTheme: AppBarTheme(
        backgroundColor: scheme.surfaceContainerHighest,
        foregroundColor: scheme.onSurface,
        centerTitle: false,
        titleTextStyle: TextStyle(
          fontFamily: 'Roboto',
          fontSize: 20,
          fontWeight: FontWeight.w700,
          color: scheme.onSurface,
        ),
      ),
      cardTheme: CardThemeData(
        margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: scheme.outlineVariant),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(0, 52),
          textStyle: const TextStyle(
            fontFamily: 'Roboto',
            fontSize: 17,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48)),
      ),
      inputDecorationTheme: const InputDecorationTheme(
        border: OutlineInputBorder(),
        isDense: true,
      ),
      listTileTheme: const ListTileThemeData(
        titleTextStyle: TextStyle(
          fontFamily: 'Roboto',
          fontSize: 17,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  /// The colour for a state that is not a completed visit.
  static Color warn(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? warnDark : warnLight;
}
