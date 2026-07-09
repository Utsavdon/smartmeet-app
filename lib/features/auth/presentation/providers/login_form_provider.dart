import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Ephemeral UI state for LoginScreen's form: password visibility only (the
/// controllers/key below are plumbing, not observed state — see
/// [LoginFormState] vs [LoginFormNotifier] fields).
class LoginFormState {
  const LoginFormState({this.obscurePassword = true});

  final bool obscurePassword;

  LoginFormState copyWith({bool? obscurePassword}) {
    return LoginFormState(obscurePassword: obscurePassword ?? this.obscurePassword);
  }
}

/// Owns LoginScreen's form controllers and key so the screen itself can be a
/// stateless [ConsumerWidget] — the controllers live exactly as long as this
/// `.autoDispose` provider is watched (i.e. exactly as long as LoginScreen
/// is on-screen), and are disposed via [dispose] the same way a
/// `State.dispose()` would, just triggered by Riverpod instead of the
/// widget lifecycle directly.
class LoginFormNotifier extends StateNotifier<LoginFormState> {
  LoginFormNotifier() : super(const LoginFormState());

  final formKey = GlobalKey<FormState>();
  final emailController = TextEditingController();
  final passwordController = TextEditingController();

  void toggleObscurePassword() {
    state = state.copyWith(obscurePassword: !state.obscurePassword);
  }

  @override
  void dispose() {
    emailController.dispose();
    passwordController.dispose();
    super.dispose();
  }
}

final loginFormProvider = StateNotifierProvider.autoDispose<LoginFormNotifier, LoginFormState>(
  (ref) => LoginFormNotifier(),
);
