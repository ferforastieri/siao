import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';

import '../site_config.dart';
import 'app_icons.dart';

class SiteShell extends StatelessComponent {
  const SiteShell({required this.child, this.showHeader = true, super.key});

  final Component child;
  final bool showHeader;

  @override
  Component build(BuildContext context) => div([
    a(href: '#conteudo', classes: 'skip', [.text('Pular para o conteúdo')]),
    div(
      classes: 'page-vines',
      attributes: const {'aria-hidden': 'true'},
      [
        img(
          src: '/assets/brand/branch-left.png',
          width: 287,
          height: 836,
          alt: '',
          loading: MediaLoading.lazy,
          attributes: const {'decoding': 'async'},
          classes: 'vine vine-left',
        ),
        img(
          src: '/assets/brand/branch-right.png',
          width: 287,
          height: 836,
          alt: '',
          loading: MediaLoading.lazy,
          attributes: const {'decoding': 'async'},
          classes: 'vine vine-right',
        ),
      ],
    ),
    if (showHeader)
      header(classes: 'site-header', [
        nav(
          classes: 'nav',
          attributes: const {'aria-label': 'Navegação principal'},
          [
            a(href: '/', classes: 'brand', [
              img(
                src: '/assets/family-logo.png',
                width: 44,
                height: 44,
                alt: '',
                classes: 'brand-mark',
              ),
              span(classes: 'brand-title', [.text('Sião')]),
              span(
                classes: 'brand-divider',
                attributes: const {'aria-hidden': 'true'},
                [],
              ),
              span(classes: 'brand-tagline', [
                .text('Memórias e rotina em um espaço privado'),
              ]),
            ]),
            div(classes: 'nav-links', [
              a(href: '/#para-familias-sud', [.text('Para famílias SUD')]),
              a(href: '/#recursos', [.text('Recursos')]),
              a(href: '/#planos', [.text('Planos')]),
              a(href: '/#faq', [.text('Dúvidas')]),
            ]),
            div(classes: 'nav-actions', [
              a(href: appHome, classes: 'ds-button ds-button-secondary', [
                appIcon('login'),
                .text('Entrar'),
              ]),
            ]),
          ],
        ),
      ]),
    main_(id: 'conteudo', [child]),
    footer(classes: 'site-footer', [
      div(classes: 'footer-inner', [
        p(classes: 'copyright', [.text('© 2026 Sião')]),
        nav(
          classes: 'footer-links',
          attributes: const {'aria-label': 'Legal'},
          [
            a(href: '$appHome#/termos', [.text('Termos')]),
            a(href: '$appHome#/privacidade', [.text('Privacidade')]),
          ],
        ),
      ]),
    ]),
  ]);
}
