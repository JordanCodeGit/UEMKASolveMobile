import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '/core/constants/app_colors.dart';
import '/core/widgets/user_menu_chip.dart';
import '/features/auth/controllers/auth_controller.dart';

class CashbookScreen extends ConsumerWidget {
  const CashbookScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(authControllerProvider).valueOrNull;

    final userName = session?.user.name.trim().isNotEmpty == true
        ? session!.user.name.trim()
        : 'Pengguna';

    final role = session?.user.role;

    return Scaffold(
      backgroundColor: const Color(0xFFF7FBFF),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 118),
          children: [
            _CashbookHeader(
              userName: userName,
              role: role,
            ),
            const SizedBox(height: 16),
            const _BalanceCard(),
            const SizedBox(height: 16),
            const _TransactionDateGroup(
              day: '18',
              weekday: 'Sabtu',
              monthYear: 'Oktober 2025',
              transactions: [
                _CashbookTransaction(
                  title: 'Penjualan Produk',
                  subtitle: 'Produk A terjual 15 pcs',
                  amount: 'Rp1.500.000',
                  isIncome: true,
                  isChecked: false,
                ),
                _CashbookTransaction(
                  title: 'Pembayaran Sewa',
                  subtitle: 'Tagihan sewa ruko',
                  amount: 'Rp430.000',
                  isIncome: false,
                  isChecked: false,
                ),
              ],
            ),
            const SizedBox(height: 16),
            const _TransactionDateGroup(
              day: '17',
              weekday: 'Jumat',
              monthYear: 'Oktober 2025',
              transactions: [
                _CashbookTransaction(
                  title: 'Penjualan Produk',
                  subtitle: 'Produk A terjual 15 pcs',
                  amount: 'Rp1.500.000',
                  isIncome: true,
                  isChecked: true,
                ),
                _CashbookTransaction(
                  title: 'Pembayaran Sewa',
                  subtitle: 'Tagihan sewa ruko',
                  amount: 'Rp430.000',
                  isIncome: false,
                  isChecked: true,
                ),
              ],
            ),
            const SizedBox(height: 16),
            const _TransactionDateGroup(
              day: '16',
              weekday: 'Kamis',
              monthYear: 'September 2025',
              transactions: [
                _CashbookTransaction(
                  title: 'Penjualan Produk',
                  subtitle: 'Produk A terjual 15 pcs',
                  amount: 'Rp1.500.000',
                  isIncome: true,
                  isChecked: true,
                ),
              ],
            ),
            const _CashbookSummaryFooter(),
          ],
        ),
      ),
    );
  }
}

class _CashbookHeader extends StatelessWidget {
  final String userName;
  final String? role;

  const _CashbookHeader({
    required this.userName,
    required this.role,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const Expanded(
          child: Text(
            'Buku Kas',
            style: TextStyle(
              color: AppColors.darkText,
              fontSize: 23,
              fontWeight: FontWeight.w900,
              letterSpacing: -0.2,
            ),
          ),
        ),
        _IconCircleButton(
          icon: Icons.notifications_none_rounded,
          showDot: true,
          onTap: () {},
        ),
        const SizedBox(width: 10),
        SizedBox(
          width: 176,
          child: UserMenuChip(
            userName: userName,
            role: role,
          ),
        ),
      ],
    );
  }
}

class _BalanceCard extends StatelessWidget {
  const _BalanceCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(13, 12, 13, 13),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(9),
        border: Border.all(
          color: const Color(0xFFDDEBFF),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.blue.withOpacity(0.10),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              const Icon(
                Icons.account_balance_wallet_outlined,
                size: 16,
                color: AppColors.darkText,
              ),
              const SizedBox(width: 5),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'SALDO',
                      style: TextStyle(
                        color: AppColors.darkText,
                        fontSize: 10,
                        fontWeight: FontWeight.w900,
                        height: 1,
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Rp 3.103.000',
                      style: TextStyle(
                        color: AppColors.darkText,
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                        height: 1,
                      ),
                    ),
                  ],
                ),
              ),
              _SmallSquareButton(
                icon: Icons.calendar_month_outlined,
                onTap: () {},
              ),
              const SizedBox(width: 8),
              _SmallSquareButton(
                icon: Icons.filter_alt_outlined,
                onTap: () {},
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            height: 34,
            decoration: BoxDecoration(
              color: const Color(0xFFEAF3FF),
              borderRadius: BorderRadius.circular(9),
            ),
            child: const Row(
              children: [
                SizedBox(width: 14),
                Icon(
                  Icons.search_rounded,
                  color: AppColors.blue,
                  size: 20,
                ),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Cari transaksi...',
                    style: TextStyle(
                      color: AppColors.softText,
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TransactionDateGroup extends StatelessWidget {
  final String day;
  final String weekday;
  final String monthYear;
  final List<_CashbookTransaction> transactions;

  const _TransactionDateGroup({
    required this.day,
    required this.weekday,
    required this.monthYear,
    required this.transactions,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Container(
              width: 38,
              height: 38,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: const Color(0xFFEAF3FF),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                day,
                style: const TextStyle(
                  color: AppColors.darkText,
                  fontSize: 15,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
            const SizedBox(width: 9),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    weekday,
                    style: const TextStyle(
                      color: AppColors.darkText,
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      height: 1.15,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    monthYear,
                    style: const TextStyle(
                      color: AppColors.softText,
                      fontSize: 10,
                      fontWeight: FontWeight.w500,
                      height: 1.1,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Container(
          padding: const EdgeInsets.symmetric(vertical: 5),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(9),
            border: Border.all(
              color: const Color(0xFFDDEBFF),
              width: 1,
            ),
            boxShadow: [
              BoxShadow(
                color: AppColors.blue.withOpacity(0.08),
                blurRadius: 12,
                offset: const Offset(0, 5),
              ),
            ],
          ),
          child: Column(
            children: transactions,
          ),
        ),
      ],
    );
  }
}

class _CashbookTransaction extends StatelessWidget {
  final String title;
  final String subtitle;
  final String amount;
  final bool isIncome;
  final bool isChecked;

  const _CashbookTransaction({
    required this.title,
    required this.subtitle,
    required this.amount,
    required this.isIncome,
    required this.isChecked,
  });

  @override
  Widget build(BuildContext context) {
    final Color color = isIncome ? AppColors.success : AppColors.danger;
    final IconData mainIcon =
        isIncome ? Icons.shopping_cart_outlined : Icons.receipt_long_outlined;

    return Padding(
      padding: const EdgeInsets.fromLTRB(9, 8, 9, 8),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: isIncome
                  ? AppColors.success.withOpacity(0.14)
                  : const Color(0xFF3B82F6).withOpacity(0.14),
              shape: BoxShape.circle,
            ),
            child: Icon(
              mainIcon,
              color: isIncome ? AppColors.success : const Color(0xFF3B82F6),
              size: 19,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Transform.translate(
              offset: const Offset(0, -1),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.darkText,
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      height: 1.1,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.softText,
                      fontSize: 10,
                      fontWeight: FontWeight.w500,
                      height: 1.1,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 8),
          Icon(
            isChecked ? Icons.check_circle_rounded : Icons.error_rounded,
            color: color,
            size: 12,
          ),
          const SizedBox(width: 6),
          Text(
            amount,
            style: TextStyle(
              color: color,
              fontSize: 12,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      ),
    );
  }
}

class _CashbookSummaryFooter extends StatelessWidget {
  const _CashbookSummaryFooter();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 45,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: const BoxDecoration(
        color: Color(0xFFDDF0FF),
        borderRadius: BorderRadius.only(
          bottomLeft: Radius.circular(11),
          bottomRight: Radius.circular(11),
        ),
      ),
      child: Row(
        children: [
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _SummaryText(
                  label: 'Total Pemasukan',
                  value: 'Rp 7.550.000',
                  valueColor: AppColors.success,
                ),
                SizedBox(height: 4),
                _SummaryText(
                  label: 'Total Pengeluaran',
                  value: 'Rp 5.950.000',
                  valueColor: AppColors.danger,
                ),
              ],
            ),
          ),
          Container(
            height: 24,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: const Color(0xFFCCFFE3),
              borderRadius: BorderRadius.circular(5),
            ),
            child: const Row(
              children: [
                Text(
                  'Laba : ',
                  style: TextStyle(
                    color: AppColors.darkText,
                    fontSize: 9,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  'Rp 1.600.000',
                  style: TextStyle(
                    color: AppColors.success,
                    fontSize: 9,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SummaryText extends StatelessWidget {
  final String label;
  final String value;
  final Color valueColor;

  const _SummaryText({
    required this.label,
    required this.value,
    required this.valueColor,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(
          '$label : ',
          style: const TextStyle(
            color: AppColors.darkText,
            fontSize: 8.5,
            fontWeight: FontWeight.w700,
          ),
        ),
        Text(
          value,
          style: TextStyle(
            color: valueColor,
            fontSize: 8.5,
            fontWeight: FontWeight.w900,
          ),
        ),
      ],
    );
  }
}

class _IconCircleButton extends StatelessWidget {
  final IconData icon;
  final bool showDot;
  final VoidCallback onTap;

  const _IconCircleButton({
    required this.icon,
    required this.onTap,
    this.showDot = false,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0xFFEAF3FF),
      shape: const CircleBorder(),
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: SizedBox(
          width: 42,
          height: 42,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Icon(
                icon,
                color: AppColors.blue,
                size: 22,
              ),
              if (showDot)
                Positioned(
                  top: 9,
                  right: 9,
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

  const _SmallSquareButton({
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(7),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(7),
        child: Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(7),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.09),
                blurRadius: 10,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Icon(
            icon,
            color: AppColors.darkText,
            size: 17,
          ),
        ),
      ),
    );
  }
}
