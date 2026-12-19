import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/brutalist_button.dart';
import '../../../../core/widgets/brutalist_input.dart';
import '../../../../core/widgets/mascot_widget.dart';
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
      headerTag: 'AUTH // REGISTRASI MAHASISWA',
      title: 'Buat Akun Baru',
      subtitle:
          'Mulai pencatatan keuangan terstruktur dengan sinkronisasi Supabase.',
      mascot: InisiatorMascot.peeking,
      errorMessage: authState.errorMessage,
      infoMessage: authState.infoMessage,
      footer: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Flexible(
            child: Text(
              'Sudah punya akun?',
              style: AppTypography.bodySm(color: AppColors.onSurfaceVariant),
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
              shape: AppBorders.zeroShape,
            ),
            child: Text(
              'KEMBALI KE MASUK ->',
              style: AppTypography.labelLg().copyWith(
                decoration: TextDecoration.underline,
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
            BrutalistInput(
              controller: _nameController,
              label: 'Nama Lengkap',
              hintText: 'Raka Pratama',
              validator: AuthValidators.validateName,
              enabled: !authState.isSubmitting,
            ),
            const SizedBox(height: AppSpacing.md),
            BrutalistInput(
              controller: _emailController,
              label: 'Email',
              hintText: 'raka@kampus.id',
              keyboardType: TextInputType.emailAddress,
              validator: AuthValidators.validateEmail,
              enabled: !authState.isSubmitting,
            ),
            const SizedBox(height: AppSpacing.md),
            BrutalistInput(
              controller: _passwordController,
              label: 'Kata Sandi',
              hintText: 'Minimal 6 karakter',
              obscureText: _obscurePassword,
              validator: (value) =>
                  AuthValidators.validatePassword(value, isSignUp: true),
              enabled: !authState.isSubmitting,
              suffixWidget: IconButton(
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
            const SizedBox(height: AppSpacing.md),
            BrutalistInput(
              controller: _confirmController,
              label: 'Konfirmasi Kata Sandi',
              hintText: 'Ulangi kata sandi',
              obscureText: _obscureConfirm,
              validator: (value) => AuthValidators.validateConfirmPassword(
                value,
                _passwordController.text,
              ),
              enabled: !authState.isSubmitting,
              suffixWidget: IconButton(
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
            const SizedBox(height: AppSpacing.lg),
            BrutalistButton(
              label: 'BUAT AKUN INISIATOR',
              expand: true,
              isLoading: authState.isSubmitting,
              onPressed: _submit,
            ),
          ],
        ),
      ),
    );
  }
}
