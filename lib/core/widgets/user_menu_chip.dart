import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '/core/constants/app_colors.dart';
import '/features/auth/controllers/auth_controller.dart';

class UserMenuChip extends ConsumerStatefulWidget {
  final String userName;
  final String? role;

  const UserMenuChip({
    super.key,
    required this.userName,
    required this.role,
  });

  @override
  ConsumerState<UserMenuChip> createState() => _UserMenuChipState();
}

class _UserMenuChipState extends ConsumerState<UserMenuChip> {
  bool _isOpen = false;

  String get _displayName {
    final name = widget.userName.trim();
    return name.isEmpty ? 'Pengguna' : name;
  }

  String get _roleLabel {
    final normalizedRole = widget.role?.toLowerCase().trim();

    if (normalizedRole == 'owner' ||
        normalizedRole == 'admin' ||
        normalizedRole == 'pemilik') {
      return 'Owner';
    }

    if (normalizedRole == 'bendahara') {
      return 'Bendahara';
    }

    if (normalizedRole == 'sekretaris') {
      return 'Sekretaris';
    }

    return 'User';
  }

  String get _initials {
    final parts = _displayName
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .toList();

    if (parts.isEmpty) return 'U';

    if (parts.length == 1) {
      final first = parts.first;
      return first.substring(0, first.length >= 2 ? 2 : 1).toUpperCase();
    }

    return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
  }

  Future<void> _showUserMenu() async {
    final renderBox = context.findRenderObject() as RenderBox?;
    if (renderBox == null) return;

    final overlay = Overlay.of(context).context.findRenderObject() as RenderBox;

    final position = RelativeRect.fromRect(
      Rect.fromPoints(
        renderBox.localToGlobal(
          Offset(0, renderBox.size.height + 8),
          ancestor: overlay,
        ),
        renderBox.localToGlobal(
          Offset(renderBox.size.width, renderBox.size.height + 8),
          ancestor: overlay,
        ),
      ),
      Offset.zero & overlay.size,
    );

    setState(() => _isOpen = true);

    final selected = await showMenu<String>(
      context: context,
      position: position,
      color: Colors.white,
      elevation: 10,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
      ),
      constraints: const BoxConstraints(
        minWidth: 190,
        maxWidth: 230,
      ),
      items: [
        PopupMenuItem<String>(
          value: 'logout',
          padding: EdgeInsets.zero,
          child: Container(
            height: 60,
            padding: const EdgeInsets.symmetric(horizontal: 18),
            alignment: Alignment.centerLeft,
            child: const Row(
              children: [
                Icon(
                  Icons.logout_rounded,
                  color: AppColors.danger,
                  size: 22,
                ),
                SizedBox(width: 14),
                Text(
                  'Keluar',
                  style: TextStyle(
                    color: AppColors.danger,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );

    if (!mounted) return;
    setState(() => _isOpen = false);

    if (selected == 'logout') {
      await ref.read(authControllerProvider.notifier).logout();

      if (!mounted) return;
      context.go('/login');
    }
  }

  @override
  Widget build(BuildContext context) {
    final label = '$_roleLabel - $_displayName';

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: _showUserMenu,
        borderRadius: BorderRadius.circular(28),
        child: Container(
          height: 46,
          padding: const EdgeInsets.fromLTRB(8, 6, 13, 6),
          decoration: BoxDecoration(
            color: const Color(0xFFEAF3FF),
            borderRadius: BorderRadius.circular(28),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircleAvatar(
                radius: 17,
                backgroundColor: const Color(0xFFD3DFEC),
                child: Text(
                  _initials,
                  style: const TextStyle(
                    color: AppColors.darkText,
                    fontSize: 13,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              const SizedBox(width: 9),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 150),
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.black,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 7),
              AnimatedRotation(
                turns: _isOpen ? 0.5 : 0,
                duration: const Duration(milliseconds: 180),
                child: const Icon(
                  Icons.keyboard_arrow_down_rounded,
                  color: AppColors.softText,
                  size: 20,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
