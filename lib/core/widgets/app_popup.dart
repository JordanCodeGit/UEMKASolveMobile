import 'package:flutter/material.dart';

import '/core/constants/app_colors.dart';
import '/core/utils/responsive.dart';

enum AppPopupType {
  success,
  error,
  warning,
  info,
  noInternet,
}

class AppPopup {
  static Future<void> show(
    BuildContext context, {
    required String title,
    required String message,
    AppPopupType type = AppPopupType.info,
    String buttonText = 'OK',
  }) async {
    final isNoInternet = _isNoInternetMessage(message) || _isNoInternetMessage(title);
    final effectiveType = isNoInternet ? AppPopupType.noInternet : type;
    final effectiveTitle = isNoInternet ? 'No Internet' : title;
    final effectiveMessage = isNoInternet ? '' : message;
    final config = _getConfig(effectiveType);
    final cleanedMessage = _cleanMessage(effectiveMessage);
    final showMessage = cleanedMessage.isNotEmpty;

    await showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (context) {
        final maxHeight = MediaQuery.sizeOf(context).height * 0.78;
        final inset = context.screenWidth < 360 ? 18.0 : 28.0;
        final iconSize = context.isSmallPhone ? 62.0 : 72.0;

        return Dialog(
          insetPadding: EdgeInsets.symmetric(horizontal: inset),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
          ),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: maxHeight,
              maxWidth: 430,
            ),
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                context.isSmallPhone ? 20 : 24,
                context.isSmallPhone ? 24 : 28,
                context.isSmallPhone ? 20 : 24,
                22,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: iconSize,
                    height: iconSize,
                    decoration: BoxDecoration(
                      color: config.color.withValues(alpha: 0.12),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      config.icon,
                      color: config.color,
                      size: iconSize * 0.58,
                    ),
                  ),
                  const SizedBox(height: 18),
                  Text(
                    effectiveTitle,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: AppColors.darkText,
                      fontSize: context.font(20),
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  if (showMessage) ...[
                    const SizedBox(height: 10),
                    Flexible(
                      child: SingleChildScrollView(
                        child: Text(
                          cleanedMessage,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: AppColors.softText,
                            fontSize: context.font(14),
                            height: 1.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ],
                  SizedBox(height: showMessage ? 24 : 28),
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: effectiveType == AppPopupType.success ||
                                effectiveType == AppPopupType.info
                            ? AppColors.primaryGradient
                            : null,
                        color: effectiveType == AppPopupType.error ||
                                effectiveType == AppPopupType.warning ||
                                effectiveType == AppPopupType.noInternet
                            ? config.color
                            : null,
                        borderRadius: BorderRadius.circular(26),
                      ),
                      child: ElevatedButton(
                        onPressed: () => Navigator.of(context).pop(),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.transparent,
                          shadowColor: Colors.transparent,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(26),
                          ),
                        ),
                        child: Text(
                          buttonText,
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: context.font(14),
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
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


  static Future<void> noInternet(
    BuildContext context, {
    String buttonText = 'OK',
  }) {
    return show(
      context,
      title: 'No Internet',
      message: '',
      type: AppPopupType.noInternet,
      buttonText: buttonText,
    );
  }

  static bool _isNoInternetMessage(String value) {
    final normalized = value.toLowerCase().replaceAll('-', ' ').trim();
    return normalized == 'no internet' ||
        normalized.contains('no internet') ||
        normalized.contains('tidak ada internet') ||
        normalized.contains('tidak terhubung internet') ||
        normalized.contains('koneksi internet') ||
        normalized.contains('connection timeout') ||
        normalized.contains('connection error');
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
      case AppPopupType.noInternet:
        return const _PopupConfig(
          icon: Icons.signal_wifi_connected_no_internet_4_rounded,
          color: AppColors.danger,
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
