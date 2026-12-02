import 'package:flutter/material.dart';

/// Semantic colors shared by Material controls and the custom ledger widgets.
class LedgerPalette {
  const LedgerPalette._({
    required this.paper,
    required this.surface,
    required this.inset,
    required this.ink,
    required this.muted,
    required this.line,
    required this.red,
    required this.onRed,
    required this.redSoft,
    required this.green,
    required this.gold,
    required this.blue,
    required this.orange,
  });

  final Color paper, surface, inset, ink, muted, line;
  final Color red, onRed, redSoft, green, gold, blue, orange;

  static const light = LedgerPalette._(
    paper: Color(0xFFFAF8F5),
    surface: Color(0xFFFFFDFC),
    inset: Color(0xFFF3EEE7),
    ink: Color(0xFF302925),
    muted: Color(0xFF756B63),
    line: Color(0xFFE8E0D7),
    red: Color(0xFFC62828),
    onRed: Colors.white,
    redSoft: Color(0xFFF8EAE7),
    green: Color(0xFF35624A),
    gold: Color(0xFF875D13),
    blue: Color(0xFF386689),
    orange: Color(0xFF99551D),
  );

  static const dark = LedgerPalette._(
    paper: Color(0xFF1B1919),
    surface: Color(0xFF262323),
    inset: Color(0xFF322E2D),
    ink: Color(0xFFE9E1DB),
    muted: Color(0xFFBEB1A9),
    line: Color(0xFF504846),
    red: Color(0xFFF09B8D),
    onRed: Color(0xFF411C18),
    redSoft: Color(0xFF482D2B),
    green: Color(0xFF9AC9A6),
    gold: Color(0xFFDBBA7E),
    blue: Color(0xFFA1C3DB),
    orange: Color(0xFFE3AC83),
  );

  static LedgerPalette forBrightness(Brightness brightness) =>
      brightness == Brightness.dark ? dark : light;
}

extension LedgerThemeContext on BuildContext {
  LedgerPalette get ledgerColors =>
      LedgerPalette.forBrightness(Theme.of(this).brightness);
}
