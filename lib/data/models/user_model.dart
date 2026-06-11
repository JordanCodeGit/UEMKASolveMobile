class UserModel {
  final int id;
  final String name;
  final String email;
  final String? role;
  final String? emailVerifiedAt;
  final bool hasPendingInvitation;
  final BusinessSummary? business;

  const UserModel({
    required this.id,
    required this.name,
    required this.email,
    this.role,
    this.emailVerifiedAt,
    this.hasPendingInvitation = false,
    this.business,
  });

  factory UserModel.fromJson(Map<String, dynamic> json) {
    return UserModel(
      id: int.parse(json['id'].toString()),
      name: json['name']?.toString() ?? '',
      email: json['email']?.toString() ?? '',
      role: json['role']?.toString(),
      emailVerifiedAt: json['email_verified_at']?.toString(),
      hasPendingInvitation: json['has_pending_invitation'] == true ||
          json['has_pending_invitation'] == 1,
      business: json['business'] != null
          ? BusinessSummary.fromJson(
              Map<String, dynamic>.from(json['business']),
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
      'business': business?.toJson(),
    };
  }

  bool get hasRole => role != null && role!.isNotEmpty;

  bool get isOwner => role == 'owner';

  bool get isSekretaris => role == 'sekretaris';

  bool get isBendahara => role == 'bendahara';

  bool get isEmailVerified =>
      emailVerifiedAt != null && emailVerifiedAt!.isNotEmpty;

  UserModel copyWith({
    int? id,
    String? name,
    String? email,
    String? role,
    String? emailVerifiedAt,
    bool? hasPendingInvitation,
    BusinessSummary? business,
  }) {
    return UserModel(
      id: id ?? this.id,
      name: name ?? this.name,
      email: email ?? this.email,
      role: role ?? this.role,
      emailVerifiedAt: emailVerifiedAt ?? this.emailVerifiedAt,
      hasPendingInvitation:
          hasPendingInvitation ?? this.hasPendingInvitation,
      business: business ?? this.business,
    );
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
      namaUsaha: json['nama_usaha']?.toString() ?? '',
      logo: json['logo']?.toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'nama_usaha': namaUsaha,
      'logo': logo,
    };
  }
}