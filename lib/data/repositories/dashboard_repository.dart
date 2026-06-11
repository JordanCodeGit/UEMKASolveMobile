import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/api_constants.dart';
import '../../core/network/api_service.dart';
import '../models/dashboard_model.dart';

final dashboardRepositoryProvider = Provider<DashboardRepository>((ref) {
  return DashboardRepository(ref.read(apiServiceProvider));
});

class DashboardRepository {
  final ApiService _api;

  DashboardRepository(this._api);

  Future<DashboardModel> fetchDashboard({
    String? startDate,
    String? endDate,
    bool allTimeMonthly = false,
    String doughnutMode = 'pengeluaran',
  }) async {
    final params = <String, dynamic>{
      'doughnut_mode': doughnutMode,
      if (allTimeMonthly) ...{
        'mode': 'monthly',
        'all_time': 'true',
      },
      if (startDate != null) 'start_date': startDate,
      if (endDate != null) 'end_date': endDate,
    };

    final response = await _api.get(
      ApiConstants.dashboard,
      params: params,
    );

    return DashboardModel.fromJson(
      Map<String, dynamic>.from(response.data as Map),
    );
  }
}
