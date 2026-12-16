import 'package:material_ui/material_ui.dart';

ThemeData buildTheme(Brightness brightness) => ThemeData(
  colorScheme: ColorScheme.fromSeed(
    seedColor: const Color(0xFF1B7F5C),
    brightness: brightness,
  ),
  useMaterial3: true,
);
