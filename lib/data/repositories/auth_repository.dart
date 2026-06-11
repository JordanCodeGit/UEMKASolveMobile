import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/api_constants.dart';
import '../../core/network/api_service.dart';
import '../../core/storage/secure_storage_service.dart';
import '../models/auth_session.dart';
import '../models/user_model.dart';

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return AuthRepository(
    apiService: ref.read(apiServiceProvider),
    storage: ref.read(secureStorageServiceProvider),
  );
});

class AuthRepository {
  final ApiService apiService;
  final SecureStorageService storage;

  AuthRepository({
    required this.apiService,
    required this.storage,
  });

  Future<AuthSession> login({
    required String email,
    required String password,
    bool remember = true,
  }) async {
    final response = await apiService.post(
      ApiConstants.login,
      body: {
        'email': email,
        'password': password,
        'remember': remember,
        'device_name': 'flutter-mobile',
      },
    );

    final session = AuthSession.fromLoginJson(
      Map<String, dynamic>.from(response.data as Map),
    );

    await storage.saveToken(session.accessToken);
    await storage.saveSession(session.toStorageJson());

    return session;
  }

  Future<AuthSession> googleLogin({
    required String idToken,
  }) async {
    final response = await apiService.post(
      ApiConstants.googleLogin,
      body: {
        'id_token': idToken,
        'device_name': 'flutter-mobile',
      },
    );

    final session = AuthSession.fromLoginJson(
      Map<String, dynamic>.from(response.data as Map),
    );

    await storage.saveToken(session.accessToken);
    await storage.saveSession(session.toStorageJson());

    return session;
  }

  Future<void> register({
    required String name,
    required String email,
    required String password,
  }) async {
    await apiService.post(
      ApiConstants.register,
      body: {
        'name': name,
        'email': email,
        'password': password,
        'password_confirmation': password,
      },
    );
  }

  Future<void> forgotPassword({
    required String email,
  }) async {
    await apiService.post(
      ApiConstants.forgotPassword,
      body: {
        'email': email,
      },
    );
  }

  Future<void> resetPassword({
    required String email,
    required String token,
    required String password,
    required String passwordConfirmation,
  }) async {
    await apiService.post(
      ApiConstants.resetPassword,
      body: {
        'email': email,
        'token': token,
        'password': password,
        'password_confirmation': passwordConfirmation,
      },
    );
  }

  Future<void> logout() async {
    try {
      await apiService.post(ApiConstants.logout);
    } catch (_) {
      // Abaikan error jaringan/logout API. Session lokal tetap harus dibersihkan.
    }

    await clearSession();
  }

  Future<AuthSession?> restoreSession() async {
    final rawSession = await storage.readSession();

    if (rawSession == null || rawSession.isEmpty) {
      return null;
    }

    try {
      return AuthSession.fromStorageJson(rawSession);
    } catch (_) {
      await clearSession();
      return null;
    }
  }

  Future<void> clearSession() async {
    await storage.clear();
  }

  Future<AuthSession> setRole({
    required String role,
    required AuthSession currentSession,
  }) async {
    final response = await apiService.post(
      ApiConstants.setRole,
      body: {
        'role': role,
      },
    );

    final data = Map<String, dynamic>.from(response.data);
    final updatedUser = UserModel.fromJson(
      Map<String, dynamic>.from(data['user']),
    );

    final updatedSession = AuthSession(
      accessToken: currentSession.accessToken,
      tokenType: currentSession.tokenType,
      user: updatedUser,
    );

    await storage.saveToken(updatedSession.accessToken);
    await storage.saveSession(updatedSession.toStorageJson());

    return updatedSession;
  }
}