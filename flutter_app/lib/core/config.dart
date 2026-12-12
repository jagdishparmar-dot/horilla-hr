import 'package:flutter/foundation.dart';

/// ClockMe API configuration.
///
/// The live base URL is stored on device and applied at startup. CLI / live
/// API tests may still pass `--dart-define=API_BASE_URL=...`.
class AppConfig {
  AppConfig._();

  static const definedApiBaseUrl = String.fromEnvironment('API_BASE_URL');

  static String? _runtimeApiBaseUrl;

  /// Last applied API root, used by Dio and relative media URLs.
  static String get apiBaseUrl {
    final runtime = _runtimeApiBaseUrl;
    if (runtime != null && runtime.isNotEmpty) return runtime;
    if (definedApiBaseUrl.isNotEmpty) {
      return ServerUrl.normalize(definedApiBaseUrl);
    }
    throw StateError('Server URL is not configured');
  }

  static bool get isConfigured {
    final runtime = _runtimeApiBaseUrl;
    if (runtime != null && runtime.isNotEmpty) return true;
    return definedApiBaseUrl.isNotEmpty;
  }

  /// Origin without `/api/v1` — used to resolve relative media URLs.
  static String get mediaOrigin {
    if (!isConfigured) return '';
    return ServerUrl.mediaOrigin(apiBaseUrl);
  }

  static void apply(String apiBaseUrl) {
    _runtimeApiBaseUrl = apiBaseUrl;
  }

  static void clear() {
    _runtimeApiBaseUrl = null;
  }
}

/// Parse, trim, and normalize a ClockMe server address to an `/api/v1` root.
class ServerUrl {
  ServerUrl._();

  static const apiSuffix = '/api/v1';

  /// Returns a canonical `https://…/api/v1` URL.
  ///
  /// Cleartext is accepted only when [allowPrivateCleartext] is true, and
  /// only for loopback or private LAN hosts. Release builds pass false via
  /// [kDebugMode]. Throws [FormatException] with a short, user-facing message.
  static String normalize(String raw, {bool? allowPrivateCleartext}) {
    final allowHttp = allowPrivateCleartext ?? kDebugMode;
    var text = raw.trim();
    if (text.isEmpty) {
      throw const FormatException('Enter your server address.');
    }
    text = text.replaceAll(RegExp(r'\s+'), '');

    final hasScheme = text.contains('://');
    if (!hasScheme) {
      // Debug builds default private hosts to http for a local runserver.
      // Release and profile always default to https.
      final probe = Uri.tryParse('https://$text');
      final host = probe?.host ?? '';
      final useHttp = allowHttp && _isPrivateOrLoopbackHost(host);
      text = useHttp ? 'http://$text' : 'https://$text';
    }

    final uri = Uri.tryParse(text);
    if (uri == null || uri.host.isEmpty) {
      throw const FormatException('That does not look like a valid address.');
    }
    final scheme = uri.scheme.toLowerCase();
    if (scheme != 'https' && scheme != 'http') {
      throw const FormatException('Use an https:// address.');
    }
    if (scheme == 'http' &&
        !(allowHttp && _isPrivateOrLoopbackHost(uri.host))) {
      throw const FormatException('Use https:// (secure connections only).');
    }
    if (uri.userInfo.isNotEmpty) {
      throw const FormatException('Do not include a username in the address.');
    }

    var path = uri.path;
    while (path.endsWith('/')) {
      path = path.substring(0, path.length - 1);
    }
    if (!_hasApiSuffix(path)) {
      path = '$path$apiSuffix';
    }

    return Uri(
      scheme: scheme,
      host: uri.host.toLowerCase(),
      port: uri.hasPort ? uri.port : null,
      path: path,
    ).toString();
  }

  /// Loopback, `*.localhost` (RFC 6761), Android emulator host-loopback,
  /// and RFC1918 private IPv4.
  static bool _isPrivateOrLoopbackHost(String host) {
    final h = host.toLowerCase();
    if (h == 'localhost' ||
        h.endsWith('.localhost') ||
        h == '127.0.0.1' ||
        h == '::1' ||
        h == '10.0.2.2') {
      return true;
    }
    final parts = h.split('.');
    if (parts.length != 4) return false;
    final nums = <int>[];
    for (final part in parts) {
      final n = int.tryParse(part);
      if (n == null || n < 0 || n > 255) return false;
      nums.add(n);
    }
    if (nums[0] == 10) return true;
    if (nums[0] == 192 && nums[1] == 168) return true;
    if (nums[0] == 172 && nums[1] >= 16 && nums[1] <= 31) return true;
    return false;
  }

  static bool isValid(String raw) {
    try {
      normalize(raw);
      return true;
    } on FormatException {
      return false;
    }
  }

  static String mediaOrigin(String apiBaseUrl) {
    final uri = Uri.parse(apiBaseUrl);
    final path = uri.path.replaceAll(RegExp(r'/api/v1/?$'), '');
    return uri
        .replace(path: path.isEmpty ? '' : path)
        .toString()
        .replaceAll(RegExp(r'/$'), '');
  }

  /// User-facing host, without the `/api/v1` suffix the client appends.
  static String display(String? apiBaseUrl) {
    if (apiBaseUrl == null || apiBaseUrl.trim().isEmpty) return '';
    try {
      return mediaOrigin(normalize(apiBaseUrl));
    } on FormatException {
      return apiBaseUrl.trim();
    }
  }

  static bool _hasApiSuffix(String path) =>
      path == apiSuffix || path.endsWith(apiSuffix);
}
