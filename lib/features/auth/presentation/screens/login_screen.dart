import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/theme/colors.dart';
import '../../../../core/utils/extensions.dart';
import '../../../../core/utils/validators.dart';
import '../providers/auth_provider.dart';
import '../providers/login_form_provider.dart';
import '../widgets/auth_text_field.dart';

class LoginScreen extends ConsumerWidget {
  const LoginScreen({super.key});

  Future<void> _submit(BuildContext context, WidgetRef ref) async {
    final form = ref.read(loginFormProvider.notifier);
    if (!form.formKey.currentState!.validate()) return;

    final success = await ref.read(authProvider.notifier).login(
          email: form.emailController.text.trim(),
          password: form.passwordController.text,
        );
    if (!context.mounted) return;
    if (success) {
      context.go('/home');
    } else {
      final error = ref.read(authProvider).errorMessage;
      context.showSnackBar(error ?? 'Login failed', isError: true);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authState = ref.watch(authProvider);
    final formState = ref.watch(loginFormProvider);
    final form = ref.read(loginFormProvider.notifier);

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
            child: Form(
              key: form.formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 60,
                      height: 60,
                      decoration: BoxDecoration(
                        gradient: AppColors.brandGradient,
                        borderRadius: BorderRadius.circular(16),
                        boxShadow: [
                          BoxShadow(color: AppColors.primary.withValues(alpha: 0.35), blurRadius: 20, spreadRadius: 1),
                        ],
                      ),
                      child: const Icon(Icons.videocam_rounded, size: 28, color: Colors.white),
                    ),
                  ),
                  const SizedBox(height: 24),
                  Text(
                    'Welcome back',
                    style: context.textTheme.headlineSmall,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Log in to join or start a meeting',
                    style: context.textTheme.bodyMedium?.copyWith(color: context.colors.outline),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 32),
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
                    textInputAction: TextInputAction.done,
                    validator: (v) => Validators.notEmpty(v, fieldName: 'Password'),
                    autofillHints: const [AutofillHints.password],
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
                        : const Text('Log in'),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text("Don't have an account?", style: context.textTheme.bodyMedium?.copyWith(color: context.colors.outline)),
                      TextButton(
                        onPressed: () => context.push('/signup'),
                        child: const Text('Sign up'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ⚡ IMPROVEMENT SUGGESTIONS FOR LOGIN_SCREEN:
// 1. Add "Forgot password" flow once the backend exposes a password-reset endpoint;
//    currently there's no reset path if a user is locked out.
// 2. Persist the last-used email locally (non-sensitive) to prefill the field on
//    return visits, reducing login friction.
// PRIORITY: Low
// IMPLEMENTATION_EFFORT: Low
// IMPACT: Medium
