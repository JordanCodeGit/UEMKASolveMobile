import 'package:flutter/material.dart';

import '/core/constants/app_colors.dart';

enum AppPopupType {
  success,
  error,
  warning,
  info,
}

class AppPopup {
  static Future<void> show(
    BuildContext context, {
    required String title,
    required String message,
    AppPopupType type = AppPopupType.info,
    String buttonText = 'OK',
  }) async {
    final config = _getConfig(type);

    await showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (context) {
        return Dialog(
          insetPadding: const EdgeInsets.symmetric(horizontal: 28),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 28, 24, 22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 72,
                  height: 72,
                  decoration: BoxDecoration(
                    color: config.color.withOpacity(0.12),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    config.icon,
                    color: config.color,
                    size: 42,
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: AppColors.darkText,
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  _cleanMessage(message),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: AppColors.softText,
                    fontSize: 14,
                    height: 1.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 26),
                SizedBox(
                  width: double.infinity,
                  height: 46,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: type == AppPopupType.success ||
                              type == AppPopupType.info
                          ? AppColors.primaryGradient
                          : null,
                      color: type == AppPopupType.error ||
                              type == AppPopupType.warning
                          ? config.color
                          : null,
                      borderRadius: BorderRadius.circular(24),
                    ),
                    child: ElevatedButton(
                      onPressed: () => Navigator.of(context).pop(),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.transparent,
                        shadowColor: Colors.transparent,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(24),
                        ),
                      ),
                      child: Text(
                        buttonText,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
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
  }

  static Future<void> success(
    BuildContext context, {
    required String title,
    required String message,
    String buttonText = 'OK',
  }) {
    return show(
      context,
      title: title,
      message: message,
      type: AppPopupType.success,
      buttonText: buttonText,
    );
  }

  static Future<void> error(
    BuildContext context, {
    required String title,
    required String message,
    String buttonText = 'OK',
  }) {
    return show(
      context,
      title: title,
      message: message,
      type: AppPopupType.error,
      buttonText: buttonText,
    );
  }

  static Future<void> warning(
    BuildContext context, {
    required String title,
    required String message,
    String buttonText = 'OK',
  }) {
    return show(
      context,
      title: title,
      message: message,
      type: AppPopupType.warning,
      buttonText: buttonText,
    );
  }

  static String _cleanMessage(String message) {
    return message
        .replaceFirst('Exception: ', '')
        .replaceFirst('AppException: ', '')
        .trim();
  }

  static _PopupConfig _getConfig(AppPopupType type) {
    switch (type) {
      case AppPopupType.success:
        return const _PopupConfig(
          icon: Icons.check_circle_outline_rounded,
          color: AppColors.success,
        );
      case AppPopupType.error:
        return const _PopupConfig(
          icon: Icons.error_outline_rounded,
          color: AppColors.danger,
        );
      case AppPopupType.warning:
        return const _PopupConfig(
          icon: Icons.warning_amber_rounded,
          color: AppColors.warning,
        );
      case AppPopupType.info:
        return const _PopupConfig(
          icon: Icons.info_outline_rounded,
          color: AppColors.blue,
        );
    }
  }
}

class _PopupConfig {
  final IconData icon;
  final Color color;

  const _PopupConfig({
    required this.icon,
    required this.color,
  });
}
