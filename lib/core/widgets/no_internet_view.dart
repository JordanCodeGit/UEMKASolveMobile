import 'package:flutter/material.dart';

import '/core/constants/app_colors.dart';
import '/core/utils/responsive.dart';

class NoInternetView extends StatelessWidget {
  final bool compact;

  const NoInternetView({
    super.key,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final iconSize = compact ? 58.0 : 84.0;

    return ColoredBox(
      color: Colors.white.withValues(alpha: 0.96),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: iconSize,
                height: iconSize,
                decoration: BoxDecoration(
                  color: AppColors.danger.withValues(alpha: 0.10),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.signal_wifi_connected_no_internet_4_rounded,
                  size: iconSize * 0.56,
                  color: AppColors.danger,
                ),
              ),
              const SizedBox(height: 18),
              Text(
                'No Internet',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AppColors.darkText,
                  fontSize: context.font(compact ? 20 : 24),
                  fontWeight: FontWeight.w900,
                  letterSpacing: 0.2,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
