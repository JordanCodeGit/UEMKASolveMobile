import 'dart:math' as math;
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import 'package:uemkasolve_mobile/core/constants/api_constants.dart';
import 'package:uemkasolve_mobile/core/constants/app_colors.dart';
import 'package:uemkasolve_mobile/core/utils/formatters.dart';
import 'package:uemkasolve_mobile/core/utils/responsive.dart';
import 'package:uemkasolve_mobile/core/widgets/user_menu_chip.dart';
import 'package:uemkasolve_mobile/data/models/dashboard_model.dart';
import 'package:uemkasolve_mobile/data/models/transaction_model.dart';
import 'package:uemkasolve_mobile/data/repositories/dashboard_repository.dart';
import 'package:uemkasolve_mobile/data/repositories/transaction_repository.dart';
import 'package:uemkasolve_mobile/features/auth/controllers/auth_controller.dart';
import 'package:uemkasolve_mobile/features/notifications/controllers/notification_popup_controller.dart';
import 'package:uemkasolve_mobile/features/notifications/widgets/notification_popup.dart';

// Jangan pakai autoDispose agar filter dashboard tetap tersimpan
// ketika user pindah ke page lain lalu kembali ke Dashboard.
final dashboardFilterProvider = StateProvider<_DashboardFilter>((ref) {
  return _DashboardFilter.thisMonth;
});

// Jangan pakai autoDispose agar pilihan Pemasukan/Pengeluaran
// pada Persentase Kas tidak kembali ke default saat pindah page.
final dashboardDoughnutTypeProvider = StateProvider<_DoughnutType>((ref) {
  return _DoughnutType.pengeluaran;
});

final dashboardOverviewProvider = FutureProvider.autoDispose<DashboardModel>((ref) async {
  final filter = ref.watch(dashboardFilterProvider);
  final dashboard = await ref.read(dashboardRepositoryProvider).fetchDashboard(
        startDate: filter.startDate,
        endDate: filter.endDate,
        allTimeMonthly: filter.allTimeMonthly,
      );
  final transactionRepository = ref.read(transactionRepositoryProvider);

  // Saldo di dashboard mengikuti saldo keseluruhan transaksi verified.
  // Pemasukan, pengeluaran, dan laba mengikuti filter periode grafik
  // agar sama seperti web: Bulan Ini = periode bulan ini, Semua = all-time.
  final totalSummaryData = await transactionRepository.getTransactionsPage(
    page: 1,
    perPage: 1,
    status: 'verified',
  );
  final filteredSummaryData = await transactionRepository.getTransactionsPage(
    page: 1,
    perPage: 1,
    status: 'verified',
    startDate: filter.startDate,
    endDate: filter.endDate,
  );

  final totalSummaryMap = _summaryMapFromRaw(totalSummaryData['summary']);
  final filteredSummaryMap = _summaryMapFromRaw(filteredSummaryData['summary']);

  final totalPemasukan = _summaryValue(totalSummaryMap, 'total_pemasukan', 'pemasukan');
  final totalPengeluaran = _summaryValue(totalSummaryMap, 'total_pengeluaran', 'pengeluaran');
  final filteredPemasukan = _summaryValue(filteredSummaryMap, 'total_pemasukan', 'pemasukan');
  final filteredPengeluaran = _summaryValue(filteredSummaryMap, 'total_pengeluaran', 'pengeluaran');

  final saldo = _summaryValue(totalSummaryMap, 'saldo_real', 'saldo').abs() > 0
      ? _summaryValue(totalSummaryMap, 'saldo_real', 'saldo')
      : totalPemasukan - totalPengeluaran;
  final laba = filteredSummaryMap.containsKey('laba')
      ? _safeToDouble(filteredSummaryMap['laba'])
      : filteredPemasukan - filteredPengeluaran;

  return DashboardModel(
    summary: DashboardSummaryModel(
      saldo: saldo,
      pemasukan: filteredPemasukan,
      pengeluaran: filteredPengeluaran,
      laba: laba,
      pemasukanPercentChange: dashboard.summary.pemasukanPercentChange,
      pengeluaranPercentChange: dashboard.summary.pengeluaranPercentChange,
      labaPercentChange: dashboard.summary.labaPercentChange,
    ),
    recentTransactions: dashboard.recentTransactions
        .where(_isVerifiedTransaction)
        .toList(),
    raw: dashboard.raw,
  );
});

// Backward compatibility untuk file lain yang masih memanggil dashboardDataProvider.
// Provider ini mengarah ke data ringkasan dashboard agar CashbookScreen tetap bisa compile.
final dashboardDataProvider = dashboardOverviewProvider;


final dashboardSaldoMetricProvider = FutureProvider.autoDispose<_SummaryMetric>((ref) async {
  final summary = await _fetchVerifiedSummary(ref);
  final pemasukan = _summaryValue(summary, 'total_pemasukan', 'pemasukan');
  final pengeluaran = _summaryValue(summary, 'total_pengeluaran', 'pengeluaran');
  final saldoFromApi = _summaryValue(summary, 'saldo_real', 'saldo');
  final saldo = saldoFromApi.abs() > 0 ? saldoFromApi : pemasukan - pengeluaran;

  return _SummaryMetric(value: saldo);
});

final dashboardPeriodSummaryMetricProvider =
    FutureProvider.autoDispose<_PeriodSummaryMetric>((ref) async {
  final filter = ref.watch(dashboardFilterProvider);
  return _loadPeriodSummaryMetric(ref, filter);
});

final dashboardAllTimeSummaryMetricProvider =
    FutureProvider.autoDispose<_PeriodSummaryMetric>((ref) async {
  return _loadPeriodSummaryMetric(ref, _DashboardFilter.allTime);
});

final dashboardChartProvider = FutureProvider.autoDispose<_ChartData>((ref) async {
  final filter = ref.watch(dashboardFilterProvider);
  final transactions = await ref.read(transactionRepositoryProvider).getTransactions(
        startDate: filter.startDate,
        endDate: filter.endDate,
        status: 'verified',
        page: 1,
        perPage: 1000,
      );

  return _chartDataFromVerifiedTransactions(transactions, filter);
});

final dashboardDoughnutProvider =
    FutureProvider.autoDispose<_DoughnutData>((ref) async {
  final filter = ref.watch(dashboardFilterProvider);
  final doughnutType = ref.watch(dashboardDoughnutTypeProvider);
  final transactions = await ref.read(transactionRepositoryProvider).getTransactions(
        startDate: filter.startDate,
        endDate: filter.endDate,
        status: 'verified',
        page: 1,
        perPage: 1000,
      );

  return _doughnutDataFromVerifiedTransactions(
    transactions,
    tipe: doughnutType.value,
  );
});

final dashboardRecentTransactionsProvider =
    FutureProvider.autoDispose<List<TransactionModel>>((ref) async {
  final filter = ref.watch(dashboardFilterProvider);

  // Histori transaksi mengikuti filter periode grafik. Menggunakan endpoint
  // transaksi yang sudah tersedia agar filter bulan tetap akurat tanpa
  // mengubah Laravel/backend.
  return ref.read(transactionRepositoryProvider).getTransactions(
        startDate: filter.startDate,
        endDate: filter.endDate,
        status: 'verified',
        page: 1,
        perPage: 4,
      );
});

class _DoughnutType {
  final String label;
  final String value;

  const _DoughnutType({
    required this.label,
    required this.value,
  });

  static const pengeluaran = _DoughnutType(
    label: 'Pengeluaran',
    value: 'pengeluaran',
  );

  static const pemasukan = _DoughnutType(
    label: 'Pemasukan',
    value: 'pemasukan',
  );

  static const values = <_DoughnutType>[pengeluaran, pemasukan];
}

class _DashboardFilter {
  final String label;
  final String? startDate;
  final String? endDate;
  final bool allTimeMonthly;

  const _DashboardFilter({
    required this.label,
    this.startDate,
    this.endDate,
    this.allTimeMonthly = false,
  });

  static _DashboardFilter get thisMonth {
    final now = DateTime.now();
    final start = DateTime(now.year, now.month, 1);
    final end = DateTime(now.year, now.month + 1, 0);

    return _DashboardFilter._range('Bulan Ini', start, end);
  }

  static _DashboardFilter previousMonth() {
    final now = DateTime.now();
    final start = DateTime(now.year, now.month - 1, 1);
    final end = DateTime(now.year, now.month, 0);

    return _DashboardFilter._range('Bulan Lalu', start, end);
  }


  static const allTime = _DashboardFilter(
    label: 'Semua',
    allTimeMonthly: true,
  );

  static _DashboardFilter month(DateTime selectedMonth) {
    final start = DateTime(selectedMonth.year, selectedMonth.month, 1);
    final end = DateTime(selectedMonth.year, selectedMonth.month + 1, 0);
    final label = _monthYearLabel(start);

    return _DashboardFilter._range(label, start, end);
  }

  static _DashboardFilter _range(String label, DateTime start, DateTime end) {
    return _DashboardFilter(
      label: label,
      startDate: _dateParam(start),
      endDate: _dateParam(end),
    );
  }

  String get key => '$label|$startDate|$endDate|$allTimeMonthly';
}

String _dateParam(DateTime date) {
  final year = date.year.toString().padLeft(4, '0');
  final month = date.month.toString().padLeft(2, '0');
  final day = date.day.toString().padLeft(2, '0');

  return '$year-$month-$day';
}

const _monthNames = <String>[
  'Januari',
  'Februari',
  'Maret',
  'April',
  'Mei',
  'Juni',
  'Juli',
  'Agustus',
  'September',
  'Oktober',
  'November',
  'Desember',
];

String _monthYearLabel(DateTime date) {
  final monthIndex = date.month.clamp(1, 12) - 1;
  return '${_monthNames[monthIndex]} ${date.year}';
}

void _applyDashboardFilter(WidgetRef ref, _DashboardFilter filter) {
  ref.read(dashboardFilterProvider.notifier).state = filter;

  ref.invalidate(dashboardPeriodSummaryMetricProvider);
  ref.invalidate(dashboardChartProvider);
  ref.invalidate(dashboardDoughnutProvider);
  ref.invalidate(dashboardRecentTransactionsProvider);
}

void invalidateDashboardProviders(WidgetRef ref) {
  ref.invalidate(dashboardOverviewProvider);
  ref.invalidate(dashboardSaldoMetricProvider);
  ref.invalidate(dashboardPeriodSummaryMetricProvider);
  ref.invalidate(dashboardAllTimeSummaryMetricProvider);
  ref.invalidate(dashboardChartProvider);
  ref.invalidate(dashboardDoughnutProvider);
  ref.invalidate(dashboardRecentTransactionsProvider);
}

Map<String, dynamic> _summaryMapFromRaw(dynamic raw) {
  return raw is Map ? Map<String, dynamic>.from(raw) : <String, dynamic>{};
}

double _summaryValue(
  Map<String, dynamic> summary,
  String primaryKey,
  String fallbackKey,
) {
  return _safeToDouble(summary[primaryKey] ?? summary[fallbackKey]);
}


class _SummaryMetric {
  final double value;

  const _SummaryMetric({
    required this.value,
  });
}

class _PeriodSummaryMetric {
  final double pemasukan;
  final double pengeluaran;
  final double laba;
  final double pemasukanPercent;
  final double pengeluaranPercent;
  final double labaPercent;

  const _PeriodSummaryMetric({
    required this.pemasukan,
    required this.pengeluaran,
    required this.laba,
    required this.pemasukanPercent,
    required this.pengeluaranPercent,
    required this.labaPercent,
  });
}

Future<Map<String, dynamic>> _fetchVerifiedSummary(
  Ref ref, {
  String? startDate,
  String? endDate,
}) async {
  final data = await ref.read(transactionRepositoryProvider).getTransactionsPage(
        page: 1,
        perPage: 1,
        status: 'verified',
        startDate: startDate,
        endDate: endDate,
      );

  return _summaryMapFromRaw(data['summary']);
}

Future<_PeriodSummaryMetric> _loadPeriodSummaryMetric(
  Ref ref,
  _DashboardFilter filter,
) async {
  final summary = await _fetchVerifiedSummary(
    ref,
    startDate: filter.startDate,
    endDate: filter.endDate,
  );

  final pemasukan = _summaryValue(summary, 'total_pemasukan', 'pemasukan');
  final pengeluaran = _summaryValue(summary, 'total_pengeluaran', 'pengeluaran');
  final laba = summary.containsKey('laba')
      ? _safeToDouble(summary['laba'])
      : pemasukan - pengeluaran;
  final arusKas = pemasukan + pengeluaran;

  return _PeriodSummaryMetric(
    pemasukan: pemasukan,
    pengeluaran: pengeluaran,
    laba: laba,
    pemasukanPercent: arusKas <= 0 ? 0 : (pemasukan / arusKas) * 100,
    pengeluaranPercent: arusKas <= 0 ? 0 : (pengeluaran / arusKas) * 100,
    labaPercent: pemasukan <= 0 ? 0 : (laba / pemasukan) * 100,
  );
}

double _safeToDouble(dynamic value) {
  if (value == null) return 0;
  if (value is num) return value.toDouble();
  return double.tryParse(value.toString()) ?? 0;
}

bool _isVerifiedTransaction(TransactionModel transaction) {
  return transaction.status.toLowerCase().trim() == 'verified';
}

_ChartData _chartDataFromVerifiedTransactions(
  List<TransactionModel> transactions,
  _DashboardFilter filter,
) {
  final verifiedTransactions = transactions.where(_isVerifiedTransaction).toList();

  if (filter.allTimeMonthly) {
    if (verifiedTransactions.isEmpty) {
      return const _ChartData(labels: [], income: [], expense: []);
    }

    verifiedTransactions.sort((a, b) => a.tanggalTransaksi.compareTo(b.tanggalTransaksi));
    final first = DateTime(
      verifiedTransactions.first.tanggalTransaksi.year,
      verifiedTransactions.first.tanggalTransaksi.month,
      1,
    );
    final last = DateTime(
      verifiedTransactions.last.tanggalTransaksi.year,
      verifiedTransactions.last.tanggalTransaksi.month,
      1,
    );

    final labels = <String>[];
    final income = <double>[];
    final expense = <double>[];

    var cursor = first;
    while (!cursor.isAfter(last)) {
      final monthTransactions = verifiedTransactions.where((transaction) {
        final date = transaction.tanggalTransaksi;
        return date.year == cursor.year && date.month == cursor.month;
      });

      labels.add('${_shortMonthName(cursor.month)} ${cursor.year}');
      income.add(_sumTransactions(monthTransactions, 'pemasukan'));
      expense.add(_sumTransactions(monthTransactions, 'pengeluaran'));
      cursor = DateTime(cursor.year, cursor.month + 1, 1);
    }

    return _ChartData(labels: labels, income: income, expense: expense);
  }

  final start = filter.startDate != null
      ? DateTime.tryParse(filter.startDate!)
      : null;
  final end = filter.endDate != null ? DateTime.tryParse(filter.endDate!) : null;

  if (start == null || end == null) {
    return const _ChartData(labels: [], income: [], expense: []);
  }

  final labels = <String>[];
  final income = <double>[];
  final expense = <double>[];

  var cursor = start;
  while (!cursor.isAfter(end)) {
    final dailyTransactions = verifiedTransactions.where((transaction) {
      final date = transaction.tanggalTransaksi;
      return date.year == cursor.year &&
          date.month == cursor.month &&
          date.day == cursor.day;
    });

    labels.add('${cursor.day.toString().padLeft(2, '0')} ${_shortMonthName(cursor.month)}');
    income.add(_sumTransactions(dailyTransactions, 'pemasukan'));
    expense.add(_sumTransactions(dailyTransactions, 'pengeluaran'));
    cursor = cursor.add(const Duration(days: 1));
  }

  return _ChartData(labels: labels, income: income, expense: expense);
}

_DoughnutData _doughnutDataFromVerifiedTransactions(
  List<TransactionModel> transactions, {
  required String tipe,
}) {
  final grouped = <String, double>{};

  for (final transaction in transactions.where(_isVerifiedTransaction)) {
    if (transaction.tipe.toLowerCase().trim() != tipe) continue;

    final categoryName = transaction.category?.namaKategori.trim();
    final label = categoryName != null && categoryName.isNotEmpty
        ? categoryName
        : 'Tanpa Kategori';
    grouped[label] = (grouped[label] ?? 0) + transaction.jumlah;
  }

  final entries = grouped.entries.where((entry) => entry.value > 0).toList()
    ..sort((a, b) => b.value.compareTo(a.value));

  if (entries.isEmpty) {
    return const _DoughnutData(labels: [], values: []);
  }

  return _DoughnutData(
    labels: entries.take(5).map((entry) => entry.key).toList(),
    values: entries.take(5).map((entry) => entry.value).toList(),
  );
}

double _sumTransactions(Iterable<TransactionModel> transactions, String tipe) {
  return transactions
      .where((transaction) => transaction.tipe.toLowerCase().trim() == tipe)
      .fold<double>(0, (total, transaction) => total + transaction.jumlah);
}

String _shortMonthName(int month) {
  const names = <String>[
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'Mei',
    'Jun',
    'Jul',
    'Agu',
    'Sep',
    'Okt',
    'Nov',
    'Des',
  ];

  return names[month.clamp(1, 12) - 1];
}

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(authControllerProvider).valueOrNull;

    final sessionUserName = session?.user.name.trim();
    final userName = sessionUserName != null && sessionUserName.isNotEmpty
        ? sessionUserName
        : 'Pengguna';

    final role = session?.user.role;
    final isOwner = _isOwnerRole(role);
    final isBendahara = _isBendaharaRole(role);

    final shouldShowBusinessDialog =
        session != null && isOwner && session.user.business == null;

    return Scaffold(
      backgroundColor: const Color(0xFFF4F8FF),
      body: SafeArea(
        child: Stack(
          children: [
            RefreshIndicator(
              onRefresh: () async {
                ref.invalidate(dashboardOverviewProvider);
                ref.invalidate(dashboardSaldoMetricProvider);
                ref.invalidate(dashboardPeriodSummaryMetricProvider);
                ref.invalidate(dashboardAllTimeSummaryMetricProvider);
                ref.invalidate(dashboardRecentTransactionsProvider);

                if (!isBendahara) {
                  ref.invalidate(dashboardChartProvider);
                  ref.invalidate(dashboardDoughnutProvider);
                }

                try {
                  final futures = <Future<dynamic>>[
                    ref.read(dashboardSaldoMetricProvider.future),
                    ref.read(
                      isBendahara
                          ? dashboardAllTimeSummaryMetricProvider.future
                          : dashboardPeriodSummaryMetricProvider.future,
                    ),
                    ref.read(dashboardRecentTransactionsProvider.future),
                  ];

                  if (!isBendahara) {
                    futures.add(ref.read(dashboardChartProvider.future));
                    futures.add(ref.read(dashboardDoughnutProvider.future));
                  }

                  await Future.wait(futures);
                } catch (_) {
                  // Error akan tetap ditampilkan pada section masing-masing.
                }
              },
              child: _DashboardContent(
                userName: userName,
                role: role,
                isOwner: isOwner,
                isBendahara: isBendahara,
              ),
            ),
            if (shouldShowBusinessDialog)
              Positioned.fill(
                child: _SetupBusinessPopup(userName: userName),
              ),
          ],
        ),
      ),
    );
  }

  bool _isOwnerRole(String? role) {
    final normalizedRole = role?.toLowerCase().trim();

    return normalizedRole == 'owner' ||
        normalizedRole == 'admin' ||
        normalizedRole == 'pemilik';
  }

  bool _isBendaharaRole(String? role) {
    return role?.toLowerCase().trim() == 'bendahara';
  }
}

class _SetupBusinessPopup extends ConsumerStatefulWidget {
  final String userName;

  const _SetupBusinessPopup({required this.userName});

  @override
  ConsumerState<_SetupBusinessPopup> createState() => _SetupBusinessPopupState();
}

class _SetupBusinessPopupState extends ConsumerState<_SetupBusinessPopup> {
  final _businessNameController = TextEditingController();
  final _imagePicker = ImagePicker();

  File? _selectedLogoFile;
  String? _selectedLogoName;
  String? _inlineError;
  bool _isSaving = false;

  @override
  void dispose() {
    _businessNameController.dispose();
    super.dispose();
  }

  void _setError(String message) {
    if (!mounted) return;

    setState(() {
      _inlineError = message;
    });
  }

  Future<void> _pickLogo() async {
    try {
      final pickedFile = await _imagePicker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 90,
      );

      if (pickedFile == null) return;

      final file = File(pickedFile.path);
      final fileName = pickedFile.name;
      final fileSize = await file.length();

      final lowerName = fileName.toLowerCase();
      final isValidImage = lowerName.endsWith('.jpg') ||
          lowerName.endsWith('.jpeg') ||
          lowerName.endsWith('.png') ||
          lowerName.endsWith('.webp');

      if (!isValidImage) {
        _setError(
          'Logo usaha hanya mendukung file gambar JPG, JPEG, PNG, atau WEBP.',
        );
        return;
      }

      if (fileSize > 2 * 1024 * 1024) {
        _setError('Ukuran logo usaha maksimal 2 MB.');
        return;
      }

      if (!mounted) return;

      setState(() {
        _selectedLogoFile = file;
        _selectedLogoName = fileName;
        _inlineError = null;
      });
    } catch (e) {
      _setError('Gagal memilih logo: $e');
    }
  }

  Future<void> _saveBusiness() async {
    final namaUsaha = _businessNameController.text.trim();

    if (namaUsaha.isEmpty) {
      _setError('Masukkan nama usaha terlebih dahulu.');
      return;
    }

    if (!mounted) return;

    setState(() {
      _isSaving = true;
      _inlineError = null;
    });

    try {
      await ref.read(authControllerProvider.notifier).setupBusiness(
            namaUsaha: namaUsaha,
            logoFile: _selectedLogoFile,
          );

      final authState = ref.read(authControllerProvider);

      if (!mounted) return;

      if (authState.hasError) {
        setState(() {
          _isSaving = false;
          _inlineError = authState.error.toString();
        });
        return;
      }

      ref.invalidate(dashboardOverviewProvider);
      ref.invalidate(dashboardSaldoMetricProvider);
      ref.invalidate(dashboardPeriodSummaryMetricProvider);
      ref.invalidate(dashboardAllTimeSummaryMetricProvider);
      ref.invalidate(dashboardChartProvider);
      ref.invalidate(dashboardDoughnutProvider);
      ref.invalidate(dashboardRecentTransactionsProvider);

      setState(() {
        _isSaving = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _isSaving = false;
        _inlineError = e.toString();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return PopScope(
      canPop: false,
      child: Material(
        color: Colors.black.withValues(alpha: 0.35),
        child: AnimatedPadding(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOut,
          padding: EdgeInsets.fromLTRB(22, 22, 22, 22 + bottomInset),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 430),
              child: SingleChildScrollView(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(28),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.14),
                        blurRadius: 32,
                        offset: const Offset(0, 18),
                      ),
                    ],
                  ),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(22, 24, 22, 22),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 72,
                          height: 72,
                          decoration: BoxDecoration(
                            gradient: AppColors.primaryGradient,
                            borderRadius: BorderRadius.circular(22),
                            boxShadow: [
                              BoxShadow(
                                color: AppColors.blue.withValues(alpha: 0.24),
                                blurRadius: 18,
                                offset: const Offset(0, 8),
                              ),
                            ],
                          ),
                          child: const Icon(
                            Icons.storefront_rounded,
                            color: Colors.white,
                            size: 38,
                          ),
                        ),
                        const SizedBox(height: 18),
                        const Text(
                          'Selamat Datang!',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: AppColors.darkText,
                            fontSize: 22,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Silakan lengkapi info usaha Anda untuk melanjutkan.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: AppColors.softText,
                            fontSize: 13,
                            height: 1.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 22),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: RichText(
                            text: const TextSpan(
                              text: 'Nama Usaha',
                              style: TextStyle(
                                color: AppColors.darkText,
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                              ),
                              children: [
                                TextSpan(
                                  text: ' *',
                                  style: TextStyle(
                                    color: AppColors.danger,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextField(
                          controller: _businessNameController,
                          enabled: !_isSaving,
                          textInputAction: TextInputAction.done,
                          decoration: InputDecoration(
                            hintText: 'Contoh: Tearoll Season 2',
                            filled: true,
                            fillColor: const Color(0xFFEAF3FF),
                            prefixIcon: const Icon(
                              Icons.business_center_outlined,
                              color: AppColors.blue,
                            ),
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 14,
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(16),
                              borderSide: const BorderSide(
                                color: AppColors.border,
                              ),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(16),
                              borderSide: const BorderSide(
                                color: AppColors.border,
                              ),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(16),
                              borderSide: const BorderSide(
                                color: AppColors.blue,
                                width: 1.5,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 18),
                        const Align(
                          alignment: Alignment.centerLeft,
                          child: Text(
                            'Logo Usaha (Opsional) *max 2MB',
                            style: TextStyle(
                              color: AppColors.darkText,
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        InkWell(
                          onTap: _isSaving ? null : _pickLogo,
                          borderRadius: BorderRadius.circular(16),
                          child: Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 13,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFEAF3FF),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: AppColors.border,
                              ),
                            ),
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.image_outlined,
                                  color: AppColors.blue,
                                  size: 22,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    _selectedLogoName ??
                                        'Pilih file logo usaha',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: _selectedLogoName == null
                                          ? AppColors.softText
                                          : AppColors.darkText,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                const Icon(
                                  Icons.upload_file_rounded,
                                  color: AppColors.softText,
                                  size: 20,
                                ),
                              ],
                            ),
                          ),
                        ),
                        if (_selectedLogoFile != null) ...[
                          const SizedBox(height: 12),
                          Stack(
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(14),
                                child: Image.file(
                                  _selectedLogoFile!,
                                  width: 92,
                                  height: 92,
                                  fit: BoxFit.cover,
                                ),
                              ),
                              Positioned(
                                top: 4,
                                right: 4,
                                child: InkWell(
                                  onTap: _isSaving
                                      ? null
                                      : () {
                                          setState(() {
                                            _selectedLogoFile = null;
                                            _selectedLogoName = null;
                                            _inlineError = null;
                                          });
                                        },
                                  borderRadius: BorderRadius.circular(999),
                                  child: Container(
                                    width: 24,
                                    height: 24,
                                    decoration: BoxDecoration(
                                      color: Colors.black.withValues(alpha: 0.55),
                                      shape: BoxShape.circle,
                                    ),
                                    child: const Icon(
                                      Icons.close_rounded,
                                      color: Colors.white,
                                      size: 16,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                        if (_inlineError != null) ...[
                          const SizedBox(height: 14),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: AppColors.danger.withValues(alpha: 0.10),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: AppColors.danger.withValues(alpha: 0.25),
                              ),
                            ),
                            child: Text(
                              _inlineError!,
                              style: const TextStyle(
                                color: AppColors.danger,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                height: 1.35,
                              ),
                            ),
                          ),
                        ],
                        const SizedBox(height: 22),
                        SizedBox(
                          width: double.infinity,
                          height: 48,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: AppColors.primaryGradient,
                              borderRadius: BorderRadius.circular(999),
                              boxShadow: [
                                BoxShadow(
                                  color: AppColors.blue.withValues(alpha: 0.22),
                                  blurRadius: 14,
                                  offset: const Offset(0, 7),
                                ),
                              ],
                            ),
                            child: ElevatedButton(
                              onPressed: _isSaving ? null : _saveBusiness,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.transparent,
                                foregroundColor: Colors.white,
                                shadowColor: Colors.transparent,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(999),
                                ),
                              ),
                              child: _isSaving
                                  ? const SizedBox(
                                      width: 19,
                                      height: 19,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : const Text(
                                      'Simpan dan Mulai',
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 14,
                                        fontWeight: FontWeight.w900,
                                      ),
                                    ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DashboardContent extends ConsumerWidget {
  final String userName;
  final String? role;
  final bool isOwner;
  final bool isBendahara;

  const _DashboardContent({
    required this.userName,
    required this.role,
    required this.isOwner,
    required this.isBendahara,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final filter = isBendahara ? null : ref.watch(dashboardFilterProvider);
    final doughnutType = isBendahara ? null : ref.watch(dashboardDoughnutTypeProvider);
    final chartState = isBendahara ? null : ref.watch(dashboardChartProvider);
    final doughnutState = isBendahara ? null : ref.watch(dashboardDoughnutProvider);
    final recentTransactionsState = ref.watch(dashboardRecentTransactionsProvider);
    final saldoState = ref.watch(dashboardSaldoMetricProvider);
    final periodSummaryState = ref.watch(
      isBendahara
          ? dashboardAllTimeSummaryMetricProvider
          : dashboardPeriodSummaryMetricProvider,
    );

    return ListView(
      padding: context.pagePadding(top: 12),
      children: [
        _DashboardHeader(
          title: 'Dashboard',
          subtitle: 'Halo, $userName!',
          userName: userName,
          role: role,
        ),
        const SizedBox(height: 24),
        _SummaryGrid(
          cards: [
            _AsyncDashboardSummaryCard(
              state: saldoState,
              title: isOwner ? 'TOTAL SALDO' : 'SALDO',
              icon: Icons.account_balance_wallet_outlined,
              color: AppColors.blue,
              valueOf: (metric) => metric.value,
            ),
            _AsyncPeriodSummaryCard(
              state: periodSummaryState,
              title: 'Pemasukan',
              icon: Icons.arrow_downward_rounded,
              color: AppColors.success,
              valueOf: (summary) => summary.pemasukan,
              percentOf: (summary) => summary.pemasukanPercent,
            ),
            _AsyncPeriodSummaryCard(
              state: periodSummaryState,
              title: 'Pengeluaran',
              icon: Icons.arrow_upward_rounded,
              color: AppColors.danger,
              valueOf: (summary) => summary.pengeluaran,
              percentOf: (summary) => summary.pengeluaranPercent,
            ),
            if (!isBendahara)
              _AsyncPeriodSummaryCard(
                state: periodSummaryState,
                title: 'Laba',
                icon: Icons.trending_up_rounded,
                color: AppColors.teal,
                valueOf: (summary) => summary.laba,
                percentOf: (summary) => summary.labaPercent,
              ),
          ],
        ),
        if (!isBendahara) ...[
          const SizedBox(height: 18),
          _SectionCard(
            title: isOwner ? 'Grafik Cashflow' : 'Grafik Kas',
            trailing: _MonthFilter(
              label: filter!.label,
            onTap: () {
              _showChartPeriodPicker(context, ref, filter);
            },
          ),
          child: chartState!.when(
            skipLoadingOnRefresh: false,
            data: (chart) => chart.hasData
                ? Column(
                    children: [
                      const Align(
                        alignment: Alignment.centerRight,
                        child: Wrap(
                          spacing: 14,
                          runSpacing: 6,
                          children: [
                            _CashflowLegendItem(
                              label: 'Pemasukan',
                              color: AppColors.teal,
                            ),
                            _CashflowLegendItem(
                              label: 'Pengeluaran',
                              color: Color(0xFFFF9B45),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),
                      SizedBox(
                        height: 190,
                        child: CustomPaint(
                          painter: _LineChartPainter(
                            income: chart.income,
                            expense: chart.expense,
                            labels: chart.labels,
                          ),
                          child: const SizedBox.expand(),
                        ),
                      ),
                    ],
                  )
                : const _EmptyState(
                    icon: Icons.show_chart_rounded,
                    message: 'Belum ada data grafik.',
                  ),
            loading: () => const _SectionLoading(height: 190),
            error: (error, _) => _SectionInlineError(
              message: 'Gagal memuat grafik: $error',
            ),
          ),
        ),
        const SizedBox(height: 18),
        _SectionCard(
          title: 'Persentase Kas',
          trailing: _DoughnutTypeDropdown(
            value: doughnutType!,
            onChanged: (value) {
              ref.read(dashboardDoughnutTypeProvider.notifier).state = value;
            },
          ),
          child: doughnutState!.when(
            skipLoadingOnRefresh: false,
            data: (doughnut) => doughnut.hasData
                ? Row(
                    children: [
                      SizedBox(
                        width: 130,
                        height: 130,
                        child: CustomPaint(
                          painter: _DonutChartPainter(values: doughnut.values),
                        ),
                      ),
                      const SizedBox(width: 18),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: doughnut.labels.take(5).map((label) {
                            final index = doughnut.labels.indexOf(label);
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: _LegendItem(
                                label: label,
                                color:
                                    _chartColors[index % _chartColors.length],
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                    ],
                  )
                : const _DoughnutEmptyState(),
            loading: () => const _SectionLoading(height: 130),
            error: (error, _) => _SectionInlineError(
              message: 'Gagal memuat persentase kas: $error',
            ),
          ),
        ),
          const SizedBox(height: 18),
        ],
        const SizedBox(height: 18),
        recentTransactionsState.when(
          skipLoadingOnRefresh: false,
          data: (transactions) => _RecentTransactionsCard(
            title: isOwner ? 'Histori Transaksi Terbaru' : 'Transaksi Terakhir',
            transactions: transactions,
          ),
          loading: () => _SectionCard(
            title: isOwner ? 'Histori Transaksi Terbaru' : 'Transaksi Terakhir',
            child: const _SectionLoading(height: 110),
          ),
          error: (error, _) => _SectionCard(
            title: isOwner ? 'Histori Transaksi Terbaru' : 'Transaksi Terakhir',
            child: _SectionInlineError(
              message: 'Gagal memuat transaksi: $error',
            ),
          ),
        ),
      ],
    );
  }
}

Future<void> _showChartPeriodPicker(
  BuildContext context,
  WidgetRef ref,
  _DashboardFilter currentFilter,
) async {
  final options = <_DashboardFilter>[
    _DashboardFilter.thisMonth,
    _DashboardFilter.previousMonth(),
    _DashboardFilter.allTime,
  ];

  await showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (sheetContext) {
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 16),
          child: Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.08),
                  blurRadius: 18,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(10, 10, 10, 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ...options.map((option) {
                    final selected = option.key == currentFilter.key;

                    return _PeriodPickerOption(
                      label: option.label,
                      selected: selected,
                      onTap: () {
                        _applyDashboardFilter(ref, option);
                        Navigator.of(sheetContext).pop();
                      },
                    );
                  }),
                  const Divider(height: 18, color: AppColors.border),
                  const Padding(
                    padding: EdgeInsets.fromLTRB(12, 4, 12, 8),
                    child: Text(
                      'PILIH BULAN:',
                      style: TextStyle(
                        color: AppColors.softText,
                        fontSize: 11,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.2,
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(8),
                      onTap: () async {
                        Navigator.of(sheetContext).pop();

                        final pickedMonth = await _showMonthPickerSheet(
                          context,
                          currentFilter: currentFilter,
                        );

                        if (pickedMonth == null) return;

                        _applyDashboardFilter(
                          ref,
                          _DashboardFilter.month(pickedMonth),
                        );
                      },
                      child: Container(
                        height: 44,
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                _customMonthLabel(currentFilter),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: AppColors.darkText,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            const Icon(
                              Icons.calendar_today_outlined,
                              size: 17,
                              color: AppColors.darkText,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    },
  );
}

Future<DateTime?> _showMonthPickerSheet(
  BuildContext context, {
  required _DashboardFilter currentFilter,
}) async {
  final now = DateTime.now();
  final initialMonth = _selectedMonthFromFilter(currentFilter) ?? now;
  var selectedYear = initialMonth.year;
  var selectedMonth = initialMonth.month;

  return showModalBottomSheet<DateTime>(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (sheetContext) {
      return StatefulBuilder(
        builder: (context, setState) {
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 0, 18, 16),
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.08),
                      blurRadius: 18,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          _YearNavButton(
                            icon: Icons.chevron_left_rounded,
                            onTap: () {
                              setState(() => selectedYear--);
                            },
                          ),
                          Expanded(
                            child: Center(
                              child: Text(
                                selectedYear.toString(),
                                style: const TextStyle(
                                  color: AppColors.darkText,
                                  fontSize: 16,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                          ),
                          _YearNavButton(
                            icon: Icons.chevron_right_rounded,
                            onTap: () {
                              setState(() => selectedYear++);
                            },
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      GridView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 3,
                          mainAxisExtent: 42,
                          crossAxisSpacing: 8,
                          mainAxisSpacing: 8,
                        ),
                        itemCount: _monthNames.length,
                        itemBuilder: (context, index) {
                          final month = index + 1;
                          final selected = month == selectedMonth;

                          return _MonthPickerCell(
                            label: _monthNames[index],
                            selected: selected,
                            onTap: () {
                              setState(() => selectedMonth = month);
                            },
                          );
                        },
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () {
                                Navigator.of(sheetContext).pop();
                              },
                              style: OutlinedButton.styleFrom(
                                foregroundColor: AppColors.darkText,
                                side: const BorderSide(color: AppColors.border),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                              child: const Text('Batal'),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: ElevatedButton(
                              onPressed: () {
                                Navigator.of(sheetContext).pop(
                                  DateTime(selectedYear, selectedMonth, 1),
                                );
                              },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.blue,
                                foregroundColor: Colors.white,
                                elevation: 0,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                              child: const Text('Terapkan'),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      );
    },
  );
}

DateTime? _selectedMonthFromFilter(_DashboardFilter filter) {
  final startDate = filter.startDate;
  if (startDate == null) return null;

  final parsed = DateTime.tryParse(startDate);
  if (parsed == null) return null;

  return DateTime(parsed.year, parsed.month, 1);
}

String _customMonthLabel(_DashboardFilter filter) {
  const defaultLabels = {'Bulan Ini', 'Bulan Lalu', 'Semua'};

  if (defaultLabels.contains(filter.label)) {
    return '- - - - - - - -  - - - -';
  }

  return filter.label;
}

class _YearNavButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;

  const _YearNavButton({
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0xFFF5F7FA),
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: SizedBox(
          width: 42,
          height: 36,
          child: Icon(icon, size: 22, color: AppColors.darkText),
        ),
      ),
    );
  }
}

class _MonthPickerCell extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _MonthPickerCell({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? const Color(0xFFEAF3FF) : const Color(0xFFF8FAFC),
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: selected ? AppColors.blue : AppColors.border,
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: selected ? AppColors.blue : AppColors.darkText,
              fontSize: 12,
              fontWeight: selected ? FontWeight.w900 : FontWeight.w700,
            ),
          ),
        ),
      ),
    );
  }
}

class _PeriodPickerOption extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _PeriodPickerOption({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Material(
        color: selected ? const Color(0xFFEAF3FF) : Colors.transparent,
        borderRadius: BorderRadius.circular(8),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(8),
          child: Container(
            height: 46,
            alignment: Alignment.centerLeft,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Text(
              label,
              style: TextStyle(
                color: selected ? AppColors.blue : AppColors.darkText,
                fontSize: 14,
                fontWeight: selected ? FontWeight.w900 : FontWeight.w600,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DashboardHeader extends ConsumerWidget {
  final String title;
  final String subtitle;
  final String userName;
  final String? role;

  const _DashboardHeader({
    required this.title,
    required this.subtitle,
    required this.userName,
    required this.role,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final compact = context.isSmallPhone;
    final unreadCount = ref.watch(notificationPopupControllerProvider).valueOrNull?.unreadCount ?? 0;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: AppColors.darkText,
                    fontSize: compact ? 20 : 23,
                    fontWeight: FontWeight.w900,
                    height: 1.05,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  subtitle,
                  maxLines: compact ? 2 : 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: AppColors.softText,
                    fontSize: compact ? 12 : 12.5,
                    fontWeight: FontWeight.w700,
                    height: 1.2,
                  ),
                ),
              ],
            ),
          ),
        ),
        SizedBox(width: compact ? 8 : 10),
        _NotificationButton(
          showDot: unreadCount > 0,
          onTap: () => showNotificationPopup(context, ref),
        ),
        SizedBox(width: compact ? 8 : 10),
        UserMenuChip(
          userName: userName,
          role: role,
          compact: true,
        ),
      ],
    );
  }
}

class _NotificationButton extends StatelessWidget {
  final VoidCallback onTap;
  final bool showDot;

  const _NotificationButton({
    required this.onTap,
    required this.showDot,
  });

  @override
  Widget build(BuildContext context) {
    final size = context.isSmallPhone ? 38.0 : 42.0;

    return Material(
      color: const Color(0xFFEAF3FF),
      shape: const CircleBorder(),
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: SizedBox(
          width: size,
          height: size,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Icon(
                Icons.notifications_none_rounded,
                color: AppColors.blue,
                size: context.isSmallPhone ? 20 : 22,
              ),
              if (showDot)
                Positioned(
                  top: size * 0.24,
                  right: size * 0.26,
                  child: Container(
                    width: 8,
                    height: 8,
                    decoration: const BoxDecoration(
                      color: AppColors.danger,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}


class _AsyncDashboardSummaryCard extends StatelessWidget {
  final AsyncValue<_SummaryMetric> state;
  final String title;
  final IconData icon;
  final Color color;
  final double Function(_SummaryMetric metric) valueOf;

  const _AsyncDashboardSummaryCard({
    required this.state,
    required this.title,
    required this.icon,
    required this.color,
    required this.valueOf,
  });

  @override
  Widget build(BuildContext context) {
    return state.when(
      skipLoadingOnRefresh: false,
      data: (metric) {
        return _DashboardSummaryCard(
          title: title,
          value: AppFormatters.rupiah(valueOf(metric)),
          icon: icon,
          color: color,
        );
      },
      loading: () => _DashboardSummaryCard(
        title: title,
        value: 'Memuat...',
        icon: icon,
        color: color,
      ),
      error: (error, _) => _DashboardSummaryCard(
        title: title,
        value: 'Gagal',
        icon: icon,
        color: color,
      ),
    );
  }
}

class _AsyncPeriodSummaryCard extends StatelessWidget {
  final AsyncValue<_PeriodSummaryMetric> state;
  final String title;
  final IconData icon;
  final Color color;
  final double Function(_PeriodSummaryMetric summary) valueOf;
  final double? Function(_PeriodSummaryMetric summary)? percentOf;

  const _AsyncPeriodSummaryCard({
    required this.state,
    required this.title,
    required this.icon,
    required this.color,
    required this.valueOf,
    this.percentOf,
  });

  @override
  Widget build(BuildContext context) {
    return state.when(
      skipLoadingOnRefresh: false,
      data: (summary) {
        final percent = percentOf?.call(summary);

        return _DashboardSummaryCard(
          title: title,
          value: AppFormatters.rupiah(valueOf(summary)),
          icon: icon,
          color: color,
          percent: percent == null ? null : '${percent.toStringAsFixed(2)}%',
        );
      },
      loading: () => _DashboardSummaryCard(
        title: title,
        value: 'Memuat...',
        icon: icon,
        color: color,
      ),
      error: (error, _) => _DashboardSummaryCard(
        title: title,
        value: 'Gagal',
        icon: icon,
        color: color,
      ),
    );
  }
}

class _SummaryGrid extends StatelessWidget {
  final List<Widget> cards;

  const _SummaryGrid({required this.cards});

  @override
  Widget build(BuildContext context) {
    final cardHeight = context.isSmallPhone ? 108.0 : 96.0;

    return GridView.builder(
      itemCount: cards.length,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: context.isSmallPhone ? 8 : 10,
        mainAxisSpacing: context.isSmallPhone ? 8 : 10,
        mainAxisExtent: cardHeight,
      ),
      itemBuilder: (context, index) => cards[index],
    );
  }
}

class _DashboardSummaryCard extends StatelessWidget {
  final String title;
  final String value;
  final IconData icon;
  final Color color;
  final String? percent;

  const _DashboardSummaryCard({
    required this.title,
    required this.value,
    required this.icon,
    required this.color,
    this.percent,
  });

  @override
  Widget build(BuildContext context) {
    final isMain = title.contains('SALDO');
    final compact = context.isSmallPhone;
    final displayTitle = compact && title == 'TOTAL SALDO' ? 'SALDO' : title;
    final percentText = percent;

    return Container(
      padding: EdgeInsets.all(compact ? 11 : 13),
      decoration: BoxDecoration(
        color: isMain ? AppColors.blue : Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Row(
            children: [
              Icon(
                icon,
                color: isMain ? Colors.white : color,
                size: compact ? 20 : 22,
              ),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  displayTitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: isMain ? Colors.white : AppColors.darkText,
                    fontSize: compact ? 12 : 12.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: compact ? 8 : 7),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: isMain ? Colors.white : AppColors.darkText,
              fontSize: compact ? 17 : 16,
              fontWeight: FontWeight.w900,
              height: 1.05,
            ),
          ),
          if (percentText != null) ...[
            const SizedBox(height: 5),
            Text(
              percentText,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: isMain ? Colors.white : color,
                fontSize: compact ? 10 : 9.5,
                fontWeight: FontWeight.w800,
                height: 1.0,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  final String title;
  final Widget child;
  final Widget? trailing;

  const _SectionCard({
    required this.title,
    required this.child,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final trailingWidget = trailing;

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 16,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              const Icon(Icons.grid_view_rounded, size: 15),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    color: AppColors.darkText,
                  ),
                ),
              ),
              if (trailingWidget != null) trailingWidget,
            ],
          ),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }
}

class _MonthFilter extends StatelessWidget {
  final String label;
  final VoidCallback? onTap;

  const _MonthFilter({
    required this.label,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          height: 31,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: const Color(0xFFF5F7FA),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: AppColors.border),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.calendar_month_outlined, size: 14),
              const SizedBox(width: 5),
              Text(
                label,
                style: const TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(width: 2),
              const Icon(Icons.keyboard_arrow_down_rounded, size: 14),
            ],
          ),
        ),
      ),
    );
  }
}

class _DoughnutTypeDropdown extends StatelessWidget {
  final _DoughnutType value;
  final ValueChanged<_DoughnutType> onChanged;

  const _DoughnutTypeDropdown({
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 31,
      padding: const EdgeInsets.only(left: 10, right: 6),
      decoration: BoxDecoration(
        color: const Color(0xFFF5F7FA),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.border),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<_DoughnutType>(
          value: value,
          isDense: true,
          icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 15),
          borderRadius: BorderRadius.circular(10),
          dropdownColor: Colors.white,
          style: const TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w600,
            color: AppColors.darkText,
          ),
          items: _DoughnutType.values.map((type) {
            return DropdownMenuItem<_DoughnutType>(
              value: type,
              child: Text(type.label),
            );
          }).toList(),
          onChanged: (selected) {
            if (selected == null || selected.value == value.value) return;
            onChanged(selected);
          },
        ),
      ),
    );
  }
}

class _CashflowLegendItem extends StatelessWidget {
  final String label;
  final Color color;

  const _CashflowLegendItem({
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 9,
          height: 9,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: const TextStyle(
            fontSize: 10.5,
            color: AppColors.darkText,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}

class _LegendItem extends StatelessWidget {
  final String label;
  final Color color;

  const _LegendItem({
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 9,
          height: 9,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 7),
        Expanded(
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 11,
              color: AppColors.darkText,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}

class _RecentTransactionsCard extends StatelessWidget {
  final String title;
  final List<TransactionModel> transactions;

  const _RecentTransactionsCard({
    required this.title,
    required this.transactions,
  });

  @override
  Widget build(BuildContext context) {
    return _SectionCard(
      title: title,
      child: transactions.isEmpty
          ? const _EmptyState(
              icon: Icons.receipt_long_outlined,
              message: 'Belum ada transaksi dari database.',
            )
          : Column(
              children: transactions
                  .map(
                    (transaction) => Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: _TransactionItem(transaction: transaction),
                    ),
                  )
                  .toList(),
            ),
    );
  }
}

class _TransactionItem extends StatelessWidget {
  final TransactionModel transaction;

  const _TransactionItem({
    required this.transaction,
  });

  @override
  Widget build(BuildContext context) {
    final isIncome = transaction.isPemasukan;
    final amountColor = isIncome ? AppColors.success : AppColors.danger;
    // Warna ikon mengikuti desain kategori: pemasukan hijau,
    // pengeluaran biru. Warna nominal tetap merah untuk pengeluaran.
    final iconColor = isIncome ? AppColors.success : AppColors.blue;
    final categoryName = transaction.category?.namaKategori ?? 'Tanpa Kategori';
    final note = transaction.catatan;
    final subtitle = note != null && note.isNotEmpty
        ? note
        : AppFormatters.displayDate(transaction.tanggalTransaksi);
    final amountPrefix = isIncome ? '+ ' : '- ';

    return Row(
      children: [
        CircleAvatar(
          radius: 18,
          backgroundColor: iconColor.withValues(alpha: 0.12),
          child: _categoryIconWidget(
            transaction,
            size: 18,
            color: iconColor,
          ),
        ),
        const SizedBox(width: 11),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                categoryName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: AppColors.darkText,
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: AppColors.softText,
                  fontSize: 11,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Text(
          '$amountPrefix${AppFormatters.rupiah(transaction.jumlah)}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: amountColor,
            fontSize: 12,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }
}


Widget _categoryIconWidget(
  TransactionModel transaction, {
  required double size,
  required Color color,
}) {
  final imageUrl = _categoryIconUrl(transaction);
  if (imageUrl != null) {
    return Image.network(
      imageUrl,
      width: size + 6,
      height: size + 6,
      fit: BoxFit.contain,
      errorBuilder: (_, __, ___) => Icon(
        _iconForTransaction(transaction),
        size: size,
        color: color,
      ),
    );
  }

  return Icon(
    _iconForTransaction(transaction),
    size: size,
    color: color,
  );
}

String? _categoryIconUrl(TransactionModel transaction) {
  final category = transaction.category;
  final rawIcon = category?.ikon?.trim();
  if (category == null || rawIcon == null || rawIcon.isEmpty) return null;

  final lower = rawIcon.toLowerCase();
  final isImageIcon = lower.endsWith('.png') ||
      lower.endsWith('.jpg') ||
      lower.endsWith('.jpeg') ||
      lower.endsWith('.webp') ||
      lower.endsWith('.gif');
  if (!isImageIcon) return null;

  if (lower.startsWith('http://') || lower.startsWith('https://')) {
    return rawIcon;
  }

  final appBaseUrl = ApiConstants.baseUrl.replaceFirst(RegExp(r'/api/?$'), '');
  var iconPath = rawIcon.replaceAll('\\', '/').replaceFirst(RegExp(r'^/+'), '');

  if (iconPath.startsWith('icons/')) {
    return '$appBaseUrl/$iconPath';
  }

  if (!iconPath.contains('/')) {
    final folder = category.tipe.trim().isNotEmpty
        ? category.tipe.trim()
        : (transaction.isPemasukan ? 'pemasukan' : 'pengeluaran');
    iconPath = '$folder/$iconPath';
  }

  return '$appBaseUrl/icons/$iconPath';
}

IconData _iconForTransaction(TransactionModel transaction) {
  final name = transaction.category?.namaKategori.toLowerCase() ?? '';
  final icon = transaction.category?.ikon?.toLowerCase() ?? '';

  if (name.contains('sewa') || icon.contains('home') || icon.contains('house')) {
    return Icons.home_work_outlined;
  }
  if (name.contains('gaji') || name.contains('karyawan') || icon.contains('user') || icon.contains('people')) {
    return Icons.groups_outlined;
  }
  if (name.contains('transport') || icon.contains('truck') || icon.contains('car') || icon.contains('transport')) {
    return Icons.local_shipping_outlined;
  }
  if (name.contains('bahan') ||
      name.contains('belanja') ||
      icon.contains('cart') ||
      icon.contains('shopping') ||
      icon.contains('basket') ||
      icon.contains('bag')) {
    return Icons.shopping_cart_outlined;
  }
  if (name.contains('kopi') || icon.contains('coffee') || icon.contains('cafe')) {
    return Icons.local_cafe_outlined;
  }
  if (name.contains('makan') || icon.contains('utensils') || icon.contains('food') || icon.contains('restaurant')) {
    return Icons.restaurant_outlined;
  }
  if (name.contains('jual') || name.contains('pendapatan') || icon.contains('cash') || icon.contains('money') || icon.contains('wallet')) {
    return Icons.point_of_sale_outlined;
  }
  if (icon.contains('tag')) {
    return Icons.sell_outlined;
  }

  return transaction.isPemasukan
      ? Icons.account_balance_wallet_outlined
      : Icons.receipt_long_outlined;
}

class _SectionLoading extends StatelessWidget {
  final double height;

  const _SectionLoading({required this.height});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      child: const Center(
        child: SizedBox(
          width: 22,
          height: 22,
          child: CircularProgressIndicator(strokeWidth: 2.4),
        ),
      ),
    );
  }
}

class _SectionInlineError extends StatelessWidget {
  final String message;

  const _SectionInlineError({required this.message});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.danger.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: AppColors.danger.withValues(alpha: 0.18),
        ),
      ),
      child: Text(
        message,
        style: const TextStyle(
          color: AppColors.danger,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _DoughnutEmptyState extends StatelessWidget {
  const _DoughnutEmptyState();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 130,
      child: Row(
        children: [
          SizedBox(
            width: 130,
            height: 130,
            child: CustomPaint(
              painter: const _EmptyDonutChartPainter(),
            ),
          ),
          const SizedBox(width: 18),
          const Expanded(
            child: Text(
              'Belum ada data',
              style: TextStyle(
                color: AppColors.softText,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  final IconData icon;
  final String message;

  const _EmptyState({
    required this.icon,
    required this.message,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 126,
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 42, color: AppColors.softText),
            const SizedBox(height: 10),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppColors.softText,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LineChartPainter extends CustomPainter {
  final List<double> income;
  final List<double> expense;
  final List<String> labels;

  const _LineChartPainter({
    required this.income,
    required this.expense,
    this.labels = const [],
  });

  static const _expenseColor = Color(0xFFFF9B45);

  @override
  void paint(Canvas canvas, Size size) {
    final maxValue = [...income, ...expense].fold<double>(0, math.max);
    final chartMax = _niceChartMax(maxValue);
    final chartRect = Rect.fromLTWH(
      34,
      6,
      math.max(0.0, size.width - 38),
      math.max(0.0, size.height - 30),
    );

    _drawGridAndAxisLabels(canvas, chartRect, chartMax);

    _drawLine(
      canvas,
      chartRect,
      expense,
      _expenseColor,
      chartMax,
      fillArea: true,
    );
    _drawLine(
      canvas,
      chartRect,
      income,
      AppColors.teal,
      chartMax,
      fillArea: true,
    );

    _drawXAxisLabels(canvas, chartRect, income.length, expense.length);
  }

  void _drawGridAndAxisLabels(Canvas canvas, Rect chartRect, double chartMax) {
    final gridPaint = Paint()
      ..color = const Color(0xFFE8EEF7)
      ..strokeWidth = 1;

    const tickCount = 5;

    for (int i = 0; i <= tickCount; i++) {
      final y = chartRect.bottom - (chartRect.height * i / tickCount);
      canvas.drawLine(
        Offset(chartRect.left, y),
        Offset(chartRect.right, y),
        gridPaint,
      );

      final value = chartMax * i / tickCount;
      _drawAxisText(
        canvas,
        _formatAxisValue(value),
        Offset(0, y),
        alignRight: false,
      );
    }
  }

  void _drawXAxisLabels(
    Canvas canvas,
    Rect chartRect,
    int incomeLength,
    int expenseLength,
  ) {
    final pointCount = math.max(incomeLength, expenseLength);
    if (pointCount <= 0 || labels.isEmpty) return;

    final visibleCount = math.min(pointCount, labels.length);
    final step = math.max(1, (visibleCount / 6).ceil());

    for (int i = 0; i < visibleCount; i++) {
      final isLast = i == visibleCount - 1;
      if (i % step != 0 && !isLast) continue;

      final x = visibleCount == 1
          ? chartRect.center.dx
          : chartRect.left + (chartRect.width / (visibleCount - 1)) * i;

      final label = labels[i].toString();
      _drawAxisText(
        canvas,
        label,
        Offset(x, chartRect.bottom + 8),
        alignCenter: true,
      );
    }
  }

  void _drawAxisText(
    Canvas canvas,
    String text,
    Offset offset, {
    bool alignRight = false,
    bool alignCenter = false,
  }) {
    final textPainter = TextPainter(
      text: TextSpan(
        text: text,
        style: const TextStyle(
          color: Color(0xFF94A3B8),
          fontSize: 9,
          fontWeight: FontWeight.w600,
        ),
      ),
      maxLines: 1,
      textDirection: ui.TextDirection.ltr,
    )..layout(maxWidth: 42);

    double dx = offset.dx;
    double dy = offset.dy - textPainter.height / 2;

    if (alignRight) {
      dx -= textPainter.width;
    }

    if (alignCenter) {
      dx -= textPainter.width / 2;
      dy = offset.dy;
    }

    textPainter.paint(canvas, Offset(dx, dy));
  }

  void _drawLine(
    Canvas canvas,
    Rect chartRect,
    List<double> rawValues,
    Color color,
    double chartMax, {
    bool fillArea = false,
  }) {
    if (rawValues.isEmpty) return;

    final values = _softenPeakValues(rawValues);
    final points = <Offset>[];

    for (int i = 0; i < values.length; i++) {
      final x = values.length == 1
          ? chartRect.center.dx
          : chartRect.left + (chartRect.width / (values.length - 1)) * i;
      final y = chartRect.bottom - ((values[i] / chartMax) * chartRect.height);
      points.add(Offset(x, y));
    }

    final path = _buildSmoothPath(points);

    if (fillArea && rawValues.any((value) => value > 0)) {
      final fillPath = Path.from(path)
        ..lineTo(points.last.dx, chartRect.bottom)
        ..lineTo(points.first.dx, chartRect.bottom)
        ..close();

      final fillPaint = Paint()
        ..color = color.withValues(alpha: 0.16)
        ..style = PaintingStyle.fill;

      canvas.drawPath(fillPath, fillPaint);
    }

    final paint = Paint()
      ..color = color
      ..strokeWidth = 2.6
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    canvas.drawPath(path, paint);
  }

  List<double> _softenPeakValues(List<double> values) {
    if (values.length < 3) return values;

    final softened = List<double>.from(values);

    for (int i = 0; i < values.length; i++) {
      final value = values[i];
      if (value <= 0) continue;

      if (i - 1 >= 0) {
        softened[i - 1] = math.max(softened[i - 1], value * 0.22);
      }

      if (i + 1 < softened.length) {
        softened[i + 1] = math.max(softened[i + 1], value * 0.22);
      }

      if (i - 2 >= 0) {
        softened[i - 2] = math.max(softened[i - 2], value * 0.07);
      }

      if (i + 2 < softened.length) {
        softened[i + 2] = math.max(softened[i + 2], value * 0.07);
      }
    }

    return softened;
  }

  Path _buildSmoothPath(List<Offset> points) {
    final path = Path();

    if (points.isEmpty) return path;

    path.moveTo(points.first.dx, points.first.dy);

    if (points.length == 1) {
      path.addOval(
        Rect.fromCircle(
          center: points.first,
          radius: 1.5,
        ),
      );
      return path;
    }

    for (int i = 0; i < points.length - 1; i++) {
      final current = points[i];
      final next = points[i + 1];
      final middleX = (current.dx + next.dx) / 2;

      path.cubicTo(
        middleX,
        current.dy,
        middleX,
        next.dy,
        next.dx,
        next.dy,
      );
    }

    return path;
  }

  double _niceChartMax(double maxValue) {
    if (maxValue <= 0) return 1000;

    final rawStep = maxValue / 5;
    final exponent = (math.log(rawStep) / math.ln10).floor();
    final magnitude = math.pow(10, exponent).toDouble();
    final fraction = rawStep / magnitude;

    double niceFraction;
    if (fraction <= 1) {
      niceFraction = 1;
    } else if (fraction <= 2) {
      niceFraction = 2;
    } else if (fraction <= 5) {
      niceFraction = 5;
    } else {
      niceFraction = 10;
    }

    return niceFraction * magnitude * 5;
  }

  String _formatAxisValue(double value) {
    if (value <= 0) return '0k';
    if (value >= 1000) return '${(value / 1000).round()}k';
    return value.round().toString();
  }

  @override
  bool shouldRepaint(covariant _LineChartPainter oldDelegate) {
    return oldDelegate.income != income ||
        oldDelegate.expense != expense ||
        oldDelegate.labels != labels;
  }
}

class _EmptyDonutChartPainter extends CustomPainter {
  const _EmptyDonutChartPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final strokeWidth = size.width * 0.18;
    final rect = Offset.zero & size;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.butt
      ..color = const Color(0xFFF3F4F6);

    canvas.drawArc(
      rect.deflate(strokeWidth),
      -math.pi / 2,
      math.pi * 2,
      false,
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant _EmptyDonutChartPainter oldDelegate) => false;
}

class _DonutChartPainter extends CustomPainter {
  final List<double> values;

  const _DonutChartPainter({
    required this.values,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final total = values.fold<double>(0, (sum, value) => sum + value);
    if (total <= 0) return;

    final rect = Offset.zero & size;
    final strokeWidth = size.width * 0.18;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.butt;

    double start = -math.pi / 2;

    for (int i = 0; i < values.length; i++) {
      final sweep = (values[i] / total) * math.pi * 2;
      paint.color = _chartColors[i % _chartColors.length];
      canvas.drawArc(
        rect.deflate(strokeWidth),
        start,
        sweep,
        false,
        paint,
      );
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _DonutChartPainter oldDelegate) {
    return oldDelegate.values != values;
  }
}

class _ChartData {
  final List<String> labels;
  final List<double> income;
  final List<double> expense;

  const _ChartData({
    this.labels = const [],
    required this.income,
    required this.expense,
  });

  bool get hasData {
    return income.any((value) => value > 0) ||
        expense.any((value) => value > 0);
  }
}

class _DoughnutData {
  final List<String> labels;
  final List<double> values;

  const _DoughnutData({
    required this.labels,
    required this.values,
  });

  bool get hasData => values.any((value) => value > 0);
}

const _chartColors = <Color>[
  Color(0xFF3B82F6),
  Color(0xFFF59E0B),
  Color(0xFF10B981),
  Color(0xFFEF4444),
  Color(0xFF8B5CF6),
];
