import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:uemkasolve_mobile/core/constants/api_constants.dart';
import 'package:uemkasolve_mobile/core/constants/app_colors.dart';
import 'package:uemkasolve_mobile/features/auth/controllers/auth_controller.dart';

class UserMenuChip extends ConsumerWidget {
  final String? userName;
  final String? role;
  final bool compact;

  const UserMenuChip({
    super.key,
    this.userName,
    this.role,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(authControllerProvider).valueOrNull;
    final user = session?.user;
    final business = user?.business;

    final resolvedName = (userName != null && userName!.trim().isNotEmpty)
        ? userName!.trim()
        : ((user?.name.trim().isNotEmpty ?? false)
            ? user!.name.trim()
            : 'User');

    final resolvedEmail = user?.email.trim() ?? '';
    final resolvedRole = _formatRole(role ?? user?.role);
    final businessName = business?.namaUsaha.trim() ?? '';
    final chipLabel = businessName.isNotEmpty ? businessName : resolvedRole;
    final logoUrl = _resolveBusinessLogoUrl(business?.logo);
    final initials = _getInitials(resolvedName);

    final chipHeight = compact ? 34.0 : 38.0;
    final avatarSize = compact ? 26.0 : 28.0;
    final labelFontSize = compact ? 12.0 : 13.0;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: () => _showUserMenu(
          context: context,
          ref: ref,
          name: resolvedName,
          email: resolvedEmail,
          role: resolvedRole,
          businessName: businessName,
          logoUrl: logoUrl,
          initials: initials,
        ),
        child: Container(
          height: chipHeight,
          padding: EdgeInsets.only(
            left: compact ? 4 : 5,
            right: compact ? 7 : 8,
            top: 4,
            bottom: 4,
          ),
          decoration: BoxDecoration(
            color: const Color(0xFFEAF4FF),
            borderRadius: BorderRadius.circular(999),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _BusinessAvatar(
                logoUrl: logoUrl,
                initials: initials,
                size: avatarSize,
                fontSize: compact ? 10.0 : 11.0,
              ),
              SizedBox(width: compact ? 5 : 6),
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: compact ? 86 : 150,
                ),
                child: Text(
                  chipLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: AppColors.darkText,
                    fontSize: labelFontSize,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 2),
              const Icon(
                Icons.keyboard_arrow_down_rounded,
                size: 16,
                color: AppColors.softText,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showUserMenu({
    required BuildContext context,
    required WidgetRef ref,
    required String name,
    required String email,
    required String role,
    required String businessName,
    required String? logoUrl,
    required String initials,
  }) async {
    final selected = await showMenu<String>(
      context: context,
      position: const RelativeRect.fromLTRB(1000, 85, 18, 0),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
      items: [
        PopupMenuItem<String>(
          enabled: false,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _BusinessAvatar(
                logoUrl: logoUrl,
                initials: initials,
                size: 38,
                fontSize: 13,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      businessName.isNotEmpty ? businessName : name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.darkText,
                        fontSize: 13,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.darkText,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      email,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.softText,
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      role,
                      style: const TextStyle(
                        color: AppColors.blue,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const PopupMenuDivider(),
        const PopupMenuItem<String>(
          value: 'logout',
          child: Row(
            children: [
              Icon(
                Icons.logout_rounded,
                size: 18,
                color: Colors.redAccent,
              ),
              SizedBox(width: 10),
              Text(
                'Keluar',
                style: TextStyle(
                  color: Colors.redAccent,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ],
    );

    if (selected == 'logout') {
      await ref.read(authControllerProvider.notifier).logout();

      if (!context.mounted) return;
      context.go('/login');
    }
  }

  String _formatRole(String? role) {
    final normalizedRole = role?.toLowerCase().trim();

    if (normalizedRole == 'owner' ||
        normalizedRole == 'admin' ||
        normalizedRole == 'pemilik') {
      return 'Owner';
    }

    if (normalizedRole == 'sekretaris') {
      return 'Sekretaris';
    }

    if (normalizedRole == 'bendahara') {
      return 'Bendahara';
    }

    return 'User';
  }

  String _getInitials(String name) {
    final trimmedName = name.trim();

    if (trimmedName.isEmpty) {
      return 'U';
    }

    final parts = trimmedName
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .toList();

    if (parts.length >= 2) {
      return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    }

    return parts.first.substring(0, 1).toUpperCase();
  }
}

class _BusinessAvatar extends StatelessWidget {
  final String? logoUrl;
  final String initials;
  final double size;
  final double fontSize;

  const _BusinessAvatar({
    required this.logoUrl,
    required this.initials,
    required this.size,
    required this.fontSize,
  });

  @override
  Widget build(BuildContext context) {
    final url = logoUrl;

    return Container(
      width: size,
      height: size,
      clipBehavior: Clip.antiAlias,
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        color: Color(0xFFD8E9FF),
      ),
      child: url == null || url.isEmpty
          ? _InitialAvatarText(
              initials: initials,
              fontSize: fontSize,
            )
          : Image.network(
              url,
              width: size,
              height: size,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => _InitialAvatarText(
                initials: initials,
                fontSize: fontSize,
              ),
              loadingBuilder: (context, child, loadingProgress) {
                if (loadingProgress == null) return child;

                return Center(
                  child: SizedBox(
                    width: size * 0.45,
                    height: size * 0.45,
                    child: const CircularProgressIndicator(
                      strokeWidth: 2,
                      color: AppColors.blue,
                    ),
                  ),
                );
              },
            ),
    );
  }
}

class _InitialAvatarText extends StatelessWidget {
  final String initials;
  final double fontSize;

  const _InitialAvatarText({
    required this.initials,
    required this.fontSize,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Text(
        initials,
        maxLines: 1,
        overflow: TextOverflow.clip,
        style: TextStyle(
          color: AppColors.blue,
          fontSize: fontSize,
          fontWeight: FontWeight.w900,
        ),
      ),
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
