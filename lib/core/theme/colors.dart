import 'package:flutter/material.dart';

/// Central color palette for SmartMeet. Kept separate from [AppTheme] so
/// widgets that need a raw brand color (e.g. a connection-quality dot) can
/// import just the palette without pulling in ThemeData construction.
///
/// Tokens mirror Discord's dark-theme layering and "Blurple" brand color —
/// kept 1:1 with the web client's `styles/global.css` custom properties so
/// both platforms read as one product.
class AppColors {
  AppColors._();

  static const Color primary = Color(0xFF5865F2); // Discord Blurple
  static const Color primaryHover = Color(0xFF4752C4);
  static const Color primaryActive = Color(0xFF3C45A5);
  static const Color primarySoft = Color(0x265865F2);

  // Dark surfaces (this app is dark-first — see AppTheme.dark). Named and
  // layered the way Discord layers its own dark theme: darkest at the
  // outermost chrome, progressively lighter toward content surfaces.
  static const Color backgroundDark = Color(0xFF1E1F22);
  static const Color backgroundElevatedDark = Color(0xFF383A40);
  static const Color surfaceDark = Color(0xFF2B2D31);
  static const Color surfaceRaisedDark = Color(0xFF313338);
  static const Color borderDark = Color(0xFF1E1F22);
  static const Color borderStrongDark = Color(0xFF3F4147);

  // Light surfaces, kept for AppTheme.light / system-theme users.
  static const Color backgroundLight = Color(0xFFF8FAFC);
  static const Color surfaceLight = Color(0xFFFFFFFF);
  static const Color textPrimaryLight = Color(0xFF0F172A);
  static const Color textSecondaryLight = Color(0xFF64748B);

  static const Color textPrimaryDark = Color(0xFFF2F3F5);
  static const Color textSecondaryDark = Color(0xFFB5BAC1);
  static const Color textFaintDark = Color(0xFF80848E);

  static const Color error = Color(0xFFDA373C);
  static const Color errorSoft = Color(0x26DA373C);
  static const Color success = Color(0xFF23A55A);
  static const Color warning = Color(0xFFF0B232);

  // Presence status colors (Discord's classic online/idle/dnd/offline set).
  static const Color statusOnline = Color(0xFF23A55A);
  static const Color statusIdle = Color(0xFFF0B232);
  static const Color statusDnd = Color(0xFFF23F43);
  static const Color statusOffline = Color(0xFF80848E);

  // Connection-quality indicator colors (excellent -> poor).
  static const Color qualityExcellent = Color(0xFF23A55A);
  static const Color qualityGood = Color(0xFF84CC16);
  static const Color qualityFair = Color(0xFFF0B232);
  static const Color qualityPoor = Color(0xFFF23F43);

  // Video call surface colors.
  static const Color callBackground = Color(0xFF000000);
  static const Color tileBackground = Color(0xFF2B2D31);
  static const Color mutedIndicator = Color(0xFFF23F43);
  static const Color activeSpeakerBorder = Color(0xFF23A55A);

  /// Intentionally a flat fill, not an actual gradient (both stops are the
  /// same color) — kept as a `LinearGradient` so call sites using
  /// `decoration: BoxDecoration(gradient: AppColors.brandGradient)` didn't
  /// need to change when the brand moved from an indigo/violet gradient to
  /// Discord's solid-Blurple avatar/icon treatment.
  static const LinearGradient brandGradient = LinearGradient(
    colors: [primary, primary],
  );
}
