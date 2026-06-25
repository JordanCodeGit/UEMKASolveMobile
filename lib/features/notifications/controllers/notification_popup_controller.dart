import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/models/auth_session.dart';
import '../../../data/models/mobile_notification_item.dart';
import '../../../data/repositories/notification_repository.dart';
import '../../auth/controllers/auth_controller.dart';

final notificationPopupControllerProvider =
    AsyncNotifierProvider<NotificationPopupController, NotificationPopupState>(
  NotificationPopupController.new,
);

class NotificationPopupController extends AsyncNotifier<NotificationPopupState> {
  late final NotificationRepository _repository;

  @override
  Future<NotificationPopupState> build() async {
    _repository = ref.read(notificationRepositoryProvider);
    return _load();
  }

  Future<void> refresh() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(_load);
  }

  Future<void> refreshSilently() async {
    try {
      state = AsyncData(await _load());
    } catch (_) {
      // Jangan membuat UI aktif error hanya karena notifikasi gagal refresh.
    }
  }

  Future<void> markAllAsRead() async {
    final current = state.valueOrNull;
    if (current == null) return;

    await _repository.markAllAsRead(current.items);
    state = AsyncData(
      current.copyWith(
        items: current.items.map((item) => item.copyWith(isRead: true)).toList(),
      ),
    );
  }

  Future<void> markAsRead(MobileNotificationItem item) async {
    await _repository.markAsRead(item);

    final current = state.valueOrNull;
    if (current == null) return;

    state = AsyncData(
      current.copyWith(
        items: current.items
            .map((row) => row.id == item.id ? row.copyWith(isRead: true) : row)
            .toList(),
      ),
    );
  }

  Future<NotificationPopupState> _load() async {
    final session = ref.read(authControllerProvider).valueOrNull;
    final localLogin = await _repository.getLocalLoginNotifications();
    final backendItems = await _loadBackendItems();
    final monthlyReminder = await _monthlyReminderItem(session);

    final items = <MobileNotificationItem>[
      ...localLogin,
      ...backendItems,
      if (monthlyReminder != null) monthlyReminder,
    ];

    items.sort((a, b) {
      final dateA = a.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
      final dateB = b.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
      return dateB.compareTo(dateA);
    });

    return NotificationPopupState(items: items.take(20).toList());
  }

  Future<List<MobileNotificationItem>> _loadBackendItems() async {
    try {
      return await _repository.fetchBackendNotifications();
    } catch (_) {
      try {
        return await _repository.fetchFlaggedTransactionNotifications();
      } catch (_) {
        return [];
      }
    }
  }

  Future<MobileNotificationItem?> _monthlyReminderItem(AuthSession? session) async {
    final role = (session?.user.role ?? '').toLowerCase().trim();
    if (role != 'sekretaris') return null;

    final now = DateTime.now();
    final endOfMonth = DateTime(now.year, now.month + 1, 0);
    final reminderDate = endOfMonth.subtract(const Duration(days: 7));

    if (now.year != reminderDate.year ||
        now.month != reminderDate.month ||
        now.day != reminderDate.day) {
      return null;
    }

    final id = 'monthly-reminder-${now.year}-${now.month}';
    return MobileNotificationItem.monthlyReminder(
      id: id,
      isRead: await _repository.isLocalNotificationRead(id),
      reminderDate: reminderDate,
      dueDate: endOfMonth,
      businessName: session?.user.business?.namaUsaha,
    );
  }
}

class NotificationPopupState {
  final List<MobileNotificationItem> items;

  const NotificationPopupState({required this.items});

  int get unreadCount => items.where((item) => !item.isRead).length;

  NotificationPopupState copyWith({List<MobileNotificationItem>? items}) {
    return NotificationPopupState(
      items: items ?? this.items,
    );
  }
}
