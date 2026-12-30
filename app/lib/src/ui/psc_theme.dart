import 'package:material_ui/material_ui.dart';

const String pscAppTitle = 'PoE Simple Command';

const Color pscPrimary = Color(0xFF244855);
const Color pscAccent = Color(0xFFE64833);
const Color pscSecondary = Color(0xFF874F41);
const Color pscMuted = Color(0xFF90AEAD);
const Color pscBackground = Color(0xFFFBE9D0);
const Color pscPanel = Color(0xFFFFF7EA);
const Color pscInk = Color(0xFF1D2D2F);

ThemeData buildPscTheme() {
  final colorScheme = ColorScheme.fromSeed(seedColor: pscPrimary).copyWith(
    primary: pscPrimary,
    onPrimary: pscBackground,
    secondary: pscSecondary,
    onSecondary: pscBackground,
    error: pscAccent,
    onError: Colors.white,
    surface: pscPanel,
    onSurface: pscInk,
    outline: pscMuted,
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: colorScheme,
    scaffoldBackgroundColor: pscBackground,
    appBarTheme: const AppBarTheme(
      backgroundColor: pscPrimary,
      foregroundColor: pscBackground,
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
        borderSide: const BorderSide(color: pscPrimary, width: 2),
      ),
      filled: true,
      fillColor: pscPanel,
    ),
  );
}
