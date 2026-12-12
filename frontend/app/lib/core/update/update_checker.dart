import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../toast/toast_controller.dart';

const _latestReleaseApi =
    'https://api.github.com/repos/ferforastieri/siao/releases/latest';
const _latestReleasePage =
    'https://github.com/ferforastieri/siao/releases/latest';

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
        if (url is String && url.trim().isNotEmpty) {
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

  final page = (json['html_url'] as String?)?.trim();
  return ReleaseInfo(
    version: version,
    pageUrl: page?.isNotEmpty == true ? page! : _latestReleasePage,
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
/// Qualquer falha de rede, limite de requisições ou resposta inesperada é
/// silenciosa: o app continua funcionando normalmente.
class UpdateChecker {
  UpdateChecker({
    required this.toast,
    ReleaseFetcher? fetchRelease,
    InstalledVersionReader? installedVersion,
    LinkOpener? openLink,
  })  : _fetchRelease = fetchRelease ?? _fetchLatestRelease,
        _installedVersion = installedVersion ?? _readInstalledVersion,
        _openLink = openLink ?? _launch;

  final ToastController toast;
  final ReleaseFetcher _fetchRelease;
  final InstalledVersionReader _installedVersion;
  final LinkOpener _openLink;
  final Set<String> _notifiedVersions = {};
  bool _checking = false;

  Future<void> check() async {
    if (_checking) return;
    _checking = true;
    try {
      final installed = await _installedVersion();
      if (installed == null || installed.trim().isEmpty) return;

      final json = await _fetchRelease();
      if (json == null) return;

      final release = parseLatestRelease(json);
      if (release == null) return;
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
    }
  }

  Future<void> _openSafely(Uri uri) async {
    try {
      await _openLink(uri);
    } catch (_) {
      // O link é opcional; se o sistema não abrir, o toast apenas fecha.
    }
  }

  static Future<Map<String, dynamic>?> _fetchLatestRelease() async {
    final response = await http.get(
      Uri.parse(_latestReleaseApi),
      headers: const {'Accept': 'application/vnd.github+json'},
    ).timeout(const Duration(seconds: 8));

    if (response.statusCode != 200) return null;
    final decoded = jsonDecode(response.body);
    return decoded is Map<String, dynamic> ? decoded : null;
  }

  static Future<String?> _readInstalledVersion() async {
    final info = await PackageInfo.fromPlatform();
    return info.version;
  }

  static Future<bool> _launch(Uri uri) =>
      launchUrl(uri, mode: LaunchMode.platformDefault);
}
