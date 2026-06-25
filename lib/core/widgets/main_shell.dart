import 'dart:math';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '/core/constants/app_colors.dart';
import '/core/network/network_status_service.dart';
import '/core/utils/responsive.dart';
import '/core/widgets/app_popup.dart';
import '/core/widgets/no_internet_view.dart';
import '/features/auth/controllers/auth_controller.dart';
import '/features/cashbook/cashbook_screen.dart';
import '/features/category/category_screen.dart';
import '/features/dashboard/dashboard_screen.dart';
import '/features/members/members_screen.dart';
import '/features/settings/settings_screen.dart';

class MainShell extends ConsumerStatefulWidget {
  final int initialIndex;

  const MainShell({
    super.key,
    this.initialIndex = 0,
  });

  @override
  ConsumerState<MainShell> createState() => _MainShellState();
}

class _MainShellState extends ConsumerState<MainShell> {
  late int _currentIndex;
  bool _isCreateMenuOpen = false;
  final _scanImagePicker = ImagePicker();

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
  }

  @override
  void didUpdateWidget(covariant MainShell oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.initialIndex != widget.initialIndex) {
      setState(() {
        _currentIndex = widget.initialIndex;
        _isCreateMenuOpen = false;
      });
    }
  }

  bool _isOwnerRole(String? role) {
    final normalizedRole = role?.toLowerCase().trim();

    // Logic terbaru: setelah verifikasi, user baru otomatis menjadi owner.
    // Jika session lama belum punya role, tetap tampilkan layout owner agar tidak masuk halaman pemilihan role.
    if (normalizedRole == null || normalizedRole.isEmpty) return true;

    return normalizedRole == 'owner' ||
        normalizedRole == 'admin' ||
        normalizedRole == 'pemilik';
  }

  void _closeCreateMenu() {
    if (!_isCreateMenuOpen) return;
    setState(() => _isCreateMenuOpen = false);
  }

  void _toggleCreateMenu() {
    setState(() => _isCreateMenuOpen = !_isCreateMenuOpen);
  }

  void _goToDashboard() {
    _closeCreateMenu();

    final role = ref.read(authControllerProvider).valueOrNull?.user.role;
    if (_isSekretarisRole(role)) {
      _goToCashbook();
      return;
    }

    if (_currentIndex == 0) return;

    setState(() => _currentIndex = 0);
  }

  void _goToCashbook() {
    _closeCreateMenu();

    final role = ref.read(authControllerProvider).valueOrNull?.user.role;
    final targetIndex = _isSekretarisRole(role) ? 0 : 1;
    if (_currentIndex == targetIndex) return;

    setState(() => _currentIndex = targetIndex);
  }

  Future<void> _openManualTransaction() async {
    _closeCreateMenu();
    await context.push('/transactions/create');
  }

  Future<void> _openScanReceipt() async {
    _closeCreateMenu();

    try {
      final pickedFile = await _scanImagePicker.pickImage(
        source: ImageSource.camera,
        imageQuality: 88,
        maxWidth: 1600,
      );

      if (pickedFile == null || !mounted) return;

      await context.push(
        '/transactions/create',
        extra: pickedFile.path,
      );
    } catch (error) {
      if (!mounted) return;
      await AppPopup.error(
        context,
        title: 'Scan Struk Gagal',
        message: _cleanPopupError(error),
      );
    }
  }

  String _cleanPopupError(Object? error) {
    return (error?.toString() ?? 'Terjadi kesalahan saat membuka kamera.')
        .replaceAll('Exception:', '')
        .replaceAll('AppException:', '')
        .trim();
  }

  bool _isSekretarisRole(String? role) {
    final normalizedRole = role?.toLowerCase().trim();
    return normalizedRole == 'sekretaris';
  }

  void _goToThirdMenu() {
    _closeCreateMenu();

    final role = ref.read(authControllerProvider).valueOrNull?.user.role;
    final isSekretaris = _isSekretarisRole(role);
    final targetIndex = isSekretaris ? 1 : 2;
    if (_currentIndex == targetIndex) return;

    setState(() => _currentIndex = targetIndex);
  }

  void _goToSettings() {
    _closeCreateMenu();

    final role = ref.read(authControllerProvider).valueOrNull?.user.role;
    final targetIndex = _isSekretarisRole(role)
        ? 2
        : (!_isOwnerRole(role) ? 2 : 3);

    if (_currentIndex == targetIndex) return;

    setState(() => _currentIndex = targetIndex);
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(authControllerProvider).valueOrNull;
    final role = session?.user.role;
    final networkStatus = ref.watch(networkStatusProvider);
    final isOwner = _isOwnerRole(role);
    final isSekretaris = _isSekretarisRole(role);
    final pages = isOwner
        ? const [
            DashboardScreen(),
            CashbookScreen(),
            MembersScreen(),
            SettingsScreen(),
          ]
        : isSekretaris
            ? const [
                CashbookScreen(),
                CategoryScreen(),
                SettingsScreen(),
              ]
            : const [
                DashboardScreen(),
                CashbookScreen(),
                SettingsScreen(),
              ];

    final safeIndex = min(_currentIndex, pages.length - 1);
    final isBendahara = !isOwner && !isSekretaris;
    final profileIndex = isSekretaris ? 2 : (isOwner ? 3 : 2);
    final isProfilePage = safeIndex == profileIndex;
    final showNoInternetOverlay = networkStatus.isOffline && !isProfilePage;
    final showBendaharaCreateButton = isBendahara && safeIndex == 0;

    return Scaffold(
      extendBody: true,
      body: Stack(
        children: [
          Positioned.fill(
            child: _PersistentIndexedPages(
              index: safeIndex,
              pages: pages,
            ),
          ),
          if (showBendaharaCreateButton)
            Positioned(
              right: context.isCompactWidth ? 96 : 112,
              bottom: context.isSmallPhone ? 80 : 92,
              width: context.isCompactWidth ? 178 : 190,
              child: _CreateTransactionMenu(
                isVisible: _isCreateMenuOpen,
                onManualTap: _openManualTransaction,
                onOcrTap: _openScanReceipt,
              ),
            ),
          if (showNoInternetOverlay)
            const Positioned.fill(
              child: NoInternetView(),
            ),
        ],
      ),
      bottomNavigationBar: Padding(
        padding: EdgeInsets.fromLTRB(
          context.isCompactWidth ? 8 : 10,
          0,
          context.isCompactWidth ? 8 : 10,
          context.isSmallPhone ? 12 : 18,
        ),
        child: isBendahara
            ? _BendaharaBottomBar(
                activeIndex: safeIndex,
                isCreateMenuOpen: _isCreateMenuOpen,
                showCreateButton: showBendaharaCreateButton,
                onHomeTap: _goToDashboard,
                onCashbookTap: _goToCashbook,
                onPlusTap: _toggleCreateMenu,
                onProfileTap: _goToSettings,
              )
            : isSekretaris
                ? _SekretarisBottomBar(
                    activeIndex: safeIndex,
                    onCashbookTap: _goToCashbook,
                    onCategoryTap: _goToThirdMenu,
                    onProfileTap: _goToSettings,
                  )
                : _OwnerBottomBar(
                    activeIndex: safeIndex,
                    thirdIcon: Icons.groups_2_outlined,
                    thirdActiveIcon: Icons.groups_2_rounded,
                    onHomeTap: _goToDashboard,
                    onCashbookTap: _goToCashbook,
                    onThirdTap: _goToThirdMenu,
                    onProfileTap: _goToSettings,
                  ),
      ),
    );
  }
}

class _PersistentIndexedPages extends StatelessWidget {
  final int index;
  final List<Widget> pages;

  const _PersistentIndexedPages({
    required this.index,
    required this.pages,
  });

  @override
  Widget build(BuildContext context) {
    return IndexedStack(
      index: index,
      children: [
        for (var i = 0; i < pages.length; i++)
          TickerMode(
            enabled: i == index,
            child: pages[i],
          ),
      ],
    );
  }
}

class _CreateTransactionMenu extends StatelessWidget {
  final bool isVisible;
  final VoidCallback onManualTap;
  final VoidCallback onOcrTap;

  const _CreateTransactionMenu({
    required this.isVisible,
    required this.onManualTap,
    required this.onOcrTap,
  });

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      ignoring: !isVisible,
      child: AnimatedSlide(
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutBack,
        offset: isVisible ? Offset.zero : const Offset(0.16, 0),
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
          opacity: isVisible ? 1 : 0,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(26),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
              child: Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.92),
                  borderRadius: BorderRadius.circular(26),
                  border: Border.all(
                    color: AppColors.blue.withValues(alpha: 0.36),
                    width: 1.4,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.blue.withValues(alpha: 0.18),
                      blurRadius: 22,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _CreateMenuButton(
                      icon: Icons.format_list_bulleted_rounded,
                      label: 'Input Manual',
                      isPrimary: true,
                      onTap: onManualTap,
                    ),
                    const SizedBox(height: 6),
                    _CreateMenuButton(
                      icon: Icons.photo_camera_rounded,
                      label: 'Scan Struk',
                      isPrimary: false,
                      onTap: onOcrTap,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CreateMenuButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool isPrimary;
  final VoidCallback onTap;

  const _CreateMenuButton({
    required this.icon,
    required this.label,
    required this.isPrimary,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final gradient = isPrimary ? AppColors.primaryGradient : null;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Ink(
          height: context.isSmallPhone ? 42 : 46,
          decoration: BoxDecoration(
            gradient: gradient,
            color: isPrimary ? null : const Color(0xFFEAF3FF),
            borderRadius: BorderRadius.circular(20),
            border: isPrimary
                ? null
                : Border.all(
                    color: AppColors.blue.withValues(alpha: 0.38),
                    width: 1.2,
                  ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                color: isPrimary ? Colors.white : AppColors.blue,
                size: 20,
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  label,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: isPrimary ? Colors.white : AppColors.darkText,
                    fontSize: context.font(11),
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BendaharaBottomBar extends StatelessWidget {
  final int activeIndex;
  final bool isCreateMenuOpen;
  final bool showCreateButton;
  final VoidCallback onHomeTap;
  final VoidCallback onCashbookTap;
  final VoidCallback onPlusTap;
  final VoidCallback onProfileTap;

  const _BendaharaBottomBar({
    required this.activeIndex,
    required this.isCreateMenuOpen,
    required this.showCreateButton,
    required this.onHomeTap,
    required this.onCashbookTap,
    required this.onPlusTap,
    required this.onProfileTap,
  });

  @override
  Widget build(BuildContext context) {
    final barHeight = showCreateButton
        ? (context.isSmallPhone ? 136.0 : 146.0)
        : (context.isSmallPhone ? 76.0 : 82.0);
    final plusRight = context.isCompactWidth ? 18.0 : 24.0;

    return SizedBox(
      height: barHeight,
      child: Stack(
            alignment: Alignment.bottomCenter,
            clipBehavior: Clip.none,
            children: [
              const _BottomGlow(),
              ClipRRect(
                borderRadius: BorderRadius.circular(30),
                child: BackdropFilter(
                  filter: ImageFilter.blur(
                    sigmaX: 14,
                    sigmaY: 14,
                  ),
                  child: Container(
                    height: 56,
                    decoration: _glassNavDecoration(),
                    child: Row(
                      children: [
                        Expanded(
                          child: _NavIconButton(
                            icon: Icons.home_outlined,
                            activeIcon: Icons.home_rounded,
                            isActive: activeIndex == 0,
                            onTap: onHomeTap,
                          ),
                        ),
                        Expanded(
                          child: _NavIconButton(
                            icon: Icons.auto_stories_outlined,
                            activeIcon: Icons.menu_book_rounded,
                            isActive: activeIndex == 1,
                            onTap: onCashbookTap,
                          ),
                        ),
                        Expanded(
                          child: _NavIconButton(
                            icon: Icons.person_outline_rounded,
                            activeIcon: Icons.person_rounded,
                            isActive: activeIndex == 2,
                            onTap: onProfileTap,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          if (showCreateButton)
            Positioned(
              top: -14,
              right: plusRight,
              child: _FloatingPlusButton(
                isOpen: isCreateMenuOpen,
                onTap: onPlusTap,
              ),
            ),
        ],
      ),
    );
  }
}

class _SekretarisBottomBar extends StatelessWidget {
  final int activeIndex;
  final VoidCallback onCashbookTap;
  final VoidCallback onCategoryTap;
  final VoidCallback onProfileTap;

  const _SekretarisBottomBar({
    required this.activeIndex,
    required this.onCashbookTap,
    required this.onCategoryTap,
    required this.onProfileTap,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: context.isSmallPhone ? 76 : 82,
      child: Stack(
        alignment: Alignment.bottomCenter,
        clipBehavior: Clip.none,
        children: [
          const _BottomGlow(),
          ClipRRect(
            borderRadius: BorderRadius.circular(30),
            child: BackdropFilter(
              filter: ImageFilter.blur(
                sigmaX: 14,
                sigmaY: 14,
              ),
              child: Container(
                height: 56,
                decoration: _glassNavDecoration(),
                child: Row(
                  children: [
                    Expanded(
                      child: _NavIconButton(
                        icon: Icons.auto_stories_outlined,
                        activeIcon: Icons.menu_book_rounded,
                        isActive: activeIndex == 0,
                        onTap: onCashbookTap,
                      ),
                    ),
                    Expanded(
                      child: _NavIconButton(
                        icon: Icons.grid_view_rounded,
                        activeIcon: Icons.grid_view_rounded,
                        isActive: activeIndex == 1,
                        onTap: onCategoryTap,
                      ),
                    ),
                    Expanded(
                      child: _NavIconButton(
                        icon: Icons.person_outline_rounded,
                        activeIcon: Icons.person_rounded,
                        isActive: activeIndex == 2,
                        onTap: onProfileTap,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _OwnerBottomBar extends StatelessWidget {
  final int activeIndex;
  final VoidCallback onHomeTap;
  final VoidCallback onCashbookTap;
  final IconData thirdIcon;
  final IconData thirdActiveIcon;
  final VoidCallback onThirdTap;
  final VoidCallback onProfileTap;

  const _OwnerBottomBar({
    required this.activeIndex,
    required this.onHomeTap,
    required this.onCashbookTap,
    required this.thirdIcon,
    required this.thirdActiveIcon,
    required this.onThirdTap,
    required this.onProfileTap,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: context.isSmallPhone ? 76 : 82,
      child: Stack(
        alignment: Alignment.bottomCenter,
        clipBehavior: Clip.none,
        children: [
          const _BottomGlow(),
          ClipRRect(
            borderRadius: BorderRadius.circular(30),
            child: BackdropFilter(
              filter: ImageFilter.blur(
                sigmaX: 14,
                sigmaY: 14,
              ),
              child: Container(
                height: 56,
                decoration: _glassNavDecoration(),
                child: Row(
                  children: [
                    Expanded(
                      child: _NavIconButton(
                        icon: Icons.home_outlined,
                        activeIcon: Icons.home_rounded,
                        isActive: activeIndex == 0,
                        onTap: onHomeTap,
                      ),
                    ),
                    Expanded(
                      child: _NavIconButton(
                        icon: Icons.auto_stories_outlined,
                        activeIcon: Icons.menu_book_rounded,
                        isActive: activeIndex == 1,
                        onTap: onCashbookTap,
                      ),
                    ),
                    Expanded(
                      child: _NavIconButton(
                        icon: thirdIcon,
                        activeIcon: thirdActiveIcon,
                        isActive: activeIndex == 2,
                        onTap: onThirdTap,
                      ),
                    ),
                    Expanded(
                      child: _NavIconButton(
                        icon: Icons.person_outline_rounded,
                        activeIcon: Icons.person_rounded,
                        isActive: activeIndex == 3,
                        onTap: onProfileTap,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BottomGlow extends StatelessWidget {
  const _BottomGlow();

  @override
  Widget build(BuildContext context) {
    return Positioned(
      bottom: 8,
      left: 10,
      right: 10,
      child: Container(
        height: 48,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(30),
          boxShadow: [
            BoxShadow(
              color: AppColors.blue.withValues(alpha: 0.42),
              blurRadius: 28,
              spreadRadius: 2,
              offset: const Offset(0, 8),
            ),
            BoxShadow(
              color: AppColors.teal.withValues(alpha: 0.34),
              blurRadius: 32,
              spreadRadius: 2,
              offset: const Offset(0, 4),
            ),
          ],
        ),
      ),
    );
  }
}

class _FloatingPlusButton extends StatelessWidget {
  final bool isOpen;
  final VoidCallback onTap;

  const _FloatingPlusButton({
    required this.isOpen,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Stack(
        alignment: Alignment.center,
        children: [
          const SizedBox(
            width: 68,
            height: 68,
          ),
          AnimatedScale(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutBack,
            scale: isOpen ? 1.08 : 1.0,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutBack,
              width: context.isSmallPhone ? 56 : 62,
              height: context.isSmallPhone ? 56 : 62,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.92),
                shape: BoxShape.circle,
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.85),
                  width: 1.4,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.10),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: ClipOval(
                child: BackdropFilter(
                  filter: ImageFilter.blur(
                    sigmaX: 8,
                    sigmaY: 8,
                  ),
                  child: Center(
                    child: ShaderMask(
                      shaderCallback: (bounds) {
                        return AppColors.primaryGradient.createShader(bounds);
                      },
                      child: AnimatedRotation(
                        duration: const Duration(milliseconds: 240),
                        curve: Curves.easeOutBack,
                        turns: isOpen ? 0.125 : 0,
                        child: Icon(
                          Icons.add_rounded,
                          size: context.isSmallPhone ? 38 : 42,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _NavIconButton extends StatelessWidget {
  final IconData icon;
  final IconData activeIcon;
  final bool isActive;
  final VoidCallback onTap;

  const _NavIconButton({
    required this.icon,
    required this.activeIcon,
    required this.isActive,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(30),
        splashColor: Colors.white.withValues(alpha: 0.10),
        highlightColor: Colors.white.withValues(alpha: 0.06),
        child: SizedBox(
          height: 56,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                curve: Curves.easeOutBack,
                padding: const EdgeInsets.all(2),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  boxShadow: isActive
                      ? [
                          BoxShadow(
                            color: Colors.white.withValues(alpha: 0.45),
                            blurRadius: 16,
                            spreadRadius: 1,
                          ),
                        ]
                      : [],
                ),
                child: AnimatedScale(
                  duration: const Duration(milliseconds: 180),
                  curve: Curves.easeOutBack,
                  scale: isActive ? 1.08 : 1.0,
                  child: Icon(
                    isActive ? activeIcon : icon,
                    color: Colors.white,
                    size: context.isSmallPhone ? 27 : 29,
                  ),
                ),
              ),
              const SizedBox(height: 4),
              AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                curve: Curves.easeOutCubic,
                width: isActive ? (context.isSmallPhone ? 28 : 34) : 0,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(99),
                  boxShadow: isActive
                      ? [
                          BoxShadow(
                            color: Colors.white.withValues(alpha: 0.75),
                            blurRadius: 10,
                            spreadRadius: 1,
                          ),
                        ]
                      : [],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

BoxDecoration _glassNavDecoration() {
  return BoxDecoration(
    gradient: LinearGradient(
      colors: [
        AppColors.blue.withValues(alpha: 0.90),
        AppColors.teal.withValues(alpha: 0.86),
      ],
      begin: Alignment.centerLeft,
      end: Alignment.centerRight,
    ),
    borderRadius: BorderRadius.circular(30),
    border: Border.all(
      color: Colors.white.withValues(alpha: 0.34),
      width: 1.2,
    ),
    boxShadow: [
      BoxShadow(
        color: Colors.white.withValues(alpha: 0.16),
        blurRadius: 8,
        offset: const Offset(0, -1),
      ),
      BoxShadow(
        color: Colors.black.withValues(alpha: 0.10),
        blurRadius: 16,
        offset: const Offset(0, 8),
      ),
    ],
  );
}
