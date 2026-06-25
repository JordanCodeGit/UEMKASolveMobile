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
  static const String googleLogin = '/mobile/google-login';
  static const String forgotPassword = '/mobile/forgot-password';
  static const String resetPassword = '/mobile/reset-password';

  // Members / Anggota Staff
  static const String members = '/mobile/members';
  static String memberById(int id) => '/mobile/members/$id';

  // Dashboard
  static const String dashboard = '/dashboard';

  // Transactions
  static const String transactions = '/transactions';
  static String transactionById(int id) => '/transactions/$id';
  static String transactionStatus(int id) => '/transactions/$id/status';
  static String transactionReceipt(int id) => '/transactions/$id/receipt';

  // Categories
  static const String categories = '/categories';
  static String categoryById(int id) => '/categories/$id';



  // Notifications / FCM
  static const String deviceToken = '/device-token';
  static const String notifications = '/notifications';
  static const String notificationUnreadCount = '/notifications/unread-count';
  static const String notificationReadAll = '/notifications/read-all';
  static String notificationMarkRead(int id) => '/notifications/$id/read';
  static const String flaggedNotifications = '/transactions/flagged-notifications';

  // Profile Akun
  static const String profile = '/profile';
  static const String profileUpdate = '/profile/update';
  static const String changePassword = '/profile/change-password';

  // Profile Usaha Mobile
  static const String businessProfileUpdate = '/mobile/profile/update-usaha';

  // Report / PDF
  static const String reportDownload = '/report/download';

  // OCR Gemini
  static const String ocrScan = '/ocr/scan';

  // Setup bisnis pertama kali
  static const String setupBusiness = '/setup-perusahaan';
}