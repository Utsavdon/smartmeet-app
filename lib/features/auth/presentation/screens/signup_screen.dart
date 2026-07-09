import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/utils/extensions.dart';
import '../../../../core/utils/validators.dart';
import '../providers/auth_provider.dart';
import '../providers/signup_form_provider.dart';
import '../widgets/auth_text_field.dart';

class SignupScreen extends ConsumerWidget {
  const SignupScreen({super.key});

  Future<void> _submit(BuildContext context, WidgetRef ref) async {
    final form = ref.read(signupFormProvider.notifier);
    if (!form.formKey.currentState!.validate()) return;

    final success = await ref.read(authProvider.notifier).register(
          username: form.usernameController.text.trim(),
          email: form.emailController.text.trim(),
          password: form.passwordController.text,
        );
    if (!context.mounted) return;
    if (success) {
      context.go('/home');
    } else {
      final error = ref.read(authProvider).errorMessage;
      context.showSnackBar(error ?? 'Sign up failed', isError: true);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authState = ref.watch(authProvider);
    final formState = ref.watch(signupFormProvider);
    final form = ref.read(signupFormProvider.notifier);

    return Scaffold(
      appBar: AppBar(title: const Text('Create account')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
          child: Form(
            key: form.formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Join SmartMeet',
                  style: context.textTheme.headlineSmall,
                ),
                const SizedBox(height: 6),
                Text(
                  'Free to start — no credit card required.',
                  style: context.textTheme.bodyMedium?.copyWith(color: context.colors.outline),
                ),
                const SizedBox(height: 28),
                AuthTextField(
                  label: 'Username',
                  controller: form.usernameController,
                  prefixIcon: Icons.person_outline_rounded,
                  validator: Validators.username,
                  autofillHints: const [AutofillHints.newUsername],
                ),
                const SizedBox(height: 16),
                AuthTextField(
                  label: 'Email',
                  controller: form.emailController,
                  keyboardType: TextInputType.emailAddress,
                  prefixIcon: Icons.mail_outline_rounded,
                  validator: Validators.email,
                  autofillHints: const [AutofillHints.email],
                ),
                const SizedBox(height: 16),
                AuthTextField(
                  label: 'Password',
                  controller: form.passwordController,
                  obscureText: formState.obscurePassword,
                  onToggleObscureText: form.toggleObscurePassword,
                  prefixIcon: Icons.lock_outline_rounded,
                  validator: Validators.password,
                  autofillHints: const [AutofillHints.newPassword],
                ),
                const SizedBox(height: 16),
                AuthTextField(
                  label: 'Confirm password',
                  controller: form.confirmPasswordController,
                  obscureText: formState.obscureConfirmPassword,
                  onToggleObscureText: form.toggleObscureConfirmPassword,
                  prefixIcon: Icons.lock_outline_rounded,
                  textInputAction: TextInputAction.done,
                  validator: (v) => Validators.confirmPassword(v, form.passwordController.text),
                ),
                const SizedBox(height: 28),
                ElevatedButton.icon(
                  onPressed: authState.isLoading ? null : () => _submit(context, ref),
                  icon: authState.isLoading
                      ? const SizedBox.shrink()
                      : const Icon(Icons.arrow_forward_rounded, size: 18),
                  label: authState.isLoading
                      ? const SizedBox(
                          height: 22,
                          width: 22,
                          child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white),
                        )
                      : const Text('Sign up'),
                ),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text('Already have an account?', style: context.textTheme.bodyMedium?.copyWith(color: context.colors.outline)),
                    TextButton(
                      onPressed: () => context.pop(),
                      child: const Text('Log in'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ⚡ IMPROVEMENT SUGGESTIONS FOR SIGNUP_SCREEN:
// 1. Add a live password-strength meter driven by Validators.password's rules so
//    users get feedback before hitting submit rather than after.
// PRIORITY: Low
// IMPLEMENTATION_EFFORT: Low
// IMPACT: Low
