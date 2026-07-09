import 'package:flutter/material.dart';

/// Small, focused extensions used throughout the UI layer to avoid
/// repeating boilerplate (theme lookups, date formatting, string helpers).
extension BuildContextX on BuildContext {
  ThemeData get theme => Theme.of(this);
  TextTheme get textTheme => Theme.of(this).textTheme;
  ColorScheme get colors => Theme.of(this).colorScheme;
  Size get screenSize => MediaQuery.of(this).size;

  void showSnackBar(String message, {bool isError = false}) {
    ScaffoldMessenger.of(this)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: isError ? Theme.of(this).colorScheme.error : null,
          behavior: SnackBarBehavior.floating,
        ),
      );
  }
}

extension StringX on String {
  String capitalize() {
    if (isEmpty) return this;
    return this[0].toUpperCase() + substring(1);
  }

  bool get isBlank => trim().isEmpty;

  /// Returns initials for an avatar, e.g. "Jane Doe" -> "JD".
  String initials({int maxChars = 2}) {
    final parts = trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    final buffer = StringBuffer();
    for (final part in parts.take(maxChars)) {
      buffer.write(part[0].toUpperCase());
    }
    return buffer.toString();
  }
}

extension DateTimeX on DateTime {
  String toShortTime() {
    final hour = hour12;
    final minute = this.minute.toString().padLeft(2, '0');
    final period = this.hour >= 12 ? 'PM' : 'AM';
    return '$hour:$minute $period';
  }

  int get hour12 {
    final h = hour % 12;
    return h == 0 ? 12 : h;
  }

  String toRelative() {
    final now = DateTime.now();
    final diff = now.difference(this);
    if (diff.inSeconds < 60) return 'just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    if (diff.inDays < 7) return '${diff.inDays}d ago';
    return '$year-${month.toString().padLeft(2, '0')}-${day.toString().padLeft(2, '0')}';
  }
}

extension DurationX on Duration {
  /// Formats as mm:ss or hh:mm:ss for call timers / recording playback.
  String toClock() {
    final hours = inHours;
    final minutes = inMinutes.remainder(60);
    final seconds = inSeconds.remainder(60);
    final mm = minutes.toString().padLeft(2, '0');
    final ss = seconds.toString().padLeft(2, '0');
    if (hours > 0) {
      return '${hours.toString().padLeft(2, '0')}:$mm:$ss';
    }
    return '$mm:$ss';
  }
}

// ⚡ IMPROVEMENT SUGGESTIONS FOR EXTENSIONS:
// 1. Replace the hand-rolled toShortTime/toRelative with `intl`'s DateFormat once a
//    locale strategy is settled, to get correct pluralization and locale-aware formats
//    for free instead of hard-coded English.
// PRIORITY: Low
// IMPLEMENTATION_EFFORT: Low
// IMPACT: Low
