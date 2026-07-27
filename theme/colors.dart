import 'package:flutter/material.dart';

class AppColors {
  // ── Brand ──────────────────────────────────────────────────────────
  static const Color primary = Color(0xFF16A34A);
  static const Color primaryLight = Color(0xFF86EFAC);
  static const Color primaryDark = Color(0xFF15803D);

  static const Color accent = Color(0xFFF59E0B); // warm amber
  static const Color accentLight = Color(0xFFFBBF24);

  // ── Backgrounds ────────────────────────────────────────────────────
  // Light theme now: white/near-white surfaces, stepping up slightly in
  // darkness for cards vs. raised elements, instead of the old
  // near-black background.
  static const Color background = Color(0xFFFFFFFF);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color surfaceRaised = Color(0xFFF8FAFC);

  static const Color border = Color(0xFFE2E8F0);

  // Aliases used by several screens for the same surface levels — kept
  // in sync with surface/surfaceRaised/border above.
  // `onyx` is the readable foreground color on top of solid, saturated
  // brand-colored elements (buttons, filled badges) — white reads best
  // against the vivid primary/accent greens and ambers used here.
  static const Color onyx = Color(0xFFFFFFFF);
  static const Color onyxSurface = surface;
  static const Color onyxRaised = surfaceRaised;
  static const Color onyxBorder = border;

  // ── Text ───────────────────────────────────────────────────────────
  static const Color textPrimary = Color(0xFF0F172A);
  static const Color textSecondary = Color(0xFF475569);
  static const Color textMuted = Color(0xFF94A3B8);

  // ── Status ─────────────────────────────────────────────────────────
  static const Color success = Color(0xFF16A34A);
  static const Color warning = Color(0xFFF97316);
  static const Color error = Color(0xFFEF4444);
}