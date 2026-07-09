/// Pure, dependency-free form-field validators used by auth screens and the
/// create-room dialog. Kept as static functions returning a nullable error
/// string so they plug directly into `TextFormField.validator`.
class Validators {
  Validators._();

  static final RegExp _emailRegex =
      RegExp(r'^[\w\.\-\+]+@([\w\-]+\.)+[\w\-]{2,}$');

  static String? email(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Email is required';
    }
    if (!_emailRegex.hasMatch(value.trim())) {
      return 'Enter a valid email address';
    }
    return null;
  }

  static String? password(String? value, {int minLength = 8}) {
    if (value == null || value.isEmpty) {
      return 'Password is required';
    }
    if (value.length < minLength) {
      return 'Password must be at least $minLength characters';
    }
    final bool hasLetter = value.contains(RegExp(r'[A-Za-z]'));
    final bool hasDigit = value.contains(RegExp(r'[0-9]'));
    if (!hasLetter || !hasDigit) {
      return 'Password must contain letters and numbers';
    }
    return null;
  }

  static String? confirmPassword(String? value, String original) {
    if (value == null || value.isEmpty) {
      return 'Please confirm your password';
    }
    if (value != original) {
      return 'Passwords do not match';
    }
    return null;
  }

  static final RegExp _usernameRegex = RegExp(r'^[a-zA-Z0-9]+$');

  /// Mirrors the backend's Joi rule for `/auth/register` (alphanumeric,
  /// 3-30 characters, see backend/src/utils/validators.js) — client-side
  /// validation here is purely for fast feedback; the backend re-validates.
  static String? username(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Username is required';
    }
    final trimmed = value.trim();
    if (trimmed.length < 3 || trimmed.length > 30) {
      return 'Username must be 3-30 characters';
    }
    if (!_usernameRegex.hasMatch(trimmed)) {
      return 'Username can only contain letters and numbers';
    }
    return null;
  }

  static String? roomName(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Room name is required';
    }
    if (value.trim().length > 60) {
      return 'Room name must be under 60 characters';
    }
    return null;
  }

  static String? roomPassword(String? value, {required bool required}) {
    if (!required) return null;
    if (value == null || value.isEmpty) {
      return 'Password is required for private rooms';
    }
    if (value.length < 4) {
      return 'Password must be at least 4 characters';
    }
    return null;
  }

  static String? notEmpty(String? value, {String fieldName = 'This field'}) {
    if (value == null || value.trim().isEmpty) {
      return '$fieldName is required';
    }
    return null;
  }
}

// ⚡ IMPROVEMENT SUGGESTIONS FOR VALIDATORS:
// 1. Move error copy into an l10n/ARB-based localization layer so validators return
//    keys, not hard-coded English strings, for international users.
// 2. Add async validators (e.g. debounced "email already registered" check against
//    the backend) surfaced as a separate AsyncValidator abstraction to keep sync
//    validators fast and side-effect free.
// PRIORITY: Low
// IMPLEMENTATION_EFFORT: Medium
// IMPACT: Low
