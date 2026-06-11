import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/widgets/app_popup.dart';
import '../controllers/auth_controller.dart';

class RoleSelectionScreen extends ConsumerStatefulWidget {
  const RoleSelectionScreen({super.key});

  @override
  ConsumerState<RoleSelectionScreen> createState() =>
      _RoleSelectionScreenState();
}

class _RoleSelectionScreenState extends ConsumerState<RoleSelectionScreen> {
  String? _loadingRole;

  Future<void> _selectRole(String role) async {
    setState(() => _loadingRole = role);

    await ref.read(authControllerProvider.notifier).setRole(role);

    final state = ref.read(authControllerProvider);

    if (!mounted) return;

    setState(() => _loadingRole = null);

    state.whenOrNull(
      data: (session) async {
        if (session != null) {
          await AppPopup.success(
            context,
            title: 'Role Berhasil Dipilih',
            message: 'Pengaturan peran Anda berhasil disimpan.',
          );

          if (!mounted) return;

          context.go('/home');
        }
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final isLoading = ref.watch(authControllerProvider).isLoading;

    return Scaffold(
      backgroundColor: Colors.white,
      body: Stack(
        children: [
          Positioned.fill(
            child: Image.asset(
              'assets/images/role_selection_bg.png',
              fit: BoxFit.cover,
              alignment: Alignment.topCenter,
            ),
          ),

          SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 28),
              child: Column(
                children: [
                  const SizedBox(height: 38),

                  SizedBox(
                    width: 86,
                    height: 86,
                    child: Image.asset(
                      'assets/images/logo.png',
                      fit: BoxFit.contain,
                      errorBuilder: (_, __, ___) {
                        return const Icon(
                          Icons.trending_up,
                          color: AppColors.blue,
                          size: 46,
                        );
                      },
                    ),
                  ),

                  const SizedBox(height: 12),

                  const Text(
                    'Uemkas',
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                      color: AppColors.darkText,
                      letterSpacing: 2,
                    ),
                  ),

                  const SizedBox(height: 8),

                  const Text(
                    'Pilih Peran Anda',
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.white,
                      fontWeight: FontWeight.w500,
                    ),
                  ),

                  const SizedBox(height: 22),

                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.fromLTRB(20, 22, 20, 20),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(18),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.08),
                          blurRadius: 24,
                          offset: const Offset(0, 12),
                        ),
                      ],
                    ),
                    child: Column(
                      children: [
                        const Text(
                          'Saya adalah...',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: AppColors.darkText,
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 10),
                        const Text(
                          'Pilih peran Anda untuk menyesuaikan\npengalaman pengelolaan keuangan yang\nlebih personal.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: AppColors.softText,
                            fontSize: 12,
                            height: 1.6,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: 24),

                        _RoleOptionCard(
                          title: 'Owner',
                          subtitle:
                              'Pantau ringkasan seluruh cabang\ndan performa keuangan bisnis.',
                          icon: Icons.business_center_outlined,
                          isLoading: isLoading && _loadingRole == 'owner',
                          onTap: () => _selectRole('owner'),
                        ),

                        const SizedBox(height: 12),

                        _RoleOptionCard(
                          title: 'Sekretaris',
                          subtitle:
                              'Lakukan audit, rekapitulasi data,\ndan ekspor laporan keuangan.',
                          icon: Icons.description_outlined,
                          isLoading: isLoading && _loadingRole == 'sekretaris',
                          onTap: () => _selectRole('sekretaris'),
                        ),

                        const SizedBox(height: 12),

                        _RoleOptionCard(
                          title: 'Bendahara',
                          subtitle:
                              'Input transaksi harian, scan struk\ndengan OCR, dan kelola kas tunai.',
                          icon: Icons.account_balance_wallet_outlined,
                          isLoading: isLoading && _loadingRole == 'bendahara',
                          onTap: () => _selectRole('bendahara'),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RoleOptionCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final bool isLoading;
  final VoidCallback onTap;

  const _RoleOptionCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.isLoading,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: isLoading ? null : onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 13,
          ),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: AppColors.border,
              width: 1,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 39,
                height: 39,
                decoration: BoxDecoration(
                  color: AppColors.blue.withOpacity(0.10),
                  shape: BoxShape.circle,
                ),
                child: isLoading
                    ? const Padding(
                        padding: EdgeInsets.all(10),
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Icon(
                        icon,
                        color: AppColors.blue,
                        size: 21,
                      ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        color: AppColors.darkText,
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        color: AppColors.softText,
                        fontSize: 11,
                        height: 1.35,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}