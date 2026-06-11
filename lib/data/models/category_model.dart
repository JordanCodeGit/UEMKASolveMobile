class CategoryModel {
  final int id;
  final int businessId;
  final String namaKategori;
  final String tipe; // pemasukan | pengeluaran
  final String? ikon;

  const CategoryModel({
    required this.id,
    required this.businessId,
    required this.namaKategori,
    required this.tipe,
    this.ikon,
  });

  bool get isPemasukan => tipe == 'pemasukan';

  factory CategoryModel.fromJson(Map<String, dynamic> json) {
    return CategoryModel(
      id: json['id'],
      businessId: json['business_id'],
      namaKategori: json['nama_kategori'] ?? '',
      tipe: json['tipe'] ?? '',
      ikon: json['ikon'],
    );
  }
}
