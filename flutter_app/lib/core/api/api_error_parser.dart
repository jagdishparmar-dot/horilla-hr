import 'package:dio/dio.dart';

import 'api_exception.dart';

const _fallbackGeneric = 'Something went wrong. Please try again.';
const _fallbackOffline =
    'Cannot reach the server. Check your connection and try again.';
const _fallbackForbidden = "You don't have permission to do that.";
const _fallbackNotFound = "We couldn't find what you requested.";
const _fallbackThrottled = 'Too many attempts. Wait a moment and try again.';
const _fallbackLoginRejected = 'Those credentials were not accepted.';
const _fallbackSessionExpired = 'Your session expired. Please sign in again.';

const _summaryKeys = {'error', 'detail', 'message'};
const _nonFieldKeys = {'non_field_errors', 'nonFieldErrors'};

/// Walks DRF / Django-style error bodies into a single user-facing string.
///
/// Returns null when the body has no usable message text.
String? parseApiErrorBody(Object? data) {
  final parts = <String>[];
  _walkRoot(data, parts);
  if (parts.isEmpty) return null;
  return parts.join('\n');
}

void _walkRoot(Object? data, List<String> parts) {
  if (data == null) return;
  if (data is String) {
    final text = data.trim();
    if (text.isNotEmpty) parts.add(text);
    return;
  }
  if (data is List) {
    for (final item in data) {
      _appendMessages(item, parts, label: null);
    }
    return;
  }
  if (data is! Map) return;

  for (final key in ['error', 'detail', 'message']) {
    if (!data.containsKey(key)) continue;
    final before = parts.length;
    _appendMessages(data[key], parts, label: null);
    if (parts.length > before) return;
  }

  final nonField = data['non_field_errors'] ?? data['nonFieldErrors'];
  if (nonField != null) {
    _appendMessages(nonField, parts, label: null);
  }

  data.forEach((rawKey, value) {
    final key = rawKey?.toString() ?? '';
    if (key.isEmpty) return;
    if (_summaryKeys.contains(key) || _nonFieldKeys.contains(key)) return;
    _walkField(key, value, parts);
  });
}

void _walkField(String key, Object? value, List<String> parts) {
  if (value is Map) {
    value.forEach((nestedKey, nestedValue) {
      final nested = nestedKey?.toString() ?? '';
      if (nested.isEmpty) return;
      if (_nonFieldKeys.contains(nested) || _summaryKeys.contains(nested)) {
        _appendMessages(nestedValue, parts, label: null);
      } else {
        _walkField(nested, nestedValue, parts);
      }
    });
    return;
  }
  _appendMessages(value, parts, label: _humanizeField(key));
}

void _appendMessages(Object? value, List<String> parts, {required String? label}) {
  if (value == null) return;
  if (value is String) {
    final text = value.trim();
    if (text.isEmpty) return;
    parts.add(label == null ? text : '$label: $text');
    return;
  }
  if (value is List) {
    for (final item in value) {
      _appendMessages(item, parts, label: label);
    }
    return;
  }
  if (value is Map) {
    // Unexpected shape under a field — flatten without the parent label.
    value.forEach((k, v) {
      final nested = k?.toString() ?? '';
      if (nested.isEmpty) return;
      if (_nonFieldKeys.contains(nested) || _summaryKeys.contains(nested)) {
        _appendMessages(v, parts, label: null);
      } else {
        _walkField(nested, v, parts);
      }
    });
  }
}

String _humanizeField(String key) {
  final spaced = key
      .replaceAllMapped(RegExp(r'([a-z0-9])([A-Z])'), (m) => '${m[1]} ${m[2]}')
      .replaceAll(RegExp(r'[_\-]+'), ' ')
      .trim()
      .toLowerCase();
  if (spaced.isEmpty) return key;
  return '${spaced[0].toUpperCase()}${spaced.substring(1)}';
}

String messageFromDio(DioException e) {
  final server = parseApiErrorBody(e.response?.data);
  if (server != null) {
    if (_looksSensitive(server)) return _fallbackGeneric;
    return server;
  }

  final code = e.response?.statusCode;
  final offline =
      e.type == DioExceptionType.connectionError ||
      e.type == DioExceptionType.connectionTimeout ||
      e.type == DioExceptionType.sendTimeout ||
      e.type == DioExceptionType.receiveTimeout ||
      (e.type == DioExceptionType.unknown && e.response == null);
  if (offline) return _fallbackOffline;
  if (code == 401) {
    if (e.requestOptions.path.contains('/auth/login')) {
      return _fallbackLoginRejected;
    }
    return _fallbackSessionExpired;
  }
  if (code == 403) return _fallbackForbidden;
  if (code == 404) return _fallbackNotFound;
  if (code == 429) return _fallbackThrottled;
  return _fallbackGeneric;
}

/// Short copy for snackbars and error panels. Never returns a Dio dump.
String userFacingError(Object error) {
  if (error is DioException) return messageFromDio(error);
  if (error is ApiException) return error.message;
  var text = error.toString().trim();
  const prefix = 'Exception: ';
  if (text.startsWith(prefix)) text = text.substring(prefix.length).trim();
  if (text.startsWith('DioException') ||
      text.contains('API_BASE_URL') ||
      text.contains('runserver')) {
    return _fallbackOffline;
  }
  if (text.isEmpty ||
      text.contains('StackTrace') ||
      text.contains('#0 ') ||
      _looksSensitive(text)) {
    return _fallbackGeneric;
  }
  return text;
}

/// Tokens, Authorization headers, or JWT-shaped blobs must never reach the UI.
bool _looksSensitive(String text) {
  final lower = text.toLowerCase();
  if (lower.contains('bearer ') ||
      lower.contains('authorization:') ||
      lower.contains('refresh_token') ||
      lower.contains('access_token') ||
      lower.contains('password=') ||
      lower.contains('secret_key') ||
      lower.contains('traceback') ||
      lower.contains('exception value')) {
    return true;
  }
  return RegExp(r'eyJ[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+')
      .hasMatch(text);
}

Never throwApi(DioException e) {
  throw ApiException(messageFromDio(e), statusCode: e.response?.statusCode);
}
