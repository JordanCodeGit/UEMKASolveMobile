import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:uemkasolve_mobile/core/constants/app_colors.dart';
import 'package:uemkasolve_mobile/core/utils/responsive.dart';
import 'package:uemkasolve_mobile/core/utils/category_icon_mapper.dart';
import 'package:uemkasolve_mobile/core/widgets/app_popup.dart';
import 'package:uemkasolve_mobile/data/models/category_model.dart';
import 'package:uemkasolve_mobile/data/repositories/category_repository.dart';

final categoriesProvider = FutureProvider.autoDispose<List<CategoryModel>>((ref) {
  return ref.read(categoryRepositoryProvider).getCategories();
});

class CategoryScreen extends ConsumerWidget {
  const CategoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final categoriesState = ref.watch(categoriesProvider);

    return Scaffold(
      backgroundColor: const Color(0xFFF7FBFF),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () async => ref.invalidate(categoriesProvider),
          child: ListView(
            padding: EdgeInsets.fromLTRB(
              context.isCompactWidth ? 20 : 24,
              18,
              context.isCompactWidth ? 20 : 24,
              116,
            ),
            children: [
              _HeaderCard(
                onAddTap: () => _showCategoryFormDialog(
                  context: context,
                  ref: ref,
                ),
              ),
              const SizedBox(height: 22),
              categoriesState.when(
                data: (categories) {
                  final income = categories
                      .where((category) => category.isPemasukan)
                      .toList();
                  final expense = categories
                      .where((category) => !category.isPemasukan)
                      .toList();

                  return _CategoryBoard(
                    incomeCategories: income,
                    expenseCategories: expense,
                    onEdit: (category) => _showCategoryFormDialog(
                      context: context,
                      ref: ref,
                      editingCategory: category,
                    ),
                    onDelete: (category) => _confirmDeleteCategory(
                      context: context,
                      ref: ref,
                      category: category,
                    ),
                  );
                },
                loading: () => const Padding(
                  padding: EdgeInsets.only(top: 150),
                  child: Center(
                    child: CircularProgressIndicator(color: AppColors.blue),
                  ),
                ),
                error: (error, _) => _ErrorCard(
                  message: _cleanErrorMessage(error),
                  onRetry: () => ref.invalidate(categoriesProvider),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showCategoryFormDialog({
    required BuildContext context,
    required WidgetRef ref,
    CategoryModel? editingCategory,
  }) async {
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return _CategoryFormDialog(
          editingCategory: editingCategory,
          onSubmit: ({
            required String namaKategori,
            required String tipe,
            required String iconFileName,
          }) async {
            final ikon = '$tipe/$iconFileName';

            if (editingCategory == null) {
              await ref.read(categoryRepositoryProvider).store(
                    namaKategori: namaKategori,
                    tipe: tipe,
                    ikon: ikon,
                  );
            } else {
              await ref.read(categoryRepositoryProvider).update(
                    editingCategory.id,
                    namaKategori: namaKategori,
                    tipe: tipe,
                    ikon: ikon,
                  );
            }

            ref.invalidate(categoriesProvider);
          },
        );
      },
    );
  }

  Future<void> _confirmDeleteCategory({
    required BuildContext context,
    required WidgetRef ref,
    required CategoryModel category,
  }) async {
    final confirmed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return Dialog(
          insetPadding: const EdgeInsets.symmetric(horizontal: 24),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(22, 24, 22, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 70,
                  height: 70,
                  decoration: BoxDecoration(
                    color: AppColors.danger.withValues(alpha: 0.10),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.warning_amber_rounded,
                    color: AppColors.danger,
                    size: 42,
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Hapus Kategori?',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: AppColors.darkText,
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  'Kategori "${category.namaKategori}" akan dihapus. Transaksi yang terhubung dengan kategori ini juga dapat ikut terdampak.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: AppColors.softText,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 22),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.pop(dialogContext, false),
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size.fromHeight(48),
                          side: const BorderSide(color: AppColors.border),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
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
                    const SizedBox(width: 12),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () => Navigator.pop(dialogContext, true),
                        style: ElevatedButton.styleFrom(
                          minimumSize: const Size.fromHeight(48),
                          backgroundColor: AppColors.danger,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: const Text(
                          'Hapus',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w900,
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

    if (confirmed != true) return;

    try {
      await ref.read(categoryRepositoryProvider).delete(category.id);
      ref.invalidate(categoriesProvider);

      if (!context.mounted) return;
      await AppPopup.success(
        context,
        title: 'Kategori Dihapus',
        message: 'Kategori berhasil dihapus.',
      );
    } catch (e) {
      if (!context.mounted) return;
      await AppPopup.error(
        context,
        title: 'Gagal Menghapus Kategori',
        message: _cleanErrorMessage(e),
      );
    }
  }
}

class _HeaderCard extends StatelessWidget {
  final VoidCallback onAddTap;

  const _HeaderCard({required this.onAddTap});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: AppColors.blue.withValues(alpha: 0.08),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        children: [
          const Expanded(
            child: Text(
              'Tambah Kategori Baru',
              style: TextStyle(
                color: AppColors.darkText,
                fontSize: 18,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
          const SizedBox(width: 12),
          SizedBox(
            height: 44,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: AppColors.primaryGradient,
                borderRadius: BorderRadius.circular(14),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.blue.withValues(alpha: 0.18),
                    blurRadius: 12,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: ElevatedButton.icon(
                onPressed: onAddTap,
                icon: const Icon(Icons.add_rounded, color: Colors.white, size: 19),
                label: Text(
                  context.isCompactWidth ? 'Tambah' : 'Tambah Kategori',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.transparent,
                  shadowColor: Colors.transparent,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CategoryBoard extends StatelessWidget {
  final List<CategoryModel> incomeCategories;
  final List<CategoryModel> expenseCategories;
  final ValueChanged<CategoryModel> onEdit;
  final ValueChanged<CategoryModel> onDelete;

  const _CategoryBoard({
    required this.incomeCategories,
    required this.expenseCategories,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFE4EEF8)),
        boxShadow: [
          BoxShadow(
            color: AppColors.blue.withValues(alpha: 0.08),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        children: [
          _CategorySection(
            title: 'Kategori Pemasukan',
            dotColor: AppColors.success,
            type: 'pemasukan',
            categories: incomeCategories,
            onEdit: onEdit,
            onDelete: onDelete,
          ),
          const Divider(height: 1, color: Color(0xFFE7F0FA)),
          _CategorySection(
            title: 'Kategori Pengeluaran',
            dotColor: AppColors.warning,
            type: 'pengeluaran',
            categories: expenseCategories,
            onEdit: onEdit,
            onDelete: onDelete,
          ),
        ],
      ),
    );
  }
}

class _CategorySection extends StatelessWidget {
  final String title;
  final Color dotColor;
  final String type;
  final List<CategoryModel> categories;
  final ValueChanged<CategoryModel> onEdit;
  final ValueChanged<CategoryModel> onDelete;

  const _CategorySection({
    required this.title,
    required this.dotColor,
    required this.type,
    required this.categories,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
          color: const Color(0xFFEAF3FB),
          child: Row(
            children: [
              Container(
                width: 11,
                height: 11,
                decoration: BoxDecoration(
                  color: dotColor,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 12),
              Text(
                title,
                style: const TextStyle(
                  color: AppColors.darkText,
                  fontSize: 16,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
        ),
        if (categories.isEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 22, 18, 28),
            child: Text(
              'Belum ada kategori.',
              style: TextStyle(
                color: AppColors.darkText.withValues(alpha: 0.72),
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
          )
        else
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: categories.map((category) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: _CategoryTile(
                    category: category,
                    type: type,
                    onEdit: () => onEdit(category),
                    onDelete: () => onDelete(category),
                  ),
                );
              }).toList(),
            ),
          ),
      ],
    );
  }
}

class _CategoryTile extends StatelessWidget {
  final CategoryModel category;
  final String type;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _CategoryTile({
    required this.category,
    required this.type,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final isIncome = type == 'pemasukan';
    final color = isIncome ? AppColors.blue : AppColors.success;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE3EFFA)),
        boxShadow: [
          BoxShadow(
            color: AppColors.blue.withValues(alpha: 0.08),
            blurRadius: 12,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.13),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              CategoryIconCatalog.resolveIcon(category.ikon),
              color: color,
              size: 23,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              category.namaKategori,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: AppColors.darkText,
                fontSize: 14,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          IconButton(
            onPressed: onEdit,
            icon: const Icon(
              Icons.edit_outlined,
              color: AppColors.darkText,
              size: 20,
            ),
            tooltip: 'Edit',
          ),
          IconButton(
            onPressed: onDelete,
            icon: const Icon(
              Icons.delete_outline_rounded,
              color: AppColors.danger,
              size: 20,
            ),
            tooltip: 'Hapus',
          ),
        ],
      ),
    );
  }
}

class _CategoryFormDialog extends StatefulWidget {
  final CategoryModel? editingCategory;
  final Future<void> Function({
    required String namaKategori,
    required String tipe,
    required String iconFileName,
  }) onSubmit;

  const _CategoryFormDialog({
    required this.editingCategory,
    required this.onSubmit,
  });

  @override
  State<_CategoryFormDialog> createState() => _CategoryFormDialogState();
}

class _CategoryFormDialogState extends State<_CategoryFormDialog> {
  late final TextEditingController _nameController;
  late String _selectedType;
  late String _selectedIconFile;
  bool _isSubmitting = false;

  bool get _isEditing => widget.editingCategory != null;

  @override
  void initState() {
    super.initState();

    final editing = widget.editingCategory;
    _nameController = TextEditingController(text: editing?.namaKategori ?? '');
    _selectedType = editing?.tipe == 'pemasukan' ? 'pemasukan' : 'pengeluaran';
    _selectedIconFile = CategoryIconCatalog.extractFileName(editing?.ikon) ??
        CategoryIconCatalog.icons.first.fileName;
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final name = _nameController.text.trim();

    if (name.isEmpty) {
      await AppPopup.warning(
        context,
        title: 'Nama Kategori Kosong',
        message: 'Masukkan nama kategori terlebih dahulu.',
      );
      return;
    }

    setState(() => _isSubmitting = true);

    try {
      await widget.onSubmit(
        namaKategori: name,
        tipe: _selectedType,
        iconFileName: _selectedIconFile,
      );

      if (!mounted) return;
      Navigator.of(context).pop();

      await AppPopup.success(
        context,
        title: _isEditing ? 'Kategori Disimpan' : 'Kategori Ditambahkan',
        message: _isEditing
            ? 'Perubahan kategori berhasil disimpan.'
            : 'Kategori baru berhasil ditambahkan.',
      );
    } catch (e) {
      if (!mounted) return;
      await AppPopup.error(
        context,
        title: _isEditing ? 'Gagal Menyimpan Kategori' : 'Gagal Menambah Kategori',
        message: _cleanErrorMessage(e),
      );
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final title = _isEditing
        ? 'Edit Kategori ${_capitalize(_selectedType)}'
        : 'Tambah Kategori Baru';

    return Dialog(
      insetPadding: EdgeInsets.symmetric(
        horizontal: context.isCompactWidth ? 10 : 18,
        vertical: 18,
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 640,
          maxHeight: MediaQuery.sizeOf(context).height * 0.88,
        ),
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            context.isCompactWidth ? 18 : 22,
            18,
            context.isCompactWidth ? 18 : 22,
            18,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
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
                    onPressed: _isSubmitting ? null : () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              if (!_isEditing) ...[
                _TypeSegmentedControl(
                  selectedType: _selectedType,
                  onChanged: (value) {
                    setState(() {
                      _selectedType = value;
                      _selectedIconFile = CategoryIconCatalog.icons.first.fileName;
                    });
                  },
                ),
                const SizedBox(height: 18),
              ],
              const Text(
                'Nama Kategori',
                style: TextStyle(
                  color: AppColors.darkText,
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _nameController,
                enabled: !_isSubmitting,
                textInputAction: TextInputAction.done,
                decoration: InputDecoration(
                  hintText: 'Masukkan nama kategori...',
                  hintStyle: const TextStyle(color: AppColors.softText),
                  filled: true,
                  fillColor: const Color(0xFFF1F6FC),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 14,
                  ),
                ),
              ),
              const SizedBox(height: 18),
              const Text(
                'Pilih Ikon',
                style: TextStyle(
                  color: AppColors.darkText,
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 10),
              Flexible(
                child: _IconPickerGrid(
                  selectedType: _selectedType,
                  selectedFileName: _selectedIconFile,
                  onSelected: (iconFileName) {
                    setState(() => _selectedIconFile = iconFileName);
                  },
                ),
              ),
              const SizedBox(height: 18),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  SizedBox(
                    height: 46,
                    child: OutlinedButton(
                      onPressed: _isSubmitting ? null : () => Navigator.of(context).pop(),
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: AppColors.border),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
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
                    height: 46,
                    child: ElevatedButton(
                      onPressed: _isSubmitting ? null : _submit,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.blue,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        padding: const EdgeInsets.symmetric(horizontal: 18),
                      ),
                      child: _isSubmitting
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                color: Colors.white,
                                strokeWidth: 2,
                              ),
                            )
                          : Text(
                              _isEditing ? 'Simpan Kategori' : 'Tambah Kategori',
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TypeSegmentedControl extends StatelessWidget {
  final String selectedType;
  final ValueChanged<String> onChanged;

  const _TypeSegmentedControl({
    required this.selectedType,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 42,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: const Color(0xFFEAF3FB),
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
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Center(
          child: Text(
            label,
            style: TextStyle(
              color: isActive ? AppColors.blue : AppColors.darkText,
              fontSize: 13,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ),
    );
  }
}

class _IconPickerGrid extends StatelessWidget {
  final String selectedType;
  final String selectedFileName;
  final ValueChanged<String> onSelected;

  const _IconPickerGrid({
    required this.selectedType,
    required this.selectedFileName,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    final activeColor = selectedType == 'pemasukan' ? AppColors.blue : AppColors.success;
    final columns = context.screenWidth < 380 ? 6 : 8;

    return Container(
      constraints: BoxConstraints(
        maxHeight: context.isSmallPhone ? 248 : 318,
      ),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0xFFEAF3FB),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFD9E6F3)),
      ),
      child: GridView.builder(
        shrinkWrap: true,
        itemCount: CategoryIconCatalog.icons.length,
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: columns,
          crossAxisSpacing: 8,
          mainAxisSpacing: 8,
        ),
        itemBuilder: (context, index) {
          final item = CategoryIconCatalog.icons[index];
          final isSelected = item.fileName == selectedFileName;

          return Material(
            color: isSelected ? activeColor : Colors.white,
            borderRadius: BorderRadius.circular(10),
            child: InkWell(
              onTap: () => onSelected(item.fileName),
              borderRadius: BorderRadius.circular(10),
              child: Center(
                child: Icon(
                  item.icon,
                  color: isSelected ? Colors.white : activeColor,
                  size: context.isSmallPhone ? 20 : 22,
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _ErrorCard extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const _ErrorCard({
    required this.message,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.danger.withValues(alpha: 0.18)),
      ),
      child: Column(
        children: [
          const Icon(Icons.error_outline_rounded, color: AppColors.danger, size: 42),
          const SizedBox(height: 10),
          const Text(
            'Gagal Memuat Kategori',
            style: TextStyle(
              color: AppColors.darkText,
              fontSize: 16,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.softText,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 14),
          OutlinedButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('Coba Lagi'),
          ),
        ],
      ),
    );
  }
}

String _capitalize(String value) {
  if (value.isEmpty) return value;
  return value[0].toUpperCase() + value.substring(1);
}

String _cleanErrorMessage(Object? error) {
  final raw = error?.toString() ?? 'Terjadi kesalahan.';

  return raw
      .replaceAll('Exception:', '')
      .replaceAll('AppException:', '')
      .replaceAll('ValidationException:', '')
      .replaceAll('ForbiddenException:', '')
      .replaceAll('UnauthorizedException:', '')
      .trim();
}
