import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '/core/constants/app_colors.dart';
import '/core/widgets/user_menu_chip.dart';
import '/features/auth/controllers/auth_controller.dart';

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(authControllerProvider).valueOrNull;

    final userName = session?.user.name.trim().isNotEmpty == true
        ? session!.user.name.trim()
        : 'Pengguna';

    final role = session?.user.role;

    if (_isOwnerRole(role)) {
      return _OwnerDashboardView(
        userName: userName,
        role: role,
      );
    }

    return _BendaharaDashboardView(
      userName: userName,
      role: role,
    );
  }

  bool _isOwnerRole(String? role) {
    final normalizedRole = role?.toLowerCase().trim();

    return normalizedRole == 'owner' ||
        normalizedRole == 'admin' ||
        normalizedRole == 'pemilik';
  }
}

class _BendaharaDashboardView extends StatelessWidget {
  final String userName;
  final String? role;

  const _BendaharaDashboardView({
    required this.userName,
    required this.role,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF4F8FF),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 118),
          children: [
            _DashboardHeader(
              title: 'Dashboard',
              subtitle: 'Halo, $userName!',
              userName: userName,
              role: role,
            ),
            const SizedBox(height: 16),
            const _SummaryGrid(
              cards: [
                _DashboardSummaryCard(
                  title: 'SALDO',
                  value: 'Rp 3.103.000',
                  icon: Icons.account_balance_wallet_outlined,
                  color: AppColors.blue,
                ),
                _DashboardSummaryCard(
                  title: 'Pemasukan',
                  value: 'Rp 4.201.000',
                  icon: Icons.arrow_downward_rounded,
                  color: AppColors.success,
                  percent: '+10,74%',
                ),
                _DashboardSummaryCard(
                  title: 'Pengeluaran',
                  value: 'Rp 5.304.000',
                  icon: Icons.arrow_upward_rounded,
                  color: AppColors.danger,
                  percent: '+30,74%',
                ),
                _DashboardSummaryCard(
                  title: 'Laba',
                  value: 'Rp 1.103.000',
                  icon: Icons.trending_up_rounded,
                  color: AppColors.teal,
                  percent: '+10,74%',
                ),
              ],
            ),
            const SizedBox(height: 18),
            _SectionCard(
              title: 'Grafik Kas',
              trailing: _MonthFilter(label: 'Oktober - 2024'),
              child: SizedBox(
                height: 160,
                child: CustomPaint(
                  painter: _LineChartPainter(),
                  child: const SizedBox.expand(),
                ),
              ),
            ),
            const SizedBox(height: 18),
            _SectionCard(
              title: 'Persentase Kas',
              trailing: _SmallDropdown(label: 'Pengeluaran'),
              child: Row(
                children: [
                  SizedBox(
                    width: 130,
                    height: 130,
                    child: CustomPaint(
                      painter: _DonutChartPainter(),
                    ),
                  ),
                  const SizedBox(width: 18),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _LegendItem(
                          label: 'Belanja bahan baku',
                          color: AppColors.teal,
                        ),
                        SizedBox(height: 10),
                        _LegendItem(
                          label: 'Gaji karyawan',
                          color: AppColors.blue,
                        ),
                        SizedBox(height: 10),
                        _LegendItem(
                          label: 'Sewa ruko',
                          color: Color(0xFF1D7ED8),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            const _RecentTransactionsCard(
              title: 'Transaksi Terakhir',
              transactions: [
                _TransactionItem(
                  title: 'Penjualan Produk',
                  subtitle: 'Produk A terjual 15 pcs',
                  amount: '+ Rp 500.000',
                  isIncome: true,
                ),
                _TransactionItem(
                  title: 'Pembayaran Sewa',
                  subtitle: 'Tagihan sewa ruko',
                  amount: '- Rp 430.000',
                  isIncome: false,
                ),
                _TransactionItem(
                  title: 'Gaji Karyawan',
                  subtitle: 'Pembayaran gaji bulan ini',
                  amount: '- Rp 200.000',
                  isIncome: false,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _OwnerDashboardView extends StatelessWidget {
  final String userName;
  final String? role;

  const _OwnerDashboardView({
    required this.userName,
    required this.role,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF4F8FF),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 118),
          children: [
            _DashboardHeader(
              title: 'Dashboard',
              subtitle: 'Halo, $userName!',
              userName: userName,
              role: role,
            ),
            const SizedBox(height: 16),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                gradient: AppColors.primaryGradient,
                borderRadius: BorderRadius.circular(18),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.blue.withOpacity(0.25),
                    blurRadius: 18,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Ringkasan Keuangan UMKM',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  SizedBox(height: 8),
                  Text(
                    'Pantau saldo, arus kas, dan transaksi terbaru dari seluruh aktivitas usaha.',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      height: 1.5,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            const _SummaryGrid(
              cards: [
                _DashboardSummaryCard(
                  title: 'TOTAL SALDO',
                  value: 'Rp 3.103.000',
                  icon: Icons.account_balance_wallet_outlined,
                  color: AppColors.blue,
                ),
                _DashboardSummaryCard(
                  title: 'Pemasukan',
                  value: 'Rp 4.201.000',
                  icon: Icons.arrow_downward_rounded,
                  color: AppColors.success,
                  percent: '+10,74%',
                ),
                _DashboardSummaryCard(
                  title: 'Pengeluaran',
                  value: 'Rp 5.304.000',
                  icon: Icons.arrow_upward_rounded,
                  color: AppColors.danger,
                  percent: '+30,74%',
                ),
                _DashboardSummaryCard(
                  title: 'Laba',
                  value: 'Rp 1.103.000',
                  icon: Icons.trending_up_rounded,
                  color: AppColors.teal,
                  percent: '+10,74%',
                ),
              ],
            ),
            const SizedBox(height: 18),
            _SectionCard(
              title: 'Grafik Cashflow',
              trailing: _MonthFilter(label: 'Oktober - 2024'),
              child: SizedBox(
                height: 170,
                child: CustomPaint(
                  painter: _LineChartPainter(),
                  child: const SizedBox.expand(),
                ),
              ),
            ),
            const SizedBox(height: 18),
            const _RecentTransactionsCard(
              title: 'Histori Transaksi Terbaru',
              transactions: [
                _TransactionItem(
                  title: 'Penjualan Produk A',
                  subtitle: 'Diinput oleh Bendahara',
                  amount: '+ Rp 500.000',
                  isIncome: true,
                ),
                _TransactionItem(
                  title: 'Belanja Bahan Baku',
                  subtitle: 'Diinput oleh Bendahara',
                  amount: '- Rp 650.000',
                  isIncome: false,
                ),
                _TransactionItem(
                  title: 'Sewa Ruko',
                  subtitle: 'Diinput oleh Bendahara',
                  amount: '- Rp 500.000',
                  isIncome: false,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _DashboardHeader extends StatelessWidget {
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
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Transform.translate(
            offset: const Offset(0, 1),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: AppColors.darkText,
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                    height: 1.1,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  style: const TextStyle(
                    color: AppColors.softText,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
        _NotificationButton(onTap: () {}),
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

class _NotificationButton extends StatelessWidget {
  final VoidCallback onTap;

  const _NotificationButton({
    required this.onTap,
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
              const Icon(
                Icons.notifications_none_rounded,
                color: AppColors.blue,
                size: 22,
              ),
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

class _SummaryGrid extends StatelessWidget {
  final List<_DashboardSummaryCard> cards;

  const _SummaryGrid({required this.cards});

  @override
  Widget build(BuildContext context) {
    return GridView.count(
      crossAxisCount: 2,
      childAspectRatio: 1.75,
      crossAxisSpacing: 10,
      mainAxisSpacing: 10,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      children: cards,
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

    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: isMain ? AppColors.blue : Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.06),
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Row(
        children: [
          Icon(
            icon,
            color: isMain ? Colors.white : color,
            size: 22,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: isMain ? Colors.white : AppColors.darkText,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: isMain ? Colors.white : AppColors.darkText,
                    fontSize: 14,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                if (percent != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    percent!,
                    style: TextStyle(
                      color: isMain ? Colors.white : color,
                      fontSize: 9,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ],
            ),
          ),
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
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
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
              if (trailing != null) trailing!,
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

  const _MonthFilter({required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 31,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: const Color(0xFFF5F7FA),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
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
          const SizedBox(width: 4),
          const Icon(Icons.keyboard_arrow_down, size: 14),
        ],
      ),
    );
  }
}

class _SmallDropdown extends StatelessWidget {
  final String label;

  const _SmallDropdown({required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 28,
      padding: const EdgeInsets.symmetric(horizontal: 9),
      decoration: BoxDecoration(
        color: const Color(0xFFF5F7FA),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w600,
            ),
          ),
          const Icon(Icons.keyboard_arrow_down, size: 14),
        ],
      ),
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
  final List<_TransactionItem> transactions;

  const _RecentTransactionsCard({
    required this.title,
    required this.transactions,
  });

  @override
  Widget build(BuildContext context) {
    return _SectionCard(
      title: title,
      child: Column(
        children: transactions
            .map(
              (transaction) => Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: transaction,
              ),
            )
            .toList(),
      ),
    );
  }
}

class _TransactionItem extends StatelessWidget {
  final String title;
  final String subtitle;
  final String amount;
  final bool isIncome;

  const _TransactionItem({
    required this.title,
    required this.subtitle,
    required this.amount,
    required this.isIncome,
  });

  @override
  Widget build(BuildContext context) {
    final color = isIncome ? AppColors.success : AppColors.danger;

    return Row(
      children: [
        CircleAvatar(
          radius: 18,
          backgroundColor: color.withOpacity(0.12),
          child: Icon(
            isIncome
                ? Icons.shopping_cart_outlined
                : Icons.receipt_long_outlined,
            color: color,
            size: 18,
          ),
        ),
        const SizedBox(width: 11),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  color: AppColors.darkText,
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                subtitle,
                style: const TextStyle(
                  color: AppColors.softText,
                  fontSize: 11,
                ),
              ),
            ],
          ),
        ),
        Text(
          amount,
          style: TextStyle(
            color: color,
            fontSize: 12,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }
}

class _LineChartPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final gridPaint = Paint()
      ..color = const Color(0xFFE8EEF7)
      ..strokeWidth = 1;

    for (int i = 1; i <= 4; i++) {
      final y = size.height * i / 5;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    final incomePaint = Paint()
      ..color = AppColors.teal
      ..strokeWidth = 2.5
      ..style = PaintingStyle.stroke;

    final expensePaint = Paint()
      ..color = const Color(0xFFFF9B45)
      ..strokeWidth = 2.5
      ..style = PaintingStyle.stroke;

    final incomePath = Path()
      ..moveTo(0, size.height * 0.70)
      ..cubicTo(
        size.width * 0.18,
        size.height * 0.10,
        size.width * 0.28,
        size.height * 0.90,
        size.width * 0.45,
        size.height * 0.55,
      )
      ..cubicTo(
        size.width * 0.62,
        size.height * 0.18,
        size.width * 0.70,
        size.height * 0.95,
        size.width * 0.85,
        size.height * 0.42,
      )
      ..cubicTo(
        size.width * 0.93,
        size.height * 0.15,
        size.width,
        size.height * 0.60,
        size.width,
        size.height * 0.48,
      );

    final expensePath = Path()
      ..moveTo(0, size.height * 0.52)
      ..cubicTo(
        size.width * 0.22,
        size.height * 0.74,
        size.width * 0.26,
        size.height * 0.20,
        size.width * 0.42,
        size.height * 0.25,
      )
      ..cubicTo(
        size.width * 0.60,
        size.height * 0.32,
        size.width * 0.56,
        size.height * 0.95,
        size.width * 0.76,
        size.height * 0.70,
      )
      ..cubicTo(
        size.width * 0.88,
        size.height * 0.52,
        size.width * 0.90,
        size.height * 0.72,
        size.width,
        size.height * 0.18,
      );

    canvas.drawPath(incomePath, incomePaint);
    canvas.drawPath(expensePath, expensePaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _DonutChartPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final strokeWidth = size.width * 0.18;

    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.butt;

    paint.color = AppColors.teal;
    canvas.drawArc(rect.deflate(strokeWidth), -1.57, 3.7, false, paint);

    paint.color = AppColors.blue;
    canvas.drawArc(rect.deflate(strokeWidth), 2.2, 1.7, false, paint);

    paint.color = const Color(0xFF1D7ED8);
    canvas.drawArc(rect.deflate(strokeWidth), 4.0, 1.3, false, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
