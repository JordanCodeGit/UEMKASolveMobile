import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/constants/api_constants.dart';
import '../../core/network/api_service.dart';
import '../models/mobile_notification_item.dart';

final notificationRepositoryProvider = Provider<NotificationRepository>((ref) {
  return NotificationRepository(
    apiService: ref.read(apiServiceProvider),
  );
});

class NotificationRepository {
  final ApiService apiService;

  const NotificationRepository({required this.apiService});

  static const _loginHistoryKey = 'uemka_login_notification_history';
  static const _readLocalKeysKey = 'uemka_read_notification_keys';

  Future<void> registerDeviceToken(String token) async {
    await apiService.post(
      ApiConstants.deviceToken,
      body: {
        'token': token,
        'platform': Platform.isAndroid ? 'android' : Platform.operatingSystem,
        'device_name': _deviceName(),
      },
    );
  }

  Future<void> removeDeviceToken(String token) async {
    await apiService.delete(
      ApiConstants.deviceToken,
      body: {'token': token},
    );
  }

  Future<void> recordLoginNotification(String username) async {
    final prefs = await SharedPreferences.getInstance();
    final rows = await getRawLoginHistory();
    final now = DateTime.now();

    rows.insert(0, {
      'id': 'login-${now.millisecondsSinceEpoch}',
      'username': username,
      'device': 'Mobile App',
      'platform': Platform.isAndroid ? 'Android' : Platform.operatingSystem,
      'created_at': now.toIso8601String(),
      'is_read': false,
    });

    final limitedRows = rows.take(10).toList();
    await prefs.setString(_loginHistoryKey, jsonEncode(limitedRows));
  }

  Future<List<Map<String, dynamic>>> getRawLoginHistory() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_loginHistoryKey);
    if (raw == null || raw.isEmpty) return [];

    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return [];
      return decoded
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<List<MobileNotificationItem>> getLocalLoginNotifications() async {
    final rows = await getRawLoginHistory();
    return rows.map(MobileNotificationItem.fromLocalLogin).toList();
  }

  Future<List<MobileNotificationItem>> fetchBackendNotifications() async {
    final response = await apiService.get(
      ApiConstants.notifications,
      params: const {
        'page': 1,
        'per_page': 15,
      },
    );

    final data = response.data;
    if (data is! Map) return [];

    final notificationsData = data['notifications'];
    List<dynamic> rows = const [];

    if (notificationsData is Map && notificationsData['data'] is List) {
      rows = notificationsData['data'] as List;
    } else if (notificationsData is List) {
      rows = notificationsData;
    }

    return rows
        .whereType<Map>()
        .map((item) => MobileNotificationItem.fromAppNotification(Map<String, dynamic>.from(item)))
        .toList();
  }

  Future<List<MobileNotificationItem>> fetchFlaggedTransactionNotifications() async {
    final response = await apiService.get(ApiConstants.flaggedNotifications);
    final data = response.data;

    if (data is! List) return [];

    final readKeys = await _readLocalKeys();
    return data.whereType<Map>().map((item) {
      final map = Map<String, dynamic>.from(item);
      final key = "flagged-${map['id'] ?? map.hashCode}-${map['updated_at'] ?? ''}";
      return MobileNotificationItem.fromFlaggedTransaction(
        map,
        isRead: readKeys.contains(key),
      );
    }).toList();
  }

  Future<void> markAllAsRead(List<MobileNotificationItem> currentItems) async {
    final prefs = await SharedPreferences.getInstance();

    final loginRows = await getRawLoginHistory();
    final updatedLoginRows = loginRows
        .map((item) => {
              ...item,
              'is_read': true,
            })
        .toList();
    await prefs.setString(_loginHistoryKey, jsonEncode(updatedLoginRows));

    final readKeys = await _readLocalKeys();
    readKeys.addAll(currentItems.map((item) => item.id));
    await prefs.setStringList(_readLocalKeysKey, readKeys.toList());

    try {
      await apiService.post(ApiConstants.notificationReadAll);
    } catch (_) {
      // Backend lama belum punya /api/notifications/read-all. Popup tetap ditandai read lokal.
    }
  }

  Future<void> markAsRead(MobileNotificationItem item) async {
    if (item.backendId != null) {
      try {
        await apiService.post(ApiConstants.notificationMarkRead(item.backendId!));
      } catch (_) {
        // Backend lama boleh tidak punya endpoint read per notifikasi.
      }
    }

    final prefs = await SharedPreferences.getInstance();
    final readKeys = await _readLocalKeys();
    readKeys.add(item.id);
    await prefs.setStringList(_readLocalKeysKey, readKeys.toList());
  }


  Future<bool> isLocalNotificationRead(String id) async {
    final readKeys = await _readLocalKeys();
    return readKeys.contains(id);
  }

  Future<Set<String>> _readLocalKeys() async {
    final prefs = await SharedPreferences.getInstance();
    return (prefs.getStringList(_readLocalKeysKey) ?? const []).toSet();
  }

  String _deviceName() {
    if (Platform.isAndroid) return 'Flutter Mobile • Android';
    if (Platform.isIOS) return 'Flutter Mobile • iOS';
    return 'Flutter Mobile • ${Platform.operatingSystem}';
  }
}
