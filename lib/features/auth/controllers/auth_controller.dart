import 'dart:io';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/models/auth_session.dart';
import '../../../core/services/push_notification_service.dart';
import '../../../data/repositories/auth_repository.dart';
import '../../../data/repositories/notification_repository.dart';

final authControllerProvider =
    AsyncNotifierProvider<AuthController, AuthSession?>(AuthController.new);

class AuthController extends AsyncNotifier<AuthSession?> {
  late final AuthRepository _authRepository;

  @override
  Future<AuthSession?> build() async {
    _authRepository = ref.read(authRepositoryProvider);
    return _authRepository.restoreSession();
  }

  Future<void> login({
    required String email,
    required String password,
    bool remember = true,
  }) async {
    state = const AsyncLoading();

    state = await AsyncValue.guard(() async {
      final session = await _authRepository.login(
        email: email,
        password: password,
        remember: remember,
      );

      await ref.read(notificationRepositoryProvider).recordLoginNotification(session.user.name);
      await ref.read(pushNotificationServiceProvider).showLoginNotification(session.user.name);

      return session;
    });
  }

  Future<void> setupBusiness({
    required String namaUsaha,
    File? logoFile,
  }) async {
    final currentSession = state.valueOrNull;

    if (currentSession == null) {
      state = AsyncError(
        Exception('Session tidak ditemukan. Silakan login ulang.'),
        StackTrace.current,
      );
      return;
    }

    try {
      final updatedSession = await _authRepository.setupBusiness(
        namaUsaha: namaUsaha,
        logoFile: logoFile,
        currentSession: currentSession,
      );

      state = AsyncData(updatedSession);
    } catch (e, stackTrace) {
      state = AsyncError(e, stackTrace);
    }
  }


  Future<void> updateBusinessProfile({
    required String namaUsaha,
    File? logoFile,
  }) async {
    final currentSession = state.valueOrNull;

    if (currentSession == null) {
      state = AsyncError(
        Exception('Session tidak ditemukan. Silakan login ulang.'),
        StackTrace.current,
      );
      return;
    }

    try {
      final updatedSession = await _authRepository.updateBusinessProfile(
        namaUsaha: namaUsaha,
        logoFile: logoFile,
        currentSession: currentSession,
      );

      state = AsyncData(updatedSession);
    } catch (e, stackTrace) {
      state = AsyncError(e, stackTrace);
    }
  }

  Future<void> googleLogin({
    required String idToken,
  }) async {
    state = const AsyncLoading();

    state = await AsyncValue.guard(() async {
      final session = await _authRepository.googleLogin(
        idToken: idToken,
      );

      await ref.read(notificationRepositoryProvider).recordLoginNotification(session.user.name);
      await ref.read(pushNotificationServiceProvider).showLoginNotification(session.user.name);

      return session;
    });
  }

  Future<void> register({
    required String name,
    required String email,
    required String password,
  }) async {
    state = const AsyncLoading();

    state = await AsyncValue.guard(() async {
      await _authRepository.register(
        name: name,
        email: email,
        password: password,
      );

      return null;
    });
  }

  Future<void> forgotPassword({
    required String email,
  }) async {
    final currentSession = state.valueOrNull;

    state = const AsyncLoading();

    state = await AsyncValue.guard(() async {
      await _authRepository.forgotPassword(email: email);
      return currentSession;
    });
  }

  Future<void> resetPassword({
    required String email,
    required String token,
    required String password,
    required String passwordConfirmation,
  }) async {
    final currentSession = state.valueOrNull;

    state = const AsyncLoading();

    state = await AsyncValue.guard(() async {
      await _authRepository.resetPassword(
        email: email,
        token: token,
        password: password,
        passwordConfirmation: passwordConfirmation,
      );

      return currentSession;
    });
  }

  Future<void> updateProfile({
    required String name,
    required String email,
  }) async {
    final currentSession = state.valueOrNull;

    if (currentSession == null) {
      state = AsyncError(
        Exception('Session tidak ditemukan. Silakan login ulang.'),
        StackTrace.current,
      );
      return;
    }

    state = const AsyncLoading();

    state = await AsyncValue.guard(() async {
      return _authRepository.updateProfile(
        name: name,
        email: email,
        currentSession: currentSession,
      );
    });
  }

  Future<void> changePassword({
    required String currentPassword,
    required String password,
    required String passwordConfirmation,
  }) async {
    final currentSession = state.valueOrNull;

    if (currentSession == null) {
      state = AsyncError(
        Exception('Session tidak ditemukan. Silakan login ulang.'),
        StackTrace.current,
      );
      return;
    }

    state = const AsyncLoading();

    state = await AsyncValue.guard(() async {
      await _authRepository.changePassword(
        currentPassword: currentPassword,
        password: password,
        passwordConfirmation: passwordConfirmation,
      );

      return currentSession;
    });
  }

  Future<void> logout() async {
    state = const AsyncLoading();

    state = await AsyncValue.guard(() async {
      await ref.read(pushNotificationServiceProvider).unregisterDeviceToken();
      await _authRepository.logout();
      return null;
    });
  }

  Future<void> clearSession() async {
    await _authRepository.clearSession();
    state = const AsyncData(null);
  }
}