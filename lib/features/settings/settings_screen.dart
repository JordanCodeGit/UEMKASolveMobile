import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import 'package:uemkasolve_mobile/core/constants/app_colors.dart';
import 'package:uemkasolve_mobile/core/constants/api_constants.dart';
import 'package:uemkasolve_mobile/core/widgets/app_popup.dart';
import 'package:uemkasolve_mobile/features/auth/controllers/auth_controller.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  final _businessNameController = TextEditingController();

  final _nameController = TextEditingController();
  final _emailController = TextEditingController();

  final _currentPasswordController = TextEditingController();
  final _newPasswordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  final _imagePicker = ImagePicker();

  int _selectedTab = 0;

  bool _obscureCurrentPassword = true;
  bool _obscureNewPassword = true;
  bool _obscureConfirmPassword = true;

  bool _isSyncedFromSession = false;
  bool _isSavingBusiness = false;
  bool _isSavingAccount = false;

  File? _selectedLogoFile;
  String? _selectedLogoName;

  @override
  void dispose() {
    _businessNameController.dispose();
    _nameController.dispose();
    _emailController.dispose();
    _currentPasswordController.dispose();
    _newPasswordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  void _syncUserData({
    required String name,
    required String email,
    required String businessName,
  }) {
    if (_isSyncedFromSession) return;

    _nameController.text = name;
    _emailController.text = email;
    _businessNameController.text = businessName;

    _isSyncedFromSession = true;
  }

  Future<void> _pickLogo() async {
    final pickedFile = await _imagePicker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 90,
    );

    if (pickedFile == null) return;

    final file = File(pickedFile.path);
    final fileSize = await file.length();
    final fileName = pickedFile.name;
    final lowerName = fileName.toLowerCase();

    final isValidImage = lowerName.endsWith('.jpg') ||
        lowerName.endsWith('.jpeg') ||
        lowerName.endsWith('.png') ||
        lowerName.endsWith('.webp');

    if (!isValidImage) {
      if (!mounted) return;

      await AppPopup.warning(
        context,
        title: 'Format Logo Tidak Valid',
        message: 'Logo usaha hanya mendukung file JPG, JPEG, PNG, atau WEBP.',
      );
      return;
    }

    if (fileSize > 2 * 1024 * 1024) {
      if (!mounted) return;

      await AppPopup.warning(
        context,
        title: 'Ukuran Logo Terlalu Besar',
        message: 'Ukuran logo usaha maksimal 2 MB.',
      );
      return;
    }

    setState(() {
      _selectedLogoFile = file;
      _selectedLogoName = fileName;
    });
  }

  Future<void> _saveBusinessProfile() async {
    final businessName = _businessNameController.text.trim();

    if (businessName.isEmpty) {
      await AppPopup.warning(
        context,
        title: 'Nama Usaha Kosong',
        message: 'Nama usaha wajib diisi.',
      );
      return;
    }

    setState(() => _isSavingBusiness = true);

    try {
      await ref.read(authControllerProvider.notifier).updateBusinessProfile(
            namaUsaha: businessName,
            logoFile: _selectedLogoFile,
          );

      final authState = ref.read(authControllerProvider);

      if (!mounted) return;

      if (authState.hasError) {
        await AppPopup.error(
          context,
          title: 'Gagal Menyimpan Profil Usaha',
          message: _cleanErrorMessage(authState.error),
        );
        return;
      }

      setState(() {
        _selectedLogoFile = null;
        _selectedLogoName = null;
      });

      await AppPopup.success(
        context,
        title: 'Profil Usaha Disimpan',
        message: 'Profil usaha berhasil diperbarui.',
      );
    } catch (e) {
      if (!mounted) return;

      await AppPopup.error(
        context,
        title: 'Gagal Menyimpan Profil Usaha',
        message: _cleanErrorMessage(e),
      );
    } finally {
      if (mounted) {
        setState(() => _isSavingBusiness = false);
      }
    }
  }

  Future<void> _saveAccountProfile({required bool isGoogleAccount}) async {
    final name = _nameController.text.trim();
    final email = _emailController.text.trim();

    final currentPassword = _currentPasswordController.text.trim();
    final newPassword = _newPasswordController.text.trim();
    final confirmPassword = _confirmPasswordController.text.trim();

    if (name.isEmpty || email.isEmpty) {
      await AppPopup.warning(
        context,
        title: 'Data Belum Lengkap',
        message: 'Nama lengkap dan email wajib diisi.',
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

    final wantsToChangePassword = currentPassword.isNotEmpty ||
        newPassword.isNotEmpty ||
        confirmPassword.isNotEmpty;

    if (!isGoogleAccount && wantsToChangePassword) {
      if (currentPassword.isEmpty ||
          newPassword.isEmpty ||
          confirmPassword.isEmpty) {
        await AppPopup.warning(
          context,
          title: 'Password Belum Lengkap',
          message:
              'Untuk mengubah password, isi password saat ini, password baru, dan konfirmasi password baru.',
        );
        return;
      }

      if (newPassword.length < 8) {
        await AppPopup.warning(
          context,
          title: 'Password Terlalu Pendek',
          message: 'Password baru minimal 8 karakter.',
        );
        return;
      }

      if (newPassword != confirmPassword) {
        await AppPopup.error(
          context,
          title: 'Password Tidak Sama',
          message: 'Konfirmasi password baru harus sama dengan password baru.',
        );
        return;
      }
    }

    setState(() => _isSavingAccount = true);

    try {
      await ref.read(authControllerProvider.notifier).updateProfile(
            name: name,
            email: email,
          );

      var authState = ref.read(authControllerProvider);

      if (!mounted) return;

      if (authState.hasError) {
        await AppPopup.error(
          context,
          title: 'Gagal Menyimpan Profil Akun',
          message: _cleanErrorMessage(authState.error),
        );
        return;
      }

      if (!isGoogleAccount && wantsToChangePassword) {
        await ref.read(authControllerProvider.notifier).changePassword(
              currentPassword: currentPassword,
              password: newPassword,
              passwordConfirmation: confirmPassword,
            );

        authState = ref.read(authControllerProvider);

        if (!mounted) return;

        if (authState.hasError) {
          await AppPopup.error(
            context,
            title: 'Gagal Mengubah Password',
            message: _cleanErrorMessage(authState.error),
          );
          return;
        }

        _currentPasswordController.clear();
        _newPasswordController.clear();
        _confirmPasswordController.clear();
      }

      if (!mounted) return;

      await AppPopup.success(
        context,
        title: 'Profil Akun Disimpan',
        message: isGoogleAccount
            ? 'Profil akun Google berhasil diperbarui.'
            : wantsToChangePassword
                ? 'Profil akun dan password berhasil diperbarui.'
                : 'Profil akun berhasil diperbarui.',
      );
    } catch (e) {
      if (!mounted) return;

      await AppPopup.error(
        context,
        title: 'Gagal Menyimpan Profil Akun',
        message: _cleanErrorMessage(e),
      );
    } finally {
      if (mounted) {
        setState(() => _isSavingAccount = false);
      }
    }
  }

  String _cleanErrorMessage(Object? error) {
    final raw = error?.toString() ?? 'Terjadi kesalahan.';

    return raw
        .replaceAll('Exception:', '')
        .replaceAll('AppException:', '')
        .replaceAll('ValidationException:', '')
        .replaceAll('ForbiddenException:', '')
        .replaceAll('UnauthorizedException:', '')
        .trim();
  }

  bool _isOwnerRole(String? role) {
    final normalized = role?.toLowerCase().trim();
    if (normalized == null || normalized.isEmpty) return true;
    return normalized == 'owner' ||
        normalized == 'admin' ||
        normalized == 'pemilik';
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(authControllerProvider).valueOrNull;
    final user = session?.user;

    final userName =
        user?.name.trim().isNotEmpty == true ? user!.name.trim() : 'Pengguna';

    final userEmail =
        user?.email.trim().isNotEmpty == true ? user!.email.trim() : '-';

    final businessName = user?.business?.namaUsaha.trim() ?? '';
    final businessLogoUrl = _resolveBusinessLogoUrl(user?.business?.logo);
    final isGoogleAccount = user?.isGoogleAccount ?? false;
    final role = user?.role;
    final canManageBusinessProfile = _isOwnerRole(role);
    final effectiveTab = canManageBusinessProfile ? _selectedTab : 1;
    final activeProfileTab = canManageBusinessProfile ? _selectedTab : 1;

    _syncUserData(
      name: userName,
      email: userEmail,
      businessName: businessName,
    );

    return Scaffold(
      backgroundColor: const Color(0xFFF7FBFF),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 10, 24, 118),
          children: [
            _ProfileHeader(
              userName: userName,
              userEmail: userEmail,
              businessLogoUrl: businessLogoUrl,
              selectedLogoFile: _selectedLogoFile,
            ),
            const SizedBox(height: 124),
            _ProfileTabs(
              selectedTab: activeProfileTab,
              showBusinessProfile: canManageBusinessProfile,
              onChanged: (index) {
                if (!canManageBusinessProfile) return;
                setState(() => _selectedTab = index);
              },
            ),
            const SizedBox(height: 24),
            if (effectiveTab == 0)
              _buildBusinessProfile(businessLogoUrl: businessLogoUrl)
            else
              _buildAccountProfile(isGoogleAccount: isGoogleAccount),
          ],
        ),
      ),
    );
  }

  Widget _buildBusinessProfile({
    required String? businessLogoUrl,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _SectionTitle('Ubah Profil Usaha'),
        const SizedBox(height: 20),
        const _ProfileLabel(
          text: 'Nama Usaha',
          isRequired: true,
        ),
        const SizedBox(height: 8),
        _ProfileTextField(
          controller: _businessNameController,
          hintText: 'Nama usaha',
          prefixIcon: Icons.storefront_rounded,
        ),
        const SizedBox(height: 6),
        const Text(
          'Nama usaha akan muncul di laporan PDF',
          style: TextStyle(
            color: AppColors.softText,
            fontSize: 11.5,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 20),
        const _ProfileLabel(text: 'Logo Usaha'),
        const SizedBox(height: 8),
        _LogoFilePicker(
          fileName: _selectedLogoName,
          isDisabled: _isSavingBusiness,
          onChooseFile: _pickLogo,
        ),
        const SizedBox(height: 6),
        const Text(
          'Format: PNG, JPG, JPEG, WEBP, maksimal 2MB',
          style: TextStyle(
            color: AppColors.softText,
            fontSize: 11.5,
            fontWeight: FontWeight.w500,
          ),
        ),
        if (_selectedLogoFile != null) ...[
          const SizedBox(height: 14),
          _SelectedLogoPreview(
            logoFile: _selectedLogoFile!,
            fileName: _selectedLogoName ?? 'Logo baru',
            onRemove: _isSavingBusiness
                ? null
                : () {
                    setState(() {
                      _selectedLogoFile = null;
                      _selectedLogoName = null;
                    });
                  },
          ),
        ],
        const SizedBox(height: 26),
        _GradientActionButton(
          text: 'Simpan Perubahan',
          isLoading: _isSavingBusiness,
          onPressed: _saveBusinessProfile,
        ),
      ],
    );
  }

  Widget _buildAccountProfile({
    required bool isGoogleAccount,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _SectionTitle('Ubah Akun'),
        const SizedBox(height: 20),
        const _ProfileLabel(
          text: 'Nama Lengkap',
          isRequired: true,
        ),
        const SizedBox(height: 8),
        _ProfileTextField(
          controller: _nameController,
          hintText: 'Nama lengkap',
          prefixIcon: Icons.person_outline_rounded,
        ),
        const SizedBox(height: 16),
        const _ProfileLabel(
          text: 'Email',
          isRequired: true,
        ),
        const SizedBox(height: 8),
        _ProfileTextField(
          controller: _emailController,
          hintText: 'Email',
          keyboardType: TextInputType.emailAddress,
          prefixIcon: Icons.email_outlined,
          readOnly: true,
        ),
        const SizedBox(height: 6),
        const Text(
          'Email hanya ditampilkan dan tidak dapat diubah melalui aplikasi mobile.',
          style: TextStyle(
            color: AppColors.softText,
            fontSize: 11.5,
            fontWeight: FontWeight.w500,
          ),
        ),
        if (isGoogleAccount) ...[
          const SizedBox(height: 18),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFFEAF6FF),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: const Color(0xFFDCEEFF),
              ),
            ),
            child: const Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.info_outline_rounded,
                  color: AppColors.blue,
                  size: 20,
                ),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Akun ini terhubung dengan Google. Perubahan password tidak tersedia untuk akun Google.',
                    style: TextStyle(
                      color: AppColors.darkText,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      height: 1.4,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
        if (!isGoogleAccount) ...[
          const SizedBox(height: 28),
          const _SectionTitle('Ubah Password'),
          const SizedBox(height: 14),
          const _ProfileLabel(text: 'Password Saat Ini'),
          const SizedBox(height: 8),
          _ProfileTextField(
            controller: _currentPasswordController,
            hintText: 'Password saat ini',
            obscureText: _obscureCurrentPassword,
            prefixIcon: Icons.lock_outline_rounded,
            suffixIcon: IconButton(
              onPressed: () {
                setState(() {
                  _obscureCurrentPassword = !_obscureCurrentPassword;
                });
              },
              icon: Icon(
                _obscureCurrentPassword
                    ? Icons.visibility_off_outlined
                    : Icons.visibility_outlined,
                color: AppColors.softText,
                size: 20,
              ),
            ),
          ),
          const SizedBox(height: 16),
          const _ProfileLabel(text: 'Password Baru'),
          const SizedBox(height: 8),
          _ProfileTextField(
            controller: _newPasswordController,
            hintText: 'Password baru',
            obscureText: _obscureNewPassword,
            prefixIcon: Icons.lock_reset_rounded,
            suffixIcon: IconButton(
              onPressed: () {
                setState(() {
                  _obscureNewPassword = !_obscureNewPassword;
                });
              },
              icon: Icon(
                _obscureNewPassword
                    ? Icons.visibility_off_outlined
                    : Icons.visibility_outlined,
                color: AppColors.softText,
                size: 20,
              ),
            ),
          ),
          const SizedBox(height: 16),
          const _ProfileLabel(text: 'Konfirmasi Password Baru'),
          const SizedBox(height: 8),
          _ProfileTextField(
            controller: _confirmPasswordController,
            hintText: 'Konfirmasi password baru',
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
        ],
        const SizedBox(height: 26),
        _GradientActionButton(
          text: 'Simpan Perubahan',
          isLoading: _isSavingAccount,
          onPressed: () => _saveAccountProfile(
            isGoogleAccount: isGoogleAccount,
          ),
        ),
      ],
    );
  }
}

String? _resolveBusinessLogoUrl(String? logo) {
  final raw = logo?.trim();

  if (raw == null || raw.isEmpty || raw.toLowerCase() == 'null') {
    return null;
  }

  if (raw.startsWith('http://') || raw.startsWith('https://')) {
    return raw;
  }

  final baseUrl = ApiConstants.baseUrl.replaceFirst(
    RegExp(r'/api/?$'),
    '',
  );

  final normalizedLogo = raw.replaceFirst(RegExp(r'^/+'), '');

  if (normalizedLogo.startsWith('storage/')) {
    return '$baseUrl/$normalizedLogo';
  }

  if (normalizedLogo.startsWith('logos/') ||
      normalizedLogo.startsWith('business_logos/') ||
      normalizedLogo.startsWith('uploads/')) {
    return '$baseUrl/storage/$normalizedLogo';
  }

  return '$baseUrl/$normalizedLogo';
}

class _BusinessLogoImage extends StatelessWidget {
  final String? logoUrl;
  final File? previewFile;
  final double width;
  final double height;
  final BoxFit fit;

  const _BusinessLogoImage({
    required this.logoUrl,
    this.previewFile,
    required this.width,
    required this.height,
    required this.fit,
  });

  @override
  Widget build(BuildContext context) {
    final file = previewFile;

    if (file != null) {
      return Image.file(
        file,
        width: width,
        height: height,
        fit: fit,
        errorBuilder: (_, __, ___) => _DefaultBusinessLogo(
          width: width,
          height: height,
          fit: fit,
        ),
      );
    }

    final url = logoUrl;

    if (url != null && url.isNotEmpty) {
      return Image.network(
        url,
        width: width,
        height: height,
        fit: fit,
        errorBuilder: (_, __, ___) => _DefaultBusinessLogo(
          width: width,
          height: height,
          fit: fit,
        ),
        loadingBuilder: (context, child, loadingProgress) {
          if (loadingProgress == null) return child;

          return SizedBox(
            width: width,
            height: height,
            child: const Center(
              child: SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: AppColors.blue,
                ),
              ),
            ),
          );
        },
      );
    }

    return _DefaultBusinessLogo(
      width: width,
      height: height,
      fit: fit,
    );
  }
}

class _DefaultBusinessLogo extends StatelessWidget {
  final double width;
  final double height;
  final BoxFit fit;

  const _DefaultBusinessLogo({
    required this.width,
    required this.height,
    required this.fit,
  });

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      'assets/images/logo.png',
      width: width,
      height: height,
      fit: fit,
      errorBuilder: (_, __, ___) => SizedBox(
        width: width,
        height: height,
        child: const Icon(
          Icons.storefront_rounded,
          color: AppColors.blue,
          size: 44,
        ),
      ),
    );
  }
}


class _LogoFilePicker extends StatelessWidget {
  final String? fileName;
  final bool isDisabled;
  final VoidCallback onChooseFile;

  const _LogoFilePicker({
    required this.fileName,
    required this.isDisabled,
    required this.onChooseFile,
  });

  @override
  Widget build(BuildContext context) {
    final hasFile = fileName != null && fileName!.trim().isNotEmpty;

    return Container(
      width: double.infinity,
      constraints: const BoxConstraints(minHeight: 66),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: AppColors.primaryGradient,
              borderRadius: BorderRadius.circular(12),
              boxShadow: [
                BoxShadow(
                  color: AppColors.blue.withValues(alpha: 0.16),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Material(
              color: Colors.transparent,
              borderRadius: BorderRadius.circular(12),
              child: InkWell(
                onTap: isDisabled ? null : onChooseFile,
                borderRadius: BorderRadius.circular(12),
                child: const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  child: Text(
                    'Choose File',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              hasFile ? fileName! : 'No file chosen',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: hasFile ? AppColors.darkText : AppColors.softText,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SelectedLogoPreview extends StatelessWidget {
  final File logoFile;
  final String fileName;
  final VoidCallback? onRemove;

  const _SelectedLogoPreview({
    required this.logoFile,
    required this.fileName,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 12,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                width: 92,
                height: 92,
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  color: AppColors.inputBg,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.border),
                ),
                child: Image.file(
                  logoFile,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => const Icon(
                    Icons.broken_image_outlined,
                    color: AppColors.softText,
                    size: 34,
                  ),
                ),
              ),
              Positioned(
                top: -8,
                right: -8,
                child: Material(
                  color: AppColors.danger,
                  shape: const CircleBorder(),
                  child: InkWell(
                    onTap: onRemove,
                    customBorder: const CircleBorder(),
                    child: const SizedBox(
                      width: 26,
                      height: 26,
                      child: Icon(
                        Icons.close_rounded,
                        color: Colors.white,
                        size: 18,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Preview',
                  style: TextStyle(
                    color: AppColors.darkText,
                    fontSize: 13,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  fileName,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.softText,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    height: 1.35,
                  ),
                ),
                const SizedBox(height: 8),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ProfileHeader extends StatelessWidget {
  final String userName;
  final String userEmail;
  final String? businessLogoUrl;
  final File? selectedLogoFile;

  const _ProfileHeader({
    required this.userName,
    required this.userEmail,
    required this.businessLogoUrl,
    required this.selectedLogoFile,
  });

  @override
  Widget build(BuildContext context) {
    return Stack(
      alignment: Alignment.topCenter,
      clipBehavior: Clip.none,
      children: [
        Container(
          height: 74,
          width: double.infinity,
          decoration: BoxDecoration(
            gradient: AppColors.primaryGradient,
            borderRadius: BorderRadius.circular(9),
            boxShadow: [
              BoxShadow(
                color: AppColors.blue.withValues(alpha: 0.16),
                blurRadius: 14,
                offset: const Offset(0, 6),
              ),
            ],
          ),
        ),
        Positioned(
          top: 32,
          child: Column(
            children: [
              Container(
                width: 78,
                height: 78,
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(10),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.08),
                      blurRadius: 12,
                      offset: const Offset(0, 5),
                    ),
                  ],
                ),
                child: _BusinessLogoImage(
                  logoUrl: businessLogoUrl,
                  previewFile: selectedLogoFile,
                  width: 78,
                  height: 78,
                  fit: BoxFit.cover,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                userName,
                style: const TextStyle(
                  color: AppColors.darkText,
                  fontSize: 16,
                  fontWeight: FontWeight.w900,
                  height: 1,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                userEmail,
                style: const TextStyle(
                  color: AppColors.softText,
                  fontSize: 10,
                  fontWeight: FontWeight.w500,
                  height: 1,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ProfileTabs extends StatelessWidget {
  final int selectedTab;
  final bool showBusinessProfile;
  final ValueChanged<int> onChanged;

  const _ProfileTabs({
    required this.selectedTab,
    required this.onChanged,
    this.showBusinessProfile = true,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 42,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: const Color(0xFFBFDFFF),
        borderRadius: BorderRadius.circular(13),
      ),
      child: Row(
        children: [
          if (showBusinessProfile)
            Expanded(
              child: _TabButton(
                label: 'Profil Usaha',
                icon: Icons.storefront_rounded,
                isActive: selectedTab == 0,
                onTap: () => onChanged(0),
              ),
            ),
          Expanded(
            child: _TabButton(
              label: 'Profil Akun',
              icon: Icons.manage_accounts_rounded,
              isActive: !showBusinessProfile || selectedTab == 1,
              onTap: () => onChanged(1),
            ),
          ),
        ],
      ),
    );
  }
}

class _TabButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool isActive;
  final VoidCallback onTap;

  const _TabButton({
    required this.label,
    required this.icon,
    required this.isActive,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: isActive ? Colors.white : Colors.transparent,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Center(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 16,
                color: AppColors.darkText,
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: const TextStyle(
                  color: AppColors.darkText,
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String text;

  const _SectionTitle(this.text);

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        color: AppColors.darkText,
        fontSize: 20,
        fontWeight: FontWeight.w900,
      ),
    );
  }
}

class _ProfileLabel extends StatelessWidget {
  final String text;
  final bool isRequired;

  const _ProfileLabel({
    required this.text,
    this.isRequired = false,
  });

  @override
  Widget build(BuildContext context) {
    return RichText(
      text: TextSpan(
        text: text,
        style: const TextStyle(
          color: AppColors.darkText,
          fontSize: 13,
          fontWeight: FontWeight.w800,
        ),
        children: [
          if (isRequired)
            const TextSpan(
              text: ' *',
              style: TextStyle(
                color: AppColors.danger,
                fontWeight: FontWeight.w900,
              ),
            ),
        ],
      ),
    );
  }
}

class _ProfileTextField extends StatelessWidget {
  final TextEditingController controller;
  final String hintText;
  final TextInputType? keyboardType;
  final bool obscureText;
  final bool readOnly;
  final IconData? prefixIcon;
  final Widget? suffixIcon;

  const _ProfileTextField({
    required this.controller,
    required this.hintText,
    this.keyboardType,
    this.obscureText = false,
    this.readOnly = false,
    this.prefixIcon,
    this.suffixIcon,
  });

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      keyboardType: keyboardType,
      obscureText: obscureText,
      readOnly: readOnly,
      style: const TextStyle(
        color: AppColors.darkText,
        fontSize: 13,
        fontWeight: FontWeight.w700,
      ),
      decoration: InputDecoration(
        hintText: hintText,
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
        fillColor: readOnly ? const Color(0xFFEAF3FF) : AppColors.inputBg,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(24),
          borderSide: const BorderSide(
            color: AppColors.border,
          ),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(24),
          borderSide: const BorderSide(
            color: AppColors.border,
          ),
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

class _GradientActionButton extends StatelessWidget {
  final String text;
  final bool isLoading;
  final VoidCallback? onPressed;

  const _GradientActionButton({
    required this.text,
    required this.isLoading,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 49,
      width: double.infinity,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: AppColors.primaryGradient,
          borderRadius: BorderRadius.circular(24),
          boxShadow: [
            BoxShadow(
              color: AppColors.blue.withValues(alpha: 0.22),
              blurRadius: 14,
              offset: const Offset(0, 7),
            ),
          ],
        ),
        child: ElevatedButton(
          onPressed: isLoading ? null : onPressed,
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.transparent,
            disabledBackgroundColor: Colors.transparent,
            shadowColor: Colors.transparent,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(24),
            ),
          ),
          child: isLoading
              ? const SizedBox(
                  width: 19,
                  height: 19,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : Text(
                  text,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.w900,
                  ),
                ),
        ),
      ),
    );
  }
}
