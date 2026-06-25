import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:open_filex/open_filex.dart';

import 'package:uemkasolve_mobile/core/constants/app_colors.dart';
import 'package:uemkasolve_mobile/core/utils/formatters.dart';
import 'package:uemkasolve_mobile/core/utils/category_icon_mapper.dart';
import 'package:uemkasolve_mobile/core/widgets/app_popup.dart';
import 'package:uemkasolve_mobile/core/widgets/user_menu_chip.dart';
import 'package:uemkasolve_mobile/data/models/category_model.dart';
import 'package:uemkasolve_mobile/data/models/transaction_model.dart';
import 'package:uemkasolve_mobile/data/repositories/category_repository.dart';
import 'package:uemkasolve_mobile/data/repositories/transaction_repository.dart';
import 'package:uemkasolve_mobile/data/repositories/report_repository.dart';
import 'package:uemkasolve_mobile/features/auth/controllers/auth_controller.dart';
import 'package:uemkasolve_mobile/features/dashboard/dashboard_screen.dart';
import 'package:uemkasolve_mobile/features/notifications/controllers/notification_popup_controller.dart';
import 'package:uemkasolve_mobile/features/notifications/widgets/notification_popup.dart';

final cashbookDataProvider = FutureProvider.autoDispose<Map<String, dynamic>>((ref) async {
  final repository = ref.read(transactionRepositoryProvider);

  // Data tabel tetap boleh memuat pending/flagged agar sekretaris bisa audit.
  final pageData = await repository.getTransactionsPage(
    perPage: 100,
    includePending: true,
  );

  // Ringkasan saldo/pemasukan/pengeluaran/laba harus hanya verified.
  // Jadi transaksi pending/flagged belum mengubah saldo sebelum diverifikasi.
  final verifiedSummaryData = await repository.getTransactionsPage(
    page: 1,
    perPage: 1,
    status: 'verified',
  );

  return {
    ...pageData,
    'summary': verifiedSummaryData['summary'],
  };
});

final cashbookSelectedTransactionsProvider = StateProvider.autoDispose<Set<int>>((ref) {
  return <int>{};
});

final cashbookAllSelectedProvider = StateProvider.autoDispose<bool>((ref) {
  return false;
});

final cashbookSearchQueryProvider = StateProvider.autoDispose<String>((ref) {
  return '';
});

final cashbookTypeFilterProvider =
    StateProvider.autoDispose<_CashbookTransactionType>((ref) {
  return _CashbookTransactionType.all;
});

final cashbookMinNominalFilterProvider = StateProvider.autoDispose<double?>((ref) {
  return null;
});

final cashbookMaxNominalFilterProvider = StateProvider.autoDispose<double?>((ref) {
  return null;
});

final cashbookPeriodFilterProvider =
    StateProvider.autoDispose<_CashbookPeriodFilter>((ref) {
  return _CashbookPeriodFilter.all;
});

final cashbookCategoryFilterProvider = StateProvider.autoDispose<int?>((ref) {
  return null;
});

final cashbookCategoriesProvider = FutureProvider.autoDispose<List<CategoryModel>>((ref) async {
  return ref.read(categoryRepositoryProvider).getCategories();
});

class _CashbookTransactionType {
  final String label;
  final String? value;

  const _CashbookTransactionType({
    required this.label,
    required this.value,
  });

  static const all = _CashbookTransactionType(label: 'Semua', value: null);
  static const pemasukan = _CashbookTransactionType(label: 'Pemasukan (+)', value: 'pemasukan');
  static const pengeluaran = _CashbookTransactionType(label: 'Pengeluaran (-)', value: 'pengeluaran');

  static const values = <_CashbookTransactionType>[all, pemasukan, pengeluaran];
}

class _CashbookPeriodFilter {
  final String label;
  final DateTime? start;
  final DateTime? end;

  const _CashbookPeriodFilter({
    required this.label,
    this.start,
    this.end,
  });

  static const all = _CashbookPeriodFilter(label: 'Semua');

  static _CashbookPeriodFilter get thisMonth {
    final now = DateTime.now();
    return _CashbookPeriodFilter._range(
      'Bulan Ini',
      DateTime(now.year, now.month, 1),
      DateTime(now.year, now.month + 1, 0),
    );
  }

  static _CashbookPeriodFilter previousMonth() {
    final now = DateTime.now();
    return _CashbookPeriodFilter._range(
      'Bulan Lalu',
      DateTime(now.year, now.month - 1, 1),
      DateTime(now.year, now.month, 0),
    );
  }

  static _CashbookPeriodFilter month(DateTime month) {
    return _CashbookPeriodFilter._range(
      _cashbookMonthYearLabel(month),
      DateTime(month.year, month.month, 1),
      DateTime(month.year, month.month + 1, 0),
    );
  }

  static _CashbookPeriodFilter _range(String label, DateTime start, DateTime end) {
    return _CashbookPeriodFilter(
      label: label,
      start: DateTime(start.year, start.month, start.day),
      end: DateTime(end.year, end.month, end.day, 23, 59, 59, 999),
    );
  }

  bool get isAll => start == null && end == null;

  bool contains(DateTime value) {
    if (isAll) return true;
    final date = DateTime(value.year, value.month, value.day, 12);
    final min = start == null ? null : DateTime(start!.year, start!.month, start!.day);
    final max = end == null ? null : DateTime(end!.year, end!.month, end!.day, 23, 59, 59, 999);
    if (min != null && date.isBefore(min)) return false;
    if (max != null && date.isAfter(max)) return false;
    return true;
  }

  String get key => '$label|${start?.millisecondsSinceEpoch}|${end?.millisecondsSinceEpoch}';
}


class CashbookScreen extends ConsumerWidget {
  const CashbookScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(authControllerProvider).valueOrNull;
    final state = ref.watch(cashbookDataProvider);

    final userName = session?.user.name.trim().isNotEmpty == true
        ? session!.user.name.trim()
        : 'Pengguna';
    final role = session?.user.role;
    final businessName = session?.user.business?.namaUsaha.trim().isNotEmpty == true
        ? session!.user.business!.namaUsaha.trim()
        : 'Usaha Saya';

    return Scaffold(
      backgroundColor: const Color(0xFFF7FBFF),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () async => ref.invalidate(cashbookDataProvider),
          child: state.when(
            data: (data) {
              final transactions = (data['transactions'] as List<TransactionModel>? ?? []);
              final summary = Map<String, dynamic>.from(data['summary'] as Map? ?? {});
              return _CashbookBody(
                userName: userName,
                role: role,
                businessName: businessName,
                transactions: transactions,
                summary: summary,
              );
            },
            loading: () => ListView(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 118),
              children: [
                _CashbookHeader(userName: userName, role: role),
                const SizedBox(height: 180),
                const Center(child: CircularProgressIndicator()),
              ],
            ),
            error: (error, _) => ListView(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 118),
              children: [
                _CashbookHeader(userName: userName, role: role),
                const SizedBox(height: 16),
                _ErrorCard(message: error.toString()),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CashbookBody extends ConsumerWidget {
  final String userName;
  final String? role;
  final String businessName;
  final List<TransactionModel> transactions;
  final Map<String, dynamic> summary;

  const _CashbookBody({
    required this.userName,
    required this.role,
    required this.businessName,
    required this.transactions,
    required this.summary,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final periodFilter = ref.watch(cashbookPeriodFilterProvider);
    final searchQuery = ref.watch(cashbookSearchQueryProvider).trim();
    final typeFilter = ref.watch(cashbookTypeFilterProvider);
    final categoryFilterId = ref.watch(cashbookCategoryFilterProvider);
    final minNominal = ref.watch(cashbookMinNominalFilterProvider);
    final maxNominal = ref.watch(cashbookMaxNominalFilterProvider);

    final isBendahara = _isBendaharaRole(role);
    final isSekretaris = _isSekretarisRole(role);
    final isOwner = _isOwnerRole(role);
    final canDownloadPdf = isSekretaris;

    final periodVerifiedTransactions = transactions
        .where((transaction) => transaction.status.toLowerCase().trim() == 'verified')
        .where((transaction) => periodFilter.contains(transaction.tanggalTransaksi))
        .toList();

    final rawSaldo = _toDouble(summary['saldo_real']);
    final periodSummary = _summaryFromTransactions(periodVerifiedTransactions);
    final periodSaldo = periodFilter.isAll ? rawSaldo : periodSummary.saldo;

    // Buku Kas adalah daftar transaksi/audit, jadi transaksi yang masih
    // pending atau flagged tetap harus tampil di sini. Yang dibatasi hanya
    // perhitungan keuangan: saldo, pemasukan, pengeluaran, laba, grafik,
    // persentase kas, histori dashboard, dan PDF tetap memakai transaksi
    // verified saja.
    final visibleTransactions = _filterCashbookTransactions(
      transactions,
      periodFilter: periodFilter,
      searchQuery: isSekretaris ? '' : searchQuery,
      typeFilter: isSekretaris ? _CashbookTransactionType.all : typeFilter,
      categoryId: isSekretaris ? categoryFilterId : null,
      minNominal: minNominal,
      maxNominal: maxNominal,
    );
    final visibleVerifiedTransactions = visibleTransactions
        .where((transaction) => transaction.status.toLowerCase().trim() == 'verified')
        .toList();
    final filteredSummary = _summaryFromTransactions(visibleVerifiedTransactions);
    final saldo = filteredSummary.saldo;
    final totalPemasukan = filteredSummary.pemasukan;
    final totalPengeluaran = filteredSummary.pengeluaran;
    final laba = filteredSummary.laba;

    // Untuk sekretaris, filter rentang waktu dipakai untuk daftar transaksi,
    // total di footer, dan laporan. Nilai SALDO utama tetap mengikuti saldo
    // keseluruhan verified agar tidak berubah menjadi negatif hanya karena
    // sedang memfilter satu tanggal/rentang tertentu. Untuk role lain, card
    // saldo tetap mengikuti filter periode, tetapi tidak ikut berubah karena
    // filter jenis/kategori/range nominal.
    final balanceSaldo = isSekretaris ? rawSaldo : periodSaldo;
    final verifiedTransactions = visibleVerifiedTransactions;
    final visibleIds = visibleTransactions
        .map((transaction) => transaction.id)
        .where((id) => id > 0)
        .toSet();
    final selectedIds = ref.watch(cashbookSelectedTransactionsProvider);
    final selectedVisibleIds = selectedIds.intersection(visibleIds);
    final allSelectedRequested = ref.watch(cashbookAllSelectedProvider);
    final isSelectionMode = isBendahara && selectedVisibleIds.isNotEmpty;
    final isAllVisibleSelected = visibleIds.isNotEmpty &&
        selectedVisibleIds.length == visibleIds.length &&
        allSelectedRequested;
    final grouped = _groupTransactions(visibleTransactions);

    if (selectedVisibleIds.length != selectedIds.length) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        ref.read(cashbookSelectedTransactionsProvider.notifier).state = selectedVisibleIds;
        if (selectedVisibleIds.isEmpty) {
          ref.read(cashbookAllSelectedProvider.notifier).state = false;
        }
      });
    }

    void clearSelection() {
      ref.read(cashbookSelectedTransactionsProvider.notifier).state = <int>{};
      ref.read(cashbookAllSelectedProvider.notifier).state = false;
    }

    void toggleSelection(TransactionModel transaction) {
      if (!isBendahara || transaction.id <= 0) return;

      final current = ref.read(cashbookSelectedTransactionsProvider);
      final next = Set<int>.from(current);
      if (next.contains(transaction.id)) {
        next.remove(transaction.id);
      } else {
        next.add(transaction.id);
      }

      ref.read(cashbookSelectedTransactionsProvider.notifier).state = next;
      ref.read(cashbookAllSelectedProvider.notifier).state =
          visibleIds.isNotEmpty && next.intersection(visibleIds).length == visibleIds.length;
    }

    void selectAllTransactions() {
      if (!isBendahara || visibleIds.isEmpty) return;
      ref.read(cashbookSelectedTransactionsProvider.notifier).state = visibleIds;
      ref.read(cashbookAllSelectedProvider.notifier).state = true;
    }

    Future<void> deleteSelectedTransactions() async {
      final idsToDelete = ref
          .read(cashbookSelectedTransactionsProvider)
          .intersection(visibleIds)
          .toList(growable: false);
      if (idsToDelete.isEmpty) return;

      await _showDeleteTransactionsDialog(
        context: context,
        ref: ref,
        transactionIds: idsToDelete,
        isAllSelected: isAllVisibleSelected,
        onDeleted: clearSelection,
      );
    }

    Future<void> pickSekretarisDate({required bool isStart}) async {
      final current = ref.read(cashbookPeriodFilterProvider);
      final picked = await _showCashbookDatePicker(
        context,
        initialDate: isStart
            ? (current.start ?? current.end ?? DateTime.now())
            : (current.end ?? current.start ?? DateTime.now()),
      );
      if (picked == null) return;

      DateTime? nextStart = current.start;
      DateTime? nextEnd = current.end;

      if (isStart) {
        nextStart = DateTime(picked.year, picked.month, picked.day);
        if (nextEnd != null && nextStart.isAfter(nextEnd)) {
          nextEnd = DateTime(picked.year, picked.month, picked.day, 23, 59, 59, 999);
        }
      } else {
        nextEnd = DateTime(picked.year, picked.month, picked.day, 23, 59, 59, 999);
        if (nextStart != null && nextEnd.isBefore(nextStart)) {
          nextStart = DateTime(picked.year, picked.month, picked.day);
        }
      }

      ref.read(cashbookPeriodFilterProvider.notifier).state =
          nextStart == null && nextEnd == null
              ? _CashbookPeriodFilter.all
              : _CashbookPeriodFilter(
                  label: _cashbookDateRangeLabel(nextStart, nextEnd),
                  start: nextStart,
                  end: nextEnd,
                );
      ref.read(cashbookSelectedTransactionsProvider.notifier).state = <int>{};
      ref.read(cashbookAllSelectedProvider.notifier).state = false;
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 118),
      children: [
        _CashbookHeader(userName: userName, role: role),
        const SizedBox(height: 16),
        _BalanceCard(
          saldo: balanceSaldo,
          periodLabel: periodFilter.label,
          showPdfButton: canDownloadPdf,
          showPeriodButton: !isSekretaris,
          onPeriodTap: () => _showCashbookPeriodPicker(context, ref, periodFilter),
          onPdfTap: () async {
            final isReportEmpty = verifiedTransactions.isEmpty &&
                saldo == 0 &&
                totalPemasukan == 0 &&
                totalPengeluaran == 0 &&
                laba == 0;

            if (isReportEmpty) {
              await AppPopup.warning(
                context,
                title: 'Data Masih Kosong',
                message:
                    'Belum ada data transaksi untuk dibuat menjadi laporan PDF.',
              );
              return;
            }

            await _showPdfPreview(
              context: context,
              ref: ref,
              businessName: businessName,
              saldo: saldo,
              totalPemasukan: totalPemasukan,
              totalPengeluaran: totalPengeluaran,
              laba: laba,
              transactions: verifiedTransactions,
            );
          },
        ),
        const SizedBox(height: 14),
        _CashbookSearchToolbar(
          searchQuery: searchQuery,
          showSearchField: !isSekretaris,
          showInlineDateRange: isSekretaris,
          inlineStartLabel: _cashbookShortDateLabel(periodFilter.start),
          inlineEndLabel: _cashbookShortDateLabel(periodFilter.end),
          onInlineStartTap: () => pickSekretarisDate(isStart: true),
          onInlineEndTap: () => pickSekretarisDate(isStart: false),
          showAddButton: isBendahara && !isSelectionMode,
          isFilterActive: isSekretaris
              ? (!periodFilter.isAll || categoryFilterId != null || minNominal != null || maxNominal != null)
              : (typeFilter != _CashbookTransactionType.all || minNominal != null || maxNominal != null),
          onSearchChanged: (value) {
            ref.read(cashbookSearchQueryProvider.notifier).state = value;
          },
          onFilterTap: () => isSekretaris
              ? _showSekretarisCashbookFilterDialog(context, ref)
              : _showCashbookFilterDialog(context, ref),
          onAddTap: () => context.push('/transactions/create'),
        ),
        if (isSelectionMode) ...[
          const SizedBox(height: 12),
          _CashbookDeleteSelectionBar(
            selectedCount: selectedVisibleIds.length,
            isAllSelected: isAllVisibleSelected,
            onSelectAll: selectAllTransactions,
            onClear: clearSelection,
            onDelete: deleteSelectedTransactions,
          ),
        ],
        const SizedBox(height: 16),
        if (visibleTransactions.isEmpty)
          const _EmptyState(
            icon: Icons.receipt_long_outlined,
            message: 'Belum ada transaksi di database.',
          )
        else
          ...grouped.entries.map(
            (entry) => Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: _TransactionDateGroup(
                date: entry.key,
                transactions: entry.value,
                canAudit: isSekretaris,
                canSelect: isBendahara,
                selectedIds: selectedVisibleIds,
                isSelectionMode: isSelectionMode,
                onTransactionTap: isSekretaris
                    ? (transaction) => _showTransactionAuditDialog(
                          context: context,
                          ref: ref,
                          transaction: transaction,
                        )
                    : isBendahara
                        ? (transaction) async {
                            final changed = await context.push<bool>(
                              '/transactions/create',
                              extra: {'transaction': transaction},
                            );
                            if (changed == true) {
                              ref.invalidate(cashbookDataProvider);
                              ref.invalidate(dashboardDataProvider);
                            }
                          }
                        : isOwner
                            ? (transaction) => _showTransactionDetailDialog(
                                  context: context,
                                  transaction: transaction,
                                )
                            : null,
                onTransactionLongPress: isBendahara ? toggleSelection : null,
                onTransactionSelectionTap: isBendahara ? toggleSelection : null,
              ),
            ),
          ),
        _CashbookSummaryFooter(
          totalPemasukan: totalPemasukan,
          totalPengeluaran: totalPengeluaran,
          laba: laba,
        ),
      ],
    );
  }

  Map<DateTime, List<TransactionModel>> _groupTransactions(List<TransactionModel> source) {
    final result = <DateTime, List<TransactionModel>>{};
    for (final transaction in source) {
      final date = DateTime(
        transaction.tanggalTransaksi.year,
        transaction.tanggalTransaksi.month,
        transaction.tanggalTransaksi.day,
      );
      result.putIfAbsent(date, () => []).add(transaction);
    }
    return result;
  }

  bool _isBendaharaRole(String? role) {
    return role?.toLowerCase().trim() == 'bendahara';
  }

  bool _isSekretarisRole(String? role) {
    return role?.toLowerCase().trim() == 'sekretaris';
  }

  bool _isOwnerRole(String? role) {
    final normalized = role?.toLowerCase().trim();
    if (normalized == null || normalized.isEmpty) return true;
    return normalized == 'owner' ||
        normalized == 'admin' ||
        normalized == 'pemilik';
  }

  Future<void> _showTransactionDetailDialog({
    required BuildContext context,
    required TransactionModel transaction,
  }) async {
    await showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (dialogContext) {
        return _TransactionAuditDialog(
          transaction: transaction,
          canEditStatus: false,
          showBendaharaNote: transaction.auditNote?.trim().isNotEmpty == true,
          allowReceiptAction: false,
          onSave: null,
        );
      },
    );
  }

  Future<void> _showTransactionAuditDialog({
    required BuildContext context,
    required WidgetRef ref,
    required TransactionModel transaction,
  }) async {
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return _TransactionAuditDialog(
          transaction: transaction,
          canEditStatus: true,
          showBendaharaNote: true,
          onSave: (status, auditNote) async {
            await ref.read(transactionRepositoryProvider).updateStatus(
                  transaction.id,
                  status: status,
                  auditNote: auditNote,
                );

            ref.invalidate(cashbookDataProvider);
            ref.invalidate(dashboardDataProvider);
          },
        );
      },
    );
  }

  Future<void> _showDeleteTransactionsDialog({
    required BuildContext context,
    required WidgetRef ref,
    required List<int> transactionIds,
    required bool isAllSelected,
    required VoidCallback onDeleted,
  }) async {
    final confirmed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return _DeleteTransactionsConfirmDialog(
          selectedLabel: isAllSelected ? 'semua' : transactionIds.length.toString(),
        );
      },
    );

    if (confirmed != true) return;

    try {
      await ref.read(transactionRepositoryProvider).deleteMany(transactionIds);
      onDeleted();
      ref.invalidate(cashbookDataProvider);
      ref.invalidate(dashboardDataProvider);

      if (!context.mounted) return;
      await AppPopup.success(
        context,
        title: 'Transaksi Dihapus',
        message: isAllSelected
            ? 'Semua transaksi terpilih berhasil dihapus.'
            : '${transactionIds.length} transaksi terpilih berhasil dihapus.',
      );
    } catch (error) {
      if (!context.mounted) return;
      await AppPopup.error(
        context,
        title: 'Gagal Menghapus',
        message: error.toString(),
      );
    }
  }

  Future<void> _showPdfPreview({
    required BuildContext context,
    required WidgetRef ref,
    required String businessName,
    required double saldo,
    required double totalPemasukan,
    required double totalPengeluaran,
    required double laba,
    required List<TransactionModel> transactions,
  }) async {
    final now = DateTime.now();
    final startDate = DateTime(now.year, now.month, 1);
    final endDate = DateTime(now.year, now.month + 1, 0);

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return _PdfPreviewDialog(
          businessName: businessName,
          startDate: startDate,
          endDate: endDate,
          saldo: saldo,
          totalPemasukan: totalPemasukan,
          totalPengeluaran: totalPengeluaran,
          laba: laba,
          transactions: transactions,
          onDownload: () async {
            try {
              final filePath = await ref.read(reportRepositoryProvider).downloadCashbookPdf(
                    startDate: startDate,
                    endDate: endDate,
                  );

              if (!dialogContext.mounted) return;

              Navigator.of(dialogContext).pop();

              await AppPopup.success(
                context,
                title: 'PDF Berhasil Dibuat',
                message: 'Laporan berhasil disimpan. File akan dibuka otomatis.',
              );

              await OpenFilex.open(filePath);
            } catch (e) {
              if (!dialogContext.mounted) return;

              await AppPopup.error(
                dialogContext,
                title: 'Gagal Download PDF',
                message: e.toString().replaceAll('Exception:', '').trim(),
              );
            }
          },
        );
      },
    );
  }
}


class _CashbookSummaryValues {
  final double saldo;
  final double pemasukan;
  final double pengeluaran;
  final double laba;

  const _CashbookSummaryValues({
    required this.saldo,
    required this.pemasukan,
    required this.pengeluaran,
    required this.laba,
  });
}

_CashbookSummaryValues _summaryFromTransactions(List<TransactionModel> transactions) {
  var pemasukan = 0.0;
  var pengeluaran = 0.0;

  for (final transaction in transactions) {
    if (transaction.isPemasukan) {
      pemasukan += transaction.jumlah;
    } else {
      pengeluaran += transaction.jumlah;
    }
  }

  final saldo = pemasukan - pengeluaran;
  final laba = saldo;

  return _CashbookSummaryValues(
    saldo: saldo,
    pemasukan: pemasukan,
    pengeluaran: pengeluaran,
    laba: laba,
  );
}

List<TransactionModel> _filterCashbookTransactions(
  List<TransactionModel> source, {
  required _CashbookPeriodFilter periodFilter,
  required String searchQuery,
  required _CashbookTransactionType typeFilter,
  required int? categoryId,
  required double? minNominal,
  required double? maxNominal,
}) {
  final normalizedQuery = searchQuery.toLowerCase().trim();

  return source.where((transaction) {
    if (!periodFilter.contains(transaction.tanggalTransaksi)) {
      return false;
    }

    if (typeFilter.value == 'pemasukan' && !transaction.isPemasukan) {
      return false;
    }
    if (typeFilter.value == 'pengeluaran' && transaction.isPemasukan) {
      return false;
    }

    if (categoryId != null && transaction.categoryId != categoryId) {
      return false;
    }

    final nominal = transaction.jumlah.abs();
    if (minNominal != null && nominal < minNominal) {
      return false;
    }
    if (maxNominal != null && nominal > maxNominal) {
      return false;
    }

    if (normalizedQuery.isEmpty) {
      return true;
    }

    final category = transaction.category?.namaKategori.toLowerCase() ?? '';
    final note = transaction.catatan?.toLowerCase() ?? '';
    final status = transaction.status.toLowerCase();
    final amount = transaction.jumlah.toStringAsFixed(0);
    final date = _cashbookSearchDate(transaction.tanggalTransaksi).toLowerCase();

    return category.contains(normalizedQuery) ||
        note.contains(normalizedQuery) ||
        status.contains(normalizedQuery) ||
        amount.contains(normalizedQuery) ||
        date.contains(normalizedQuery);
  }).toList();
}

Future<void> _showCashbookFilterDialog(BuildContext context, WidgetRef ref) async {
  var selectedType = ref.read(cashbookTypeFilterProvider);
  final minController = TextEditingController(
    text: ref.read(cashbookMinNominalFilterProvider)?.toStringAsFixed(0) ?? '',
  );
  final maxController = TextEditingController(
    text: ref.read(cashbookMaxNominalFilterProvider)?.toStringAsFixed(0) ?? '',
  );

  double? parseNominal(String value) {
    final cleaned = value.replaceAll('.', '').replaceAll(',', '').trim();
    if (cleaned.isEmpty) return null;
    return double.tryParse(cleaned);
  }

  await showDialog<void>(
    context: context,
    barrierDismissible: true,
    builder: (dialogContext) {
      return StatefulBuilder(
        builder: (context, setState) {
          return Dialog(
            insetPadding: const EdgeInsets.symmetric(horizontal: 24),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 18, 18, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Filter Transaksi',
                          style: TextStyle(
                            color: AppColors.darkText,
                            fontSize: 19,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                      InkWell(
                        onTap: () => Navigator.of(dialogContext).pop(),
                        borderRadius: BorderRadius.circular(99),
                        child: const Padding(
                          padding: EdgeInsets.all(4),
                          child: Icon(Icons.close_rounded, color: AppColors.softText),
                        ),
                      ),
                    ],
                  ),
                  const Divider(height: 24, color: Color(0xFFE9F1FA)),
                  const Text(
                    'Jenis Transaksi',
                    style: TextStyle(
                      color: AppColors.darkText,
                      fontSize: 14,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 10),
                  _CashbookFilterDropdown(
                    value: selectedType,
                    onChanged: (value) {
                      if (value == null) return;
                      setState(() => selectedType = value);
                    },
                  ),
                  const SizedBox(height: 20),
                  const Text(
                    'Rentang Nominal (Rp)',
                    style: TextStyle(
                      color: AppColors.darkText,
                      fontSize: 14,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: _CashbookNominalField(
                          controller: minController,
                          hint: 'Min',
                        ),
                      ),
                      const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 12),
                        child: Text(
                          '–',
                          style: TextStyle(
                            color: AppColors.darkText,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                      Expanded(
                        child: _CashbookNominalField(
                          controller: maxController,
                          hint: 'Max',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 26),
                  Row(
                    children: [
                      Expanded(
                        child: SizedBox(
                          height: 48,
                          child: OutlinedButton(
                            onPressed: () {
                              ref.read(cashbookTypeFilterProvider.notifier).state =
                                  _CashbookTransactionType.all;
                              ref.read(cashbookMinNominalFilterProvider.notifier).state = null;
                              ref.read(cashbookMaxNominalFilterProvider.notifier).state = null;
                              Navigator.of(dialogContext).pop();
                            },
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppColors.blue,
                              side: const BorderSide(color: AppColors.blue),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            child: const Text(
                              'Reset',
                              style: TextStyle(fontWeight: FontWeight.w900),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: SizedBox(
                          height: 48,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: AppColors.primaryGradient,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: ElevatedButton(
                              onPressed: () {
                                ref.read(cashbookTypeFilterProvider.notifier).state = selectedType;
                                ref.read(cashbookMinNominalFilterProvider.notifier).state =
                                    parseNominal(minController.text);
                                ref.read(cashbookMaxNominalFilterProvider.notifier).state =
                                    parseNominal(maxController.text);
                                Navigator.of(dialogContext).pop();
                              },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.transparent,
                                shadowColor: Colors.transparent,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              child: const Text(
                                'Terapkan Filter',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      );
    },
  );

}


Future<void> _showSekretarisCashbookFilterDialog(BuildContext context, WidgetRef ref) async {
  final minController = TextEditingController(
    text: ref.read(cashbookMinNominalFilterProvider)?.toStringAsFixed(0) ?? '',
  );
  final maxController = TextEditingController(
    text: ref.read(cashbookMaxNominalFilterProvider)?.toStringAsFixed(0) ?? '',
  );

  var startDate = ref.read(cashbookPeriodFilterProvider).start;
  var endDate = ref.read(cashbookPeriodFilterProvider).end;
  var selectedCategoryId = ref.read(cashbookCategoryFilterProvider);

  double? parseNominal(String value) {
    final cleaned = value.replaceAll('.', '').replaceAll(',', '').trim();
    if (cleaned.isEmpty) return null;
    return double.tryParse(cleaned);
  }

  List<CategoryModel> categories = const [];
  Object? categoryError;
  try {
    categories = await ref.read(cashbookCategoriesProvider.future);
  } catch (error) {
    categoryError = error;
  }

  if (selectedCategoryId != null && !categories.any((category) => category.id == selectedCategoryId)) {
    selectedCategoryId = null;
  }

  if (!context.mounted) return;

  await showDialog<void>(
    context: context,
    barrierDismissible: true,
    builder: (dialogContext) {
      return StatefulBuilder(
        builder: (context, setState) {
          return Dialog(
            insetPadding: const EdgeInsets.symmetric(horizontal: 18),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 18, 18, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Filter Transaksi',
                          style: TextStyle(
                            color: AppColors.darkText,
                            fontSize: 19,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                      InkWell(
                        onTap: () => Navigator.of(dialogContext).pop(),
                        borderRadius: BorderRadius.circular(99),
                        child: const Padding(
                          padding: EdgeInsets.all(4),
                          child: Icon(Icons.close_rounded, color: AppColors.softText),
                        ),
                      ),
                    ],
                  ),
                  const Divider(height: 24, color: Color(0xFFE9F1FA)),
                  const Text(
                    'Kategori',
                    style: TextStyle(
                      color: AppColors.darkText,
                      fontSize: 14,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 10),
                  if (categoryError != null)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.danger.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Text(
                        'Kategori gagal dimuat. Filter kategori dinonaktifkan sementara.',
                        style: TextStyle(
                          color: AppColors.danger,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    )
                  else
                    _CashbookCategoryFilterDropdown(
                      value: selectedCategoryId,
                      categories: categories,
                      onChanged: (value) => setState(() => selectedCategoryId = value),
                    ),
                  const SizedBox(height: 18),
                  const Text(
                    'Range Nominal (IDR)',
                    style: TextStyle(
                      color: AppColors.darkText,
                      fontSize: 14,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: _CashbookNominalField(
                          controller: minController,
                          hint: 'MIN',
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _CashbookNominalField(
                          controller: maxController,
                          hint: 'Maks',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 26),
                  Row(
                    children: [
                      Expanded(
                        child: SizedBox(
                          height: 48,
                          child: OutlinedButton(
                            onPressed: () {
                              ref.read(cashbookPeriodFilterProvider.notifier).state = _CashbookPeriodFilter.all;
                              ref.read(cashbookCategoryFilterProvider.notifier).state = null;
                              ref.read(cashbookMinNominalFilterProvider.notifier).state = null;
                              ref.read(cashbookMaxNominalFilterProvider.notifier).state = null;
                              ref.read(cashbookSearchQueryProvider.notifier).state = '';
                              Navigator.of(dialogContext).pop();
                            },
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppColors.blue,
                              side: const BorderSide(color: AppColors.blue),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            child: const Text(
                              'Reset',
                              style: TextStyle(fontWeight: FontWeight.w900),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: SizedBox(
                          height: 48,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: AppColors.primaryGradient,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: ElevatedButton.icon(
                              onPressed: () {
                                final normalizedStart = startDate == null
                                    ? null
                                    : DateTime(startDate.year, startDate.month, startDate.day);
                                final normalizedEnd = endDate == null
                                    ? null
                                    : DateTime(endDate.year, endDate.month, endDate.day, 23, 59, 59, 999);

                                ref.read(cashbookPeriodFilterProvider.notifier).state =
                                    normalizedStart == null && normalizedEnd == null
                                        ? _CashbookPeriodFilter.all
                                        : _CashbookPeriodFilter(
                                            label: _cashbookDateRangeLabel(normalizedStart, normalizedEnd),
                                            start: normalizedStart,
                                            end: normalizedEnd,
                                          );
                                ref.read(cashbookCategoryFilterProvider.notifier).state = selectedCategoryId;
                                ref.read(cashbookMinNominalFilterProvider.notifier).state =
                                    parseNominal(minController.text);
                                ref.read(cashbookMaxNominalFilterProvider.notifier).state =
                                    parseNominal(maxController.text);
                                Navigator.of(dialogContext).pop();
                              },
                              icon: const Icon(Icons.filter_alt_rounded, size: 18, color: Colors.white),
                              label: const Text(
                                'Terapkan Filter',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.transparent,
                                shadowColor: Colors.transparent,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      );
    },
  );

}

Future<void> _showCashbookPeriodPicker(
  BuildContext context,
  WidgetRef ref,
  _CashbookPeriodFilter currentFilter,
) async {
  final options = <_CashbookPeriodFilter>[
    _CashbookPeriodFilter.thisMonth,
    _CashbookPeriodFilter.previousMonth(),
    _CashbookPeriodFilter.all,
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
              borderRadius: BorderRadius.circular(16),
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
                    return _CashbookPeriodOption(
                      label: option.label,
                      selected: selected,
                      onTap: () {
                        ref.read(cashbookPeriodFilterProvider.notifier).state = option;
                        ref.read(cashbookSelectedTransactionsProvider.notifier).state = <int>{};
                        ref.read(cashbookAllSelectedProvider.notifier).state = false;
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
                      borderRadius: BorderRadius.circular(10),
                      onTap: () async {
                        Navigator.of(sheetContext).pop();
                        final picked = await _showCashbookMonthPicker(
                          context,
                          currentFilter: currentFilter,
                        );
                        if (picked == null) return;
                        ref.read(cashbookPeriodFilterProvider.notifier).state =
                            _CashbookPeriodFilter.month(picked);
                        ref.read(cashbookSelectedTransactionsProvider.notifier).state = <int>{};
                        ref.read(cashbookAllSelectedProvider.notifier).state = false;
                      },
                      child: Container(
                        height: 44,
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                _cashbookCustomMonthLabel(currentFilter),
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

Future<DateTime?> _showCashbookMonthPicker(
  BuildContext context, {
  required _CashbookPeriodFilter currentFilter,
}) async {
  final now = DateTime.now();
  final initialMonth = currentFilter.start ?? now;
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
                  borderRadius: BorderRadius.circular(16),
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
                          _CashbookYearButton(
                            icon: Icons.chevron_left_rounded,
                            onTap: () => setState(() => selectedYear--),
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
                          _CashbookYearButton(
                            icon: Icons.chevron_right_rounded,
                            onTap: () => setState(() => selectedYear++),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      GridView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 3,
                          mainAxisExtent: 42,
                          crossAxisSpacing: 8,
                          mainAxisSpacing: 8,
                        ),
                        itemCount: _cashbookMonthNames.length,
                        itemBuilder: (context, index) {
                          final month = index + 1;
                          return _CashbookMonthCell(
                            label: _cashbookMonthNames[index],
                            selected: selectedMonth == month,
                            onTap: () => setState(() => selectedMonth = month),
                          );
                        },
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () => Navigator.of(sheetContext).pop(),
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
                                Navigator.of(sheetContext).pop(DateTime(selectedYear, selectedMonth, 1));
                              },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.blue,
                                foregroundColor: Colors.white,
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

const _cashbookMonthNames = <String>[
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

String _cashbookMonthYearLabel(DateTime date) {
  final index = date.month.clamp(1, 12) - 1;
  return '${_cashbookMonthNames[index]} ${date.year}';
}

String _cashbookCustomMonthLabel(_CashbookPeriodFilter filter) {
  if (filter.start == null) return '----------  ----';
  return _cashbookMonthYearLabel(filter.start!);
}

String _cashbookSearchDate(DateTime date) {
  final day = date.day.toString().padLeft(2, '0');
  final month = date.month.toString().padLeft(2, '0');
  return '$day/$month/${date.year} ${_cashbookMonthYearLabel(date)}';
}


String _cashbookShortDateLabel(DateTime? date) {
  if (date == null) return '--/--/----';
  final month = date.month.toString().padLeft(2, '0');
  final day = date.day.toString().padLeft(2, '0');
  return '$month/$day/${date.year}';
}

String _cashbookDateRangeLabel(DateTime? start, DateTime? end) {
  if (start == null && end == null) return 'Semua';
  if (start != null && end != null) {
    return '${_cashbookShortDateLabel(start)} - ${_cashbookShortDateLabel(end)}';
  }
  if (start != null) return 'Mulai ${_cashbookShortDateLabel(start)}';
  return 'Sampai ${_cashbookShortDateLabel(end)}';
}

Future<DateTime?> _showCashbookDatePicker(
  BuildContext context, {
  required DateTime initialDate,
}) async {
  var selectedYear = initialDate.year;
  var selectedMonth = initialDate.month;
  var selectedDay = initialDate.day;

  return showModalBottomSheet<DateTime>(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (sheetContext) {
      return StatefulBuilder(
        builder: (context, setState) {
          final daysInMonth = DateTime(selectedYear, selectedMonth + 1, 0).day;
          if (selectedDay > daysInMonth) selectedDay = daysInMonth;

          void shiftMonth(int delta) {
            final shifted = DateTime(selectedYear, selectedMonth + delta, 1);
            setState(() {
              selectedYear = shifted.year;
              selectedMonth = shifted.month;
              final maxDay = DateTime(selectedYear, selectedMonth + 1, 0).day;
              selectedDay = selectedDay.clamp(1, maxDay).toInt();
            });
          }

          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 0, 18, 16),
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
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
                          _CashbookPickerHeaderButton(
                            icon: Icons.chevron_left_rounded,
                            onTap: () => shiftMonth(-1),
                          ),
                          Expanded(
                            child: Center(
                              child: Text(
                                '${_cashbookMonthNames[selectedMonth - 1]} $selectedYear',
                                style: const TextStyle(
                                  color: AppColors.darkText,
                                  fontSize: 16,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                          ),
                          _CashbookPickerHeaderButton(
                            icon: Icons.chevron_right_rounded,
                            onTap: () => shiftMonth(1),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      GridView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 7,
                          mainAxisExtent: 36,
                          crossAxisSpacing: 6,
                          mainAxisSpacing: 6,
                        ),
                        itemCount: daysInMonth,
                        itemBuilder: (context, index) {
                          final day = index + 1;
                          return _CashbookDayCell(
                            label: day.toString(),
                            selected: selectedDay == day,
                            onTap: () => setState(() => selectedDay = day),
                          );
                        },
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () => Navigator.of(sheetContext).pop(),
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
                                  DateTime(selectedYear, selectedMonth, selectedDay),
                                );
                              },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.blue,
                                foregroundColor: Colors.white,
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

class _CashbookCategoryFilterDropdown extends StatelessWidget {
  final int? value;
  final List<CategoryModel> categories;
  final ValueChanged<int?> onChanged;

  const _CashbookCategoryFilterDropdown({
    required this.value,
    required this.categories,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final safeValue = value != null && categories.any((category) => category.id == value)
        ? value!
        : -1;

    return Container(
      height: 56,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FBFF),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFE4EFFD)),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<int>(
          value: safeValue,
          isExpanded: true,
          borderRadius: BorderRadius.circular(12),
          dropdownColor: Colors.white,
          icon: const Icon(Icons.keyboard_arrow_down_rounded, color: AppColors.darkText),
          style: const TextStyle(
            color: AppColors.darkText,
            fontSize: 14,
            fontWeight: FontWeight.w700,
          ),
          items: [
            const DropdownMenuItem<int>(
              value: -1,
              child: Text('Semua Kategori'),
            ),
            ...categories.map(
              (category) => DropdownMenuItem<int>(
                value: category.id,
                child: Text(category.namaKategori),
              ),
            ),
          ],
          onChanged: (selected) => onChanged(selected == null || selected == -1 ? null : selected),
        ),
      ),
    );
  }
}

class _CashbookDayCell extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _CashbookDayCell({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? AppColors.blue : const Color(0xFFF4F8FF),
      borderRadius: BorderRadius.circular(9),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(9),
        child: Center(
          child: Text(
            label,
            style: TextStyle(
              color: selected ? Colors.white : AppColors.darkText,
              fontSize: 12,
              fontWeight: FontWeight.w900,
            ),
          ),
        ),
      ),
    );
  }
}

class _CashbookPickerHeaderButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;

  const _CashbookPickerHeaderButton({
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          color: const Color(0xFFF4F8FF),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(icon, color: AppColors.darkText),
      ),
    );
  }
}

class _CashbookFilterDropdown extends StatelessWidget {
  final _CashbookTransactionType value;
  final ValueChanged<_CashbookTransactionType?> onChanged;

  const _CashbookFilterDropdown({
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 56,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FBFF),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFE4EFFD)),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<_CashbookTransactionType>(
          value: value,
          isExpanded: true,
          borderRadius: BorderRadius.circular(12),
          dropdownColor: Colors.white,
          icon: const Icon(Icons.keyboard_arrow_down_rounded, color: AppColors.darkText),
          style: const TextStyle(
            color: AppColors.darkText,
            fontSize: 14,
            fontWeight: FontWeight.w700,
          ),
          items: _CashbookTransactionType.values
              .map(
                (type) => DropdownMenuItem<_CashbookTransactionType>(
                  value: type,
                  child: Text(type.label),
                ),
              )
              .toList(),
          onChanged: onChanged,
        ),
      ),
    );
  }
}

class _CashbookNominalField extends StatelessWidget {
  final TextEditingController controller;
  final String hint;

  const _CashbookNominalField({
    required this.controller,
    required this.hint,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 56,
      child: TextField(
        controller: controller,
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        decoration: InputDecoration(
          filled: true,
          fillColor: const Color(0xFFF8FBFF),
          hintText: hint,
          hintStyle: const TextStyle(
            color: AppColors.softText,
            fontWeight: FontWeight.w700,
          ),
          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(color: Color(0xFFE4EFFD)),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(color: AppColors.blue),
          ),
        ),
        style: const TextStyle(
          color: AppColors.darkText,
          fontSize: 14,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _CashbookPeriodOption extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _CashbookPeriodOption({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
        decoration: BoxDecoration(
          color: selected ? AppColors.blue.withValues(alpha: 0.08) : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? AppColors.blue : AppColors.darkText,
            fontSize: 14,
            fontWeight: selected ? FontWeight.w900 : FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

class _CashbookYearButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;

  const _CashbookYearButton({required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          color: const Color(0xFFF3F7FC),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(icon, color: AppColors.darkText),
      ),
    );
  }
}

class _CashbookMonthCell extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _CashbookMonthCell({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? AppColors.blue : const Color(0xFFF3F7FC),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: selected ? Colors.white : AppColors.darkText,
            fontSize: 12,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }
}


class _PdfPreviewDialog extends StatefulWidget {
  final String businessName;
  final DateTime startDate;
  final DateTime endDate;
  final double saldo;
  final double totalPemasukan;
  final double totalPengeluaran;
  final double laba;
  final List<TransactionModel> transactions;
  final Future<void> Function() onDownload;

  const _PdfPreviewDialog({
    required this.businessName,
    required this.startDate,
    required this.endDate,
    required this.saldo,
    required this.totalPemasukan,
    required this.totalPengeluaran,
    required this.laba,
    required this.transactions,
    required this.onDownload,
  });

  @override
  State<_PdfPreviewDialog> createState() => _PdfPreviewDialogState();
}

class _PdfPreviewDialogState extends State<_PdfPreviewDialog> {
  bool _includeSummary = true;
  bool _includeChart = true;
  bool _includeDetails = true;
  bool _isDownloading = false;
  String _percentageType = 'pengeluaran';

  @override
  Widget build(BuildContext context) {
    final period = _formatMonthYear(widget.startDate);
    final previewTransactions = widget.transactions.take(8).toList();

    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.86,
        ),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 14, 10, 8),
              child: Row(
                children: [
                  const Icon(Icons.picture_as_pdf_outlined, size: 20, color: AppColors.darkText),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'Preview Laporan Buku Kas',
                      style: TextStyle(
                        color: AppColors.darkText,
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: _isDownloading ? null : () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              child: Column(
                children: [
                  _PreviewCheckTile(
                    value: _includeSummary,
                    label: 'Sertakan ringkasan keuangan',
                    onChanged: (value) => setState(() => _includeSummary = value ?? true),
                  ),
                  _PreviewCheckTile(
                    value: _includeChart,
                    label: 'Sertakan grafik kas',
                    onChanged: (value) => setState(() => _includeChart = value ?? true),
                  ),
                  _PreviewCheckTile(
                    value: _includeDetails,
                    label: 'Sertakan rincian transaksi',
                    onChanged: (value) => setState(() => _includeDetails = value ?? true),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 18),
                padding: const EdgeInsets.fromLTRB(12, 14, 12, 12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: ListView(
                  children: [
                    Text(
                      'Laporan Buku Kas',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: AppColors.darkText,
                        fontSize: 15,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      widget.businessName,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: AppColors.darkText,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Periode: $period',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: AppColors.softText,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const Divider(height: 24),
                    if (_includeSummary) ...[
                      const _PreviewSectionTitle('Ringkasan Keuangan'),
                      const SizedBox(height: 10),
                      _PreviewSummaryGrid(
                        saldo: widget.saldo,
                        pemasukan: widget.totalPemasukan,
                        pengeluaran: widget.totalPengeluaran,
                        laba: widget.laba,
                      ),
                      const SizedBox(height: 16),
                    ],
                    if (_includeChart) ...[
                      const _PreviewSectionTitle('Grafik Kas'),
                      const SizedBox(height: 10),
                      _PreviewChartCard(
                        transactions: widget.transactions,
                        startDate: widget.startDate,
                        endDate: widget.endDate,
                        pemasukan: widget.totalPemasukan,
                        pengeluaran: widget.totalPengeluaran,
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          const Expanded(child: _PreviewSectionTitle('Persentase Kas')),
                          _PreviewMiniDropdown(
                            value: _percentageType,
                            onChanged: (value) {
                              if (value == null) return;
                              setState(() => _percentageType = value);
                            },
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      _PreviewPercentageCard(
                        transactions: widget.transactions,
                        tipe: _percentageType,
                      ),
                      const SizedBox(height: 16),
                    ],
                    if (_includeDetails) ...[
                      const _PreviewSectionTitle('Rincian Transaksi'),
                      const SizedBox(height: 10),
                      if (previewTransactions.isEmpty)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 18),
                          child: Center(
                            child: Text(
                              'Belum ada transaksi pada periode ini.',
                              style: TextStyle(
                                color: AppColors.softText,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        )
                      else
                        _PreviewTransactionTable(transactions: previewTransactions),
                    ],
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 14, 18, 16),
              child: Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: 46,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: AppColors.primaryGradient,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: ElevatedButton(
                          onPressed: _isDownloading
                              ? null
                              : () async {
                                  setState(() => _isDownloading = true);
                                  await widget.onDownload();
                                  if (mounted) setState(() => _isDownloading = false);
                                },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.transparent,
                            disabledBackgroundColor: Colors.transparent,
                            shadowColor: Colors.transparent,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                          ),
                          child: _isDownloading
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                )
                              : const Text(
                                  'Download sebagai PDF',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w900,
                                    fontSize: 13,
                                  ),
                                ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  SizedBox(
                    height: 46,
                    child: OutlinedButton(
                      onPressed: _isDownloading ? null : () => Navigator.of(context).pop(),
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: Color(0xFFD9E4F2)),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                      child: const Text(
                        'Tutup',
                        style: TextStyle(
                          color: AppColors.darkText,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PreviewCheckTile extends StatelessWidget {
  final bool value;
  final String label;
  final ValueChanged<bool?> onChanged;

  const _PreviewCheckTile({
    required this.value,
    required this.label,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 26,
      child: Row(
        children: [
          Transform.scale(
            scale: 0.82,
            child: Checkbox(
              value: value,
              activeColor: AppColors.blue,
              onChanged: onChanged,
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              visualDensity: VisualDensity.compact,
            ),
          ),
          Expanded(
            child: Text(
              label,
              style: const TextStyle(
                color: AppColors.darkText,
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PreviewSectionTitle extends StatelessWidget {
  final String text;

  const _PreviewSectionTitle(this.text);

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        color: AppColors.darkText,
        fontSize: 13,
        fontWeight: FontWeight.w900,
      ),
    );
  }
}

class _PreviewSummaryGrid extends StatelessWidget {
  final double saldo;
  final double pemasukan;
  final double pengeluaran;
  final double laba;

  const _PreviewSummaryGrid({
    required this.saldo,
    required this.pemasukan,
    required this.pengeluaran,
    required this.laba,
  });

  @override
  Widget build(BuildContext context) {
    final totalCashflow = (pemasukan.abs() + pengeluaran.abs()).abs();

    return GridView(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: 8,
        crossAxisSpacing: 8,
        mainAxisExtent: 82,
      ),
      children: [
        _PreviewSummaryCard(
          title: 'SALDO',
          value: AppFormatters.rupiah(saldo),
          icon: Icons.account_balance_wallet_outlined,
          color: AppColors.blue,
          isMain: true,
        ),
        _PreviewSummaryCard(
          title: 'Pemasukan',
          value: AppFormatters.rupiah(pemasukan),
          icon: Icons.arrow_downward_rounded,
          color: AppColors.success,
          percent: _formatPreviewPercent(pemasukan, totalCashflow),
        ),
        _PreviewSummaryCard(
          title: 'Pengeluaran',
          value: AppFormatters.rupiah(pengeluaran),
          icon: Icons.arrow_upward_rounded,
          color: AppColors.danger,
          percent: _formatPreviewPercent(pengeluaran, totalCashflow),
        ),
        _PreviewSummaryCard(
          title: 'Laba',
          value: AppFormatters.rupiah(laba),
          icon: Icons.trending_up_rounded,
          color: AppColors.teal,
          percent: _formatPreviewPercent(laba, pemasukan == 0 ? totalCashflow : pemasukan.abs()),
        ),
      ],
    );
  }
}

class _PreviewSummaryCard extends StatelessWidget {
  final String title;
  final String value;
  final IconData icon;
  final Color color;
  final String? percent;
  final bool isMain;

  const _PreviewSummaryCard({
    required this.title,
    required this.value,
    required this.icon,
    required this.color,
    this.percent,
    this.isMain = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 9, 10, 9),
      decoration: BoxDecoration(
        color: isMain ? AppColors.blue : Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isMain ? AppColors.blue : const Color(0xFFE7EEF8),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 4),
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
                size: 15,
                color: isMain ? Colors.white : color,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: isMain ? Colors.white : AppColors.darkText,
                    fontSize: 9.5,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 7),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: isMain ? Colors.white : AppColors.darkText,
              fontSize: 12,
              fontWeight: FontWeight.w900,
              height: 1.05,
            ),
          ),
          if (percent != null) ...[
            const SizedBox(height: 4),
            Text(
              percent!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: color,
                fontSize: 8.8,
                fontWeight: FontWeight.w800,
                height: 1,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _PreviewChartCard extends StatelessWidget {
  final List<TransactionModel> transactions;
  final DateTime startDate;
  final DateTime endDate;
  final double pemasukan;
  final double pengeluaran;

  const _PreviewChartCard({
    required this.transactions,
    required this.startDate,
    required this.endDate,
    required this.pemasukan,
    required this.pengeluaran,
  });

  @override
  Widget build(BuildContext context) {
    final chart = _PreviewCashflowData.fromTransactions(
      transactions: transactions,
      startDate: startDate,
      endDate: endDate,
      fallbackPemasukan: pemasukan,
      fallbackPengeluaran: pengeluaran,
    );

    return Container(
      height: 166,
      padding: const EdgeInsets.fromLTRB(10, 10, 10, 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE5EFFD)),
      ),
      child: Column(
        children: [
          const Align(
            alignment: Alignment.centerRight,
            child: Wrap(
              spacing: 12,
              runSpacing: 4,
              children: [
                _PreviewLegend(color: AppColors.teal, text: 'Pemasukan'),
                _PreviewLegend(color: Color(0xFFFF9B45), text: 'Pengeluaran'),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Expanded(
            child: CustomPaint(
              painter: _PreviewLineChartPainter(
                income: chart.income,
                expense: chart.expense,
                labels: chart.labels,
              ),
              child: const SizedBox.expand(),
            ),
          ),
        ],
      ),
    );
  }
}

class _PreviewMiniDropdown extends StatelessWidget {
  final String value;
  final ValueChanged<String?> onChanged;

  const _PreviewMiniDropdown({
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 34,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FBFF),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFE5EFFD)),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: value,
          isDense: true,
          borderRadius: BorderRadius.circular(12),
          dropdownColor: Colors.white,
          icon: const Icon(
            Icons.keyboard_arrow_down_rounded,
            size: 15,
            color: AppColors.darkText,
          ),
          style: const TextStyle(
            color: AppColors.darkText,
            fontSize: 10,
            fontWeight: FontWeight.w700,
          ),
          items: const [
            DropdownMenuItem(value: 'pengeluaran', child: Text('Pengeluaran')),
            DropdownMenuItem(value: 'pemasukan', child: Text('Pemasukan')),
          ],
          onChanged: onChanged,
        ),
      ),
    );
  }
}

class _PreviewPercentageCard extends StatelessWidget {
  final List<TransactionModel> transactions;
  final String tipe;

  const _PreviewPercentageCard({
    required this.transactions,
    required this.tipe,
  });

  @override
  Widget build(BuildContext context) {
    final data = _PreviewPercentageData.fromTransactions(
      transactions,
      isPemasukan: tipe == 'pemasukan',
    );

    return Container(
      constraints: const BoxConstraints(minHeight: 128),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE5EFFD)),
      ),
      child: data.hasData
          ? Row(
              children: [
                SizedBox(
                  width: 92,
                  height: 92,
                  child: CustomPaint(
                    painter: _PreviewDonutPainter(values: data.values),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(math.min(data.labels.length, 4), (index) {
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 7),
                        child: _PreviewLegend(
                          color: _previewChartColors[index % _previewChartColors.length],
                          text: '${data.labels[index]} ${data.percentages[index].toStringAsFixed(1)}%',
                        ),
                      );
                    }),
                  ),
                ),
              ],
            )
          : const Center(
              child: Text(
                'Belum ada data persentase kas.',
                style: TextStyle(
                  color: AppColors.softText,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
    );
  }
}

class _PreviewLegend extends StatelessWidget {
  final Color color;
  final String text;

  const _PreviewLegend({required this.color, required this.text});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Flexible(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: AppColors.darkText,
              fontSize: 9.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }
}

class _PreviewTransactionTable extends StatelessWidget {
  final List<TransactionModel> transactions;

  const _PreviewTransactionTable({required this.transactions});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFE5EFFD)),
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
            decoration: const BoxDecoration(
              color: Color(0xFFF1F7FF),
              borderRadius: BorderRadius.vertical(top: Radius.circular(10)),
            ),
            child: const Row(
              children: [
                Expanded(flex: 4, child: Text('Kategori', style: _tableHeaderStyle)),
                Expanded(flex: 3, child: Text('Tanggal', style: _tableHeaderStyle)),
                Expanded(flex: 3, child: Text('Nominal', textAlign: TextAlign.right, style: _tableHeaderStyle)),
              ],
            ),
          ),
          ...transactions.map((transaction) {
            final amountColor = transaction.isPemasukan ? AppColors.success : AppColors.danger;
            final iconColor = transaction.isPemasukan ? AppColors.blue : const Color(0xFF0EA65B);
            final categoryName = transaction.category?.namaKategori ?? 'Tanpa Kategori';

            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              child: Row(
                children: [
                  Expanded(
                    flex: 4,
                    child: Row(
                      children: [
                        Container(
                          width: 22,
                          height: 22,
                          decoration: BoxDecoration(
                            color: iconColor.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(7),
                          ),
                          child: _categoryIconWidget(
                            transaction,
                            size: 13,
                            color: iconColor,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            categoryName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: AppColors.darkText,
                              fontSize: 9.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    flex: 3,
                    child: Text(
                      _formatShortDate(transaction.tanggalTransaksi),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.softText,
                        fontSize: 9.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Expanded(
                    flex: 3,
                    child: Text(
                      AppFormatters.rupiah(transaction.jumlah),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.right,
                      style: TextStyle(
                        color: amountColor,
                        fontSize: 9.5,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }
}

class _PreviewCashflowData {
  final List<double> income;
  final List<double> expense;
  final List<String> labels;

  const _PreviewCashflowData({
    required this.income,
    required this.expense,
    required this.labels,
  });

  factory _PreviewCashflowData.fromTransactions({
    required List<TransactionModel> transactions,
    required DateTime startDate,
    required DateTime endDate,
    required double fallbackPemasukan,
    required double fallbackPengeluaran,
  }) {
    final totalDays = math.max(1, endDate.difference(startDate).inDays + 1);
    final income = List<double>.filled(totalDays, 0);
    final expense = List<double>.filled(totalDays, 0);

    for (final transaction in transactions) {
      final date = DateTime(
        transaction.tanggalTransaksi.year,
        transaction.tanggalTransaksi.month,
        transaction.tanggalTransaksi.day,
      );

      final normalizedStart = DateTime(startDate.year, startDate.month, startDate.day);
      final normalizedEnd = DateTime(endDate.year, endDate.month, endDate.day);
      if (date.isBefore(normalizedStart) || date.isAfter(normalizedEnd)) continue;

      final index = date.difference(normalizedStart).inDays;
      if (index < 0 || index >= totalDays) continue;

      if (transaction.isPemasukan) {
        income[index] += transaction.jumlah.abs();
      } else {
        expense[index] += transaction.jumlah.abs();
      }
    }

    final hasDailyData = income.any((value) => value > 0) || expense.any((value) => value > 0);
    if (!hasDailyData && (fallbackPemasukan > 0 || fallbackPengeluaran > 0)) {
      final middleIndex = math.min(totalDays - 1, math.max(0, (totalDays / 2).floor()));
      income[middleIndex] = fallbackPemasukan.abs();
      expense[middleIndex] = fallbackPengeluaran.abs();
    }

    return _PreviewCashflowData(
      income: income,
      expense: expense,
      labels: List.generate(totalDays, (index) => '${startDate.add(Duration(days: index)).day}'),
    );
  }
}

class _PreviewPercentageData {
  final List<String> labels;
  final List<double> values;
  final List<double> percentages;

  const _PreviewPercentageData({
    required this.labels,
    required this.values,
    required this.percentages,
  });

  bool get hasData => values.any((value) => value > 0);

  factory _PreviewPercentageData.fromTransactions(
    List<TransactionModel> transactions, {
    required bool isPemasukan,
  }) {
    final grouped = <String, double>{};

    for (final transaction in transactions.where((item) => item.isPemasukan == isPemasukan)) {
      final label = transaction.category?.namaKategori.trim().isNotEmpty == true
          ? transaction.category!.namaKategori.trim()
          : 'Lainnya';
      grouped[label] = (grouped[label] ?? 0) + transaction.jumlah.abs();
    }

    final entries = grouped.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final limited = entries.take(5).toList();
    final total = limited.fold<double>(0, (sum, entry) => sum + entry.value);

    return _PreviewPercentageData(
      labels: limited.map((entry) => entry.key).toList(),
      values: limited.map((entry) => entry.value).toList(),
      percentages: limited.map((entry) {
        if (total <= 0) return 0.0;
        return (entry.value / total) * 100;
      }).toList(),
    );
  }
}

class _PreviewLineChartPainter extends CustomPainter {
  final List<double> income;
  final List<double> expense;
  final List<String> labels;

  const _PreviewLineChartPainter({
    required this.income,
    required this.expense,
    required this.labels,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final allValues = [...income, ...expense];
    final maxValue = allValues.isEmpty ? 0.0 : allValues.reduce(math.max);
    final chartMax = _nicePreviewChartMax(maxValue);

    final leftPadding = 33.0;
    final rightPadding = 4.0;
    final topPadding = 4.0;
    final bottomPadding = 19.0;
    final chartWidth = math.max(1.0, size.width - leftPadding - rightPadding);
    final chartHeight = math.max(1.0, size.height - topPadding - bottomPadding);
    final origin = Offset(leftPadding, topPadding + chartHeight);

    final gridPaint = Paint()
      ..color = const Color(0xFFEFF4FA)
      ..strokeWidth = 1;

    for (var i = 0; i <= 5; i++) {
      final y = topPadding + (chartHeight / 5) * i;
      canvas.drawLine(Offset(leftPadding, y), Offset(size.width - rightPadding, y), gridPaint);

      final axisValue = chartMax - (chartMax / 5) * i;
      _drawText(
        canvas,
        _formatPreviewAxisValue(axisValue),
        Offset(0, y - 6),
        color: AppColors.softText,
        fontSize: 8.5,
        fontWeight: FontWeight.w700,
      );
    }

    final axisPaint = Paint()
      ..color = const Color(0xFFDCE5F0)
      ..strokeWidth = 1;
    canvas.drawLine(origin, Offset(size.width - rightPadding, origin.dy), axisPaint);

    final labelIndexes = _previewLabelIndexes(labels.length);
    for (final index in labelIndexes) {
      if (index < 0 || index >= labels.length) continue;
      final x = labels.length <= 1 ? leftPadding : leftPadding + (chartWidth / (labels.length - 1)) * index;
      _drawText(
        canvas,
        labels[index],
        Offset(x - 4, size.height - 12),
        color: AppColors.softText,
        fontSize: 8.3,
        fontWeight: FontWeight.w700,
      );
    }

    _drawPreviewSeries(
      canvas: canvas,
      values: income,
      chartMax: chartMax,
      leftPadding: leftPadding,
      topPadding: topPadding,
      chartWidth: chartWidth,
      chartHeight: chartHeight,
      color: AppColors.teal,
      fillOpacity: 0.20,
    );

    _drawPreviewSeries(
      canvas: canvas,
      values: expense,
      chartMax: chartMax,
      leftPadding: leftPadding,
      topPadding: topPadding,
      chartWidth: chartWidth,
      chartHeight: chartHeight,
      color: const Color(0xFFFF9B45),
      fillOpacity: 0.16,
    );
  }

  void _drawPreviewSeries({
    required Canvas canvas,
    required List<double> values,
    required double chartMax,
    required double leftPadding,
    required double topPadding,
    required double chartWidth,
    required double chartHeight,
    required Color color,
    required double fillOpacity,
  }) {
    if (values.isEmpty) return;

    final points = <Offset>[];
    for (var i = 0; i < values.length; i++) {
      final x = values.length <= 1 ? leftPadding : leftPadding + (chartWidth / (values.length - 1)) * i;
      final normalized = chartMax <= 0 ? 0.0 : (values[i] / chartMax).clamp(0.0, 1.0);
      final y = topPadding + chartHeight - (normalized * chartHeight);
      points.add(Offset(x, y));
    }

    final path = _smoothPreviewPath(points);
    final linePaint = Paint()
      ..color = color
      ..strokeWidth = 2.2
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final fillPath = Path.from(path)
      ..lineTo(points.last.dx, topPadding + chartHeight)
      ..lineTo(points.first.dx, topPadding + chartHeight)
      ..close();
    final fillPaint = Paint()
      ..color = color.withValues(alpha: fillOpacity)
      ..style = PaintingStyle.fill;

    canvas.drawPath(fillPath, fillPaint);
    canvas.drawPath(path, linePaint);
  }

  Path _smoothPreviewPath(List<Offset> points) {
    final path = Path();
    if (points.isEmpty) return path;
    path.moveTo(points.first.dx, points.first.dy);

    if (points.length == 1) return path;

    for (var i = 0; i < points.length - 1; i++) {
      final current = points[i];
      final next = points[i + 1];
      final control = Offset((current.dx + next.dx) / 2, current.dy);
      final end = Offset((current.dx + next.dx) / 2, next.dy);
      path.quadraticBezierTo(control.dx, control.dy, end.dx, end.dy);
      path.quadraticBezierTo(end.dx, next.dy, next.dx, next.dy);
    }

    return path;
  }

  @override
  bool shouldRepaint(covariant _PreviewLineChartPainter oldDelegate) {
    return oldDelegate.income != income ||
        oldDelegate.expense != expense ||
        oldDelegate.labels != labels;
  }
}

class _PreviewDonutPainter extends CustomPainter {
  final List<double> values;

  const _PreviewDonutPainter({required this.values});

  @override
  void paint(Canvas canvas, Size size) {
    final total = values.fold<double>(0, (sum, value) => sum + value.abs());
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) / 2;
    final strokeWidth = radius * 0.36;
    final rect = Rect.fromCircle(center: center, radius: radius - strokeWidth / 2);

    if (total <= 0) {
      final paint = Paint()
        ..color = const Color(0xFFEAF1FA)
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round;
      canvas.drawArc(rect, -math.pi / 2, math.pi * 2, false, paint);
      return;
    }

    var startAngle = -math.pi / 2;
    for (var i = 0; i < values.length; i++) {
      final sweepAngle = (values[i].abs() / total) * math.pi * 2;
      final paint = Paint()
        ..color = _previewChartColors[i % _previewChartColors.length]
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.butt;
      canvas.drawArc(rect, startAngle, sweepAngle, false, paint);
      startAngle += sweepAngle;
    }
  }

  @override
  bool shouldRepaint(covariant _PreviewDonutPainter oldDelegate) {
    return oldDelegate.values != values;
  }
}

const List<Color> _previewChartColors = [
  Color(0xFF3B82F6), // blue
  Color(0xFFF59E0B), // orange
  Color(0xFF10B981), // green
  Color(0xFFEF4444), // red
  Color(0xFF8B5CF6), // purple
  Color(0xFFEC4899), // pink
  Color(0xFF64748B), // slate
];

const _tableHeaderStyle = TextStyle(
  color: AppColors.softText,
  fontSize: 9.5,
  fontWeight: FontWeight.w900,
);

String _formatPreviewPercent(double value, double total) {
  if (total <= 0) return '0.00%';
  return '${((value.abs() / total.abs()) * 100).clamp(0, 999).toStringAsFixed(2)}%';
}

double _nicePreviewChartMax(double maxValue) {
  if (maxValue <= 0) return 100000;

  final exponent = (math.log(maxValue) / math.ln10).floor();
  final magnitude = math.pow(10, exponent).toDouble();
  final normalized = maxValue / magnitude;

  final niceNormalized = normalized <= 1
      ? 1.0
      : normalized <= 2
          ? 2.0
          : normalized <= 5
              ? 5.0
              : 10.0;

  return niceNormalized * magnitude;
}

String _formatPreviewAxisValue(double value) {
  if (value <= 0) return '0k';
  if (value >= 1000000) {
    final million = value / 1000000;
    return million % 1 == 0 ? '${million.toStringAsFixed(0)}m' : '${million.toStringAsFixed(1)}m';
  }

  return '${(value / 1000).round()}k';
}

List<int> _previewLabelIndexes(int length) {
  if (length <= 1) return [0];
  if (length <= 7) return List.generate(length, (index) => index);

  final indexes = <int>{0, length - 1};
  final step = math.max(1, (length / 5).floor());
  for (var i = 0; i < length; i += step) {
    indexes.add(i);
  }

  return indexes.toList()..sort();
}

void _drawText(
  Canvas canvas,
  String text,
  Offset offset, {
  required Color color,
  required double fontSize,
  required FontWeight fontWeight,
}) {
  final textPainter = TextPainter(
    text: TextSpan(
      text: text,
      style: TextStyle(
        color: color,
        fontSize: fontSize,
        fontWeight: fontWeight,
      ),
    ),
    textDirection: TextDirection.ltr,
  )..layout();

  textPainter.paint(canvas, offset);
}

class _CashbookHeader extends ConsumerWidget {
  final String userName;
  final String? role;

  const _CashbookHeader({
    required this.userName,
    required this.role,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unreadCount = ref.watch(notificationPopupControllerProvider).valueOrNull?.unreadCount ?? 0;

    return Row(
      children: [
        const Expanded(
          child: Text(
            'Buku Kas',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: AppColors.darkText,
              fontSize: 24,
              fontWeight: FontWeight.w900,
              letterSpacing: -0.2,
              height: 1.08,
            ),
          ),
        ),

        const SizedBox(width: 8),

        _IconCircleButton(
          icon: Icons.notifications_none_rounded,
          showDot: unreadCount > 0,
          compact: true,
          onTap: () => showNotificationPopup(context, ref),
        ),

        const SizedBox(width: 8),

        UserMenuChip(
          userName: userName,
          role: role,
          compact: true,
        ),
      ],
    );
  }
}

class _BalanceCard extends StatelessWidget {
  final double saldo;
  final String periodLabel;
  final bool showPdfButton;
  final bool showPeriodButton;
  final VoidCallback onPeriodTap;
  final VoidCallback onPdfTap;

  const _BalanceCard({
    required this.saldo,
    required this.periodLabel,
    required this.showPdfButton,
    required this.showPeriodButton,
    required this.onPeriodTap,
    required this.onPdfTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFDDEBFF), width: 1),
        boxShadow: [
          BoxShadow(
            color: AppColors.blue.withValues(alpha: 0.12),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        children: [
          const Icon(
            Icons.account_balance_wallet_outlined,
            size: 22,
            color: AppColors.darkText,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'SALDO',
                  style: TextStyle(
                    color: AppColors.darkText,
                    fontSize: 14,
                    fontWeight: FontWeight.w900,
                    height: 1,
                    letterSpacing: 0.4,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  AppFormatters.rupiah(saldo),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.darkText,
                    fontSize: 24,
                    fontWeight: FontWeight.w900,
                    height: 1,
                  ),
                ),
              ],
            ),
          ),
          if (showPeriodButton)
            _BalancePeriodButton(
              label: periodLabel,
              onTap: onPeriodTap,
            ),
          if (showPdfButton) ...[
            const SizedBox(width: 10),
            _SmallSquareButton(
              icon: Icons.print_outlined,
              onTap: onPdfTap,
              backgroundColor: AppColors.teal,
              iconColor: Colors.white,
            ),
          ],
        ],
      ),
    );
  }
}


class _BalancePeriodButton extends StatelessWidget {
  final String label;
  final VoidCallback onTap;

  const _BalancePeriodButton({
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final compactLabel = label.length > 10 ? label.substring(0, 10) : label;

    return Material(
      color: const Color(0xFFEAF3FF),
      borderRadius: BorderRadius.circular(13),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(13),
        child: Container(
          height: 48,
          constraints: const BoxConstraints(minWidth: 52, maxWidth: 112),
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                Icons.calendar_month_outlined,
                size: 22,
                color: AppColors.blue,
              ),
              if (label != 'Semua') ...[
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    compactLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.darkText,
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _CashbookSearchToolbar extends StatefulWidget {
  final String searchQuery;
  final bool showSearchField;
  final bool showInlineDateRange;
  final String inlineStartLabel;
  final String inlineEndLabel;
  final VoidCallback? onInlineStartTap;
  final VoidCallback? onInlineEndTap;
  final bool showAddButton;
  final bool isFilterActive;
  final ValueChanged<String> onSearchChanged;
  final VoidCallback onFilterTap;
  final VoidCallback onAddTap;

  const _CashbookSearchToolbar({
    required this.searchQuery,
    required this.showSearchField,
    this.showInlineDateRange = false,
    this.inlineStartLabel = '--/--/----',
    this.inlineEndLabel = '--/--/----',
    this.onInlineStartTap,
    this.onInlineEndTap,
    required this.showAddButton,
    required this.isFilterActive,
    required this.onSearchChanged,
    required this.onFilterTap,
    required this.onAddTap,
  });

  @override
  State<_CashbookSearchToolbar> createState() => _CashbookSearchToolbarState();
}

class _CashbookSearchToolbarState extends State<_CashbookSearchToolbar> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.searchQuery);
  }

  @override
  void didUpdateWidget(covariant _CashbookSearchToolbar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.searchQuery != _controller.text) {
      _controller.value = TextEditingValue(
        text: widget.searchQuery,
        selection: TextSelection.collapsed(offset: widget.searchQuery.length),
      );
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        if (widget.showSearchField) ...[
          Expanded(
            child: Container(
              height: 44,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: const Color(0xFFEAF3FF),
                borderRadius: BorderRadius.circular(13),
              ),
              child: Row(
                children: [
                  const Icon(Icons.search_rounded, color: AppColors.blue, size: 21),
                  const SizedBox(width: 9),
                  Expanded(
                    child: TextField(
                      controller: _controller,
                      onChanged: widget.onSearchChanged,
                      textInputAction: TextInputAction.search,
                      decoration: const InputDecoration(
                        isDense: true,
                        border: InputBorder.none,
                        hintText: 'Cari transaksi...',
                        hintStyle: TextStyle(
                          color: AppColors.softText,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      style: const TextStyle(
                        color: AppColors.darkText,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  if (_controller.text.isNotEmpty)
                    InkWell(
                      onTap: () {
                        _controller.clear();
                        widget.onSearchChanged('');
                        setState(() {});
                      },
                      borderRadius: BorderRadius.circular(99),
                      child: const Padding(
                        padding: EdgeInsets.all(3),
                        child: Icon(Icons.close_rounded, color: AppColors.softText, size: 17),
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 10),
        ] else if (widget.showInlineDateRange) ...[
          Expanded(
            child: Row(
              children: [
                Expanded(
                  child: _CashbookInlineDateButton(
                    label: widget.inlineStartLabel,
                    onTap: widget.onInlineStartTap,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _CashbookInlineDateButton(
                    label: widget.inlineEndLabel,
                    onTap: widget.onInlineEndTap,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
        ] else
          const Spacer(),
        _SmallSquareButton(
          icon: widget.isFilterActive ? Icons.filter_alt_rounded : Icons.filter_alt_outlined,
          onTap: widget.onFilterTap,
          size: 44,
          backgroundColor: widget.isFilterActive ? AppColors.blue : Colors.white,
          iconColor: widget.isFilterActive ? Colors.white : AppColors.darkText,
        ),
        if (widget.showAddButton) ...[
          const SizedBox(width: 10),
          _SmallSquareButton(
            icon: Icons.add_rounded,
            onTap: widget.onAddTap,
            size: 44,
            backgroundColor: AppColors.success,
            iconColor: Colors.white,
          ),
        ],
      ],
    );
  }
}


class _CashbookInlineDateButton extends StatelessWidget {
  final String label;
  final VoidCallback? onTap;

  const _CashbookInlineDateButton({
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0xFFEAF3FF),
      borderRadius: BorderRadius.circular(13),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(13),
        child: Container(
          height: 44,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.darkText,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 4),
              const Icon(
                Icons.calendar_month_outlined,
                color: AppColors.blue,
                size: 18,
              ),
            ],
          ),
        ),
      ),
    );
  }
}


class _CashbookDeleteSelectionBar extends StatelessWidget {
  final int selectedCount;
  final bool isAllSelected;
  final VoidCallback onSelectAll;
  final VoidCallback onClear;
  final VoidCallback onDelete;

  const _CashbookDeleteSelectionBar({
    required this.selectedCount,
    required this.isAllSelected,
    required this.onSelectAll,
    required this.onClear,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final selectedLabel = isAllSelected ? 'semua' : selectedCount.toString();

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.danger.withValues(alpha: 0.18)),
        boxShadow: [
          BoxShadow(
            color: AppColors.danger.withValues(alpha: 0.08),
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Row(
        children: [
          InkWell(
            onTap: onClear,
            borderRadius: BorderRadius.circular(10),
            child: const Padding(
              padding: EdgeInsets.all(6),
              child: Icon(
                Icons.close_rounded,
                color: AppColors.softText,
                size: 20,
              ),
            ),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: Text(
              isAllSelected
                  ? 'Semua transaksi dipilih'
                  : '$selectedCount transaksi dipilih',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: AppColors.darkText,
                fontSize: 12,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
          TextButton(
            onPressed: onSelectAll,
            style: TextButton.styleFrom(
              foregroundColor: AppColors.blue,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              minimumSize: const Size(0, 36),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: const Text(
              'Pilih Semua',
              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w900),
            ),
          ),
          const SizedBox(width: 4),
          Material(
            color: AppColors.danger,
            borderRadius: BorderRadius.circular(12),
            child: InkWell(
              onTap: onDelete,
              borderRadius: BorderRadius.circular(12),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.delete_outline_rounded, color: Colors.white, size: 18),
                    const SizedBox(width: 5),
                    Text(
                      'Hapus ($selectedLabel)',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DeleteTransactionsConfirmDialog extends StatefulWidget {
  final String selectedLabel;

  const _DeleteTransactionsConfirmDialog({required this.selectedLabel});

  @override
  State<_DeleteTransactionsConfirmDialog> createState() => _DeleteTransactionsConfirmDialogState();
}

class _DeleteTransactionsConfirmDialogState extends State<_DeleteTransactionsConfirmDialog> {
  static const int _initialSeconds = 3;
  late int _remainingSeconds;
  Timer? _timer;
  bool _isDeleting = false;

  @override
  void initState() {
    super.initState();
    _remainingSeconds = _initialSeconds;
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return;
      if (_remainingSeconds <= 1) {
        timer.cancel();
        setState(() => _remainingSeconds = 0);
      } else {
        setState(() => _remainingSeconds -= 1);
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final canDelete = _remainingSeconds == 0 && !_isDeleting;
    final buttonText = canDelete
        ? 'Ya, Hapus'
        : 'Ya, Hapus (${_remainingSeconds}s)';

    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 26),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(22, 24, 22, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: AppColors.danger.withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.delete_outline_rounded,
                color: AppColors.danger,
                size: 36,
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Hapus Transaksi',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppColors.darkText,
                fontSize: 19,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              'Yakin ingin menghapus ${widget.selectedLabel} transaksi terpilih?',
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppColors.softText,
                fontSize: 13,
                height: 1.45,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 22),
            Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 46,
                    child: OutlinedButton(
                      onPressed: _isDeleting ? null : () => Navigator.of(context).pop(false),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.darkText,
                        side: const BorderSide(color: Color(0xFFE4EFFD)),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(24),
                        ),
                      ),
                      child: const Text(
                        'Batal',
                        style: TextStyle(fontWeight: FontWeight.w900),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: SizedBox(
                    height: 46,
                    child: ElevatedButton(
                      onPressed: canDelete
                          ? () {
                              setState(() => _isDeleting = true);
                              Navigator.of(context).pop(true);
                            }
                          : null,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.danger,
                        disabledBackgroundColor: AppColors.danger.withValues(alpha: 0.35),
                        foregroundColor: Colors.white,
                        disabledForegroundColor: Colors.white.withValues(alpha: 0.75),
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(24),
                        ),
                      ),
                      child: Text(
                        buttonText,
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontWeight: FontWeight.w900),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _TransactionDateGroup extends StatelessWidget {
  final DateTime date;
  final List<TransactionModel> transactions;
  final bool canAudit;
  final bool canSelect;
  final Set<int> selectedIds;
  final bool isSelectionMode;
  final ValueChanged<TransactionModel>? onTransactionTap;
  final ValueChanged<TransactionModel>? onTransactionLongPress;
  final ValueChanged<TransactionModel>? onTransactionSelectionTap;

  const _TransactionDateGroup({
    required this.date,
    required this.transactions,
    required this.canAudit,
    required this.canSelect,
    required this.selectedIds,
    required this.isSelectionMode,
    required this.onTransactionTap,
    required this.onTransactionLongPress,
    required this.onTransactionSelectionTap,
  });

  @override
  Widget build(BuildContext context) {
    final day = date.day.toString().padLeft(2, '0');
    final weekday = _formatWeekday(date);
    final monthYear = _formatMonthYear(date);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 46,
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 7),
            decoration: BoxDecoration(
              color: const Color(0xFFEAF3FF),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Column(
              children: [
                Text(
                  day,
                  style: const TextStyle(
                    color: AppColors.darkText,
                    fontSize: 15,
                    fontWeight: FontWeight.w900,
                    height: 1,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  weekday,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.softText,
                    fontSize: 9,
                    fontWeight: FontWeight.w700,
                    height: 1,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Container(
            padding: const EdgeInsets.fromLTRB(10, 10, 10, 6),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFE4EFFD)),
              boxShadow: [
                BoxShadow(
                  color: AppColors.blue.withValues(alpha: 0.08),
                  blurRadius: 14,
                  offset: const Offset(0, 5),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  monthYear,
                  style: const TextStyle(
                    color: AppColors.softText,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const Divider(height: 14, color: Color(0xFFEAF1FA)),
                ...transactions.map(
                  (transaction) => _CashbookTransactionTile(
                    transaction: transaction,
                    canAudit: canAudit,
                    canSelect: canSelect,
                    isSelected: selectedIds.contains(transaction.id),
                    isSelectionMode: isSelectionMode,
                    onTap: onTransactionTap == null
                        ? null
                        : () => onTransactionTap!(transaction),
                    onLongPress: onTransactionLongPress == null
                        ? null
                        : () => onTransactionLongPress!(transaction),
                    onSelectionTap: onTransactionSelectionTap == null
                        ? null
                        : () => onTransactionSelectionTap!(transaction),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _CashbookTransactionTile extends StatelessWidget {
  final TransactionModel transaction;
  final bool canAudit;
  final bool canSelect;
  final bool isSelected;
  final bool isSelectionMode;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final VoidCallback? onSelectionTap;

  const _CashbookTransactionTile({
    required this.transaction,
    required this.canAudit,
    required this.canSelect,
    required this.isSelected,
    required this.isSelectionMode,
    required this.onTap,
    required this.onLongPress,
    required this.onSelectionTap,
  });

  @override
  Widget build(BuildContext context) {
    final amountColor = transaction.isPemasukan ? AppColors.success : AppColors.danger;
    final iconColor = transaction.isPemasukan ? AppColors.blue : const Color(0xFF0EA65B);
    final title = transaction.category?.namaKategori ?? 'Tanpa Kategori';
    final subtitle = transaction.catatan?.trim().isNotEmpty == true
        ? transaction.catatan!.trim()
        : _formatTime(transaction.tanggalTransaksi);
    final amountPrefix = transaction.isPemasukan ? '+' : '-';

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: isSelectionMode ? onSelectionTap : onTap,
          onLongPress: canSelect ? onLongPress : null,
          borderRadius: BorderRadius.circular(12),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 4),
            decoration: BoxDecoration(
              color: isSelected ? AppColors.blue.withValues(alpha: 0.08) : Colors.transparent,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: isSelected ? AppColors.blue.withValues(alpha: 0.35) : Colors.transparent,
                width: 1,
              ),
            ),
            child: Row(
              children: [
                if (isSelectionMode) ...[
                  Icon(
                    isSelected
                        ? Icons.check_circle_rounded
                        : Icons.radio_button_unchecked_rounded,
                    color: isSelected ? AppColors.blue : AppColors.softText,
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                ],
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: iconColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: _categoryIconWidget(
                    transaction,
                    size: 18,
                    color: iconColor,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.darkText,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.softText,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _StatusMiniIcon(status: transaction.status),
                        const SizedBox(width: 5),
                        Text(
                          '$amountPrefix${AppFormatters.rupiah(transaction.jumlah)}',
                          style: TextStyle(
                            color: amountColor,
                            fontSize: 11,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ],
                    ),
                    if (canAudit) ...[
                      const SizedBox(height: 4),
                      _StatusPill(status: transaction.status),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _StatusMiniIcon extends StatelessWidget {
  final String status;

  const _StatusMiniIcon({required this.status});

  @override
  Widget build(BuildContext context) {
    final color = _statusColor(status);
    final icon = _statusIcon(status);

    return Icon(icon, size: 13, color: color);
  }
}

class _StatusPill extends StatelessWidget {
  final String status;

  const _StatusPill({required this.status});

  @override
  Widget build(BuildContext context) {
    final color = _statusColor(status);
    final label = _statusLabel(status);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 9,
          fontWeight: FontWeight.w900,
        ),
      ),
    );
  }
}

class _TransactionAuditDialog extends ConsumerStatefulWidget {
  final TransactionModel transaction;
  final Future<void> Function(String status, String? auditNote)? onSave;
  final bool canEditStatus;
  final bool showBendaharaNote;
  final bool allowReceiptAction;

  const _TransactionAuditDialog({
    required this.transaction,
    required this.onSave,
    this.canEditStatus = true,
    this.showBendaharaNote = true,
    this.allowReceiptAction = true,
  });

  @override
  ConsumerState<_TransactionAuditDialog> createState() => _TransactionAuditDialogState();
}

class _TransactionAuditDialogState extends ConsumerState<_TransactionAuditDialog> {
  late String _status;
  late final TextEditingController _bendaharaNoteController;
  bool _isSaving = false;
  bool _isLoadingReceipt = false;

  @override
  void initState() {
    super.initState();
    _status = _normalizeStatus(widget.transaction.status);
    _bendaharaNoteController = TextEditingController(
      text: widget.transaction.auditNote?.trim() ?? '',
    );
  }

  @override
  void dispose() {
    _bendaharaNoteController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_isSaving) return;

    setState(() => _isSaving = true);

    try {
      final save = widget.onSave;
      if (save == null) {
        if (!mounted) return;
        Navigator.of(context).pop();
        return;
      }

      await save(_status, _bendaharaNoteController.text.trim());

      if (!mounted) return;
      Navigator.of(context).pop();
    } catch (error) {
      if (!mounted) return;
      await AppPopup.error(
        context,
        title: 'Gagal Menyimpan Status',
        message: error.toString().replaceAll('Exception:', '').trim(),
      );
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _showReceiptImage() async {
    if (_isLoadingReceipt) return;

    setState(() => _isLoadingReceipt = true);

    try {
      final receiptBytes = await ref
          .read(transactionRepositoryProvider)
          .getReceiptBytes(widget.transaction.id);

      if (!mounted) return;

      await showDialog<void>(
        context: context,
        barrierDismissible: true,
        builder: (dialogContext) {
          return Dialog(
            insetPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 22),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
            ),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: 520,
                maxHeight: MediaQuery.of(dialogContext).size.height * 0.82,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 6, 8),
                    child: Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'Struk Transaksi',
                            style: TextStyle(
                              color: AppColors.darkText,
                              fontSize: 17,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                        IconButton(
                          onPressed: () => Navigator.of(dialogContext).pop(),
                          icon: const Icon(Icons.close_rounded),
                        ),
                      ],
                    ),
                  ),
                  const Divider(height: 1, color: Color(0xFFE9F1FA)),
                  Flexible(
                    child: InteractiveViewer(
                      minScale: 0.7,
                      maxScale: 4,
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Image.memory(
                          receiptBytes,
                          fit: BoxFit.contain,
                          errorBuilder: (_, __, ___) => const Padding(
                            padding: EdgeInsets.all(24),
                            child: Text(
                              'Gambar struk tidak dapat ditampilkan.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: AppColors.softText,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      );
    } catch (error) {
      if (!mounted) return;
      await AppPopup.error(
        context,
        title: 'Gagal Membuka Struk',
        message: error.toString().replaceAll('Exception:', '').trim(),
      );
    } finally {
      if (mounted) setState(() => _isLoadingReceipt = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final transaction = widget.transaction;
    final categoryName = transaction.category?.namaKategori ?? 'Tanpa Kategori';
    final catatan = transaction.catatan?.trim().isNotEmpty == true
        ? transaction.catatan!.trim()
        : '-';
    final titlePrefix = widget.canEditStatus ? 'Edit' : 'Detail';
    final title = transaction.isPemasukan
        ? '$titlePrefix Transaksi Pemasukan'
        : '$titlePrefix Transaksi Pengeluaran';
    final auditNote = transaction.auditNote?.trim().isNotEmpty == true
        ? transaction.auditNote!.trim()
        : '-';
    final hasReceiptAction = widget.allowReceiptAction &&
        transaction.receiptPath?.trim().isNotEmpty == true;

    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 18),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.88,
          maxWidth: 520,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 14, 8, 10),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      title,
                      style: const TextStyle(
                        color: AppColors.darkText,
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: _isSaving ? null : () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
            ),
            const Divider(height: 1, color: Color(0xFFE9F1FA)),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const _AuditLabel('Jumlah'),
                    const SizedBox(height: 8),
                    _AuditReadOnlyField(AppFormatters.rupiah(transaction.jumlah)),
                    const SizedBox(height: 16),
                    const _AuditLabel('Kategori'),
                    const SizedBox(height: 8),
                    _AuditReadOnlyField(categoryName),
                    const SizedBox(height: 16),
                    const _AuditLabel('Tanggal'),
                    const SizedBox(height: 8),
                    _AuditReadOnlyField(_formatAuditDate(transaction.tanggalTransaksi)),
                    const SizedBox(height: 16),
                    const _AuditLabel('Catatan'),
                    const SizedBox(height: 8),
                    _AuditReadOnlyField(catatan, minHeight: 92, maxLines: 4),
                    if (hasReceiptAction) ...[
                      const SizedBox(height: 14),
                      SizedBox(
                        width: double.infinity,
                        height: 44,
                        child: OutlinedButton.icon(
                          onPressed: (_isSaving || _isLoadingReceipt) ? null : _showReceiptImage,
                          icon: const Icon(Icons.photo_camera_rounded, size: 18),
                          label: Text(_isLoadingReceipt ? 'Memuat Struk...' : 'Lihat Struk Transaksi'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.blue,
                            side: const BorderSide(color: AppColors.blue),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    const _AuditLabel('Status'),
                    const SizedBox(height: 8),
                    if (widget.canEditStatus)
                      _StatusDropdown(
                        value: _status,
                        onChanged: _isSaving
                            ? null
                            : (value) {
                                if (value == null) return;
                                setState(() => _status = value);
                              },
                      )
                    else
                      _AuditReadOnlyField(_statusLabel(_status)),
                    if (widget.showBendaharaNote) ...[
                      const SizedBox(height: 16),
                      const _AuditLabel('Catatan untuk Bendahara'),
                      const SizedBox(height: 8),
                      if (widget.canEditStatus)
                        TextField(
                          controller: _bendaharaNoteController,
                          enabled: !_isSaving,
                          maxLines: 4,
                          minLines: 3,
                          style: const TextStyle(
                            color: AppColors.darkText,
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            height: 1.45,
                          ),
                          decoration: InputDecoration(
                            hintText: 'Tambahkan catatan untuk bendahara...',
                            hintStyle: const TextStyle(
                              color: AppColors.softText,
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                            ),
                            filled: true,
                            fillColor: Colors.white,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 13,
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: const BorderSide(color: AppColors.blue),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: const BorderSide(color: AppColors.blue),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: const BorderSide(color: AppColors.blue, width: 1.4),
                            ),
                          ),
                        )
                      else
                        _AuditReadOnlyField(auditNote, minHeight: 76, maxLines: 4),
                    ],
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 16),
              child: widget.canEditStatus
                  ? Row(
                      children: [
                        Expanded(
                          child: SizedBox(
                            height: 46,
                            child: OutlinedButton(
                              onPressed: _isSaving ? null : () => Navigator.of(context).pop(),
                              style: OutlinedButton.styleFrom(
                                side: const BorderSide(color: AppColors.border),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                              ),
                              child: const Text(
                                'Batal',
                                style: TextStyle(
                                  color: AppColors.darkText,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: SizedBox(
                            height: 46,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                gradient: AppColors.primaryGradient,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: ElevatedButton(
                                onPressed: _isSaving ? null : _save,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.transparent,
                                  disabledBackgroundColor: Colors.transparent,
                                  shadowColor: Colors.transparent,
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                ),
                                child: _isSaving
                                    ? const SizedBox(
                                        width: 18,
                                        height: 18,
                                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                      )
                                    : const Text(
                                        'Simpan Status',
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontWeight: FontWeight.w900,
                                        ),
                                      ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    )
                  : SizedBox(
                      height: 46,
                      width: double.infinity,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: AppColors.primaryGradient,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: ElevatedButton(
                          onPressed: () => Navigator.of(context).pop(),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.transparent,
                            shadowColor: Colors.transparent,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                          child: const Text(
                            'Tutup',
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AuditLabel extends StatelessWidget {
  final String text;

  const _AuditLabel(this.text);

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        color: AppColors.darkText,
        fontSize: 13,
        fontWeight: FontWeight.w800,
      ),
    );
  }
}

class _AuditReadOnlyField extends StatelessWidget {
  final String value;
  final double minHeight;
  final int maxLines;

  const _AuditReadOnlyField(
    this.value, {
    this.minHeight = 50,
    this.maxLines = 1,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      constraints: BoxConstraints(minHeight: minHeight),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      decoration: BoxDecoration(
        color: const Color(0xFFEAF3FF),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFDDEBFF)),
      ),
      alignment: Alignment.centerLeft,
      child: Text(
        value,
        maxLines: maxLines,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(
          color: AppColors.softText,
          fontSize: 13,
          fontWeight: FontWeight.w700,
          height: 1.45,
        ),
      ),
    );
  }
}

class _StatusDropdown extends StatelessWidget {
  final String value;
  final ValueChanged<String?>? onChanged;

  const _StatusDropdown({
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return DropdownButtonFormField<String>(
      initialValue: _normalizeStatus(value),
      decoration: InputDecoration(
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: AppColors.blue),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: AppColors.blue),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: AppColors.blue, width: 1.4),
        ),
      ),
      items: const [
        DropdownMenuItem(value: 'verified', child: Text('Verified')),
        DropdownMenuItem(value: 'flagged', child: Text('Flagged')),
        DropdownMenuItem(value: 'pending', child: Text('Pending')),
      ],
      onChanged: onChanged,
    );
  }
}

class _CashbookSummaryFooter extends StatelessWidget {
  final double totalPemasukan;
  final double totalPengeluaran;
  final double laba;

  const _CashbookSummaryFooter({
    required this.totalPemasukan,
    required this.totalPengeluaran,
    required this.laba,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(top: 2),
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFE4EFFD)),
      ),
      child: Column(
        children: [
          _SummaryRow(label: 'Total Pemasukan', value: AppFormatters.rupiah(totalPemasukan), color: AppColors.success),
          const SizedBox(height: 9),
          _SummaryRow(label: 'Total Pengeluaran', value: AppFormatters.rupiah(totalPengeluaran), color: AppColors.danger),
          const Divider(height: 22),
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Laba',
                  style: TextStyle(
                    color: AppColors.darkText,
                    fontSize: 13,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              Text(
                AppFormatters.rupiah(laba),
                style: const TextStyle(
                  color: AppColors.blue,
                  fontSize: 14,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _SummaryRow({required this.label, required this.value, required this.color});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: const TextStyle(
              color: AppColors.darkText,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        Text(
          value,
          style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w900),
        ),
      ],
    );
  }
}

class _IconCircleButton extends StatelessWidget {
  final IconData icon;
  final bool showDot;
  final bool compact;
  final VoidCallback onTap;

  const _IconCircleButton({
    required this.icon,
    required this.onTap,
    this.showDot = false,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final size = compact ? 38.0 : 42.0;
    final iconSize = compact ? 20.0 : 22.0;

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
                icon,
                color: AppColors.blue,
                size: iconSize,
              ),
              if (showDot)
                Positioned(
                  top: compact ? 8 : 9,
                  right: compact ? 8 : 9,
                  child: Container(
                    width: 7,
                    height: 7,
                    decoration: BoxDecoration(
                      color: AppColors.danger,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: Colors.white,
                        width: 1,
                      ),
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

class _SmallSquareButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  final double size;
  final Color backgroundColor;
  final Color iconColor;

  const _SmallSquareButton({
    required this.icon,
    required this.onTap,
    this.size = 42,
    this.backgroundColor = const Color(0xFFEAF3FF),
    this.iconColor = AppColors.blue,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: backgroundColor,
      borderRadius: BorderRadius.circular(12),
      elevation: backgroundColor == Colors.white ? 2 : 0,
      shadowColor: AppColors.blue.withValues(alpha: 0.16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: SizedBox(
          width: size,
          height: size,
          child: Icon(icon, color: iconColor, size: size >= 44 ? 22 : 20),
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  final IconData icon;
  final String message;

  const _EmptyState({required this.icon, required this.message});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 54, horizontal: 18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFE4EFFD)),
      ),
      child: Column(
        children: [
          Icon(icon, color: AppColors.softText, size: 58),
          const SizedBox(height: 12),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.softText, fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}

class _ErrorCard extends StatelessWidget {
  final String message;

  const _ErrorCard({required this.message});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.danger.withValues(alpha: 0.25)),
      ),
      child: Text(
        message,
        style: const TextStyle(color: AppColors.danger, fontWeight: FontWeight.w600),
      ),
    );
  }
}


const List<String> _monthNamesId = [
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

const List<String> _shortMonthNamesId = [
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

const List<String> _weekdayNamesId = [
  'Senin',
  'Selasa',
  'Rabu',
  'Kamis',
  'Jumat',
  'Sabtu',
  'Minggu',
];

String _formatMonthYear(DateTime date) {
  final month = _monthNamesId[date.month - 1];
  return '$month ${date.year}';
}

String _formatShortDate(DateTime date) {
  final day = date.day.toString().padLeft(2, '0');
  final month = _shortMonthNamesId[date.month - 1];
  return '$day $month ${date.year}';
}

String _formatWeekday(DateTime date) {
  return _weekdayNamesId[date.weekday - 1];
}

String _formatTime(DateTime date) {
  final hour = date.hour.toString().padLeft(2, '0');
  final minute = date.minute.toString().padLeft(2, '0');
  return '$hour:$minute';
}



Widget _categoryIconWidget(
  TransactionModel transaction, {
  required double size,
  required Color color,
}) {
  return Icon(
    _iconForTransaction(transaction),
    size: size,
    color: color,
  );
}

IconData _iconForTransaction(TransactionModel transaction) {
  // Seluruh tampilan transaksi harus memakai ikon kategori yang sama
  // dengan page Kategori. Jangan fallback ke panah pemasukan/pengeluaran,
  // karena panah itu bukan ikon kategori yang dipilih user.
  return CategoryIconCatalog.resolveIcon(
    transaction.category?.ikon,
    fallback: Icons.sell_outlined,
  );
}
String _normalizeStatus(String? status) {
  final normalized = status?.toLowerCase().trim();
  if (normalized == 'verified' || normalized == 'flagged' || normalized == 'pending') {
    return normalized!;
  }
  return 'pending';
}

String _statusLabel(String? status) {
  switch (_normalizeStatus(status)) {
    case 'verified':
      return 'Verified';
    case 'flagged':
      return 'Flagged';
    default:
      return 'Pending';
  }
}

Color _statusColor(String? status) {
  switch (_normalizeStatus(status)) {
    case 'verified':
      return AppColors.success;
    case 'flagged':
      return AppColors.danger;
    default:
      return AppColors.warning;
  }
}

IconData _statusIcon(String? status) {
  switch (_normalizeStatus(status)) {
    case 'verified':
      return Icons.verified_rounded;
    case 'flagged':
      return Icons.error_rounded;
    default:
      return Icons.info_rounded;
  }
}

String _formatAuditDate(DateTime date) {
  final day = date.day.toString();
  final month = date.month.toString();
  final year = date.year.toString();
  return '$day/$month/$year';
}

double _toDouble(dynamic value) {
  if (value == null) return 0;
  if (value is num) return value.toDouble();
  return double.tryParse(value.toString()) ?? 0;
}
