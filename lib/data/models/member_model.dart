class MemberModel {
  final int id;
  final int businessId;
  final int userId;
  final String email;
  final String? name;
  final String role;
  final String status;
  final String? createdAt;
  final String? acceptedAt;

  const MemberModel({
    required this.id,
    required this.businessId,
    required this.userId,
    required this.email,
    required this.role,
    required this.status,
    this.name,
    this.createdAt,
    this.acceptedAt,
  });

  bool get isSekretaris => role.toLowerCase().trim() == 'sekretaris';

  bool get isBendahara => role.toLowerCase().trim() == 'bendahara';

  bool get isAccepted => status.toLowerCase().trim() == 'accepted';

  bool get isPending => status.toLowerCase().trim() == 'pending';

  String get roleLabel {
    if (isSekretaris) return 'Sekretaris';
    if (isBendahara) return 'Bendahara';
    return role;
  }

  String get statusLabel {
    if (isAccepted) return 'Aktif';
    if (isPending) return 'Menunggu undangan diterima';
    return status.isEmpty ? 'Menunggu undangan diterima' : status;
  }

  factory MemberModel.fromJson(Map<String, dynamic> json) {
    return MemberModel(
      id: _parseInt(json['id']),
      businessId: _parseInt(json['business_id']),
      userId: _parseInt(json['user_id']),
      email: json['email']?.toString() ??
          json['invited_email']?.toString() ??
          '',
      name: json['name']?.toString(),
      role: json['role']?.toString().toLowerCase().trim() ?? '',
      status: json['status']?.toString().toLowerCase().trim() ?? 'pending',
      createdAt: json['created_at']?.toString(),
      acceptedAt: json['accepted_at']?.toString(),
    );
  }

  static int _parseInt(dynamic value) {
    if (value == null) return 0;
    return int.tryParse(value.toString()) ?? 0;
  }
}