import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

class ApiException implements Exception {
  final int statusCode;
  final String code;
  final String message;
  final bool isNetworkError;

  const ApiException({
    required this.statusCode,
    required this.code,
    required this.message,
    this.isNetworkError = false,
  });

  @override
  String toString() => 'ApiException($statusCode, $code): $message';
}

typedef IdTokenProvider = Future<String?> Function();

/// Authoritative runtime environment configuration for the API client.
class AppEnvironmentConfig {
  static const String neonApiBaseUrl = String.fromEnvironment(
    'NEON_API_BASE_URL',
    defaultValue: 'https://ghalyworld-church-manager.vercel.app/api',
  );

  static String resolveApiBaseUrl() {
    const defined = String.fromEnvironment('API_BASE_URL');
    return (defined.isNotEmpty ? defined : neonApiBaseUrl).replaceFirst(
      RegExp(r'/+$'),
      '',
    );
  }
}

class ChurchApiClient {
  final http.Client _http;
  final String baseUrl;
  final IdTokenProvider _getIdToken;
  final Future<void> Function()? _onUnauthorized;

  ChurchApiClient({
    http.Client? httpClient,
    String? baseUrlOverride,
    required IdTokenProvider getIdToken,
    Future<void> Function()? onUnauthorized,
  }) : this._internal(
         httpClient,
         baseUrlOverride,
         getIdToken,
         onUnauthorized,
       );

  ChurchApiClient._internal(
    http.Client? httpClient,
    String? baseUrlOverride,
    this._getIdToken,
    this._onUnauthorized,
  ) : _http = httpClient ?? http.Client(),
      baseUrl = baseUrlOverride ?? resolveDefaultApiBaseUrl();

  static String resolveDefaultApiBaseUrl() =>
      AppEnvironmentConfig.resolveApiBaseUrl();

  Future<Map<String, dynamic>> getJson(
    String path, {
    String? tenantId,
    Map<String, String>? query,
  }) async {
    return _send('GET', path, tenantId: tenantId, query: query);
  }

  Future<Map<String, dynamic>> postJson(
    String path, {
    String? tenantId,
    Map<String, dynamic>? body,
  }) async {
    return _send('POST', path, tenantId: tenantId, body: body);
  }

  Future<Map<String, dynamic>> postJsonWithHeaders(
    String path, {
    String? tenantId,
    Map<String, dynamic>? body,
    Map<String, String>? extraHeaders,
  }) async {
    return _send(
      'POST',
      path,
      tenantId: tenantId,
      body: body,
      extraHeaders: extraHeaders,
    );
  }

  Future<Map<String, dynamic>> patchJson(
    String path, {
    String? tenantId,
    Map<String, dynamic>? body,
  }) async {
    return _send('PATCH', path, tenantId: tenantId, body: body);
  }

  Future<Map<String, dynamic>> _send(
    String method,
    String path, {
    String? tenantId,
    Map<String, String>? query,
    Map<String, dynamic>? body,
    Map<String, String>? extraHeaders,
  }) async {
    final normalizedPath = path.startsWith('/') ? path : '/$path';
    final rawUri = baseUrl.startsWith('/')
        ? Uri.base.resolve('$baseUrl$normalizedPath')
        : Uri.parse('$baseUrl$normalizedPath');
    final uri = rawUri.replace(
      queryParameters: (query != null && query.isNotEmpty) ? query : null,
    );

    final headers = <String, String>{
      'content-type': 'application/json',
      ...?extraHeaders,
    };
    final token = await _getIdToken();
    if (token != null && token.isNotEmpty) {
      headers['authorization'] = 'Bearer $token';
    }
    if (tenantId != null && tenantId.isNotEmpty) {
      headers['x-tenant-id'] = tenantId;
    }

    http.Response resp;
    try {
      if (method == 'GET') {
        resp = await _http
            .get(uri, headers: headers)
            .timeout(const Duration(seconds: 15));
      } else if (method == 'POST') {
        resp = await _http
            .post(uri, headers: headers, body: jsonEncode(body ?? const {}))
            .timeout(const Duration(seconds: 20));
      } else if (method == 'PATCH') {
        resp = await _http
            .patch(uri, headers: headers, body: jsonEncode(body ?? const {}))
            .timeout(const Duration(seconds: 20));
      } else {
        throw ApiException(
          statusCode: 405,
          code: 'UNSUPPORTED_METHOD',
          message: 'Method $method unsupported',
        );
      }
    } catch (e) {
      if (e is ApiException) rethrow;
      if (kDebugMode) {
        debugPrint('[ChurchApiClient] Network error on $method ${uri.path}');
      }
      throw ApiException(
        statusCode: 0,
        code: 'NETWORK_UNREACHABLE',
        message: 'Could not reach server: $e',
        isNetworkError: true,
      );
    }

    if (resp.statusCode == 401 && token?.isNotEmpty == true) {
      await _onUnauthorized?.call();
    }

    Map<String, dynamic>? decoded;
    String? decodeError;
    if (resp.body.isNotEmpty) {
      try {
        final raw = jsonDecode(resp.body);
        if (raw is Map<String, dynamic>) {
          decoded = raw;
        } else {
          decodeError = 'Expected a JSON object response.';
        }
      } on FormatException {
        decodeError = 'The server returned invalid JSON.';
      }
    }

    if (resp.statusCode >= 200 && resp.statusCode < 300) {
      if (resp.statusCode == 204) return const {};
      if (decoded == null) {
        throw ApiException(
          statusCode: resp.statusCode,
          code: 'INVALID_RESPONSE',
          message: decodeError ?? 'The server returned an empty response.',
        );
      }
      return decoded;
    }

    final errObj = decoded?['error'] as Map<String, dynamic>?;
    final errCode = (errObj?['code'] ?? 'HTTP_${resp.statusCode}').toString();
    final errMsg =
        (errObj?['message'] ?? 'Request failed (${resp.statusCode}).')
            .toString();
    if (kDebugMode) {
      debugPrint(
        '[ChurchApiClient] HTTP ${resp.statusCode} ($errCode) on $method ${uri.path}',
      );
    }
    throw ApiException(
      statusCode: resp.statusCode,
      code: errCode,
      message: errMsg,
    );
  }
}
