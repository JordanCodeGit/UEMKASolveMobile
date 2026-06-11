import 'category_model.dart';

class TransactionModel {
  final int id;
  final int businessId;
  final int categoryId;
  final double jumlah;
  final String? catatan;
  final DateTime tanggalTransaksi;
  final String status; // pending | verified | flagged
  final CategoryModel? category;

  const TransactionModel({
    required this.id,
    required this.businessId,
    required this.categoryId,
    required this.jumlah,
    this.catatan,
    required this.tanggalTransaksi,
    this.status = 'pending',
    this.category,
  });

  String get tipe => category?.tipe ?? '';
  bool get isPemasukan => tipe == 'pemasukan';

  factory TransactionModel.fromJson(Map<String, dynamic> json) {
    return TransactionModel(
      id: json['id'],
      businessId: json['business_id'],
      categoryId: json['category_id'],
      jumlah: double.parse(json['jumlah'].toString()),
      catatan: json['catatan'],
      tanggalTransaksi: DateTime.parse(json['tanggal_transaksi'].toString()),
      status: json['status'] ?? 'pending',
      category: json['category'] != null
          ? CategoryModel.fromJson(Map<String, dynamic>.from(json['category']))
          : null,
    );
  }
}
