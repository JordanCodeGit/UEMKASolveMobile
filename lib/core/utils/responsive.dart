import 'dart:math' as math;

import 'package:flutter/material.dart';

extension UemkaResponsive on BuildContext {
  Size get screenSize => MediaQuery.sizeOf(this);
  double get screenWidth => screenSize.width;
  double get screenHeight => screenSize.height;

  bool get isCompactWidth => screenWidth < 360;
  bool get isSmallPhone => screenWidth < 380 || screenHeight < 720;

  double scaleWidth(
    double value, {
    double minFactor = 0.90,
    double maxFactor = 1.12,
  }) {
    final factor = (screenWidth / 390).clamp(minFactor, maxFactor).toDouble();
    return value * factor;
  }

  double scaleHeight(
    double value, {
    double minFactor = 0.82,
    double maxFactor = 1.08,
  }) {
    final factor = (screenHeight / 844).clamp(minFactor, maxFactor).toDouble();
    return value * factor;
  }

  double font(
    double value, {
    double minFactor = 1.02,
    double maxFactor = 1.10,
  }) {
    final factor = (screenWidth / 390).clamp(minFactor, maxFactor).toDouble();
    return value * factor;
  }

  EdgeInsets pagePadding({
    double top = 16,
    double bottom = 120,
  }) {
    final horizontal = screenWidth < 360 ? 16.0 : 20.0;
    return EdgeInsets.fromLTRB(
      horizontal,
      scaleHeight(top, minFactor: 0.85),
      horizontal,
      bottom + math.max(0, MediaQuery.paddingOf(this).bottom * 0.35),
    );
  }
}
