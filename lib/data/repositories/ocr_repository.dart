import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/api_constants.dart';
import '../../core/network/api_service.dart';
import '../models/ocr_result_model.dart';

final ocrRepositoryProvider = Provider<OcrRepository>((ref) {
  return OcrRepository(ref.read(apiServiceProvider));
});

class OcrRepository {
  final ApiService _api;

  const OcrRepository(this._api);

  /// Backend aktual:
  /// POST /api/ocr/scan
  /// multipart field: image
  /// max: 4MB
  Future<OcrResult> scan(String imagePath) async {
    final response = await _api.postMultipart(
      ApiConstants.ocrScan,
      filePath: imagePath,
      fileField: 'image',
    );

    return OcrResult.fromJson(Map<String, dynamic>.from(response.data));
  }
}
