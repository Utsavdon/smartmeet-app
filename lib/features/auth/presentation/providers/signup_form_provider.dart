import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class SignupFormState {
  const SignupFormState({this.obscurePassword = true, this.obscureConfirmPassword = true});

  final bool obscurePassword;
  final bool obscureConfirmPassword;

  SignupFormState copyWith({bool? obscurePassword, bool? obscureConfirmPassword}) {
    return SignupFormState(
      obscurePassword: obscurePassword ?? this.obscurePassword,
      obscureConfirmPassword: obscureConfirmPassword ?? this.obscureConfirmPassword,
    );
  }
}

/// Owns SignupScreen's form controllers/key so the screen can be a
/// stateless `ConsumerWidget` — controllers live exactly as long as this
/// `.autoDispose` provider is watched and are disposed via [dispose] the
/// same way `State.dispose()` would, just triggered by Riverpod.
class SignupFormNotifier extends StateNotifier<SignupFormState> {
  SignupFormNotifier() : super(const SignupFormState());

  final formKey = GlobalKey<FormState>();
  final usernameController = TextEditingController();
  final emailController = TextEditingController();
  final passwordController = TextEditingController();
  final confirmPasswordController = TextEditingController();

  void toggleObscurePassword() {
    state = state.copyWith(obscurePassword: !state.obscurePassword);
  }

  void toggleObscureConfirmPassword() {
    state = state.copyWith(obscureConfirmPassword: !state.obscureConfirmPassword);
  }

  @override
  void dispose() {
    usernameController.dispose();
    emailController.dispose();
    passwordController.dispose();
    confirmPasswordController.dispose();
    super.dispose();
  }
}

final signupFormProvider = StateNotifierProvider.autoDispose<SignupFormNotifier, SignupFormState>(
  (ref) => SignupFormNotifier(),
);
