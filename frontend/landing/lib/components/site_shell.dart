import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';

import '../site_config.dart';
import 'app_icons.dart';

const _androidDownloadUrl =
    'https://github.com/ferforastieri/siao/releases/latest/download/app-release.apk';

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
              span(classes: 'brand-text', [
                span(classes: 'brand-title', [.text('Sião')]),
                span(classes: 'brand-tagline', [
                  .text('Memórias e rotina em um espaço privado'),
                ]),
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
                .text('Abrir o Sião'),
              ]),
            ]),
          ],
        ),
      ]),
    main_(id: 'conteudo', [child]),
    footer(classes: 'site-footer', [
      div(classes: 'footer-grid', [
        div(classes: 'footer-brand', [
          img(src: '/assets/family-logo.png', width: 74, height: 74, alt: ''),
          h2([.text('Sião')]),
          p([
            .text(
              'Um espaço privado para a família guardar memórias, história e fé.',
            ),
          ]),
        ]),
        _footerColumn('Comece', [
          ('Criar nosso espaço', appHome),
          ('Abrir aplicativo', appHome),
          ('Baixar para Android', _androidDownloadUrl),
        ]),
        _footerColumn('O Sião', [
          ('Para famílias SUD', '/#para-familias-sud'),
          ('Recursos', '/#recursos'),
          ('Planos', '/#planos'),
          ('Dúvidas', '/#faq'),
        ]),
        _footerColumn('Confiança', [
          ('Política de privacidade', '/app/#/privacidade'),
          ('Termos de uso', '/app/#/termos'),
        ]),
      ]),
      div(classes: 'footer-bottom', [
        p(classes: 'copyright', [.text('© 2026 Sião. Projeto independente.')]),
        p(classes: 'footer-disclaimer', [
          .text(
            'Sem vínculo ou endosso oficial da Igreja de Jesus Cristo dos Santos dos Últimos Dias.',
          ),
        ]),
      ]),
    ]),
  ]);

  Component _footerColumn(String title, List<(String, String)> links) => div([
    h3([.text(title)]),
    nav(
      attributes: {'aria-label': title},
      [
        for (final item in links) a(href: item.$2, [.text(item.$1)]),
      ],
    ),
  ]);
}
