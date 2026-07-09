import 'package:flutter/material.dart';

/// Shared text field used by LoginScreen/SignupScreen so both screens render
/// visually identical inputs and share obscure-text/validation wiring.
///
/// Deliberately stateless: obscure-text visibility is owned by the parent
/// screen's Riverpod notifier (e.g. `LoginFormNotifier`) and passed in, so
/// this widget has no local state of its own to manage or dispose.
class AuthTextField extends StatelessWidget {
  const AuthTextField({
    super.key,
    required this.label,
    required this.controller,
    this.obscureText = false,
    this.onToggleObscureText,
    this.keyboardType,
    this.validator,
    this.textInputAction = TextInputAction.next,
    this.prefixIcon,
    this.autofillHints,
  });

  final String label;
  final TextEditingController controller;
  final bool obscureText;
  final VoidCallback? onToggleObscureText;
  final TextInputType? keyboardType;
  final String? Function(String?)? validator;
  final TextInputAction textInputAction;
  final IconData? prefixIcon;
  final Iterable<String>? autofillHints;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      obscureText: obscureText,
      keyboardType: keyboardType,
      textInputAction: textInputAction,
      validator: validator,
      autofillHints: autofillHints,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: prefixIcon != null ? Icon(prefixIcon) : null,
        suffixIcon: onToggleObscureText != null
            ? IconButton(
                icon: Icon(obscureText ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                onPressed: onToggleObscureText,
              )
            : null,
      ),
    );
  }
}

// ⚡ IMPROVEMENT SUGGESTIONS FOR AUTH_TEXT_FIELD:
// 1. Add a debounced onChanged hook for async validation (e.g. email availability)
//    surfaced as a small inline spinner/check icon.
// PRIORITY: Low
// IMPLEMENTATION_EFFORT: Low
// IMPACT: Low
