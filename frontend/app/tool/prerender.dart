import 'dart:convert';
import 'dart:io';

import '../lib/features/landing/landing_content.dart' as content;

/// Generates the crawlable HTML for the Flutter landing page.
///
/// The Flutter app owns `/` for people. This script fills the `seo-shell`
/// already present in `web/index.html` so non-JavaScript crawlers and link
/// unfurlers receive the same copy, headings, FAQ and prices. The Flutter
/// bootstrap stays untouched and takes over the page for people.
///
/// Usage (after `flutter build web`):
///
///     dart run tool/prerender.dart https://siao.fer.tec.br
Future<void> main(List<String> arguments) async {
  final siteUrl =
      (arguments.isNotEmpty ? arguments.first : 'https://siao.fer.tec.br')
          .replaceFirst(RegExp(r'/+$'), '');
  final buildDir = Directory(arguments.length > 1 ? arguments[1] : 'build/web');
  final index = File('${buildDir.path}/index.html');
  if (!index.existsSync()) {
    stderr.writeln(
      'Missing ${index.path}. Run `flutter build web` before the prerender.',
    );
    exitCode = 66;
    return;
  }

  var html = await index.readAsString();
  html = _replaceBlock(
    html,
    'SEO_HEAD',
    _head(siteUrl),
    fallbackBefore: '</head>',
  );
  html = _replaceBlock(
    html,
    'SEO_SHELL',
    _shell(siteUrl),
    fallbackBefore: '<script src="web-push.js"></script>',
  );
  final hashedAssets = await _hashedAssetMap(buildDir);
  if (hashedAssets.isNotEmpty) {
    final keys = hashedAssets.keys.toList()
      ..sort((left, right) => right.length.compareTo(left.length));
    for (final base in keys) {
      html = html.replaceAll(base, hashedAssets[base]!);
    }
  }
  await index.writeAsString(html);

  await _versionFontAssets(buildDir);
  await _patchBootstrap(buildDir);
  await File('${buildDir.path}/sitemap.xml').writeAsString(_sitemap(siteUrl));
  await File('${buildDir.path}/robots.txt').writeAsString(_robots(siteUrl));
  stdout.writeln('SEO prerender written to ${buildDir.path}.');
}

Future<Map<String, String>> _hashedAssetMap(Directory buildDir) async {
  final manifest = File('${buildDir.path}/precache_manifest.json');
  if (!await manifest.exists()) return const {};
  try {
    final decoded = jsonDecode(await manifest.readAsString());
    if (decoded is! Map) return const {};
    final entries = decoded['entries'];
    if (entries is! List) return const {};
    final map = <String, String>{};
    for (final entry in entries) {
      if (entry is! Map) continue;
      final url = entry['url'];
      if (url is! String || entry['urlHashed'] != true) continue;
      final base = _unhashAssetUrl(url);
      if (base != null) map[base] = url;
    }
    return map;
  } catch (_) {
    return const {};
  }
}

String? _unhashAssetUrl(String path) {
  final slash = path.lastIndexOf('/');
  final directory = slash >= 0 ? path.substring(0, slash + 1) : '';
  final filename = slash >= 0 ? path.substring(slash + 1) : path;
  final dot = filename.lastIndexOf('.');
  if (dot <= 0) return null;
  final stem = filename.substring(0, dot);
  final extension = filename.substring(dot);
  final match = RegExp(r'^(.*)\.([0-9a-f]{8,16})$').firstMatch(stem);
  if (match == null) return null;
  return '$directory${match.group(1)}$extension';
}

Future<void> _patchBootstrap(Directory buildDir) async {
  final bootstrap = File('${buildDir.path}/flutter_bootstrap.js');
  if (!await bootstrap.exists()) return;
  final original = await bootstrap.readAsString();
  final cleaned = original.replaceAll(
    RegExp(r'\n\s*serviceWorkerSettings:\s*\{[\s\S]*?\},?'),
    '',
  );
  if (cleaned != original) await bootstrap.writeAsString(cleaned);
}

/// Adds a content hash to the Flutter web font manifest and font files.
///
/// Flutter asset URLs are not content-hashed by default, so a long-lived
/// immutable cache can keep an old MaterialIcons subset (or old manifest)
/// forever after an app update. The engine supports pointing
/// `_flutter.buildConfig.fontManifest` to a versioned manifest; the manifest
/// then points to versioned font files, forcing every browser to fetch the
/// current glyphs.
Future<void> _versionFontAssets(Directory buildDir) async {
  final assetsDir = Directory('${buildDir.path}/assets');
  final manifestFile = File('${assetsDir.path}/FontManifest.json');
  if (!await manifestFile.exists()) return;
  final decoded = jsonDecode(await manifestFile.readAsString());
  if (decoded is! List) return;

  for (final familyEntry in decoded) {
    if (familyEntry is! Map) continue;
    final fonts = familyEntry['fonts'];
    if (fonts is! List) continue;
    for (final fontEntry in fonts) {
      if (fontEntry is! Map) continue;
      final asset = fontEntry['asset'];
      if (asset is! String || asset.isEmpty || asset.contains('?')) continue;
      final source = File('${assetsDir.path}/$asset');
      if (!await source.exists()) continue;
      final bytes = await source.readAsBytes();
      final versionedAsset = _versionedAssetPath(asset, _hashBytes(bytes));
      final target = File('${assetsDir.path}/$versionedAsset');
      if (source.absolute.path != target.absolute.path) {
        await target.parent.create(recursive: true);
        await target.writeAsBytes(bytes, flush: true);
        await source.delete();
      }
      fontEntry['asset'] = versionedAsset;
    }
  }

  final manifestJson = jsonEncode(decoded);
  await manifestFile.writeAsString(manifestJson);
  final manifestName =
      'FontManifest.${_hashBytes(utf8.encode(manifestJson))}.json';
  await File('${assetsDir.path}/$manifestName').writeAsString(manifestJson);

  final bootstrap = File('${buildDir.path}/flutter_bootstrap.js');
  if (await bootstrap.exists()) {
    final lines = (await bootstrap.readAsString()).split('\n');
    var patched = false;
    for (var i = 0; i < lines.length; i++) {
      final line = lines[i];
      if (!line.contains('_flutter.buildConfig = ')) continue;
      final match = RegExp(
        r'^(\s*_flutter\.buildConfig\s*=\s*)(\{.*\})(;\s*)$',
      ).firstMatch(line);
      if (match == null) continue;
      final config = Map<String, dynamic>.from(
        jsonDecode(match.group(2)!) as Map,
      );
      if (config['fontManifest'] == manifestName) {
        patched = true;
        break;
      }
      config['fontManifest'] = manifestName;
      lines[i] = '${match.group(1)}${jsonEncode(config)}${match.group(3)}';
      patched = true;
      break;
    }
    if (patched) await bootstrap.writeAsString(lines.join('\n'));
  }
}

String _versionedAssetPath(String asset, String hash) {
  final slash = asset.lastIndexOf('/');
  final directory = slash >= 0 ? asset.substring(0, slash + 1) : '';
  final filename = slash >= 0 ? asset.substring(slash + 1) : asset;
  final dot = filename.lastIndexOf('.');
  final extension = dot > 0 ? filename.substring(dot) : '';
  var stem = dot > 0 ? filename.substring(0, dot) : filename;
  stem = stem.replaceFirst(RegExp(r'\.[0-9a-f]{8,16}$'), '');
  return '$directory$stem.$hash$extension';
}

String _hashBytes(List<int> bytes) {
  var hash = 0x811c9dc5;
  for (final byte in bytes) {
    hash ^= byte;
    hash = (hash * 0x01000193) & 0xffffffff;
  }
  return hash.toRadixString(16).padLeft(8, '0');
}

String _replaceBlock(
  String html,
  String name,
  String value, {
  required String fallbackBefore,
}) {
  final pattern = RegExp(
    '<!-- ${name}_START -->[\\s\\S]*?<!-- ${name}_END -->',
  );
  final block = '<!-- ${name}_START -->\n$value\n<!-- ${name}_END -->';
  if (pattern.hasMatch(html)) return html.replaceFirst(pattern, block);
  return html.replaceFirst(fallbackBefore, '$block\n$fallbackBefore');
}

String _head(String siteUrl) {
  final image = '$siteUrl/og-siao.png';
  final jsonLd = jsonEncode(_structuredData(siteUrl));
  return '''
    <title>${_text(content.landingTitle)}</title>
    <meta name="description" content="${_attr(content.landingDescription)}">
    <meta name="keywords" content="${_attr(content.landingKeywords)}">
    <meta name="author" content="Sião">
    <meta name="robots" content="index,follow,max-image-preview:large">
    <link rel="canonical" href="$siteUrl/">
    <link rel="alternate" hreflang="pt-BR" href="$siteUrl/">
    <meta property="og:type" content="website">
    <meta property="og:site_name" content="Sião">
    <meta property="og:locale" content="pt_BR">
    <meta property="og:title" content="${_attr(content.landingTitle)}">
    <meta property="og:description" content="${_attr(content.landingDescription)}">
    <meta property="og:url" content="$siteUrl/">
    <meta property="og:image" content="$image">
    <meta property="og:image:width" content="1200">
    <meta property="og:image:height" content="630">
    <meta property="og:image:alt" content="Ramo de rosas do Sião com o nome e o posicionamento do app.">
    <meta name="twitter:card" content="summary_large_image">
    <meta name="twitter:title" content="${_attr(content.landingTitle)}">
    <meta name="twitter:description" content="${_attr(content.landingDescription)}">
    <meta name="twitter:image" content="$image">
    <meta name="twitter:image:alt" content="Ramo de rosas do Sião com o nome e o posicionamento do app.">
    <link rel="icon" type="image/png" href="favicon.png">
    <link rel="apple-touch-icon" href="icons/Icon-192.png">
    <link rel="manifest" href="manifest.json">
    <script type="application/ld+json">$jsonLd</script>''';
}

String _shell(String siteUrl) {
  final values = content.landingValues
      .map(
        (value) => '''
          <article class="seo-card">
            <h3>${_text(value.title)}</h3>
            <p>${_text(value.body)}</p>
          </article>''',
      )
      .join();
  final privacyPoints =
      content.privacyPoints.map((point) => '<li>${_text(point)}</li>').join();
  final faq = content.landingFaq
      .map(
        (item) => '''
          <details>
            <summary>${_text(item.question)}</summary>
            <p>${_text(item.answer)}</p>
          </details>''',
      )
      .join();
  final plans = content.landingPlans
      .map(
        (plan) => '''
          <article class="seo-card seo-plan">
            <h3>${_text(plan.name)}</h3>
            <p class="seo-plan-price">${_text(plan.price)} <small>${_text(plan.cadence)}</small></p>
            <p>${_text(plan.description)}</p>
            <ul>${plan.features.map((feature) => '<li>${_text(feature)}</li>').join()}</ul>
          </article>''',
      )
      .join();

  return '''
      <div class="seo-wrap">
        <header class="seo-header">
          <a href="#inicio" aria-label="Sião — início">
            <img src="assets/assets/brand/family-logo.png" alt="Emblema do Sião com ramos de rosas">
          </a>
          <nav class="seo-nav" aria-label="Seções">
            <a href="#explicacao">Explicação</a>
            <a href="#perguntas">Perguntas</a>
            <a href="#precos">Preços</a>
          </nav>
          <a class="seo-entry" href="#inicio">Criar família</a>
        </header>
        <main>
          <section class="seo-hero" id="inicio">
            <p class="seo-kicker">${_text(content.heroKicker)}</p>
            <h1>${_text(content.heroTitle)}</h1>
            <p class="seo-lede">${_text(content.heroLede)}</p>
            <div class="seo-actions">
              <a class="seo-btn" href="#inicio">${_text(content.heroPrimaryCta)}</a>
            </div>
          </section>

          <section class="seo-section" id="explicacao">
            <p class="seo-kicker">${_text(content.explanationKicker)}</p>
            <h2>${_text(content.explanationTitle)}</h2>
            <p class="seo-lede">${_text(content.explanationLede)}</p>
            <div class="seo-grid">$values</div>
            <div class="seo-privacy">
              <h3>${_text(content.privacyTitle)}</h3>
              <p>${_text(content.privacyBody)}</p>
              <ul>$privacyPoints</ul>
            </div>
            <p class="seo-note">${_text(content.inclusiveNote)}</p>
          </section>

          <section class="seo-section" id="perguntas">
            <p class="seo-kicker">${_text(content.faqKicker)}</p>
            <h2>${_text(content.faqTitle)}</h2>
            <p class="seo-lede">${_text(content.faqLede)}</p>
            <div class="seo-faq">$faq</div>
          </section>

          <section class="seo-section" id="precos">
            <p class="seo-kicker">${_text(content.pricingKicker)}</p>
            <h2>${_text(content.pricingTitle)}</h2>
            <p class="seo-lede">${_text(content.pricingLede)}</p>
            <div class="seo-plans">$plans</div>
            <p class="seo-note">${_text(content.pricingNote)}</p>
          </section>

          <section class="seo-section" id="motivacao">
            <p class="seo-kicker">${_text(content.motivationKicker)}</p>
            <h2>${_text(content.motivationTitle)}</h2>
            <p class="seo-lede">${_text(content.motivationBody)}</p>
            <div class="seo-actions">
              <a class="seo-btn" href="#flor">${_text(content.motivationCta)}</a>
            </div>
          </section>
        </main>
        <footer class="seo-footer" id="flor">
          <p class="seo-note">${_text(content.flowerCaption)}</p>
          <a href="#inicio">Entrar</a>
          <a href="$siteUrl/termos">Termos</a>
          <a href="$siteUrl/privacidade">Privacidade</a>
          <a href="${_attr(content.androidDownloadUrl)}">Android</a>
          <a href="${_attr(content.releasesUrl)}">Versões</a>
          <p>${_text(content.footerCopyright)}</p>
          <p>${_text(content.disclaimer)}</p>
        </footer>
      </div>
      <noscript>
        <p class="seo-note">Ative o JavaScript para entrar no Sião ou baixe o app para Android pelo link acima.</p>
      </noscript>''';
}

Map<String, Object?> _structuredData(String siteUrl) {
  final id = '$siteUrl/';
  final offers = content.landingPlans.map((plan) {
    final price = plan.price
        .replaceAll('R\$', '')
        .replaceAll('.', '')
        .replaceAll(',', '.')
        .trim();
    return {
      '@type': 'Offer',
      'name': plan.name,
      'price': price,
      'priceCurrency': 'BRL',
      'url': id,
    };
  }).toList();

  return {
    '@context': 'https://schema.org',
    '@graph': [
      {
        '@type': 'Organization',
        '@id': '$id#organization',
        'name': 'Sião',
        'url': id,
        'logo': '$siteUrl/assets/assets/brand/family-logo.png',
        'description': content.landingDescription,
        'areaServed': 'BR',
        'knowsLanguage': 'pt-BR',
      },
      {
        '@type': 'WebSite',
        '@id': '$id#website',
        'url': id,
        'name': 'Sião',
        'inLanguage': 'pt-BR',
        'publisher': {'@id': '$id#organization'},
      },
      {
        '@type': 'SoftwareApplication',
        '@id': '$id#app',
        'name': 'Sião',
        'url': id,
        'applicationCategory': 'LifestyleApplication',
        'operatingSystem': 'Web, Android',
        'inLanguage': 'pt-BR',
        'description': content.landingDescription,
        'downloadUrl': content.androidDownloadUrl,
        'isAccessibleForFree': true,
        'publisher': {'@id': '$id#organization'},
        'featureList': content.landingValues
            .map((value) => value.title)
            .toList(growable: false),
        'offers': offers,
      },
      {
        '@type': 'FAQPage',
        '@id': '$id#faq',
        'mainEntity': content.landingFaq
            .map(
              (item) => {
                '@type': 'Question',
                'name': item.question,
                'acceptedAnswer': {
                  '@type': 'Answer',
                  'text': item.answer,
                },
              },
            )
            .toList(growable: false),
      },
    ],
  };
}

String _sitemap(String siteUrl) {
  final today = DateTime.now().toIso8601String().split('T').first;
  return '''<?xml version="1.0" encoding="UTF-8"?>
<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">
  <url>
    <loc>$siteUrl/</loc>
    <lastmod>$today</lastmod>
    <changefreq>monthly</changefreq>
    <priority>1.0</priority>
  </url>
</urlset>
''';
}

String _robots(String siteUrl) => '''User-agent: *
Allow: /
Disallow: /api/
Disallow: /ws
Disallow: /comecar
Disallow: /plano
Disallow: /perfil
Disallow: /admin
Sitemap: $siteUrl/sitemap.xml
''';

String _text(String value) => const HtmlEscape().convert(value);

String _attr(String value) =>
    const HtmlEscape(HtmlEscapeMode.attribute).convert(value);
