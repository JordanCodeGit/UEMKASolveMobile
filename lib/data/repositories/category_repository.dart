import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/api_constants.dart';
import '../../core/network/api_service.dart';
import '../models/category_model.dart';

final categoryRepositoryProvider = Provider<CategoryRepository>((ref) {
  return CategoryRepository(ref.read(apiServiceProvider));
});

class CategoryRepository {
  final ApiService _api;

  const CategoryRepository(this._api);

  Future<List<CategoryModel>> getCategories({String? tipe}) async {
    final response = await _api.get(
      ApiConstants.categories,
      params: tipe == null ? null : {'tipe': tipe},
    );

    return (response.data as List)
        .map((e) => CategoryModel.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  Future<CategoryModel> store({
    required String namaKategori,
    required String tipe,
    required String ikon,
  }) async {
    final response = await _api.post(
      ApiConstants.categories,
      body: {
        'nama_kategori': namaKategori,
        'tipe': tipe,
        'ikon': ikon,
      },
    );

    return CategoryModel.fromJson(Map<String, dynamic>.from(response.data));
  }

  Future<CategoryModel> update(
    int id, {
    required String namaKategori,
    required String tipe,
    String? ikon,
  }) async {
    final response = await _api.post(
      ApiConstants.categoryById(id),
      body: {
        'nama_kategori': namaKategori,
        'tipe': tipe,
        if (ikon != null) 'ikon': ikon,
      },
    );

    return CategoryModel.fromJson(Map<String, dynamic>.from(response.data));
  }

  Future<void> delete(int id) async {
    await _api.delete(ApiConstants.categoryById(id));
  }
}
