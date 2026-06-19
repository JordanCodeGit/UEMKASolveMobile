import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';

import '../../core/constants/api_constants.dart';
import '../../core/network/api_service.dart';

final reportRepositoryProvider = Provider<ReportRepository>((ref) {
  return ReportRepository(ref.read(apiServiceProvider));
});

class ReportRepository {
  final ApiService _api;

  const ReportRepository(this._api);

  Future<String> downloadCashbookPdf({
    required DateTime startDate,
    required DateTime endDate,
  }) async {
    final dateFormatter = DateFormat('yyyy-MM-dd');
    final fileDate = DateFormat('dd-MM-yyyy').format(DateTime.now());

    final baseDir = await getApplicationDocumentsDirectory();
    final reportDir = Directory('${baseDir.path}/reports');

    if (!await reportDir.exists()) {
      await reportDir.create(recursive: true);
    }

    final filePath = await _buildUniqueReportPath(
      reportDir: reportDir,
      baseName: 'Laporan_Keuangan_$fileDate',
    );

    await _api.download(
      ApiConstants.reportDownload,
      savePath: filePath,
      params: {
        'start_date': dateFormatter.format(startDate),
        'end_date': dateFormatter.format(endDate),
      },
    );

    return filePath;
  }

  Future<String> _buildUniqueReportPath({
    required Directory reportDir,
    required String baseName,
  }) async {
    final firstPath = '${reportDir.path}/$baseName.pdf';

    if (!await File(firstPath).exists()) {
      return firstPath;
    }

    var counter = 2;
    while (true) {
      final candidate = '${reportDir.path}/${baseName}_$counter.pdf';
      if (!await File(candidate).exists()) {
        return candidate;
      }
      counter++;
    }
  }
}
