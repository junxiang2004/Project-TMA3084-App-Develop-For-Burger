class AppError implements Exception {
  final String code;
  final String message;
  final bool retryable;

  const AppError({
    required this.code,
    required this.message,
    this.retryable = false,
  });

  @override
  String toString() => message;
}
