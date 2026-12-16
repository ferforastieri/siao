import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../toast/toast_controller.dart';
import 'apk_downloader.dart';

const _latestReleaseApi =
    'https://api.github.com/repos/ferforastieri/siao/releases/latest';
const _latestReleasePage =
    'https://github.com/ferforastieri/siao/releases/latest';
const _releasePathPrefix = '/ferforastieri/siao/releases/';
const _cacheKey = 'update.latestRelease';
const _cacheCheckedAtKey = 'update.latestReleaseCheckedAt';
const _cacheTtl = Duration(hours: 6);

typedef ReleaseFetcher = Future<Map<String, dynamic>?> Function();
typedef InstalledVersionReader = Future<String?> Function();
typedef LinkOpener = Future<bool> Function(Uri uri);

class ReleaseInfo {
  const ReleaseInfo({
    required this.version,
    required this.pageUrl,
    this.apkUrl,
  });

  final String version;
  final String pageUrl;
  final String? apkUrl;

  String get downloadUrl => apkUrl ?? pageUrl;
}

bool _isAllowedReleaseUrl(String? value, {required bool apk}) {
  if (value == null) return false;
  final uri = Uri.tryParse(value.trim());
  if (uri == null || uri.scheme != 'https') return false;
  if (uri.host.toLowerCase() != 'github.com') return false;
  if (uri.userInfo.isNotEmpty) return false;
  if (!uri.path.startsWith(_releasePathPrefix)) return false;
  if (apk && !uri.path.toLowerCase().endsWith('.apk')) return false;
  return true;
}

ReleaseInfo? parseLatestRelease(Map<String, dynamic> json) {
  final tag = (json['tag_name'] as String?)?.trim();
  final name = (json['name'] as String?)?.trim();
  final assets = json['assets'];

  String? apkUrl;
  String? assetVersion;
  if (assets is List) {
    for (final asset in assets) {
      if (asset is! Map) continue;
      final assetName = (asset['name'] as String?)?.trim() ?? '';
      final url = asset['browser_download_url'];
      if (assetName.toLowerCase().endsWith('.apk')) {
        assetVersion ??= _semverFrom(assetName);
        if (url is String && _isAllowedReleaseUrl(url, apk: true)) {
          if (assetName == 'app-release.apk') {
            apkUrl = url.trim();
          } else {
            apkUrl ??= url.trim();
          }
        }
      }
    }
  }

  final version = _semverFrom(tag) ?? _semverFrom(name) ?? assetVersion;
  if (version == null) return null;

  final rawPage = json['html_url'];
  final page = rawPage is String && _isAllowedReleaseUrl(rawPage, apk: false)
      ? rawPage.trim()
      : _latestReleasePage;
  return ReleaseInfo(
    version: version,
    pageUrl: page,
    apkUrl: apkUrl,
  );
}

String? _semverFrom(String? value) {
  if (value == null || value.trim().isEmpty) return null;
  final match = RegExp(r'(\d+(?:\.\d+){2,3})').firstMatch(value);
  return match?.group(1);
}

String normalizeVersion(String value) =>
    value.trim().replaceFirst(RegExp(r'^[vV]'), '');

bool isNewerVersion(String candidate, String installed) {
  final candidateParts = _versionParts(candidate);
  final installedParts = _versionParts(installed);
  final length = candidateParts.length > installedParts.length
      ? candidateParts.length
      : installedParts.length;

  for (var index = 0; index < length; index++) {
    final candidatePart =
        index < candidateParts.length ? candidateParts[index] : 0;
    final installedPart =
        index < installedParts.length ? installedParts[index] : 0;
    if (candidatePart != installedPart) {
      return candidatePart > installedPart;
    }
  }
  return false;
}

List<int> _versionParts(String value) {
  final core = normalizeVersion(value).split('+').first.split('-').first;
  return [
    for (final part in core.split('.')) int.tryParse(part) ?? 0,
  ];
}

/// Consulta a última release do GitHub sem bloquear a inicialização.
///
/// A checagem só faz sentido para o APK Android. Falhas de rede, limite de
/// requisições ou respostas inesperadas são silenciosas.
class UpdateChecker extends ChangeNotifier {
  UpdateChecker({
    required this.toast,
    ReleaseFetcher? fetchRelease,
    InstalledVersionReader? installedVersion,
    LinkOpener? openLink,
  })  : _fetchRelease = fetchRelease ?? _fetchLatestRelease,
        _installedVersion = installedVersion ?? _readInstalledVersion,
        _openLink = openLink ?? openUpdateDownload,
        _useCache = fetchRelease == null;

  final ToastController toast;
  final ReleaseFetcher _fetchRelease;
  final InstalledVersionReader _installedVersion;
  final LinkOpener _openLink;
  final bool _useCache;
  final Set<String> _notifiedVersions = {};
  bool _checking = false;
  bool _disposed = false;

  ReleaseInfo? latestRelease;
  String? installedVersion;
  bool checking = false;

  static bool get supportsApkUpdates =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  bool get updateAvailable {
    final release = latestRelease;
    final installed = installedVersion;
    if (release == null || installed == null || installed.trim().isEmpty) {
      return false;
    }
    return isNewerVersion(release.version, installed);
  }

  Future<void> check({bool force = false}) async {
    if (_checking) return;
    _checking = true;
    checking = true;
    _notify();
    try {
      final installed =
          (installedVersion ??= (await _installedVersion())?.trim()) ?? '';
      if (installed.isEmpty) return;

      Map<String, dynamic>? json;
      if (!force && _useCache) {
        json = await _readCachedRelease();
      }
      if (json == null) {
        try {
          json = await _fetchRelease();
        } catch (_) {
          json = null;
        }
        if (json != null && _useCache) {
          await _writeCachedRelease(json);
        }
      }
      if (json == null) return;

      final release = parseLatestRelease(json);
      if (release == null) return;
      latestRelease = release;
      if (!isNewerVersion(release.version, installed)) return;
      if (!_notifiedVersions.add(release.version)) return;

      toast.info(
        'Nova versão ${release.version} do Sião disponível.',
        actionLabel: 'Baixar',
        duration: const Duration(seconds: 9),
        onAction: () => unawaited(_openSafely(Uri.parse(release.downloadUrl))),
      );
    } catch (_) {
      // A atualização é um aviso opcional. Nunca interrompe a abertura do app.
    } finally {
      _checking = false;
      checking = false;
      _notify();
    }
  }

  /// Inicia o download direto do APK quando há uma atualização pendente.
  Future<bool> downloadUpdate() async {
    var release = latestRelease;
    if (release == null || !updateAvailable) {
      await check(force: true);
      release = latestRelease;
    }
    if (release == null) {
      toast.error('Não foi possível verificar a atualização.');
      return false;
    }
    if (!updateAvailable) {
      toast.info('Você já está na versão mais recente.');
      return false;
    }
    final opened = await _openSafely(Uri.parse(release.downloadUrl));
    if (opened) {
      toast.info(
        'Download do APK iniciado. Acompanhe a notificação para instalar.',
      );
    } else {
      toast.error('Não foi possível iniciar o download do APK.');
    }
    return opened;
  }

  Future<bool> _openSafely(Uri uri) async {
    try {
      return await _openLink(uri);
    } catch (_) {
      return false;
    }
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  static Future<Map<String, dynamic>?> _readCachedRelease() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final checkedAt = prefs.getInt(_cacheCheckedAtKey);
      if (checkedAt == null) return null;
      if (DateTime.now().millisecondsSinceEpoch - checkedAt >
          _cacheTtl.inMilliseconds) {
        return null;
      }
      final raw = prefs.getString(_cacheKey);
      if (raw == null || raw.isEmpty) return null;
      final decoded = jsonDecode(raw);
      if (decoded is Map) return Map<String, dynamic>.from(decoded);
    } catch (_) {
      // Cache opcional: em caso de falha, consulta o GitHub.
    }
    return null;
  }

  static Future<void> _writeCachedRelease(Map<String, dynamic> json) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_cacheKey, jsonEncode(json));
      await prefs.setInt(
        _cacheCheckedAtKey,
        DateTime.now().millisecondsSinceEpoch,
      );
    } catch (_) {
      // Sem cache persistente o app continua funcionando normalmente.
    }
  }

  static Future<Map<String, dynamic>?> _fetchLatestRelease() async {
    final response = await http.get(
      Uri.parse(_latestReleaseApi),
      headers: const {
        'Accept': 'application/vnd.github+json',
        'User-Agent': 'Siao-App',
      },
    ).timeout(const Duration(seconds: 8));

    if (response.statusCode != 200) return null;
    final decoded = jsonDecode(response.body);
    return decoded is Map<String, dynamic> ? decoded : null;
  }

  static Future<String?> _readInstalledVersion() async {
    final info = await PackageInfo.fromPlatform();
    return info.version;
  }
}
