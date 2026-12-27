import 'package:material_ui/material_ui.dart';

// A deep teal with a warm accent: reads well on cut-outs of any colour.
const _seed = Color(0xFF1F5C5A);

ThemeData dripdTheme(Brightness b) => ThemeData(
      colorScheme: ColorScheme.fromSeed(seedColor: _seed, brightness: b),
      useMaterial3: true,
      visualDensity: VisualDensity.standard,
      cardTheme: const CardThemeData(clipBehavior: Clip.antiAlias),
    );
