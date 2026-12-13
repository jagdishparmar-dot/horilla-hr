import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_exception.dart';
import '../../core/api/dio_client.dart';
import '../../core/server_url_provider.dart';
import '../../core/storage/token_storage.dart';
import 'models.dart';

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  // Resolve Dio lazily so session restore can start without creating the
  // API client before a server URL is configured.
  return AuthRepository(
    dioFactory: () => ref.read(dioProvider),
    storage: ref.watch(tokenStorageProvider),
    serverReady: () => ref.read(serverUrlProvider).isReady,
  );
});

class AuthRepository {
  AuthRepository({
    Dio? dio,
    Dio Function()? dioFactory,
    required TokenStorage storage,
    Dio? logoutDio,
    bool Function()? serverReady,
  }) : _dio = dio,
       _dioFactory = dioFactory,
       _storage = storage,
       _logoutDio = logoutDio,
       _serverReady = serverReady;

  final Dio? _dio;
  final Dio Function()? _dioFactory;
  final TokenStorage _storage;
  final bool Function()? _serverReady;

  /// No Authorization header and no refresh interceptor. Logout only needs
  /// the refresh token in the body, so an expired access token is irrelevant.
  final Dio? _logoutDio;

  Dio get _client {
    final existing = _dio;
    if (existing != null) return existing;
    final factory = _dioFactory;
    if (factory == null) {
      throw ApiException('Connect to your server before continuing.');
    }
    return factory();
  }

  bool get _canReachServer => _serverReady?.call() ?? (_dio != null);

  Future<AuthSession> login({
    required String username,
    required String password,
  }) async {
    try {
      final response = await _client.post(
        '/auth/login/',
        data: {'username': username, 'password': password},
      );
      final data = response.data;
      if (data is! Map) {
        throw ApiException('Sign-in did not return a session. Try again.');
      }
      final json = Map<String, dynamic>.from(data);
      final access = json['access'];
      final refresh = json['refresh'];
      if (access is! String ||
          access.isEmpty ||
          refresh is! String ||
          refresh.isEmpty) {
        throw ApiException('Sign-in did not return a session. Try again.');
      }
      final session = AuthSession.fromLoginJson(json);
      await _storage.saveTokens(access: access, refresh: refresh);
      await _storage.saveSessionSnapshot(session.toStorageJson());
      return session;
    } on DioException catch (e) {
      throwApi(e);
    }
  }

  Future<bool> hasSession() async {
    final access = await _storage.readAccess();
    final refresh = await _storage.readRefresh();
    return access != null &&
        access.isNotEmpty &&
        refresh != null &&
        refresh.isNotEmpty;
  }

  /// Tokens plus the last login snapshot (role, employee id). Null if signed out.
  Future<AuthSession?> restoreSession() async {
    if (!await hasSession()) return null;
    final snap = await _storage.readSessionSnapshot();
    if (snap == null) return null;
    return AuthSession.fromStorageJson(snap);
  }

  Future<void> persistSession(AuthSession session) =>
      _storage.saveSessionSnapshot(session.toStorageJson());

  /// Refills role/permissions when the snapshot is missing (older installs).
  Future<Capabilities> fetchCapabilities() async {
    if (!_canReachServer) {
      throw ApiException('Connect to your server before continuing.');
    }
    try {
      final response = await _client.get('/base/capabilities/');
      final data = response.data;
      if (data is Map<String, dynamic>) {
        return Capabilities.fromJson(data);
      }
      if (data is Map) {
        return Capabilities.fromJson(Map<String, dynamic>.from(data));
      }
      return Capabilities.empty;
    } on DioException catch (e) {
      throwApi(e);
    }
  }

  Future<void> logout() async {
    final owned = _logoutDio == null;
    final plain = _logoutDio ?? newPlainDio();
    try {
      final refresh = await _storage.readRefresh();
      if (refresh != null && refresh.isNotEmpty) {
        await plain.post('/auth/logout/', data: {'refresh': refresh});
      }
    } catch (_) {
      // Best-effort revoke; always clear local tokens.
    } finally {
      if (owned) plain.close();
      await clearLocalSession();
    }
  }

  Future<void> clearLocalSession() async {
    try {
      await _storage.clear();
    } catch (_) {}
  }

  /// Emails the web password-reset link. [identifier] is a username or email.
  Future<String> requestPasswordReset(String identifier) async {
    final owned = _logoutDio == null;
    final dio = _logoutDio ?? newPlainDio();
    try {
      final response = await dio.post(
        '/auth/forgot-password/',
        data: {'email': identifier},
      );
      final data = response.data;
      if (data is Map) {
        final message = data['message'];
        if (message is String && message.trim().isNotEmpty) {
          return message.trim();
        }
      }
      return 'If an account exists, a reset link has been sent.';
    } on DioException catch (e) {
      throwApi(e);
    } finally {
      if (owned) dio.close();
    }
  }
}
