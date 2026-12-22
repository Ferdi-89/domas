import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../../core/theme/app_colors.dart';
import '../application/auth_providers.dart';
import '../domain/auth_validators.dart';
import 'widgets/auth_receipt_frame.dart';

/// Halaman Registrasi Akun Baru (`UC-01`).
class RegisterPage extends ConsumerStatefulWidget {
  const RegisterPage({super.key});

  @override
  ConsumerState<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends ConsumerState<RegisterPage> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();
  bool _obscurePassword = true;
  bool _obscureConfirm = true;

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final result = await ref.read(authControllerProvider.notifier).signUp(
          name: _nameController.text,
          email: _emailController.text,
          password: _passwordController.text,
        );
    if (!mounted || result == null) return;

    if (result.requiresEmailConfirmation) {
      context.go('/login');
    } else if (result.profile != null) {
      context.go('/beranda');
    }
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authControllerProvider);

    return AuthReceiptFrame(
      title: 'Buat Akun DOMAS',
      subtitle: 'Mulai catat keuangan kuliahmu dengan rapi dan bebas ribet.',
      errorMessage: authState.errorMessage,
      infoMessage: authState.infoMessage,
      footer: Wrap(
        alignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 4,
        children: [
          Text(
            'Sudah punya akun?',
            style: GoogleFonts.plusJakartaSans(
              fontSize: 14,
              color: AppColors.onSurfaceVariant,
            ),
          ),
          TextButton(
            onPressed: authState.isSubmitting
                ? null
                : () {
                    ref.read(authControllerProvider.notifier).clearMessages();
                    context.go('/login');
                  },
            style: TextButton.styleFrom(
              foregroundColor: AppColors.primary,
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: Text(
              'Masuk',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AuthTextField(
              controller: _nameController,
              label: 'Nama Lengkap',
              hintText: 'Contoh: Raka Mahendra',
              textInputAction: TextInputAction.next,
              validator: AuthValidators.validateName,
              enabled: !authState.isSubmitting,
            ),
            const SizedBox(height: 14),
            AuthTextField(
              controller: _emailController,
              label: 'Email',
              hintText: 'nama@kampus.ac.id',
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
              validator: AuthValidators.validateEmail,
              enabled: !authState.isSubmitting,
            ),
            const SizedBox(height: 14),
            AuthTextField(
              controller: _passwordController,
              label: 'Kata Sandi',
              hintText: 'Masukkan kata sandi',
              obscureText: _obscurePassword,
              textInputAction: TextInputAction.next,
              validator: (value) =>
                  AuthValidators.validatePassword(value, isSignUp: true),
              enabled: !authState.isSubmitting,
              suffixIcon: IconButton(
                onPressed: () {
                  setState(() => _obscurePassword = !_obscurePassword);
                },
                tooltip: _obscurePassword
                    ? 'Tampilkan kata sandi'
                    : 'Sembunyikan kata sandi',
                icon: Icon(
                  _obscurePassword
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                  size: 18,
                  color: AppColors.onSurfaceVariant,
                ),
              ),
            ),
            const SizedBox(height: 14),
            AuthTextField(
              controller: _confirmController,
              label: 'Konfirmasi Kata Sandi',
              hintText: 'Ulangi kata sandi',
              obscureText: _obscureConfirm,
              textInputAction: TextInputAction.done,
              validator: (value) => AuthValidators.validateConfirmPassword(
                value,
                _passwordController.text,
              ),
              enabled: !authState.isSubmitting,
              onFieldSubmitted: (_) => _submit(),
              suffixIcon: IconButton(
                onPressed: () {
                  setState(() => _obscureConfirm = !_obscureConfirm);
                },
                tooltip: _obscureConfirm
                    ? 'Tampilkan konfirmasi kata sandi'
                    : 'Sembunyikan konfirmasi kata sandi',
                icon: Icon(
                  _obscureConfirm
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                  size: 18,
                  color: AppColors.onSurfaceVariant,
                ),
              ),
            ),
            const SizedBox(height: 20),
            AuthPrimaryButton(
              label: 'Daftar Akun',
              isLoading: authState.isSubmitting,
              onPressed: _submit,
            ),
            const SizedBox(height: 12),
            GoogleAuthButton(
              label: 'Daftar dengan Google',
              isLoading: authState.isSubmitting,
              onPressed: () async {
                final success = await ref
                    .read(authControllerProvider.notifier)
                    .signInWithGoogle();
                if (success && mounted) {
                  context.go('/beranda');
                }
              },
            ),
          ],
        ),
      ),
    );
  }
}
