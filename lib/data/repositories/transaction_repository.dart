import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/api_constants.dart';
import '../../core/network/api_service.dart';
import '../models/transaction_model.dart';

final transactionRepositoryProvider = Provider<TransactionRepository>((ref) {
  return TransactionRepository(ref.read(apiServiceProvider));
});

class TransactionRepository {
  final ApiService _api;

  const TransactionRepository(this._api);

  Future<List<TransactionModel>> getTransactions({
    String? search,
    String? startDate,
    String? endDate,
    String? tipe,
    int? categoryId,
    String? status,
    bool includePending = false,
    int page = 1,
    int perPage = 10,
  }) async {
    final response = await _api.get(
      ApiConstants.transactions,
      params: {
        'page': page,
        'per_page': perPage,
        if (includePending) 'include_pending': 'true',
        if (search != null && search.isNotEmpty) 'search': search,
        if (startDate != null) 'start_date': startDate,
        if (endDate != null) 'end_date': endDate,
        if (tipe != null) 'tipe': tipe,
        if (categoryId != null) 'category_id': categoryId,
        if (status != null) 'status': status else if (!includePending) 'status': 'verified',
      },
    );

    final data = Map<String, dynamic>.from(response.data);
    final pagination = Map<String, dynamic>.from(data['pagination'] ?? {});
    return (pagination['data'] as List? ?? [])
        .map((e) => TransactionModel.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  Future<Map<String, dynamic>> getTransactionsPage({
    String? search,
    String? startDate,
    String? endDate,
    String? tipe,
    int? categoryId,
    String? status,
    bool includePending = false,
    int page = 1,
    int perPage = 10,
  }) async {
    final response = await _api.get(
      ApiConstants.transactions,
      params: {
        'page': page,
        'per_page': perPage,
        if (includePending) 'include_pending': 'true',
        if (search != null && search.isNotEmpty) 'search': search,
        if (startDate != null) 'start_date': startDate,
        if (endDate != null) 'end_date': endDate,
        if (tipe != null) 'tipe': tipe,
        if (categoryId != null) 'category_id': categoryId,
        if (status != null) 'status': status else if (!includePending) 'status': 'verified',
      },
    );

    final data = Map<String, dynamic>.from(response.data);
    final pagination = Map<String, dynamic>.from(data['pagination'] ?? {});
    final transactions = (pagination['data'] as List? ?? [])
        .map((e) => TransactionModel.fromJson(Map<String, dynamic>.from(e)))
        .toList();

    return {
      'transactions': transactions,
      'summary': data['summary'],
      'current_page': pagination['current_page'] ?? 1,
      'last_page': pagination['last_page'] ?? 1,
      'total': pagination['total'] ?? transactions.length,
    };
  }

  Future<TransactionModel> store({
    required int categoryId,
    required double jumlah,
    required String tanggalTransaksi,
    String? catatan,
    String? receiptPath,
  }) async {
    final response = await _api.post(
      ApiConstants.transactions,
      body: {
        'category_id': categoryId,
        'jumlah': jumlah,
        'tanggal_transaksi': tanggalTransaksi,
        if (catatan != null && catatan.isNotEmpty) 'catatan': catatan,
        if (receiptPath != null && receiptPath.isNotEmpty) 'receipt_path': receiptPath,
      },
    );

    return TransactionModel.fromJson(Map<String, dynamic>.from(response.data));
  }

  Future<TransactionModel> update(
    int id, {
    required int categoryId,
    required double jumlah,
    required String tanggalTransaksi,
    String? catatan,
    String? receiptPath,
  }) async {
    final response = await _api.put(
      ApiConstants.transactionById(id),
      body: {
        'category_id': categoryId,
        'jumlah': jumlah,
        'tanggal_transaksi': tanggalTransaksi,
        if (catatan != null && catatan.isNotEmpty) 'catatan': catatan,
        if (receiptPath != null && receiptPath.isNotEmpty) 'receipt_path': receiptPath,
      },
    );

    return TransactionModel.fromJson(Map<String, dynamic>.from(response.data));
  }

  Future<TransactionModel> updateStatus(
    int id, {
    required String status,
    String? auditNote,
  }) async {
    final response = await _api.patch(
      ApiConstants.transactionStatus(id),
      body: {
        'status': status,
        if (auditNote != null && auditNote.trim().isNotEmpty)
          'audit_note': auditNote.trim(),
      },
    );

    return TransactionModel.fromJson(Map<String, dynamic>.from(response.data));
  }


  Future<Uint8List> getReceiptBytes(int id) async {
    final bytes = await _api.getBytes(ApiConstants.transactionReceipt(id));
    if (bytes.isEmpty) {
      throw Exception('Struk transaksi tidak ditemukan atau file kosong.');
    }
    return bytes;
  }

  Future<void> delete(int id) async {
    await _api.delete(ApiConstants.transactionById(id));
  }

  Future<void> deleteMany(Iterable<int> ids) async {
    for (final id in ids) {
      await delete(id);
    }
  }
}
