import 'transaction_model.dart';

class DashboardModel {
  final DashboardSummaryModel summary;
  final List<TransactionModel> recentTransactions;
  final Map<String, dynamic> raw;

  const DashboardModel({
    required this.summary,
    this.recentTransactions = const [],
    this.raw = const {},
  });

  factory DashboardModel.fromJson(Map<String, dynamic> json) {
    final recentRaw = json['recent_transactions'] ??
        json['transactions'] ??
        json['latest_transactions'] ??
        [];

    return DashboardModel(
      summary: DashboardSummaryModel.fromJson(json),
      recentTransactions: recentRaw is List
          ? recentRaw
              .whereType<Map>()
              .map((e) => TransactionModel.fromJson(Map<String, dynamic>.from(e)))
              .toList()
          : const [],
      raw: json,
    );
  }
}

class DashboardSummaryModel {
  final double saldo;
  final double pemasukan;
  final double pengeluaran;
  final double laba;
  final double pemasukanPercentChange;
  final double pengeluaranPercentChange;
  final double labaPercentChange;

  const DashboardSummaryModel({
    required this.saldo,
    required this.pemasukan,
    required this.pengeluaran,
    required this.laba,
    this.pemasukanPercentChange = 0,
    this.pengeluaranPercentChange = 0,
    this.labaPercentChange = 0,
  });

  factory DashboardSummaryModel.fromJson(Map<String, dynamic> json) {
    final summary = json['summary'] is Map
        ? Map<String, dynamic>.from(json['summary'] as Map)
        : json;

    final pemasukan = _toDouble(summary['pemasukan']);
    final pengeluaran = _toDouble(summary['pengeluaran']);
    final saldo = _toDouble(summary['saldo']);
    final laba = _toDouble(summary['laba'] ?? (pemasukan - pengeluaran));

    return DashboardSummaryModel(
      saldo: saldo,
      pemasukan: pemasukan,
      pengeluaran: pengeluaran,
      laba: laba,
      pemasukanPercentChange: _toDouble(summary['pemasukan_percent_change']),
      pengeluaranPercentChange: _toDouble(summary['pengeluaran_percent_change']),
      labaPercentChange: _toDouble(summary['laba_percent_change']),
    );
  }

  static double _toDouble(dynamic value) {
    if (value == null) return 0;
    if (value is num) return value.toDouble();
    return double.tryParse(value.toString()) ?? 0;
  }
}
