class AppException implements Exception {
  final String message;
  final int? statusCode;
  final dynamic errors;
  final bool isNoInternet;

  const AppException(
    this.message, {
    this.statusCode,
    this.errors,
    this.isNoInternet = false,
  });

  factory AppException.unauthorized(String message) {
    return AppException(message, statusCode: 401);
  }

  factory AppException.forbidden(String message) {
    return AppException(message, statusCode: 403);
  }

  factory AppException.validation(String message, {dynamic errors}) {
    return AppException(message, statusCode: 422, errors: errors);
  }

  factory AppException.server(String message) {
    return AppException(message, statusCode: 500);
  }


  factory AppException.noInternet() {
    return const AppException(
      'No Internet',
      isNoInternet: true,
    );
  }

  factory AppException.unknown(String message, {int? statusCode}) {
    return AppException(message, statusCode: statusCode);
  }

  @override
  String toString() => message;
}
