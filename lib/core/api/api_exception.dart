class ApiException implements Exception {
  const ApiException({
    required this.message,
    this.statusCode,
    this.validationErrors = const {},
  });

  final String message;
  final int? statusCode;
  final Map<String, List<String>> validationErrors;

  String get userMessage {
    for (final messages in validationErrors.values) {
      if (messages.isNotEmpty) {
        return messages.first;
      }
    }

    return message;
  }

  @override
  String toString() => message;
}
