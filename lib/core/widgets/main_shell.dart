import 'dart:math';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '/core/constants/app_colors.dart';
import '/features/auth/controllers/auth_controller.dart';
import '/features/cashbook/cashbook_screen.dart';
import '/features/category/category_screen.dart';
import '/features/dashboard/dashboard_screen.dart';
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
      });
    }
  }

  bool _isOwnerRole(String? role) {
    final normalizedRole = role?.toLowerCase().trim();

    return normalizedRole == 'owner' ||
        normalizedRole == 'admin' ||
        normalizedRole == 'pemilik';
  }

  void _goToDashboard() {
    if (_currentIndex == 0) return;

    setState(() => _currentIndex = 0);
    context.go('/home');
  }

  void _goToCashbook() {
    if (_currentIndex == 1) return;

    setState(() => _currentIndex = 1);
    context.go('/cashbook');
  }

  void _goToCreateTransaction() {
    context.push('/transactions/create');
  }

  void _goToCategory() {
    if (_currentIndex == 2) return;

    setState(() => _currentIndex = 2);
    context.go('/category');
  }

  void _goToSettings() {
    if (_currentIndex == 3) return;

    setState(() => _currentIndex = 3);
    context.go('/settings');
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(authControllerProvider).valueOrNull;
    final role = session?.user.role;
    final isOwner = _isOwnerRole(role);

    final pages = isOwner
        ? const [
            DashboardScreen(),
            CashbookScreen(),
            CategoryScreen(),
            SettingsScreen(),
          ]
        : const [
            DashboardScreen(),
            CashbookScreen(),
          ];

    final safeIndex = min(_currentIndex, pages.length - 1);

    return Scaffold(
      extendBody: true,
      body: _AnimatedFadePageSwitcher(
        index: safeIndex,
        child: pages[safeIndex],
      ),
      bottomNavigationBar: Padding(
        padding: EdgeInsets.fromLTRB(
          isOwner ? 10 : 48,
          0,
          isOwner ? 10 : 48,
          18,
        ),
        child: isOwner
            ? _OwnerBottomBar(
                activeIndex: safeIndex,
                onHomeTap: _goToDashboard,
                onCashbookTap: _goToCashbook,
                onPlusTap: _goToCreateTransaction,
                onCategoryTap: _goToCategory,
                onProfileTap: _goToSettings,
              )
            : _BendaharaBottomBar(
                activeIndex: safeIndex,
                onHomeTap: _goToDashboard,
                onPlusTap: _goToCreateTransaction,
                onCashbookTap: _goToCashbook,
              ),
      ),
    );
  }
}

class _AnimatedFadePageSwitcher extends StatelessWidget {
  final int index;
  final Widget child;

  const _AnimatedFadePageSwitcher({
    required this.index,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 300),
      reverseDuration: const Duration(milliseconds: 300),
      switchInCurve: Curves.easeOut,
      switchOutCurve: Curves.easeIn,
      transitionBuilder: (widget, animation) {
        return FadeTransition(
          opacity: animation,
          child: widget,
        );
      },
      child: KeyedSubtree(
        key: ValueKey<int>(index),
        child: child,
      ),
    );
  }
}

class _BendaharaBottomBar extends StatelessWidget {
  final int activeIndex;
  final VoidCallback onHomeTap;
  final VoidCallback onPlusTap;
  final VoidCallback onCashbookTap;

  const _BendaharaBottomBar({
    required this.activeIndex,
    required this.onHomeTap,
    required this.onPlusTap,
    required this.onCashbookTap,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 82,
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
                    const SizedBox(width: 74),
                    Expanded(
                      child: _NavIconButton(
                        icon: Icons.grid_view_rounded,
                        activeIcon: Icons.grid_view_rounded,
                        isActive: activeIndex == 1,
                        onTap: onCashbookTap,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          _FloatingPlusButton(onTap: onPlusTap),
        ],
      ),
    );
  }
}

class _OwnerBottomBar extends StatelessWidget {
  final int activeIndex;
  final VoidCallback onHomeTap;
  final VoidCallback onCashbookTap;
  final VoidCallback onPlusTap;
  final VoidCallback onCategoryTap;
  final VoidCallback onProfileTap;

  const _OwnerBottomBar({
    required this.activeIndex,
    required this.onHomeTap,
    required this.onCashbookTap,
    required this.onPlusTap,
    required this.onCategoryTap,
    required this.onProfileTap,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 82,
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
                        icon: Icons.volunteer_activism_outlined,
                        activeIcon: Icons.volunteer_activism_rounded,
                        isActive: activeIndex == 1,
                        onTap: onCashbookTap,
                      ),
                    ),
                    const SizedBox(width: 70),
                    Expanded(
                      child: _NavIconButton(
                        icon: Icons.grid_view_rounded,
                        activeIcon: Icons.grid_view_rounded,
                        isActive: activeIndex == 2,
                        onTap: onCategoryTap,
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

          _FloatingPlusButton(onTap: onPlusTap),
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
              color: AppColors.blue.withOpacity(0.42),
              blurRadius: 28,
              spreadRadius: 2,
              offset: const Offset(0, 8),
            ),
            BoxShadow(
              color: AppColors.teal.withOpacity(0.34),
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
  final VoidCallback onTap;

  const _FloatingPlusButton({
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Positioned(
      top: 0,
      child: GestureDetector(
        onTap: onTap,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Container(
              width: 68,
              height: 68,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: AppColors.blue.withOpacity(0.30),
                    blurRadius: 22,
                    spreadRadius: 2,
                  ),
                  BoxShadow(
                    color: AppColors.teal.withOpacity(0.28),
                    blurRadius: 28,
                    spreadRadius: 2,
                  ),
                ],
              ),
            ),
            AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutBack,
              width: 62,
              height: 62,
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.92),
                shape: BoxShape.circle,
                border: Border.all(
                  color: Colors.white.withOpacity(0.85),
                  width: 1.4,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.14),
                    blurRadius: 18,
                    offset: const Offset(0, 8),
                  ),
                  BoxShadow(
                    color: Colors.white.withOpacity(0.55),
                    blurRadius: 8,
                    offset: const Offset(0, -2),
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
                      child: const Icon(
                        Icons.add_rounded,
                        size: 42,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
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
        splashColor: Colors.white.withOpacity(0.10),
        highlightColor: Colors.white.withOpacity(0.06),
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
                            color: Colors.white.withOpacity(0.45),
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
                    size: 29,
                  ),
                ),
              ),
              const SizedBox(height: 4),
              AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                curve: Curves.easeOutCubic,
                width: isActive ? 34 : 0,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(99),
                  boxShadow: isActive
                      ? [
                          BoxShadow(
                            color: Colors.white.withOpacity(0.75),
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
        AppColors.blue.withOpacity(0.90),
        AppColors.teal.withOpacity(0.86),
      ],
      begin: Alignment.centerLeft,
      end: Alignment.centerRight,
    ),
    borderRadius: BorderRadius.circular(30),
    border: Border.all(
      color: Colors.white.withOpacity(0.34),
      width: 1.2,
    ),
    boxShadow: [
      BoxShadow(
        color: Colors.white.withOpacity(0.16),
        blurRadius: 8,
        offset: const Offset(0, -1),
      ),
      BoxShadow(
        color: Colors.black.withOpacity(0.10),
        blurRadius: 16,
        offset: const Offset(0, 8),
      ),
    ],
  );
}