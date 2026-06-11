import 'package:flutter/material.dart';

class AppColors {
  static const blue = Color(0xFF2D9BF0);
  static const teal = Color(0xFF48D6B2);

  static const darkText = Color(0xFF333333);
  static const softText = Color(0xFF8A8A8A);
  static const inputBg = Color(0xFFF2F2F2);
  static const border = Color(0xFFE5E5E5);

  static const success = Color(0xFF22C55E);
  static const danger = Color(0xFFEF4444);
  static const warning = Color(0xFFF59E0B);

  static const primaryGradient = LinearGradient(
    colors: [blue, teal],
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
  );
}
