import 'package:flutter/material.dart';

const _seed = Color(0xFF12408F); // dark-blue primary (Report 11.4)

ThemeData buildTheme(Brightness b) {
  final scheme = ColorScheme.fromSeed(seedColor: _seed, brightness: b);
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: scheme.surface,
    visualDensity: VisualDensity.standard,
    materialTapTargetSize: MaterialTapTargetSize.padded, // >= 48dp targets
  );
}

/// Status colours always travel with an icon and label, never colour alone (Report 11.3).
class StatusStyle {
  const StatusStyle(this.label, this.icon, this.color);
  final String label;
  final IconData icon;
  final Color color;

  static StatusStyle of(String status, Brightness b) {
    final dark = b == Brightness.dark;
    switch (status) {
      case 'overdue':
        return StatusStyle('Overdue', Icons.error_rounded, dark ? const Color(0xFFFF8A80) : const Color(0xFFB3261E));
      case 'soon':
        return StatusStyle('Due soon', Icons.schedule_rounded, dark ? const Color(0xFFFFCA6B) : const Color(0xFF8A5A00));
      default:
        return StatusStyle('OK', Icons.check_circle_rounded, dark ? const Color(0xFF7DDC9A) : const Color(0xFF1B6B3A));
    }
  }
}
