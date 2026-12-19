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

/// Halaman Login (`UC-02`).
class LoginPage extends ConsumerStatefulWidget {
  const LoginPage({super.key});

  @override
  ConsumerState<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends ConsumerState<LoginPage> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _obscurePassword = true;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final success = await ref.read(authControllerProvider.notifier).signIn(
          email: _emailController.text,
          password: _passwordController.text,
        );
    if (success && mounted) {
      context.go('/beranda');
    }
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authControllerProvider);

    return AuthReceiptFrame(
      headerTag: 'AUTH // MASUK LEDGER',
      title: 'Masuk ke Akun',
      subtitle:
          'Kelola buku kas, batas anggaran, daftar belanja, dan split bill mahasiswa.',
      mascot: InisiatorMascot.pegangKoin,
      errorMessage: authState.errorMessage,
      infoMessage: authState.infoMessage,
      footer: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Flexible(
            child: Text(
              'Belum punya akun?',
              style: AppTypography.bodySm(color: AppColors.onSurfaceVariant),
            ),
          ),
          TextButton(
            onPressed: authState.isSubmitting
                ? null
                : () {
                    ref.read(authControllerProvider.notifier).clearMessages();
                    context.go('/register');
                  },
            style: TextButton.styleFrom(
              foregroundColor: AppColors.primary,
              shape: AppBorders.zeroShape,
            ),
            child: Text(
              'DAFTAR SEKARANG ->',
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
              hintText: 'Masukkan kata sandi',
              obscureText: _obscurePassword,
              validator: (value) => AuthValidators.validatePassword(value),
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
            const SizedBox(height: AppSpacing.lg),
            BrutalistButton(
              label: 'MASUK KE LEDGER',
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
