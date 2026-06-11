class ApiConstants {
  static const String baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://uemkasolve.my.id/api',
  );

  // Auth
  // Mobile login/logout/user dibuat terpisah agar tidak mengganggu auth web/session.
  static const String register = '/mobile/register';
  static const String login = '/mobile/login';
  static const String logout = '/mobile/logout';
  static const String user = '/mobile/user';
  static const String resendVerification = '/mobile/resend-verification';
  static const String setRole = '/mobile/role';
  static const String googleLogin = '/mobile/google-login';
  static const String forgotPassword = '/mobile/forgot-password';
  static const String resetPassword = '/mobile/reset-password';

  // Dashboard
  static const String dashboard = '/dashboard';

  // Transactions
  static const String transactions = '/transactions';
  static String transactionById(int id) => '/transactions/$id';
  static String transactionStatus(int id) => '/transactions/$id/status';

  // Categories
  static const String categories = '/categories';
  static String categoryById(int id) => '/categories/$id';

  // Profile
  static const String profile = '/profile';
  static const String profileUpdate = '/profile/update';
  static const String changePassword = '/profile/change-password';

  // OCR Gemini
  static const String ocrScan = '/ocr/scan';

  // Setup bisnis
  static const String setupBusiness = '/setup-perusahaan';
}
