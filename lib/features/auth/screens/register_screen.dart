import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '/core/constants/app_colors.dart';
import '/core/widgets/app_popup.dart';
import '/core/widgets/auth_page_shell.dart';
import '/core/widgets/gradient_button.dart';
import '/features/auth/controllers/auth_controller.dart';

class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final name = _nameController.text.trim();
    final email = _emailController.text.trim();
    final password = _passwordController.text;
    final confirmPassword = _confirmPasswordController.text;

    if (name.isEmpty || email.isEmpty || password.isEmpty) {
      await AppPopup.warning(
        context,
        title: 'Data Belum Lengkap',
        message: 'Nama, email, dan password wajib diisi.',
      );
      return;
    }

    if (password.length < 8) {
      await AppPopup.warning(
        context,
        title: 'Password Terlalu Pendek',
        message: 'Password minimal 8 karakter.',
      );
      return;
    }

    if (password != confirmPassword) {
      await AppPopup.error(
        context,
        title: 'Password Tidak Sama',
        message: 'Konfirmasi password harus sama dengan password.',
      );
      return;
    }

    await ref.read(authControllerProvider.notifier).register(
          name: name,
          email: email,
          password: password,
        );

    final state = ref.read(authControllerProvider);

    if (!mounted) return;

    state.whenOrNull(
      data: (_) async {
        final encodedEmail = Uri.encodeComponent(email);

        if (!mounted) return;
        context.go('/verify-email?email=$encodedEmail');
      },
      error: (error, _) async {
        await AppPopup.error(
          context,
          title: 'Daftar Gagal',
          message: error.toString(),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final isLoading = ref.watch(authControllerProvider).isLoading;

    return AuthPageShell(
      title: 'Daftar',
      children: [
        _AuthTextField(
          hint: 'Nama',
          controller: _nameController,
          prefixIcon: Icons.person_outline_rounded,
        ),
        const SizedBox(height: 14),

        _AuthTextField(
          hint: 'Email',
          controller: _emailController,
          keyboardType: TextInputType.emailAddress,
          prefixIcon: Icons.email_outlined,
        ),
        const SizedBox(height: 14),

        _AuthTextField(
          hint: 'Password',
          controller: _passwordController,
          obscureText: _obscurePassword,
          prefixIcon: Icons.lock_outline_rounded,
          suffixIcon: IconButton(
            onPressed: () {
              setState(() {
                _obscurePassword = !_obscurePassword;
              });
            },
            icon: Icon(
              _obscurePassword
                  ? Icons.visibility_off_outlined
                  : Icons.visibility_outlined,
              color: AppColors.softText,
              size: 20,
            ),
          ),
        ),
        const SizedBox(height: 14),

        _AuthTextField(
          hint: 'Konfirmasi Password',
          controller: _confirmPasswordController,
          obscureText: _obscureConfirmPassword,
          prefixIcon: Icons.lock_reset_rounded,
          suffixIcon: IconButton(
            onPressed: () {
              setState(() {
                _obscureConfirmPassword = !_obscureConfirmPassword;
              });
            },
            icon: Icon(
              _obscureConfirmPassword
                  ? Icons.visibility_off_outlined
                  : Icons.visibility_outlined,
              color: AppColors.softText,
              size: 20,
            ),
          ),
        ),

        const SizedBox(height: 18),

        GradientButton(
          text: 'Daftar',
          isLoading: isLoading,
          onPressed: _submit,
        ),

        const SizedBox(height: 14),

        GradientButton(
          text: 'Masuk',
          isOutlined: true,
          onPressed: isLoading ? null : () => context.go('/login'),
        ),
      ],
    );
  }
}

class _AuthTextField extends StatelessWidget {
  final String hint;
  final TextEditingController controller;
  final TextInputType? keyboardType;
  final bool obscureText;
  final IconData? prefixIcon;
  final Widget? suffixIcon;

  const _AuthTextField({
    required this.hint,
    required this.controller,
    this.keyboardType,
    this.obscureText = false,
    this.prefixIcon,
    this.suffixIcon,
  });

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      keyboardType: keyboardType,
      obscureText: obscureText,
      style: const TextStyle(
        color: AppColors.darkText,
        fontSize: 13,
        fontWeight: FontWeight.w600,
      ),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: const TextStyle(
          color: AppColors.softText,
          fontSize: 13,
        ),
        prefixIcon: prefixIcon == null
            ? null
            : Icon(
                prefixIcon,
                color: AppColors.softText,
                size: 20,
              ),
        suffixIcon: suffixIcon,
        filled: true,
        fillColor: AppColors.inputBg,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 18,
          vertical: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(24),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(24),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(24),
          borderSide: const BorderSide(
            color: AppColors.blue,
            width: 1.4,
          ),
        ),
      ),
    );
  }
}
