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
      id: int.tryParse(json['id']?.toString() ?? '') ?? 0,
      // Pada response transaksi, backend hanya mengirim category:id,nama_kategori,tipe,ikon.
      // Karena itu business_id bisa tidak ada. Gunakan 0 agar parsing tidak error.
      businessId: int.tryParse(json['business_id']?.toString() ?? '') ?? 0,
      namaKategori: json['nama_kategori']?.toString() ?? '',
      tipe: json['tipe']?.toString() ?? '',
      ikon: json['ikon']?.toString(),
    );
  }
}
