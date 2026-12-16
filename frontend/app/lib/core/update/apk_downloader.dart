import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

const _updateChannel = MethodChannel('com.siao.app/update');

/// Abre o link de atualização. No Android, tenta baixar o APK direto pelo
/// DownloadManager do sistema (com validação de origem no lado nativo); se
/// não for possível, abre o navegador externo.
Future<bool> openUpdateDownload(Uri uri) async {
  if (!kIsWeb &&
      defaultTargetPlatform == TargetPlatform.android &&
      uri.scheme == 'https' &&
      uri.host.toLowerCase() == 'github.com' &&
      uri.path.toLowerCase().endsWith('.apk')) {
    try {
      final started = await _updateChannel.invokeMethod<bool>('downloadApk', {
        'url': uri.toString(),
      });
      if (started == true) return true;
    } on MissingPluginException {
      // Canal ausente (build antigo): cai no navegador.
    } catch (_) {
      // Falha nativa: cai no navegador.
    }
  }
  return launchUrl(
    uri,
    mode: kIsWeb ? LaunchMode.platformDefault : LaunchMode.externalApplication,
  );
}
