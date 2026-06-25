import '../../core/utils/formatters.dart';

class MobileNotificationItem {
  final String id;
  final int? backendId;
  final String type;
  final String title;
  final String message;
  final String? primaryText;
  final String? secondaryText;
  final String? tertiaryText;
  final bool isRead;
  final bool isLocal;
  final DateTime? createdAt;
  final Map<String, dynamic> data;

  const MobileNotificationItem({
    required this.id,
    required this.backendId,
    required this.type,
    required this.title,
    required this.message,
    required this.primaryText,
    required this.secondaryText,
    required this.tertiaryText,
    required this.isRead,
    required this.isLocal,
    required this.createdAt,
    required this.data,
  });

  factory MobileNotificationItem.fromAppNotification(Map<String, dynamic> json) {
    final backendId = _asIntOrNull(json['id']);
    final data = _asMap(json['data']);
    final transaction = _asMap(json['transaction']);
    final transactionCategory = _asMap(transaction['category']);
    final type = json['type']?.toString() ?? 'notification';
    final createdAt = _parseDate(json['created_at']);

    String? primaryText;
    String? secondaryText;
    String? tertiaryText;

    if (type == 'login_success') {
      primaryText = data['username']?.toString();
      secondaryText = _joinNonEmpty([
        data['browser']?.toString(),
        data['platform']?.toString(),
      ], separator: ' • ');
      tertiaryText = _formatDateTime(_parseDate(data['login_at']) ?? createdAt);
    } else if (type == 'transaction_flagged') {
      primaryText = data['flagged_by']?.toString();
      secondaryText = _joinNonEmpty([
        data['category']?.toString() ?? transactionCategory['nama_kategori']?.toString(),
        data['formatted_amount']?.toString() ?? _formatAmount(data['amount'] ?? transaction['jumlah']),
      ], separator: ' • ');
      tertiaryText = data['audit_note']?.toString().trim().isNotEmpty == true
          ? "Catatan: ${data['audit_note']}"
          : transaction['audit_note']?.toString().trim().isNotEmpty == true
              ? "Catatan: ${transaction['audit_note']}"
              : null;
    } else if (type == 'monthly_report_reminder') {
      primaryText = data['business_name']?.toString();
      secondaryText = data['month']?.toString();
      tertiaryText = data['due_date'] != null ? "Akhir bulan: ${data['due_date']}" : null;
    }

    return MobileNotificationItem(
      id: backendId != null ? 'backend-$backendId' : 'backend-${json.hashCode}',
      backendId: backendId,
      type: type,
      title: json['title']?.toString() ?? 'Notifikasi',
      message: json['message']?.toString() ?? '',
      primaryText: primaryText,
      secondaryText: secondaryText,
      tertiaryText: tertiaryText,
      isRead: json['is_read'] == true || json['is_read'] == 1,
      isLocal: false,
      createdAt: createdAt,
      data: data,
    );
  }

  factory MobileNotificationItem.fromFlaggedTransaction(
    Map<String, dynamic> json, {
    required bool isRead,
  }) {
    final category = _asMap(json['category']);
    final categoryName = category['nama_kategori']?.toString() ?? 'Transaksi';
    final amount = _formatAmount(json['jumlah']);
    final auditNote = json['audit_note']?.toString().trim() ?? '';
    final transactionId = _asIntOrNull(json['id']);
    final updatedAt = _parseDate(json['updated_at']) ?? _parseDate(json['created_at']);
    final key = 'flagged-${transactionId ?? json.hashCode}-${json['updated_at'] ?? ''}';

    return MobileNotificationItem(
      id: key,
      backendId: null,
      type: 'transaction_flagged',
      title: 'Transaksi Perlu Dicek',
      message: "$categoryName senilai $amount ditandai flagged oleh sekretaris.${auditNote.isNotEmpty ? ' Catatan: $auditNote' : ''}",
      primaryText: categoryName,
      secondaryText: amount,
      tertiaryText: auditNote.isNotEmpty ? 'Catatan: $auditNote' : null,
      isRead: isRead,
      isLocal: true,
      createdAt: updatedAt,
      data: {
        'transaction_id': transactionId,
        'category': categoryName,
        'formatted_amount': amount,
        'audit_note': auditNote,
      },
    );
  }

  factory MobileNotificationItem.fromLocalLogin(Map<String, dynamic> json) {
    final createdAt = _parseDate(json['created_at']);

    return MobileNotificationItem(
      id: json['id']?.toString() ?? 'login-${createdAt?.millisecondsSinceEpoch ?? json.hashCode}',
      backendId: null,
      type: 'login_success',
      title: 'Login Berhasil',
      message: 'Semua riwayat login Anda tersimpan di bawah.',
      primaryText: json['username']?.toString(),
      secondaryText: _joinNonEmpty([
        json['device']?.toString(),
        json['platform']?.toString(),
      ], separator: ' • '),
      tertiaryText: _formatDateTime(createdAt),
      isRead: json['is_read'] == true,
      isLocal: true,
      createdAt: createdAt,
      data: Map<String, dynamic>.from(json),
    );
  }

  factory MobileNotificationItem.monthlyReminder({
    required String id,
    required bool isRead,
    required DateTime reminderDate,
    required DateTime dueDate,
    String? businessName,
  }) {
    return MobileNotificationItem(
      id: id,
      backendId: null,
      type: 'monthly_report_reminder',
      title: 'Cetak Laporan Bulanan',
      message: '7 hari lagi akhir bulan. Segera print laporan bulanan.',
      primaryText: businessName,
      secondaryText: AppFormatters.displayDate(reminderDate),
      tertiaryText: 'Akhir bulan: ${AppFormatters.displayDate(dueDate)}',
      isRead: isRead,
      isLocal: true,
      createdAt: reminderDate,
      data: {
        'due_date': dueDate.toIso8601String(),
        'business_name': businessName,
      },
    );
  }

  MobileNotificationItem copyWith({bool? isRead}) {
    return MobileNotificationItem(
      id: id,
      backendId: backendId,
      type: type,
      title: title,
      message: message,
      primaryText: primaryText,
      secondaryText: secondaryText,
      tertiaryText: tertiaryText,
      isRead: isRead ?? this.isRead,
      isLocal: isLocal,
      createdAt: createdAt,
      data: data,
    );
  }

  static Map<String, dynamic> _asMap(dynamic value) {
    return value is Map ? Map<String, dynamic>.from(value) : <String, dynamic>{};
  }

  static int? _asIntOrNull(dynamic value) {
    if (value == null) return null;
    return int.tryParse(value.toString());
  }

  static DateTime? _parseDate(dynamic value) {
    if (value == null) return null;
    return DateTime.tryParse(value.toString())?.toLocal();
  }

  static String? _formatDateTime(DateTime? value) {
    if (value == null) return null;
    return '${AppFormatters.displayDate(value)}, ${value.hour.toString().padLeft(2, '0')}.${value.minute.toString().padLeft(2, '0')}';
  }

  static String _formatAmount(dynamic value) {
    final amount = num.tryParse(value?.toString() ?? '') ?? 0;
    return AppFormatters.rupiah(amount);
  }

  static String? _joinNonEmpty(List<String?> values, {required String separator}) {
    final cleaned = values
        .map((value) => value?.trim())
        .where((value) => value != null && value.isNotEmpty)
        .cast<String>()
        .toList();

    if (cleaned.isEmpty) return null;
    return cleaned.join(separator);
  }
}
