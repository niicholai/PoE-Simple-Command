import 'package:material_ui/material_ui.dart';

const String pscAppTitle = 'PoE Simple Command';

const Color pscPrimary = Color(0xFF116466);
const Color pscAccent = Color(0xFFD88B85);
const Color pscPositive = Color(0xFF74BD92);
const Color pscCopper = Color(0xFFD9B08C);
const Color pscAction = Color(0xFFFFCB9A);
const Color pscSecondary = Color(0xFFABC6C0);
const Color pscMuted = Color(0xFF64847D);
const Color pscBackground = Color(0xFF0D1B1B);
const Color pscInset = Color(0xFF081717);
const Color pscPanel = Color(0xFF2C3531);
const Color pscInk = Color(0xFFD1E8E2);

ThemeData buildPscTheme() {
  final colorScheme =
      ColorScheme.fromSeed(
        seedColor: pscPrimary,
        brightness: Brightness.dark,
      ).copyWith(
        primary: pscAction,
        onPrimary: pscInset,
        secondary: pscSecondary,
        onSecondary: pscInset,
        secondaryContainer: pscPrimary,
        onSecondaryContainer: pscInk,
        error: pscAccent,
        onError: pscInset,
        surface: pscPanel,
        onSurface: pscInk,
        onSurfaceVariant: pscSecondary,
        outline: pscMuted,
      );
  return ThemeData(
    useMaterial3: true,
    fontFamily: 'Segoe UI',
    colorScheme: colorScheme,
    scaffoldBackgroundColor: pscBackground,
    appBarTheme: const AppBarTheme(
      backgroundColor: pscInset,
      foregroundColor: pscInk,
      toolbarHeight: 44,
      surfaceTintColor: Colors.transparent,
    ),
    inputDecorationTheme: InputDecorationTheme(
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: pscMuted),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: pscMuted),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: pscAction, width: 2),
      ),
      filled: true,
      fillColor: pscInset,
    ),
  );
}
