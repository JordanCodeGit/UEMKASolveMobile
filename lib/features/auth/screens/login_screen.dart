import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '/core/constants/app_colors.dart';
import '/core/widgets/app_popup.dart';
import '/core/widgets/auth_page_shell.dart';
import '/core/widgets/gradient_button.dart';
import '/features/auth/controllers/auth_controller.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _remember = true;
  bool _obscurePassword = true;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final email = _emailController.text.trim();
    final password = _passwordController.text;

    if (email.isEmpty || password.isEmpty) {
      await AppPopup.warning(
        context,
        title: 'Data Belum Lengkap',
        message: 'Email dan password wajib diisi.',
      );
      return;
    }

    await ref.read(authControllerProvider.notifier).login(
          email: email,
          password: password,
          remember: _remember,
        );

    final state = ref.read(authControllerProvider);

    if (!mounted) return;

    state.whenOrNull(
      data: (session) async {
        if (session == null) return;

        await AppPopup.success(
          context,
          title: 'Login Berhasil',
          message: 'Selamat datang kembali di UEMKASolve.',
        );

        if (!mounted) return;

        // Logic terbaru: role user baru otomatis owner dari backend,
        // sehingga halaman pemilihan role tidak dipakai lagi.
        context.go('/home');
      },
      error: (error, _) async {
        await AppPopup.error(
          context,
          title: 'Login Gagal',
          message: error.toString(),
        );
      },
    );
  }

  Future<void> _loginWithGoogle() async {
    const googleServerClientId = String.fromEnvironment(
      'GOOGLE_SERVER_CLIENT_ID',
    );

    if (googleServerClientId.isEmpty) {
      await AppPopup.error(
        context,
        title: 'Google Client ID Kosong',
        message:
            'Tambahkan --dart-define=GOOGLE_SERVER_CLIENT_ID=client_id_google_anda saat flutter run.',
      );
      return;
    }

    try {
      await GoogleSignIn.instance.initialize(
        serverClientId: googleServerClientId,
      );

      if (!GoogleSignIn.instance.supportsAuthenticate()) {
        if (!mounted) return;

        await AppPopup.error(
          context,
          title: 'Google Login Tidak Didukung',
          message: 'Perangkat ini tidak mendukung Google Sign-In native.',
        );
        return;
      }

      final googleUser = await GoogleSignIn.instance.authenticate(
        scopeHint: const [
          'email',
          'profile',
        ],
      );

      final idToken = googleUser.authentication.idToken;

      if (idToken == null || idToken.isEmpty) {
        if (!mounted) return;

        await AppPopup.error(
          context,
          title: 'Token Google Kosong',
          message: 'Google tidak mengembalikan idToken.',
        );
        return;
      }

      await ref.read(authControllerProvider.notifier).googleLogin(
            idToken: idToken,
          );

      final state = ref.read(authControllerProvider);

      if (!mounted) return;

      state.whenOrNull(
        data: (session) async {
          if (session == null) return;

          await AppPopup.success(
            context,
            title: 'Login Google Berhasil',
            message: 'Selamat datang di UEMKASolve.',
          );

          if (!mounted) return;

          // Logic terbaru: role user baru otomatis owner dari backend,
          // sehingga halaman pemilihan role tidak dipakai lagi.
          context.go('/home');
        },
        error: (error, _) async {
          await AppPopup.error(
            context,
            title: 'Login Google Gagal',
            message: error.toString(),
          );
        },
      );
    } catch (e) {
      if (!mounted) return;

      await AppPopup.error(
        context,
        title: 'Login Google Gagal',
        message: e.toString(),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authControllerProvider);
    final isLoading = authState.isLoading;

    return AuthPageShell(
      title: 'Masuk',
      children: [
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

        const SizedBox(height: 12),

        Row(
          children: [
            Checkbox(
              value: _remember,
              onChanged: (value) {
                setState(() => _remember = value ?? true);
              },
              visualDensity: VisualDensity.compact,
              activeColor: AppColors.blue,
            ),
            const Text(
              'Ingat saya',
              style: TextStyle(
                fontSize: 12,
                color: AppColors.darkText,
                fontWeight: FontWeight.w500,
              ),
            ),
            const Spacer(),
            GestureDetector(
              onTap: () => context.go('/forgot-password'),
              child: const Text(
                'Lupa Password?',
                style: TextStyle(
                  fontSize: 12,
                  color: AppColors.blue,
                  fontWeight: FontWeight.w700,
                  decoration: TextDecoration.underline,
                ),
              ),
            ),
          ],
        ),

        const SizedBox(height: 14),

        GradientButton(
          text: 'Masuk',
          isLoading: isLoading,
          onPressed: _submit,
        ),

        const SizedBox(height: 12),

        GradientButton(
          text: 'Daftar',
          isOutlined: true,
          onPressed: isLoading ? null : () => context.go('/register'),
        ),

        const SizedBox(height: 26),

        Row(
          children: [
            Expanded(child: Divider(color: Colors.grey.shade300)),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16),
              child: Text(
                'atau',
                style: TextStyle(
                  color: AppColors.softText,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            Expanded(child: Divider(color: Colors.grey.shade300)),
          ],
        ),

        const SizedBox(height: 18),

        _GoogleButton(
          text: 'Masuk dengan Google',
          onPressed: isLoading ? null : _loginWithGoogle,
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

class _GoogleButton extends StatelessWidget {
  final String text;
  final VoidCallback? onPressed;

  const _GoogleButton({
    required this.text,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 48,
      width: double.infinity,
      child: OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          backgroundColor: Colors.white,
          side: const BorderSide(
            color: Color(0xFFE5E7EB),
            width: 1.2,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          elevation: 0,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SvgPicture.asset(
              'assets/icons/google.svg',
              width: 22,
              height: 22,
            ),
            const SizedBox(width: 12),
            Text(
              text,
              style: const TextStyle(
                color: AppColors.darkText,
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
