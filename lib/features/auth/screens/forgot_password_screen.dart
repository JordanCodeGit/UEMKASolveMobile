import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '/core/constants/app_colors.dart';
import '/core/widgets/app_popup.dart';
import '/core/widgets/auth_page_shell.dart';
import '/core/widgets/custom_text_field.dart';
import '/core/widgets/gradient_button.dart';
import '/features/auth/controllers/auth_controller.dart';

class ForgotPasswordScreen extends ConsumerStatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  ConsumerState<ForgotPasswordScreen> createState() =>
      _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends ConsumerState<ForgotPasswordScreen> {
  final _emailController = TextEditingController();

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final email = _emailController.text.trim();

    if (email.isEmpty) {
      await AppPopup.warning(
        context,
        title: 'Email Kosong',
        message: 'Masukkan email akun Anda terlebih dahulu.',
      );
      return;
    }

    if (!email.contains('@')) {
      await AppPopup.warning(
        context,
        title: 'Email Tidak Valid',
        message: 'Masukkan format email yang benar.',
      );
      return;
    }

    await ref.read(authControllerProvider.notifier).forgotPassword(
          email: email,
        );

    final state = ref.read(authControllerProvider);

    if (!mounted) return;

    state.whenOrNull(
      data: (_) async {
        await AppPopup.success(
          context,
          title: 'Link Reset Dikirim',
          message:
              'Link reset password berhasil dikirim. Silakan cek inbox atau folder spam email Anda.',
        );

        if (!mounted) return;
        context.go('/login');
      },
      error: (error, _) async {
        await AppPopup.error(
          context,
          title: 'Gagal Mengirim Link',
          message: error.toString(),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authControllerProvider);
    final isLoading = authState.isLoading;

    return AuthPageShell(
      title: 'Lupa Password',
      children: [
        const Text(
          'Masukkan email yang terdaftar. Kami akan mengirimkan link untuk mengatur ulang password Anda.',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: AppColors.softText,
            fontSize: 13,
            height: 1.5,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 24),
        CustomTextField(
          hint: 'Masukkan Email',
          controller: _emailController,
          keyboardType: TextInputType.emailAddress,
        ),
        const SizedBox(height: 20),
        GradientButton(
          text: 'Kirim Link Reset',
          isLoading: isLoading,
          onPressed: _submit,
        ),
        const SizedBox(height: 16),
        GradientButton(
          text: 'Kembali ke Login',
          isOutlined: true,
          onPressed: isLoading ? null : () => context.go('/login'),
        ),
      ],
    );
  }
}
