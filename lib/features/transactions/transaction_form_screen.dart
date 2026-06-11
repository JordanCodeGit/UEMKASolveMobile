import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '/core/constants/app_colors.dart';
import '/core/widgets/app_popup.dart';

class TransactionFormScreen extends StatefulWidget {
  const TransactionFormScreen({super.key});

  @override
  State<TransactionFormScreen> createState() => _TransactionFormScreenState();
}

class _TransactionFormScreenState extends State<TransactionFormScreen> {
  final _jumlahController = TextEditingController();
  final _catatanController = TextEditingController();

  String _selectedType = 'pengeluaran';
  String? _selectedCategory;
  DateTime _selectedDate = DateTime.now();

  final List<_DummyCategory> _categories = const [
    _DummyCategory(
      id: 'belanja_bahan_baku',
      name: 'Belanja Bahan Baku',
      type: 'pengeluaran',
      icon: Icons.shopping_cart_outlined,
    ),
    _DummyCategory(
      id: 'gaji_karyawan',
      name: 'Gaji Karyawan',
      type: 'pengeluaran',
      icon: Icons.groups_outlined,
    ),
    _DummyCategory(
      id: 'sewa_ruko',
      name: 'Sewa Ruko',
      type: 'pengeluaran',
      icon: Icons.home_work_outlined,
    ),
    _DummyCategory(
      id: 'penjualan_produk',
      name: 'Penjualan Produk',
      type: 'pemasukan',
      icon: Icons.point_of_sale_outlined,
    ),
    _DummyCategory(
      id: 'pemasukan_lainnya',
      name: 'Pemasukan Lainnya',
      type: 'pemasukan',
      icon: Icons.add_card_outlined,
    ),
  ];

  @override
  void dispose() {
    _jumlahController.dispose();
    _catatanController.dispose();
    super.dispose();
  }

  List<_DummyCategory> get _filteredCategories {
    return _categories
        .where((category) => category.type == _selectedType)
        .toList();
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

  Future<void> _submit() async {
    final jumlah = _jumlahController.text.trim();

    if (jumlah.isEmpty) {
      await AppPopup.warning(
        context,
        title: 'Nominal Belum Diisi',
        message: 'Silakan isi nominal transaksi terlebih dahulu.',
      );
      return;
    }

    if (_selectedCategory == null) {
      await AppPopup.warning(
        context,
        title: 'Kategori Belum Dipilih',
        message: 'Silakan pilih kategori transaksi terlebih dahulu.',
      );
      return;
    }

    await AppPopup.success(
      context,
      title: 'Transaksi Disimpan',
      message:
          'Transaksi $_selectedType sebesar Rp $jumlah berhasil dibuat secara dummy.',
    );

    if (!mounted) return;
    context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final categories = _filteredCategories;
    final formattedDate = _formatDate(_selectedDate);

    return Scaffold(
      backgroundColor: const Color(0xFFF4F8FF),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          onPressed: () => context.pop(),
          icon: const Icon(
            Icons.arrow_back_rounded,
            color: AppColors.darkText,
          ),
        ),
        title: const Text(
          'Tambah Transaksi',
          style: TextStyle(
            color: AppColors.darkText,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
        children: [
          _TransactionTypeSwitch(
            selectedType: _selectedType,
            onChanged: (type) {
              setState(() {
                _selectedType = type;
                _selectedCategory = null;
              });
            },
          ),
          const SizedBox(height: 22),
          const _FormLabel('Jumlah'),
          const SizedBox(height: 8),
          TextField(
            controller: _jumlahController,
            keyboardType: TextInputType.number,
            decoration: _inputDecoration(
              hint: 'Nominal transaksi',
              prefixText: 'Rp ',
            ),
          ),
          const SizedBox(height: 18),
          const _FormLabel('Kategori'),
          const SizedBox(height: 8),
          DropdownButtonFormField<String>(
            value: _selectedCategory,
            items: categories.map((category) {
              return DropdownMenuItem<String>(
                value: category.id,
                child: Row(
                  children: [
                    Icon(
                      category.icon,
                      size: 18,
                      color: AppColors.blue,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        category.name,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),
            onChanged: (value) {
              setState(() => _selectedCategory = value);
            },
            decoration: _inputDecoration(
              hint: '-- Pilih Kategori --',
            ),
          ),
          const SizedBox(height: 18),
          const _FormLabel('Tanggal & Waktu'),
          const SizedBox(height: 8),
          InkWell(
            onTap: _pickDate,
            borderRadius: BorderRadius.circular(14),
            child: Container(
              height: 54,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              decoration: BoxDecoration(
                color: const Color(0xFFEAF3FF),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.border),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      formattedDate,
                      style: const TextStyle(
                        color: AppColors.darkText,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const Icon(
                    Icons.calendar_month_outlined,
                    color: AppColors.softText,
                    size: 20,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 18),
          const _FormLabel('Catatan'),
          const SizedBox(height: 8),
          TextField(
            controller: _catatanController,
            minLines: 4,
            maxLines: 5,
            decoration: _inputDecoration(
              hint: 'Contoh: pembayaran cash',
            ),
          ),
          const SizedBox(height: 28),
          _GradientSubmitButton(
            text: 'Tambah Transaksi',
            onPressed: _submit,
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 48,
            width: double.infinity,
            child: OutlinedButton(
              onPressed: () => context.pop(),
              style: OutlinedButton.styleFrom(
                side: const BorderSide(color: AppColors.border),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(24),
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
        ],
      ),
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
        horizontal: 16,
        vertical: 15,
      ),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(
          color: AppColors.blue,
          width: 1.5,
        ),
      ),
    );
  }

  String _formatDate(DateTime date) {
    final day = date.day.toString().padLeft(2, '0');
    final month = _monthName(date.month);
    final year = date.year.toString();
    final hour = date.hour.toString().padLeft(2, '0');
    final minute = date.minute.toString().padLeft(2, '0');

    return '$day $month $year, $hour:$minute';
  }

  String _monthName(int month) {
    const months = [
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

    return months[month - 1];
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
      height: 48,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: const Color(0xFFEAF3FF),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          _SwitchItem(
            label: 'Pengeluaran',
            value: 'pengeluaran',
            selectedType: selectedType,
            onChanged: onChanged,
          ),
          _SwitchItem(
            label: 'Pemasukan',
            value: 'pemasukan',
            selectedType: selectedType,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}

class _SwitchItem extends StatelessWidget {
  final String label;
  final String value;
  final String selectedType;
  final ValueChanged<String> onChanged;

  const _SwitchItem({
    required this.label,
    required this.value,
    required this.selectedType,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final isSelected = value == selectedType;

    return Expanded(
      child: InkWell(
        onTap: () => onChanged(value),
        borderRadius: BorderRadius.circular(12),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: isSelected ? Colors.white : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: isSelected ? AppColors.blue : AppColors.darkText,
              fontWeight: FontWeight.w800,
              fontSize: 13,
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

class _GradientSubmitButton extends StatelessWidget {
  final String text;
  final VoidCallback onPressed;

  const _GradientSubmitButton({
    required this.text,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 48,
      width: double.infinity,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: AppColors.primaryGradient,
          borderRadius: BorderRadius.circular(24),
          boxShadow: [
            BoxShadow(
              color: AppColors.blue.withOpacity(0.22),
              blurRadius: 14,
              offset: const Offset(0, 7),
            ),
          ],
        ),
        child: ElevatedButton(
          onPressed: onPressed,
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.transparent,
            shadowColor: Colors.transparent,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(24),
            ),
          ),
          child: Text(
            text,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ),
    );
  }
}

class _DummyCategory {
  final String id;
  final String name;
  final String type;
  final IconData icon;

  const _DummyCategory({
    required this.id,
    required this.name,
    required this.type,
    required this.icon,
  });
}
