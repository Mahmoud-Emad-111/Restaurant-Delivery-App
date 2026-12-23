import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'api_exception.dart';

class ApiClient {
  ApiClient({required this.baseUrl});

  final String baseUrl;
  final HttpClient _httpClient = HttpClient()
    ..connectionTimeout = const Duration(seconds: 15);

  String? token;

  Future<Map<String, dynamic>> get(
    String endpoint, {
    Map<String, String> query = const {},
  }) {
    return _request('GET', endpoint, query: query);
  }

  Future<Map<String, dynamic>> post(
    String endpoint, {
    Map<String, dynamic> body = const {},
    Map<String, String> headers = const {},
  }) {
    return _request('POST', endpoint, body: body, headers: headers);
  }

  Future<Map<String, dynamic>> patch(
    String endpoint, {
    Map<String, dynamic> body = const {},
  }) {
    return _request('PATCH', endpoint, body: body);
  }

  Future<Map<String, dynamic>> put(
    String endpoint, {
    Map<String, dynamic> body = const {},
  }) {
    return _request('PUT', endpoint, body: body);
  }

  Future<Map<String, dynamic>> _request(
    String method,
    String endpoint, {
    Map<String, String> query = const {},
    Map<String, dynamic>? body,
    Map<String, String> headers = const {},
  }) async {
    if (baseUrl.trim().isEmpty) {
      throw const ApiException(
        message: 'لم يتم ضبط عنوان API. شغّل التطبيق مع API_BASE_URL.',
      );
    }

    final normalizedBase = baseUrl.endsWith('/') ? baseUrl : '$baseUrl/';
    final normalizedEndpoint = endpoint.startsWith('/')
        ? endpoint.substring(1)
        : endpoint;
    final baseUri = Uri.tryParse(normalizedBase);

    if (baseUri == null || !baseUri.hasAuthority) {
      throw const ApiException(message: 'عنوان API غير صالح.');
    }

    final uri = baseUri
        .resolve(normalizedEndpoint)
        .replace(queryParameters: query.isEmpty ? null : query);

    try {
      final request = await _httpClient
          .openUrl(method, uri)
          .timeout(const Duration(seconds: 20));
      request.headers
        ..set(HttpHeaders.acceptHeader, 'application/json')
        ..set(HttpHeaders.contentTypeHeader, 'application/json');

      final currentToken = token;
      if (currentToken != null && currentToken.isNotEmpty) {
        request.headers.set(
          HttpHeaders.authorizationHeader,
          'Bearer $currentToken',
        );
      }
      for (final header in headers.entries) {
        request.headers.set(header.key, header.value);
      }
      if (body != null) {
        request.add(utf8.encode(jsonEncode(body)));
      }

      final response = await request.close().timeout(
        const Duration(seconds: 20),
      );
      final responseBody = await utf8.decoder
          .bind(response)
          .join()
          .timeout(const Duration(seconds: 20));

      Map<String, dynamic> decoded = {};
      if (responseBody.isNotEmpty) {
        final value = jsonDecode(responseBody);
        if (value is Map<String, dynamic>) {
          decoded = value;
        } else {
          throw const ApiException(message: 'استجابة الخادم بتنسيق غير متوقع.');
        }
      }

      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw _apiException(response.statusCode, decoded);
      }

      return decoded;
    } on ApiException {
      rethrow;
    } on SocketException {
      throw const ApiException(
        message: 'تعذر الاتصال بالخادم. تحقق من اتصال الإنترنت وحاول مجدداً.',
      );
    } on HttpException {
      throw const ApiException(
        message: 'تعذر إكمال الاتصال بالخادم. حاول مجدداً.',
      );
    } on TimeoutException {
      throw const ApiException(
        message: 'انتهت مهلة الاتصال بالخادم. حاول مجدداً.',
      );
    } on FormatException {
      throw const ApiException(message: 'تعذر قراءة استجابة الخادم.');
    }
  }

  ApiException _apiException(int statusCode, Map<String, dynamic> body) {
    final rawErrors = body['errors'];
    final errors = <String, List<String>>{};
    if (rawErrors is Map<String, dynamic>) {
      for (final entry in rawErrors.entries) {
        final value = entry.value;
        if (value is List) {
          errors[entry.key] = value.map((item) => item.toString()).toList();
        } else if (value != null) {
          errors[entry.key] = [value.toString()];
        }
      }
    }

    final message =
        body['message']?.toString() ??
        'تعذر إكمال الطلب (رمز الخطأ $statusCode).';

    return ApiException(
      statusCode: statusCode,
      message: message,
      validationErrors: errors,
    );
  }

  void close() {
    _httpClient.close(force: true);
  }
}
