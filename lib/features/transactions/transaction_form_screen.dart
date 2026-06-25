import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '/core/constants/app_colors.dart';
import '/core/widgets/app_popup.dart';
import '/core/utils/responsive.dart';
import '/core/utils/category_icon_mapper.dart';
import '/data/models/category_model.dart';
import '/data/models/ocr_result_model.dart';
import '/data/models/transaction_model.dart';
import '/data/repositories/category_repository.dart';
import '/data/repositories/ocr_repository.dart';
import '/data/repositories/transaction_repository.dart';
import '/features/auth/controllers/auth_controller.dart';
import '/features/cashbook/cashbook_screen.dart';

class TransactionFormScreen extends ConsumerStatefulWidget {
  final bool initialScan;
  final String? initialReceiptPath;
  final TransactionModel? initialTransaction;

  const TransactionFormScreen({
    super.key,
    this.initialScan = false,
    this.initialReceiptPath,
    this.initialTransaction,
  });

  @override
  ConsumerState<TransactionFormScreen> createState() =>
      _TransactionFormScreenState();
}

class _TransactionFormScreenState extends ConsumerState<TransactionFormScreen> {
  final _jumlahController = TextEditingController();
  final _catatanController = TextEditingController();
  final _imagePicker = ImagePicker();

  String _selectedType = 'pengeluaran';
  CategoryModel? _selectedCategory;
  DateTime _selectedDate = DateTime.now();
  String? _receiptPath;

  bool _isLoadingCategories = true;
  bool _isSubmitting = false;
  bool _isScanning = false;
  bool _hasTriggeredInitialScan = false;
  bool _isCategoryListOpen = false;
  List<CategoryModel> _categories = [];

  bool get _isEditMode => widget.initialTransaction != null;

  bool get _showBendaharaNote {
    final transaction = widget.initialTransaction;
    if (transaction == null) return false;
    final isFlagged = transaction.status.toLowerCase().trim() == 'flagged';
    return isFlagged && transaction.auditNote?.trim().isNotEmpty == true;
  }

  String _amountInput(double value) {
    if (value % 1 == 0) return value.toInt().toString();
    return value.toStringAsFixed(0);
  }

  @override
  void initState() {
    super.initState();

    final transaction = widget.initialTransaction;
    if (transaction != null) {
      _selectedType = transaction.isPemasukan ? 'pemasukan' : 'pengeluaran';
      _jumlahController.text = _amountInput(transaction.jumlah);
      _catatanController.text = transaction.catatan?.trim() ?? '';
      _selectedDate = transaction.tanggalTransaksi;
      _receiptPath = transaction.receiptPath?.trim().isNotEmpty == true
          ? transaction.receiptPath!.trim()
          : null;
      _loadCategories(preferredCategoryName: transaction.category?.namaKategori);
      return;
    }

    final initialReceiptPath = widget.initialReceiptPath?.trim();
    if (initialReceiptPath != null && initialReceiptPath.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _processInitialReceiptImage(initialReceiptPath);
      });
      return;
    }

    _loadCategories().then((_) {
      if (!mounted || !widget.initialScan || _hasTriggeredInitialScan) return;
      _hasTriggeredInitialScan = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _scanReceipt();
      });
    });
  }

  @override
  void dispose() {
    _jumlahController.dispose();
    _catatanController.dispose();
    super.dispose();
  }

  bool get _canManageCategory {
    final role = ref.read(authControllerProvider).valueOrNull?.user.role;
    return role?.toLowerCase().trim() == 'sekretaris';
  }

  Future<void> _loadCategories({String? preferredCategoryName}) async {
    if (mounted) {
      setState(() {
        _isLoadingCategories = true;
        _selectedCategory = null;
        _isCategoryListOpen = false;
      });
    }

    try {
      final result = await ref.read(categoryRepositoryProvider).getCategories(
            tipe: _selectedType,
          );

      if (!mounted) return;

      final preferredById = _findPreferredCategoryById(
        categories: result,
        preferredId: widget.initialTransaction?.categoryId,
      );
      final preferred = preferredById ??
          _findPreferredCategory(
            categories: result,
            preferredName: preferredCategoryName,
          );

      setState(() {
        _categories = result;
        _selectedCategory = preferred ?? (result.isEmpty ? null : result.first);
        _isLoadingCategories = false;
        _isCategoryListOpen = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _categories = [];
        _selectedCategory = null;
        _isLoadingCategories = false;
        _isCategoryListOpen = false;
      });

      await AppPopup.error(
        context,
        title: 'Gagal Memuat Kategori',
        message: _cleanErrorMessage(error),
      );
    }
  }

  CategoryModel? _findPreferredCategoryById({
    required List<CategoryModel> categories,
    int? preferredId,
  }) {
    if (preferredId == null || preferredId <= 0) return null;

    for (final category in categories) {
      if (category.id == preferredId) return category;
    }

    return null;
  }

  CategoryModel? _findPreferredCategory({
    required List<CategoryModel> categories,
    String? preferredName,
  }) {
    final preferred = preferredName?.toLowerCase().trim();
    if (preferred == null || preferred.isEmpty) return null;

    for (final category in categories) {
      final name = category.namaKategori.toLowerCase().trim();
      if (name == preferred ||
          name.contains(preferred) ||
          preferred.contains(name)) {
        return category;
      }
    }

    return null;
  }

  Future<void> _pickDate() async {
    final pickedDate = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );

    if (pickedDate == null) return;
    if (!mounted) return;

    final pickedTime = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_selectedDate),
    );

    setState(() {
      _selectedDate = DateTime(
        pickedDate.year,
        pickedDate.month,
        pickedDate.day,
        pickedTime?.hour ?? _selectedDate.hour,
        pickedTime?.minute ?? _selectedDate.minute,
      );
    });
  }

  double? _parseRupiah(String raw) {
    final onlyDigits = raw.replaceAll(RegExp(r'[^0-9]'), '');
    if (onlyDigits.isEmpty) return null;
    return double.tryParse(onlyDigits);
  }

  Future<void> _processInitialReceiptImage(String imagePath) async {
    await _processReceiptImage(
      imagePath,
      showSuccessPopup: false,
    );

    if (!mounted) return;

    // Jika scan dibatalkan/gagal sebelum OCR memilih kategori, form tetap harus
    // muncul dengan kategori default agar pengguna bisa mengisi manual.
    if (_isLoadingCategories) {
      await _loadCategories();
    }
  }

  Future<void> _scanReceipt({bool showSuccessPopup = true}) async {
    if (_isScanning || _isSubmitting) return;

    try {
      final pickedFile = await _imagePicker.pickImage(
        source: ImageSource.camera,
        imageQuality: 88,
        maxWidth: 1600,
      );

      if (pickedFile == null) return;

      await _processReceiptImage(
        pickedFile.path,
        showSuccessPopup: showSuccessPopup,
      );
    } catch (error) {
      if (!mounted) return;
      await AppPopup.error(
        context,
        title: 'Scan Struk Gagal',
        message: _cleanErrorMessage(error),
      );
    }
  }

  Future<void> _processReceiptImage(
    String imagePath, {
    bool showSuccessPopup = true,
  }) async {
    if (_isScanning || _isSubmitting) return;

    try {
      final imageFile = File(imagePath);
      final fileSize = await imageFile.length();
      if (fileSize > 4 * 1024 * 1024) {
        if (!mounted) return;
        await AppPopup.warning(
          context,
          title: 'Ukuran Foto Terlalu Besar',
          message: 'Ukuran foto struk maksimal 4 MB.',
        );
        return;
      }

      if (!mounted) return;
      setState(() => _isScanning = true);

      final result = await ref.read(ocrRepositoryProvider).scan(imagePath);

      if (!mounted) return;
      await _applyOcrResult(result);

      if (!mounted || !showSuccessPopup) return;
      await AppPopup.success(
        context,
        title: 'Scan Berhasil',
        message: 'Data struk berhasil dibaca dan dimasukkan ke form.',
      );
    } catch (error) {
      if (!mounted) return;
      final message = _cleanErrorMessage(error);
      if (_isMultipleReceiptError(message)) {
        await AppPopup.warning(
          context,
          title: 'Scan Struk Ditolak',
          message: message,
        );
      } else {
        await AppPopup.error(
          context,
          title: 'Scan Struk Gagal',
          message: message,
        );
      }
    } finally {
      if (mounted) setState(() => _isScanning = false);
    }
  }

  Future<void> _applyOcrResult(OcrResult result) async {
    final total = result.totalTransaksi;
    final detectedDate = _parseOcrDate(result.tanggal);
    final detectedNote = _buildOcrNote(result);

    setState(() {
      _selectedType = 'pengeluaran';
      if (total > 0) {
        _jumlahController.text = total.round().toString();
      }
      if (detectedDate != null) {
        _selectedDate = detectedDate;
      }
      if (detectedNote.isNotEmpty) {
        _catatanController.text = detectedNote;
      }
      _receiptPath = result.receiptPath;
    });

    await _loadCategories(preferredCategoryName: result.kategori);
  }

  String _buildOcrNote(OcrResult result) {
    final buffer = StringBuffer();

    final toko = result.namaToko?.trim();
    if (toko != null && toko.isNotEmpty) {
      buffer.write(toko);
    }

    if (result.items.isNotEmpty) {
      final itemNames = result.items
          .map((item) => item.namaBarang.trim())
          .where((name) => name.isNotEmpty)
          .take(3)
          .join(', ');
      if (itemNames.isNotEmpty) {
        if (buffer.isNotEmpty) buffer.write(' - ');
        buffer.write(itemNames);
      }
    }

    return buffer.toString();
  }

  DateTime? _parseOcrDate(String? raw) {
    var value = raw?.trim();
    if (value == null || value.isEmpty) return null;

    value = value
        .replaceAll(',', ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();

    final isoCandidate = value.length == 16 ? '$value:00' : value;
    final parsedIso = DateTime.tryParse(isoCandidate.replaceFirst(' ', 'T')) ??
        DateTime.tryParse(isoCandidate);
    if (parsedIso != null) return parsedIso;

    final numericMatch = RegExp(
      r'^(\d{1,4})[\-/\.](\d{1,2})[\-/\.](\d{1,4})(?:\s+(\d{1,2})[:\.](\d{1,2}))?',
    ).firstMatch(value);

    if (numericMatch != null) {
      final first = int.tryParse(numericMatch.group(1) ?? '');
      final second = int.tryParse(numericMatch.group(2) ?? '');
      final third = int.tryParse(numericMatch.group(3) ?? '');
      final hour = int.tryParse(numericMatch.group(4) ?? '') ?? 0;
      final minute = int.tryParse(numericMatch.group(5) ?? '') ?? 0;

      if (first != null && second != null && third != null) {
        int year;
        int month;
        int day;

        if ((numericMatch.group(1) ?? '').length == 4) {
          year = first;
          month = second;
          day = third;
        } else {
          year = third < 100 ? 2000 + third : third;

          if (first > 12) {
            day = first;
            month = second;
          } else if (second > 12) {
            month = first;
            day = second;
          } else {
            day = first;
            month = second;
          }
        }

        final result = _safeDateTime(year, month, day, hour, minute);
        if (result != null) return result;
      }
    }

    final monthMatch = RegExp(
      r'^(\d{1,2})\s+([A-Za-zÀ-ÿ]+)\s+(\d{2,4})(?:\s+(\d{1,2})[:\.](\d{1,2}))?',
      caseSensitive: false,
    ).firstMatch(value);

    if (monthMatch != null) {
      final day = int.tryParse(monthMatch.group(1) ?? '');
      final month = _monthNumberFromText(monthMatch.group(2));
      final rawYear = int.tryParse(monthMatch.group(3) ?? '');
      final hour = int.tryParse(monthMatch.group(4) ?? '') ?? 0;
      final minute = int.tryParse(monthMatch.group(5) ?? '') ?? 0;

      if (day != null && month != null && rawYear != null) {
        final year = rawYear < 100 ? 2000 + rawYear : rawYear;
        final result = _safeDateTime(year, month, day, hour, minute);
        if (result != null) return result;
      }
    }

    return null;
  }

  DateTime? _safeDateTime(
    int year,
    int month,
    int day, [
    int hour = 0,
    int minute = 0,
  ]) {
    if (month < 1 || month > 12 || day < 1 || day > 31) return null;
    if (hour < 0 || hour > 23 || minute < 0 || minute > 59) return null;

    final date = DateTime(year, month, day, hour, minute);
    if (date.year != year || date.month != month || date.day != day) {
      return null;
    }

    return date;
  }

  int? _monthNumberFromText(String? rawMonth) {
    final month = rawMonth?.toLowerCase().trim();
    if (month == null || month.isEmpty) return null;

    const aliases = {
      'jan': 1,
      'januari': 1,
      'january': 1,
      'feb': 2,
      'februari': 2,
      'february': 2,
      'mar': 3,
      'maret': 3,
      'march': 3,
      'apr': 4,
      'april': 4,
      'mei': 5,
      'may': 5,
      'jun': 6,
      'juni': 6,
      'june': 6,
      'jul': 7,
      'juli': 7,
      'july': 7,
      'agu': 8,
      'agustus': 8,
      'aug': 8,
      'august': 8,
      'sep': 9,
      'sept': 9,
      'september': 9,
      'okt': 10,
      'oktober': 10,
      'oct': 10,
      'october': 10,
      'nov': 11,
      'november': 11,
      'des': 12,
      'desember': 12,
      'dec': 12,
      'december': 12,
    };

    return aliases[month];
  }

  Future<void> _submit() async {
    if (_isSubmitting || _isScanning) return;

    final jumlah = _parseRupiah(_jumlahController.text.trim());

    if (jumlah == null || jumlah <= 0) {
      await AppPopup.warning(
        context,
        title: 'Nominal Belum Valid',
        message: 'Silakan isi nominal transaksi dengan angka yang benar.',
      );
      return;
    }

    if (_selectedCategory == null) {
      await AppPopup.warning(
        context,
        title: 'Kategori Belum Dipilih',
        message: _canManageCategory
            ? 'Silakan pilih kategori transaksi terlebih dahulu atau buat kategori dari menu Kategori.'
            : 'Kategori belum tersedia. Hubungi sekretaris untuk menambahkan kategori terlebih dahulu.',
      );
      return;
    }

    setState(() => _isSubmitting = true);

    try {
      final transaction = widget.initialTransaction;
      final repo = ref.read(transactionRepositoryProvider);
      final isEditMode = transaction != null;

      if (isEditMode) {
        await repo.update(
          transaction.id,
          categoryId: _selectedCategory!.id,
          jumlah: jumlah,
          tanggalTransaksi: _formatDateTimeForApi(_selectedDate),
          catatan: _catatanController.text.trim(),
          receiptPath: _receiptPath,
        );

        if (transaction.status.toLowerCase().trim() == 'flagged') {
          try {
            await repo.updateStatus(transaction.id, status: 'pending');
          } catch (_) {
            // Jika backend tidak mengizinkan bendahara mengubah status,
            // perubahan data transaksi tetap disimpan. Status akan mengikuti
            // aturan backend yang sedang aktif.
          }
        }
      } else {
        await repo.store(
          categoryId: _selectedCategory!.id,
          jumlah: jumlah,
          tanggalTransaksi: _formatDateTimeForApi(_selectedDate),
          catatan: _catatanController.text.trim(),
          receiptPath: _receiptPath,
        );
      }

      ref.invalidate(cashbookDataProvider);

      if (!mounted) return;

      await AppPopup.success(
        context,
        title: isEditMode ? 'Transaksi Diperbarui' : 'Transaksi Disimpan',
        message: isEditMode
            ? 'Transaksi berhasil diperbarui.'
            : 'Transaksi berhasil disimpan ke database.',
      );

      if (!mounted) return;
      context.pop(true);
    } catch (error) {
      if (!mounted) return;

      await AppPopup.error(
        context,
        title: 'Gagal Menyimpan Transaksi',
        message: _cleanErrorMessage(error),
      );
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  Future<void> _openCategoryPage() async {
    context.pop();
    context.go('/category');
  }


  bool _isMultipleReceiptError(String message) {
    final normalized = message.toLowerCase();
    return normalized.contains('lebih dari 1 struk') ||
        normalized.contains('lebih dari satu struk') ||
        normalized.contains('hanya diperbolehkan scan 1 struk') ||
        normalized.contains('satu struk saja');
  }

  String _cleanErrorMessage(Object? error) {
    return (error?.toString() ?? 'Terjadi kesalahan.')
        .replaceAll('Exception:', '')
        .replaceAll('AppException:', '')
        .replaceAll('ValidationException:', '')
        .replaceAll('ForbiddenException:', '')
        .replaceAll('UnauthorizedException:', '')
        .trim();
  }

  @override
  Widget build(BuildContext context) {
    final formattedDate = _formatDate(_selectedDate);

    return Scaffold(
      backgroundColor: Colors.transparent,
      resizeToAvoidBottomInset: true,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: EdgeInsets.symmetric(
              horizontal: context.isCompactWidth ? 22 : 40,
              vertical: 18,
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 430),
              child: Material(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                child: Container(
                  padding: EdgeInsets.fromLTRB(
                    context.isSmallPhone ? 18 : 24,
                    18,
                    context.isSmallPhone ? 18 : 24,
                    22,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(18),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.18),
                        blurRadius: 24,
                        offset: const Offset(0, 12),
                      ),
                    ],
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Center(
                              child: Text(
                                _isEditMode ? 'Edit Transaksi' : 'Tambah Transaksi',
                                style: const TextStyle(
                                  color: AppColors.darkText,
                                  fontSize: 19,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                          ),
                          IconButton(
                            onPressed: (_isSubmitting || _isScanning)
                                ? null
                                : () => context.pop(false),
                            icon: const Icon(
                              Icons.close_rounded,
                              color: AppColors.darkText,
                              size: 22,
                            ),
                          ),
                        ],
                      ),
                      if (!_isEditMode) ...[
                        const SizedBox(height: 10),
                        _ScanReceiptButton(
                          isLoading: _isScanning,
                          onTap: _scanReceipt,
                        ),
                        const SizedBox(height: 18),
                      ] else
                        const SizedBox(height: 10),
                      _TransactionTypeSwitch(
                        selectedType: _selectedType,
                        onChanged: (type) {
                          if (type == _selectedType || _isSubmitting || _isScanning) {
                            return;
                          }
                          setState(() {
                            _selectedType = type;
                            _isCategoryListOpen = false;
                          });
                          _loadCategories();
                        },
                      ),
                      const SizedBox(height: 18),
                      const _FormLabel('Jumlah'),
                      const SizedBox(height: 8),
                      TextField(
                        controller: _jumlahController,
                        enabled: !_isSubmitting && !_isScanning,
                        keyboardType: TextInputType.number,
                        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                        decoration: _inputDecoration(
                          hint: 'Nominal transaksi',
                          prefixText: 'Rp ',
                        ),
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          const Expanded(child: _FormLabel('Kategori')),
                          if (_canManageCategory)
                            TextButton.icon(
                              onPressed: (_isSubmitting || _isScanning)
                                  ? null
                                  : _openCategoryPage,
                              icon: const Icon(Icons.add_rounded, size: 16),
                              label: const Text('Tambah Kategori'),
                              style: TextButton.styleFrom(
                                foregroundColor: const Color(0xFF0EA65B),
                                textStyle: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      _buildCategoryDropdown(),
                      const SizedBox(height: 16),
                      const _FormLabel('Tanggal'),
                      const SizedBox(height: 8),
                      InkWell(
                        onTap: (_isSubmitting || _isScanning) ? null : _pickDate,
                        borderRadius: BorderRadius.circular(12),
                        child: Container(
                          height: 48,
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          decoration: BoxDecoration(
                            color: const Color(0xFFEAF3FF),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: AppColors.border),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  formattedDate,
                                  style: const TextStyle(
                                    color: AppColors.darkText,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              const Icon(
                                Icons.calendar_month_outlined,
                                color: AppColors.softText,
                                size: 18,
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      const _FormLabel('Catatan'),
                      const SizedBox(height: 8),
                      TextField(
                        controller: _catatanController,
                        enabled: !_isSubmitting && !_isScanning,
                        minLines: context.isSmallPhone ? 3 : 4,
                        maxLines: context.isSmallPhone ? 4 : 5,
                        decoration: _inputDecoration(
                          hint: 'Pembayaran cash',
                        ),
                      ),
                      if (_showBendaharaNote) ...[
                        const SizedBox(height: 16),
                        const _FormLabel('Catatan untuk Bendahara'),
                        const SizedBox(height: 8),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 13,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFFF7E8),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: const Color(0xFFFFDDA4)),
                          ),
                          child: Text(
                            widget.initialTransaction!.auditNote!.trim(),
                            style: const TextStyle(
                              color: AppColors.darkText,
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              height: 1.45,
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          'Catatan ini hanya tampil saat transaksi berstatus flagged. Setelah transaksi diperbaiki dan tersimpan, status akan mengikuti data terbaru dari server.',
                          style: TextStyle(
                            color: AppColors.softText,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            height: 1.35,
                          ),
                        ),
                      ],
                      if (_receiptPath != null) ...[
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            const Icon(
                              Icons.receipt_long_rounded,
                              color: AppColors.blue,
                              size: 16,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                'Struk hasil scan sudah terlampir.',
                                style: TextStyle(
                                  color: AppColors.blue.withValues(alpha: 0.92),
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                      const SizedBox(height: 24),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          SizedBox(
                            height: 44,
                            child: OutlinedButton(
                              onPressed: (_isSubmitting || _isScanning)
                                  ? null
                                  : () => context.pop(false),
                              style: OutlinedButton.styleFrom(
                                side: const BorderSide(color: AppColors.border),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                              child: const Text(
                                'Batal',
                                style: TextStyle(
                                  color: AppColors.darkText,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          SizedBox(
                            height: 44,
                            child: ElevatedButton(
                              onPressed: (_isSubmitting || _isScanning) ? null : _submit,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.blue,
                                foregroundColor: Colors.white,
                                elevation: 0,
                                padding: const EdgeInsets.symmetric(horizontal: 18),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                              child: Text(
                                _isSubmitting
                                    ? 'Menyimpan...'
                                    : _isEditMode
                                        ? 'Simpan Perubahan'
                                        : 'Tambah Transaksi',
                                style: const TextStyle(fontWeight: FontWeight.w800),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCategoryDropdown() {
    if (_isLoadingCategories) {
      return Container(
        height: 48,
        alignment: Alignment.centerLeft,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: const Color(0xFFEAF3FF),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.border),
        ),
        child: const Row(
          children: [
            SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            SizedBox(width: 12),
            Text(
              'Memuat kategori...',
              style: TextStyle(
                color: AppColors.softText,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      );
    }

    if (_categories.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: const Color(0xFFEAF3FF),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(
              Icons.info_outline_rounded,
              color: AppColors.blue,
              size: 20,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                _canManageCategory
                    ? 'Kategori $_selectedType belum tersedia. Buat kategori terlebih dahulu dari menu Kategori.'
                    : 'Kategori $_selectedType belum tersedia. Hubungi sekretaris untuk menambahkan kategori.',
                style: const TextStyle(
                  color: AppColors.darkText,
                  fontSize: 12,
                  height: 1.45,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      );
    }

    final selectedCategory = _selectedCategory;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        InkWell(
          onTap: (_isSubmitting || _isScanning)
              ? null
              : () {
                  setState(() {
                    _isCategoryListOpen = !_isCategoryListOpen;
                  });
                },
          borderRadius: BorderRadius.circular(12),
          child: Container(
            height: 48,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              color: const Color(0xFFEAF3FF),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: _isCategoryListOpen ? AppColors.blue : AppColors.border,
                width: _isCategoryListOpen ? 1.4 : 1,
              ),
            ),
            child: Row(
              children: [
                if (selectedCategory != null) ...[
                  Icon(
                    _iconForCategory(selectedCategory),
                    size: 18,
                    color: _colorForCategory(selectedCategory),
                  ),
                  const SizedBox(width: 10),
                ],
                Expanded(
                  child: Text(
                    selectedCategory?.namaKategori ?? 'Pilih kategori',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: selectedCategory == null
                          ? AppColors.softText
                          : AppColors.darkText,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                AnimatedRotation(
                  turns: _isCategoryListOpen ? 0.5 : 0,
                  duration: const Duration(milliseconds: 160),
                  child: const Icon(
                    Icons.keyboard_arrow_down_rounded,
                    color: AppColors.darkText,
                    size: 22,
                  ),
                ),
              ],
            ),
          ),
        ),
        AnimatedCrossFade(
          firstChild: const SizedBox.shrink(),
          secondChild: _CategoryInlineList(
            categories: _categories,
            selectedId: _selectedCategory?.id,
            iconBuilder: _iconForCategory,
            colorBuilder: _colorForCategory,
            onSelected: (category) {
              setState(() {
                _selectedCategory = category;
                _isCategoryListOpen = false;
              });
            },
          ),
          crossFadeState: _isCategoryListOpen
              ? CrossFadeState.showSecond
              : CrossFadeState.showFirst,
          duration: const Duration(milliseconds: 160),
        ),
      ],
    );
  }

  Color _colorForCategory(CategoryModel category) {
    return category.isPemasukan ? AppColors.blue : const Color(0xFF0EA65B);
  }

  IconData _iconForCategory(CategoryModel category) {
    // Pakai catalog ikon yang sama dengan page Kategori, Buku Kas, dan Dashboard.
    // Fallback dibuat netral agar tidak muncul panah atas/bawah jika user tidak memilih ikon panah.
    return CategoryIconCatalog.resolveIcon(
      category.ikon,
      fallback: Icons.sell_outlined,
    );
  }

  InputDecoration _inputDecoration({
    required String hint,
    String? prefixText,
  }) {
    return InputDecoration(
      hintText: hint,
      prefixText: prefixText,
      hintStyle: const TextStyle(
        color: AppColors.softText,
        fontSize: 13,
      ),
      filled: true,
      fillColor: const Color(0xFFEAF3FF),
      contentPadding: const EdgeInsets.symmetric(
        horizontal: 14,
        vertical: 13,
      ),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(
          color: AppColors.blue,
          width: 1.5,
        ),
      ),
    );
  }

  String _formatDate(DateTime date) {
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    final year = date.year.toString();

    return '$month/$day/$year';
  }

  String _formatDateTimeForApi(DateTime date) {
    final year = date.year.toString().padLeft(4, '0');
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    final hour = date.hour.toString().padLeft(2, '0');
    final minute = date.minute.toString().padLeft(2, '0');
    final second = date.second.toString().padLeft(2, '0');

    return '$year-$month-$day $hour:$minute:$second';
  }
}


class _CategoryInlineList extends StatelessWidget {
  final List<CategoryModel> categories;
  final int? selectedId;
  final IconData Function(CategoryModel category) iconBuilder;
  final Color Function(CategoryModel category) colorBuilder;
  final ValueChanged<CategoryModel> onSelected;

  const _CategoryInlineList({
    required this.categories,
    required this.selectedId,
    required this.iconBuilder,
    required this.colorBuilder,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    final maxHeight = categories.length > 4 ? 184.0 : null;

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 6),
      constraints: BoxConstraints(
        maxHeight: maxHeight ?? double.infinity,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE0EBF7)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: ListView.separated(
          shrinkWrap: true,
          padding: const EdgeInsets.symmetric(vertical: 4),
          itemCount: categories.length,
          separatorBuilder: (_, __) => const Divider(
            height: 1,
            thickness: 0.5,
            color: Color(0xFFE8F1FB),
          ),
          itemBuilder: (context, index) {
            final category = categories[index];
            final isSelected = category.id == selectedId;
            final color = colorBuilder(category);

            return Material(
              color: isSelected ? const Color(0xFFEAF3FF) : Colors.white,
              child: InkWell(
                onTap: () => onSelected(category),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 11,
                  ),
                  child: Row(
                    children: [
                      Icon(
                        iconBuilder(category),
                        color: color,
                        size: 18,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          category.namaKategori,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppColors.darkText,
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      if (isSelected)
                        Icon(
                          Icons.check_rounded,
                          color: color,
                          size: 18,
                        ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _ScanReceiptButton extends StatelessWidget {
  final bool isLoading;
  final VoidCallback onTap;

  const _ScanReceiptButton({
    required this.isLoading,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: isLoading ? null : onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 9),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: AppColors.blue, width: 1.2),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (isLoading) ...[
              const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ] else ...[
              const Icon(
                Icons.photo_camera_rounded,
                size: 16,
                color: AppColors.blue,
              ),
            ],
            const SizedBox(width: 8),
            Text(
              isLoading ? 'Memindai struk...' : 'Scan Struk Otomatis (AI)',
              style: const TextStyle(
                color: AppColors.blue,
                fontSize: 12,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TransactionTypeSwitch extends StatelessWidget {
  final String selectedType;
  final ValueChanged<String> onChanged;

  const _TransactionTypeSwitch({
    required this.selectedType,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 42,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: const Color(0xFFEAF3FF),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Expanded(
            child: _TypeTab(
              label: 'Pengeluaran',
              isActive: selectedType == 'pengeluaran',
              onTap: () => onChanged('pengeluaran'),
            ),
          ),
          Expanded(
            child: _TypeTab(
              label: 'Pemasukan',
              isActive: selectedType == 'pemasukan',
              onTap: () => onChanged('pemasukan'),
            ),
          ),
        ],
      ),
    );
  }
}

class _TypeTab extends StatelessWidget {
  final String label;
  final bool isActive;
  final VoidCallback onTap;

  const _TypeTab({
    required this.label,
    required this.isActive,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: isActive ? Colors.white : Colors.transparent,
      borderRadius: BorderRadius.circular(9),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(9),
        child: Center(
          child: Text(
            label,
            style: TextStyle(
              color: isActive ? AppColors.blue : AppColors.darkText,
              fontSize: 12,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ),
    );
  }
}

class _FormLabel extends StatelessWidget {
  final String text;

  const _FormLabel(this.text);

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        color: AppColors.darkText,
        fontSize: 14,
        fontWeight: FontWeight.w800,
      ),
    );
  }
}
