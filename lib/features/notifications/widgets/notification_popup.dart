import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/utils/responsive.dart';
import '../../../data/models/mobile_notification_item.dart';
import '../controllers/notification_popup_controller.dart';

Future<void> showNotificationPopup(BuildContext context, WidgetRef ref) async {
  await ref.read(notificationPopupControllerProvider.notifier).refreshSilently();
  if (!context.mounted) return;

  await showDialog<void>(
    context: context,
    barrierColor: Colors.black.withValues(alpha: 0.25),
    builder: (_) => const _NotificationPopupDialog(),
  );
}

class _NotificationPopupDialog extends ConsumerWidget {
  const _NotificationPopupDialog();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(notificationPopupControllerProvider);
    final width = MediaQuery.sizeOf(context).width;

    return Dialog(
      insetPadding: EdgeInsets.symmetric(
        horizontal: width < 380 ? 10 : 14,
        vertical: 24,
      ),
      backgroundColor: Colors.transparent,
      elevation: 0,
      alignment: Alignment.topCenter,
      child: Container(
        constraints: BoxConstraints(
          maxWidth: 520,
          maxHeight: MediaQuery.sizeOf(context).height * 0.72,
        ),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(22),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.12),
              blurRadius: 24,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _PopupHeader(state: state),
              Flexible(
                child: state.when(
                  loading: () => const _LoadingList(),
                  error: (error, _) => _ErrorList(message: _cleanError(error)),
                  data: (data) {
                    if (data.items.isEmpty) {
                      return const _EmptyList();
                    }

                    return RefreshIndicator(
                      onRefresh: () => ref.read(notificationPopupControllerProvider.notifier).refresh(),
                      color: AppColors.blue,
                      child: ListView.separated(
                        shrinkWrap: true,
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.fromLTRB(14, 6, 14, 16),
                        itemCount: data.items.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 10),
                        itemBuilder: (context, index) {
                          final item = data.items[index];
                          return _NotificationTile(
                            item: item,
                            onTap: () => ref
                                .read(notificationPopupControllerProvider.notifier)
                                .markAsRead(item),
                          );
                        },
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static String _cleanError(Object error) {
    return error.toString().replaceAll('Exception:', '').replaceAll('AppException:', '').trim();
  }
}

class _PopupHeader extends ConsumerWidget {
  final AsyncValue<NotificationPopupState> state;

  const _PopupHeader({required this.state});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unread = state.valueOrNull?.unreadCount ?? 0;

    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 10),
      child: Row(
        children: [
          Expanded(
            child: Text(
              'Notifikasi',
              style: TextStyle(
                color: AppColors.darkText,
                fontSize: context.font(18),
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
          TextButton(
            onPressed: unread == 0
                ? null
                : () => ref.read(notificationPopupControllerProvider.notifier).markAllAsRead(),
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: Text(
              'Tandai semua sudah dibaca',
              style: TextStyle(
                color: unread == 0 ? AppColors.softText : AppColors.blue,
                fontSize: context.font(12),
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _NotificationTile extends StatelessWidget {
  final MobileNotificationItem item;
  final VoidCallback onTap;

  const _NotificationTile({
    required this.item,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final config = _configFor(item.type);

    return Material(
      color: item.isRead ? Colors.white : const Color(0xFFF8FBFF),
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: item.isRead ? const Color(0xFFEAF0F7) : AppColors.blue.withValues(alpha: 0.18),
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: config.color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  config.icon,
                  color: config.color,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            item.title,
                            style: TextStyle(
                              color: AppColors.darkText,
                              fontSize: context.font(14),
                              fontWeight: FontWeight.w900,
                              height: 1.18,
                            ),
                          ),
                        ),
                        if (!item.isRead) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: AppColors.success,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              'Baru',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: context.font(10),
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 5),
                    Text(
                      item.message,
                      style: TextStyle(
                        color: const Color(0xFF667085),
                        fontSize: context.font(12.5),
                        fontWeight: FontWeight.w700,
                        height: 1.35,
                      ),
                    ),
                    if (item.primaryText != null && item.primaryText!.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      _InfoLine(
                        icon: Icons.person_outline_rounded,
                        text: item.primaryText!,
                        bold: true,
                      ),
                    ],
                    if (item.secondaryText != null && item.secondaryText!.isNotEmpty)
                      _InfoLine(
                        icon: item.type == 'login_success'
                            ? Icons.public_rounded
                            : Icons.payments_outlined,
                        text: item.secondaryText!,
                      ),
                    if (item.tertiaryText != null && item.tertiaryText!.isNotEmpty)
                      _InfoLine(
                        icon: item.type == 'login_success'
                            ? Icons.calendar_month_outlined
                            : Icons.sticky_note_2_outlined,
                        text: item.tertiaryText!,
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

  _NotificationConfig _configFor(String type) {
    switch (type) {
      case 'transaction_flagged':
        return const _NotificationConfig(
          icon: Icons.warning_amber_rounded,
          color: AppColors.danger,
        );
      case 'monthly_report_reminder':
        return const _NotificationConfig(
          icon: Icons.picture_as_pdf_outlined,
          color: AppColors.warning,
        );
      case 'login_success':
        return const _NotificationConfig(
          icon: Icons.verified_user_outlined,
          color: AppColors.blue,
        );
      default:
        return const _NotificationConfig(
          icon: Icons.notifications_none_rounded,
          color: AppColors.teal,
        );
    }
  }
}

class _InfoLine extends StatelessWidget {
  final IconData icon;
  final String text;
  final bool bold;

  const _InfoLine({
    required this.icon,
    required this.text,
    this.bold = false,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 14, color: AppColors.blue),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                color: bold ? AppColors.darkText : const Color(0xFF667085),
                fontSize: context.font(11.5),
                fontWeight: bold ? FontWeight.w900 : FontWeight.w700,
                height: 1.25,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LoadingList extends StatelessWidget {
  const _LoadingList();

  @override
  Widget build(BuildContext context) {
    return const SizedBox(
      height: 170,
      child: Center(
        child: CircularProgressIndicator(color: AppColors.blue),
      ),
    );
  }
}

class _EmptyList extends StatelessWidget {
  const _EmptyList();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 170,
      child: Center(
        child: Text(
          'Tidak ada notifikasi baru',
          style: TextStyle(
            color: AppColors.softText,
            fontSize: context.font(13),
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

class _ErrorList extends StatelessWidget {
  final String message;

  const _ErrorList({required this.message});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 190,
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.error_outline_rounded, color: AppColors.danger, size: 34),
            const SizedBox(height: 12),
            Text(
              'Notifikasi gagal dimuat',
              style: TextStyle(
                color: AppColors.darkText,
                fontSize: context.font(15),
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              message,
              textAlign: TextAlign.center,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: AppColors.softText,
                fontSize: context.font(12),
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NotificationConfig {
  final IconData icon;
  final Color color;

  const _NotificationConfig({
    required this.icon,
    required this.color,
  });
}
