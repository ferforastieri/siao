import 'dart:convert';

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';

import '../site_config.dart';

class SeoHead extends StatelessComponent {
  const SeoHead({
    required this.title,
    required this.description,
    required this.keywords,
    required this.path,
    this.imagePath = '/assets/og-siao.png',
    this.noIndex = false,
    this.jsonLd,
    super.key,
  });

  final String title;
  final String description;
  final String keywords;
  final String path;
  final String imagePath;
  final bool noIndex;
  final Object? jsonLd;

  @override
  Component build(BuildContext context) {
    final canonical = Uri.parse(siteUrl).resolve(path).toString();
    final image = Uri.parse(siteUrl).resolve(imagePath).toString();
    final openGraph = {
      'og:type': 'website',
      'og:site_name': 'Sião',
      'og:locale': 'pt_BR',
      'og:title': title,
      'og:description': description,
      'og:url': canonical,
      'og:image': image,
      'og:image:width': '1200',
      'og:image:height': '630',
      'og:image:alt':
          'Ramo de rosas do Sião com o texto: um lugar para a família SUD guardar memórias, história e fé.',
    };
    final twitter = {
      'twitter:card': 'summary_large_image',
      'twitter:title': title,
      'twitter:description': description,
      'twitter:image': image,
      'twitter:image:alt':
          'Ramo de rosas do Sião com o texto: um lugar para a família SUD guardar memórias, história e fé.',
    };

    return Document.head(
      title: title,
      meta: {
        'description': description,
        'keywords': keywords,
        'author': 'Sião',
        'robots': noIndex ? 'noindex,nofollow' : 'index,follow',
        'theme-color': '#FBF5E8',
      },
      children: [
        link(rel: 'canonical', href: canonical),
        link(
          rel: 'alternate',
          href: canonical,
          attributes: const {'hreflang': 'pt-BR'},
        ),
        for (final entry in openGraph.entries)
          meta(attributes: {'property': entry.key}, content: entry.value),
        for (final entry in twitter.entries)
          meta(name: entry.key, content: entry.value),
        if (jsonLd != null)
          script(
            attributes: const {'type': 'application/ld+json'},
            content: jsonEncode(jsonLd),
          ),
      ],
    );
  }
}
