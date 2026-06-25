import 'category_model.dart';

class TransactionModel {
  final int id;
  final int businessId;
  final int categoryId;
  final double jumlah;
  final String? catatan;
  final DateTime tanggalTransaksi;
  final String status; // pending | verified | flagged
  final String? receiptPath;
  final String? auditNote;
  final CategoryModel? category;

  const TransactionModel({
    required this.id,
    required this.businessId,
    required this.categoryId,
    required this.jumlah,
    this.catatan,
    required this.tanggalTransaksi,
    this.status = 'pending',
    this.receiptPath,
    this.auditNote,
    this.category,
  });

  String get tipe => category?.tipe ?? '';
  bool get isPemasukan => tipe == 'pemasukan';

  factory TransactionModel.fromJson(Map<String, dynamic> json) {
    return TransactionModel(
      id: int.tryParse(json['id']?.toString() ?? '') ?? 0,
      businessId: int.tryParse(json['business_id']?.toString() ?? '') ?? 0,
      categoryId: int.tryParse(json['category_id']?.toString() ?? '') ?? 0,
      jumlah: double.tryParse(json['jumlah']?.toString() ?? '') ?? 0,
      catatan: json['catatan']?.toString(),
      tanggalTransaksi: DateTime.tryParse(
            json['tanggal_transaksi']?.toString() ?? '',
          ) ??
          DateTime.now(),
      status: json['status']?.toString() ?? 'pending',
      receiptPath: json['receipt_path']?.toString() ?? json['receipt_url']?.toString(),
      auditNote: json['audit_note']?.toString() ??
          json['catatan_audit']?.toString() ??
          json['catatan_bendahara']?.toString(),
      category: json['category'] != null
          ? CategoryModel.fromJson(Map<String, dynamic>.from(json['category']))
          : null,
    );
  }
}
