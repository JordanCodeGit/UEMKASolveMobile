class OcrResult {
  final List<OcrItem> items;
  final double totalTransaksi;
  final String? tanggal;
  final String? namaToko;
  final String? kategori;
  final String? receiptPath;
  final String? warning;

  const OcrResult({
    required this.items,
    required this.totalTransaksi,
    this.tanggal,
    this.namaToko,
    this.kategori,
    this.receiptPath,
    this.warning,
  });

  factory OcrResult.fromJson(Map<String, dynamic> json) {
    final data = Map<String, dynamic>.from(json['data'] ?? {});
    return OcrResult(
      items: (data['items'] as List? ?? [])
          .map((e) => OcrItem.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
      totalTransaksi: double.tryParse((data['total_transaksi'] ?? 0).toString()) ?? 0,
      tanggal: (data['tanggal'] ??
              data['tanggal_transaksi'] ??
              data['transaction_date'] ??
              data['date'] ??
              json['tanggal'] ??
              json['tanggal_transaksi'])
          ?.toString(),
      namaToko: data['nama_toko']?.toString(),
      kategori: data['kategori']?.toString(),
      receiptPath: json['receipt_path']?.toString(),
      warning: json['warning']?.toString(),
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
      namaBarang: json['nama_barang']?.toString() ?? '',
      qty: int.tryParse((json['qty'] ?? 1).toString()) ?? 1,
      hargaSatuan: double.tryParse((json['harga_satuan'] ?? 0).toString()) ?? 0,
      total: double.tryParse((json['total'] ?? 0).toString()) ?? 0,
    );
  }
}
