import 'dart:async';
import 'dart:io';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

import '../../data/models/auth_session.dart';
import '../../data/repositories/notification_repository.dart';

final pushNotificationServiceProvider = Provider<PushNotificationService>((ref) {
  final service = PushNotificationService(
    ref: ref,
    repository: ref.read(notificationRepositoryProvider),
  );

  ref.onDispose(service.dispose);
  return service;
});

class PushNotificationService {
  final Ref ref;
  final NotificationRepository repository;

  static final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();
  static bool _localInitialized = false;
  static bool _timezoneInitialized = false;

  StreamSubscription<String>? _tokenRefreshSubscription;
  StreamSubscription<RemoteMessage>? _foregroundSubscription;
  StreamSubscription<RemoteMessage>? _openedSubscription;
  bool _initialized = false;
  String? _lastRegisteredToken;

  PushNotificationService({
    required this.ref,
    required this.repository,
  });

  Future<void> initializeForSession(AuthSession session) async {
    if (!_initialized) {
      _initialized = true;
      await _initializeLocalNotifications();
      await _requestFcmPermission();
      _listenForegroundMessages();
      _listenOpenedMessages();
    }

    await _registerCurrentToken();
    await scheduleMonthlyReportReminderIfNeeded(session);
  }

  Future<void> showLoginNotification(String username) async {
    await _initializeLocalNotifications();
    await _showLocalNotification(
      id: DateTime.now().millisecondsSinceEpoch ~/ 1000,
      title: 'Login Berhasil',
      body: '$username login dari Mobile App • ${Platform.isAndroid ? 'Android' : Platform.operatingSystem}',
      payload: 'login_success',
    );
  }

  Future<void> scheduleMonthlyReportReminderIfNeeded(AuthSession session) async {
    final role = (session.user.role ?? '').toLowerCase().trim();
    if (role != 'sekretaris') return;

    await _initializeLocalNotifications();
    _initializeTimezone();

    final now = DateTime.now();
    final businessName = session.user.business?.namaUsaha;

    for (var offset = 0; offset < 12; offset++) {
      final month = DateTime(now.year, now.month + offset, 1);
      final endOfMonth = DateTime(month.year, month.month + 1, 0);
      final reminderDate = endOfMonth.subtract(const Duration(days: 7));
      final scheduled = DateTime(
        reminderDate.year,
        reminderDate.month,
        reminderDate.day,
        9,
      );

      if (scheduled.isBefore(now)) continue;

      final id = 720000 + scheduled.year * 100 + scheduled.month;
      final location = tz.getLocation('Asia/Jakarta');
      final scheduledDate = tz.TZDateTime.from(scheduled, location);

      await _localNotifications.zonedSchedule(
        id,
        'Cetak Laporan Bulanan',
        '7 hari lagi akhir bulan. Segera print laporan bulanan${businessName != null && businessName.isNotEmpty ? ' $businessName' : ''}.',
        scheduledDate,
        _notificationDetails(),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
        payload: 'monthly_report_reminder',
      );
    }

    await _showImmediateMonthlyReminderIfToday(session);
  }

  Future<void> _showImmediateMonthlyReminderIfToday(AuthSession session) async {
    final now = DateTime.now();
    final endOfMonth = DateTime(now.year, now.month + 1, 0);
    final reminderDate = endOfMonth.subtract(const Duration(days: 7));

    if (now.year != reminderDate.year ||
        now.month != reminderDate.month ||
        now.day != reminderDate.day) {
      return;
    }

    final prefs = await SharedPreferences.getInstance();
    final marker = 'monthly-reminder-shown-${now.year}-${now.month}';
    if (prefs.getBool(marker) == true) return;

    await prefs.setBool(marker, true);
    await _showLocalNotification(
      id: 730000 + now.year * 100 + now.month,
      title: 'Cetak Laporan Bulanan',
      body: '7 hari lagi akhir bulan. Segera print laporan bulanan.',
      payload: 'monthly_report_reminder',
    );
  }

  Future<void> unregisterDeviceToken() async {
    final token = _lastRegisteredToken;
    if (token == null || token.isEmpty) return;

    try {
      await repository.removeDeviceToken(token);
    } catch (_) {
      // Logout lokal tetap boleh lanjut walaupun jaringan gagal.
    }
  }

  void dispose() {
    _tokenRefreshSubscription?.cancel();
    _foregroundSubscription?.cancel();
    _openedSubscription?.cancel();
  }

  Future<void> _registerCurrentToken() async {
    try {
      final messaging = FirebaseMessaging.instance;
      await messaging.setAutoInitEnabled(true);

      final token = await messaging.getToken();
      if (token != null && token.isNotEmpty) {
        await repository.registerDeviceToken(token);
        _lastRegisteredToken = token;
      }

      _tokenRefreshSubscription ??= messaging.onTokenRefresh.listen((newToken) async {
        try {
          await repository.registerDeviceToken(newToken);
          _lastRegisteredToken = newToken;
        } catch (error) {
          debugPrint('Gagal memperbarui FCM token: $error');
        }
      });
    } catch (error) {
      debugPrint('Gagal register FCM token: $error');
    }
  }

  Future<void> _requestFcmPermission() async {
    try {
      await FirebaseMessaging.instance.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );
    } catch (error) {
      debugPrint('Gagal meminta permission FCM: $error');
    }
  }

  void _listenForegroundMessages() {
    _foregroundSubscription ??= FirebaseMessaging.onMessage.listen((message) async {
      await showBackgroundRemoteNotification(message);
    });
  }

  void _listenOpenedMessages() {
    _openedSubscription ??= FirebaseMessaging.onMessageOpenedApp.listen((_) {});
  }

  static Future<void> showBackgroundRemoteNotification(RemoteMessage message) async {
    await _initializeLocalNotifications();

    final title = message.notification?.title ?? message.data['title']?.toString() ?? 'UEMKASolve';
    final body = message.notification?.body ?? message.data['body']?.toString() ?? message.data['message']?.toString() ?? 'Ada notifikasi baru.';

    await _showLocalNotification(
      id: DateTime.now().millisecondsSinceEpoch ~/ 1000,
      title: title,
      body: body,
      payload: message.data['type']?.toString(),
    );
  }

  static Future<void> _initializeLocalNotifications() async {
    if (_localInitialized) return;

    const androidSettings = AndroidInitializationSettings('@mipmap/ic_launcher');
    const initSettings = InitializationSettings(android: androidSettings);

    await _localNotifications.initialize(initSettings);

    if (Platform.isAndroid) {
      final androidPlugin = _localNotifications
          .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      await androidPlugin?.requestNotificationsPermission();
    }

    _localInitialized = true;
  }

  static void _initializeTimezone() {
    if (_timezoneInitialized) return;
    tz.initializeTimeZones();
    tz.setLocalLocation(tz.getLocation('Asia/Jakarta'));
    _timezoneInitialized = true;
  }

  static Future<void> _showLocalNotification({
    required int id,
    required String title,
    required String body,
    String? payload,
  }) async {
    await _localNotifications.show(
      id,
      title,
      body,
      _notificationDetails(),
      payload: payload,
    );
  }

  static NotificationDetails _notificationDetails() {
    const androidDetails = AndroidNotificationDetails(
      'uemkasolve_notifications',
      'UEMKASolve Notifications',
      channelDescription: 'Notifikasi transaksi, login, dan pengingat laporan UEMKASolve.',
      importance: Importance.high,
      priority: Priority.high,
      playSound: true,
      enableVibration: true,
    );

    return const NotificationDetails(android: androidDetails);
  }
}
