class OcrResult {
  final List<OcrItem> items;
  final double totalTransaksi;
  final String? tanggal;
  final String? namaToko;
  final String? kategori;

  const OcrResult({
    required this.items,
    required this.totalTransaksi,
    this.tanggal,
    this.namaToko,
    this.kategori,
  });

  factory OcrResult.fromJson(Map<String, dynamic> json) {
    final data = Map<String, dynamic>.from(json['data'] ?? {});
    return OcrResult(
      items: (data['items'] as List? ?? [])
          .map((e) => OcrItem.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
      totalTransaksi: double.parse((data['total_transaksi'] ?? 0).toString()),
      tanggal: data['tanggal']?.toString(),
      namaToko: data['nama_toko']?.toString(),
      kategori: data['kategori']?.toString(),
    );
  }
}

class OcrItem {
  final String namaBarang;
  final int qty;
  final double hargaSatuan;
  final double total;

  const OcrItem({
    required this.namaBarang,
    required this.qty,
    required this.hargaSatuan,
    required this.total,
  });

  factory OcrItem.fromJson(Map<String, dynamic> json) {
    return OcrItem(
      namaBarang: json['nama_barang'] ?? '',
      qty: int.tryParse((json['qty'] ?? 1).toString()) ?? 1,
      hargaSatuan: double.parse((json['harga_satuan'] ?? 0).toString()),
      total: double.parse((json['total'] ?? 0).toString()),
    );
  }
}
