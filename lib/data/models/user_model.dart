class UserModel {
  final int id;
  final String name;
  final String email;
  final String? role;
  final String? emailVerifiedAt;
  final bool hasPendingInvitation;
  final bool isGoogleAccount;
  final BusinessSummary? business;

  const UserModel({
    required this.id,
    required this.name,
    required this.email,
    this.role,
    this.emailVerifiedAt,
    this.hasPendingInvitation = false,
    this.isGoogleAccount = false,
    this.business,
  });

  factory UserModel.fromJson(Map<String, dynamic> json) {
    return UserModel(
      id: int.parse(json['id'].toString()),
      name: json['name']?.toString() ?? '',
      email: json['email']?.toString() ?? '',
      role: json['role']?.toString(),
      emailVerifiedAt: json['email_verified_at']?.toString(),
      hasPendingInvitation: _parseBool(json['has_pending_invitation']),
      isGoogleAccount: _parseBool(json['is_google_account']),
      business: json['business'] != null
          ? BusinessSummary.fromJson(
              Map<String, dynamic>.from(json['business'] as Map),
            )
          : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'email': email,
      'role': role,
      'email_verified_at': emailVerifiedAt,
      'has_pending_invitation': hasPendingInvitation,
      'is_google_account': isGoogleAccount,
      'business': business?.toJson(),
    };
  }

  bool get hasRole => role != null && role!.isNotEmpty;

  bool get isOwner => role?.toLowerCase().trim() == 'owner';

  bool get isSekretaris => role?.toLowerCase().trim() == 'sekretaris';

  bool get isBendahara => role?.toLowerCase().trim() == 'bendahara';

  bool get isEmailVerified =>
      emailVerifiedAt != null && emailVerifiedAt!.isNotEmpty;

  UserModel copyWith({
    int? id,
    String? name,
    String? email,
    String? role,
    String? emailVerifiedAt,
    bool? hasPendingInvitation,
    bool? isGoogleAccount,
    BusinessSummary? business,
  }) {
    return UserModel(
      id: id ?? this.id,
      name: name ?? this.name,
      email: email ?? this.email,
      role: role ?? this.role,
      emailVerifiedAt: emailVerifiedAt ?? this.emailVerifiedAt,
      hasPendingInvitation: hasPendingInvitation ?? this.hasPendingInvitation,
      isGoogleAccount: isGoogleAccount ?? this.isGoogleAccount,
      business: business ?? this.business,
    );
  }

  static bool _parseBool(dynamic value) {
    if (value == true || value == 1) return true;

    final text = value?.toString().toLowerCase().trim();
    return text == 'true' || text == '1' || text == 'yes';
  }
}

class BusinessSummary {
  final int id;
  final String namaUsaha;
  final String? logo;

  const BusinessSummary({
    required this.id,
    required this.namaUsaha,
    this.logo,
  });

  factory BusinessSummary.fromJson(Map<String, dynamic> json) {
    return BusinessSummary(
      id: int.parse(json['id'].toString()),
      namaUsaha: json['nama_usaha']?.toString() ??
          json['nama_perusahaan']?.toString() ??
          '',
      logo: _firstNonEmpty([
        json['logo_url'],
        json['logo'],
        json['logo_path'],
      ]),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'nama_usaha': namaUsaha,
      'logo': logo,
    };
  }

  static String? _firstNonEmpty(List<dynamic> values) {
    for (final value in values) {
      final text = value?.toString().trim();
      if (text != null && text.isNotEmpty && text.toLowerCase() != 'null') {
        return text;
      }
    }

    return null;
  }
}
