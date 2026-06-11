import 'dart:convert';

import 'user_model.dart';

class AuthSession {
  final String accessToken;
  final String tokenType;
  final UserModel user;

  const AuthSession({
    required this.accessToken,
    required this.tokenType,
    required this.user,
  });

  factory AuthSession.fromLoginJson(Map<String, dynamic> json) {
    return AuthSession(
      accessToken: json['access_token']?.toString() ?? '',
      tokenType: json['token_type']?.toString() ?? 'Bearer',
      user: UserModel.fromJson(
        Map<String, dynamic>.from(json['user'] as Map),
      ),
    );
  }

  factory AuthSession.fromStorageJson(String raw) {
    final json = jsonDecode(raw) as Map<String, dynamic>;
    return AuthSession(
      accessToken: json['access_token']?.toString() ?? '',
      tokenType: json['token_type']?.toString() ?? 'Bearer',
      user: UserModel.fromJson(
        Map<String, dynamic>.from(json['user'] as Map),
      ),
    );
  }

  String toStorageJson() {
    return jsonEncode({
      'access_token': accessToken,
      'token_type': tokenType,
      'user': user.toJson(),
    });
  }
}
