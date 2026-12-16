import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../data/models.dart';
import '../config/app_config.dart';
import '../files/xfile_upload.dart';
import '../retry/retry_with_backoff.dart';
import '../socket/socket_client.dart';
import 'cookie_transport.dart';
import 'authenticated_media.dart';

class AuthController extends ChangeNotifier {
  AuthController(this.socket);

  final SocketClient socket;
  final Dio dio = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 20),
      sendTimeout: const Duration(seconds: 20),
    ),
  );
  late final Future<void> _ready = sessionCookies.configure(dio);

  AppUser? user;
  bool loading = true;

  /// True when the last bootstrap could not reach the server. The cached user
  /// is kept in that case; a network failure is not a sign-out.
  bool offline = false;
  String? csrfToken;

  /// Executado antes de encerrar a sessão (ex.: cancelar push do aparelho).
  Future<void> Function()? beforeSignOut;
  Completer<bool>? _refreshCompleter;
  bool _refreshRejected = false;
  Object? _refreshFailure;

  String? takeMessage() => socket.takeLastMessage();

  static const _cachedUserKey = 'auth.cachedUser';

  Future<void> restoreCachedUser() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_cachedUserKey);
    if (raw == null) return;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        user = AppUser.fromJson(Map<String, dynamic>.from(decoded));
        notifyListeners();
      }
    } catch (_) {
      await prefs.remove(_cachedUserKey);
    }
  }

  /// Restores cookies, CSRF and the real session before releasing the app.
  ///
  /// [restoreCachedUser] may put a cached user on screen, but [loading] stays
  /// true until this finishes, so the router never mounts with cookies or CSRF
  /// still missing. A rejected session clears the cache; a network failure
  /// keeps it and retries automatically.
  Future<void> bootstrap() async {
    offline = false;
    socket.onAuthError = _refreshSession;
    socket.onBeforeRequest = _ensureSession;
    socket.onTicket = _createWsTicket;
    try {
      await _ready;
      await retryWithBackoff(
        _loadCsrf,
        delays: _bootRetryDelays,
        shouldRetry: _isRetryableNetworkError,
      );
      await retryWithBackoff(
        () => _loadCurrentUser(retry: true),
        delays: _bootRetryDelays,
        shouldRetry: _isRetryableNetworkError,
      );
    } catch (error) {
      if (_isSessionRejected(error)) {
        await _clearCachedSession();
      } else {
        offline = true;
      }
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  Future<void> login(
    String email,
    String password, {
    String? tenantSlug,
    String? invitationToken,
  }) async {
    final path = Uri.base.pathSegments;
    tenantSlug ??= Uri.base.queryParameters['tenantSlug'] ??
        (path.length >= 2 && path.first == 'f' ? path[1] : null);
    final response = await _post(
        '/auth/login',
        {
          'email': email.trim(),
          'password': password,
          if (tenantSlug != null) 'tenantSlug': tenantSlug,
          if (invitationToken != null && invitationToken.trim().isNotEmpty)
            'invitationToken': invitationToken.trim(),
        },
        retry: false);
    await _acceptSession(response);
  }

  Future<void> switchTenant(String tenantId) async {
    final response = await _post(
      '/auth/switch-tenant',
      {'tenantId': tenantId},
    );
    await _acceptSession(response);
  }

  Future<void> register(
    String name,
    String email,
    String password, {
    String? tenantSlug,
    String? invitationToken,
    bool? hideChurchContent,
  }) async {
    final path = Uri.base.pathSegments;
    tenantSlug ??= Uri.base.queryParameters['tenantSlug'] ??
        (path.length >= 2 && path.first == 'f' ? path[1] : null);
    invitationToken ??= Uri.base.queryParameters['invitation'];
    final response = await _post(
        '/auth/register',
        {
          'name': name.trim(),
          'email': email.trim(),
          'password': password,
          if (tenantSlug != null) 'tenantSlug': tenantSlug,
          if (invitationToken != null) 'invitationToken': invitationToken,
          if (hideChurchContent != null) 'hideChurchContent': hideChurchContent,
        },
        retry: false);
    await _acceptSession(response);
  }

  Future<void> updateMe({required String name}) async {
    final response = await _patch('/auth/me', {'name': name});
    _setUser(response['user']);
  }

  Future<void> updateNavigation({
    List<String>? footerItems,
    bool? showNotifications,
    bool? showChatIcon,
  }) async {
    final response = await _patch('/auth/navigation', {
      if (footerItems != null) 'footerItems': footerItems,
      if (showNotifications != null) 'showNotifications': showNotifications,
      if (showChatIcon != null) 'showChatIcon': showChatIcon,
    });
    _setUser(response['user']);
  }

  Future<void> refreshMe() => _loadCurrentUser(retry: true);

  Future<void> updateAvatar(XFile file) async {
    await _ready;
    final response = await _request(
      'POST',
      '/auth/avatar',
      data: FormData.fromMap({
        'file': await multipartFileFromXFile(file, filename: file.name),
      }),
    );
    _setUser(response['user']);
  }

  Future<void> signOut() async {
    try {
      await beforeSignOut?.call();
    } catch (_) {
      // O cancelamento de push é melhor esforço.
    }
    try {
      await _post('/auth/logout', const {}, retry: false);
    } catch (_) {
      // A sessão local ainda deve ser encerrada quando a rede falhar.
    }
    user = null;
    csrfToken = null;
    await clearAuthenticatedMediaHeaders();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_cachedUserKey);
    socket.disconnect();
    notifyListeners();
  }

  Future<void> _loadCurrentUser({required bool retry}) async {
    try {
      final response = await _get('/auth/me', retry: false);
      _setUser(response['user']);
      await refreshAuthenticatedMediaHeaders();
      await _reconnectSocket(force: true);
    } on DioException catch (error) {
      final status = error.response?.statusCode;
      if (retry && status == 401) {
        if (await _refreshSession()) {
          return _loadCurrentUser(retry: false);
        }
        if (_refreshRejected) return;
        final refreshFailure = _refreshFailure;
        if (refreshFailure != null) throw refreshFailure;
      }
      if (status == 401) {
        await _clearCachedSession();
        return;
      }
      rethrow;
    }
  }

  Future<void> _loadCsrf() async {
    final response = await _get('/auth/csrf', retry: false);
    csrfToken = response['csrfToken']?.toString();
    socket.csrfToken = csrfToken;
  }

  Future<bool> _refreshSession() async {
    final active = _refreshCompleter;
    if (active != null) return active.future;
    final completer = Completer<bool>();
    _refreshCompleter = completer;
    _refreshRejected = false;
    _refreshFailure = null;
    try {
      if (csrfToken == null) await _loadCsrf();
      Map<String, dynamic> response;
      try {
        response = await _post('/auth/refresh', const {}, retry: false);
      } on DioException catch (error) {
        if (error.response?.statusCode == 403) {
          // CSRF pode ter sido renovado em outra aba/instância do app.
          await _loadCsrf();
          response = await _post('/auth/refresh', const {}, retry: false);
        } else {
          rethrow;
        }
      }
      await _acceptSession(response);
      completer.complete(true);
      return true;
    } catch (error) {
      _refreshFailure = error;
      final status = error is DioException ? error.response?.statusCode : null;
      if (_isSessionRejected(error) || status == 400) {
        _refreshRejected = true;
        await _clearCachedSession();
      }
      completer.complete(false);
      return false;
    } finally {
      if (identical(_refreshCompleter, completer)) _refreshCompleter = null;
    }
  }

  Future<void> _clearCachedSession() async {
    final hadUser = user != null;
    user = null;
    csrfToken = null;
    socket.csrfToken = null;
    await clearAuthenticatedMediaHeaders();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_cachedUserKey);
    socket.disconnect();
    if (hadUser) notifyListeners();
  }

  Future<String?> _ensureSession() async {
    if (user == null) return null;
    return null;
  }

  Future<String?> _createWsTicket() async {
    try {
      final response = await _post('/auth/ws-ticket', const {}, retry: false);
      return response['ticket']?.toString();
    } catch (_) {
      return null;
    }
  }

  Future<void> _acceptSession(Map<String, dynamic> response) async {
    csrfToken = response['csrfToken']?.toString() ?? csrfToken;
    socket.csrfToken = csrfToken;
    _setUser(response['user']);
    await refreshAuthenticatedMediaHeaders();
    await _reconnectSocket(force: true);
  }

  void _setUser(Object? value) {
    if (value is! Map) return;
    final map = Map<String, dynamic>.from(value);
    user = AppUser.fromJson(map);
    unawaited(_cacheUser(map));
    notifyListeners();
  }

  Future<void> _cacheUser(Map<String, dynamic> value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_cachedUserKey, jsonEncode(value));
  }

  Future<void> _reconnectSocket({bool force = false}) async {
    final headers = await sessionCookies.headers(AppConfig.apiUri('/'));
    socket.connect(cookieHeader: headers['Cookie'], force: force);
  }

  static const _bootRetryDelays = [
    Duration(seconds: 1),
    Duration(seconds: 2),
  ];

  bool _isSessionRejected(Object error) {
    if (error is! DioException) return false;
    final status = error.response?.statusCode;
    return status == 401;
  }

  bool _isRetryableNetworkError(Object error) {
    if (error is! DioException) return false;
    final status = error.response?.statusCode;
    if (status == null) return true;
    if (status == 408 || status == 429) return true;
    return status >= 500;
  }

  Future<Map<String, dynamic>> _get(String path, {bool retry = true}) {
    return _request('GET', path, retry: retry);
  }

  Future<Map<String, dynamic>> _post(
    String path,
    Object data, {
    bool retry = true,
  }) {
    return _request('POST', path, data: data, retry: retry);
  }

  Future<Map<String, dynamic>> _patch(String path, Object data) {
    return _request('PATCH', path, data: data);
  }

  Future<Map<String, dynamic>> _request(
    String method,
    String path, {
    Object? data,
    bool retry = true,
  }) async {
    await _ready;
    try {
      final response = await dio.requestUri<Map<String, dynamic>>(
        AppConfig.apiUri(path),
        data: data,
        options: Options(
          method: method,
          headers: {
            'Accept': 'application/json',
            if (method != 'GET' && csrfToken != null) 'X-CSRF-Token': csrfToken,
          },
        ),
      );
      return _unwrap(response.data);
    } on DioException catch (error) {
      if (retry &&
          error.response?.statusCode == 401 &&
          await _refreshSession()) {
        return _request(method, path, data: data, retry: false);
      }
      rethrow;
    }
  }

  Map<String, dynamic> _unwrap(Map<String, dynamic>? body) {
    if (body == null) throw StateError('Resposta inválida do servidor.');
    final message = body['message'];
    if (message is String) socket.rememberMessage(message);
    final data = body['data'];
    return data is Map ? Map<String, dynamic>.from(data) : body;
  }
}

String authErrorMessage(Object error) {
  if (error is DioException) {
    final data = error.response?.data;
    final message = _messageFromResponseData(data);
    if (message != null && message.isNotEmpty) return message;
    if (error.message?.isNotEmpty == true) return error.message!;
  }
  return error.toString().replaceFirst('Exception: ', '');
}

String? _messageFromResponseData(Object? data) {
  if (data is Map) {
    final message = data['message'];
    if (message is String) return message;
    if (message is List) return message.join(', ');
    final error = data['error'];
    if (error is String) return error;
  }
  return null;
}
