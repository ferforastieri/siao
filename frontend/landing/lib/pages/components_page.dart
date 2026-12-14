import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';

import '../components/app_icons.dart';
import '../components/seo_head.dart';
import '../components/site_shell.dart';

/// Internal gallery for visual parity checks. It is noindex and mirrors the
/// family_ui components used by the app (buttons, cards, fields and chips).
class ComponentsPage extends StatelessComponent {
  const ComponentsPage({super.key});

  @override
  Component build(BuildContext context) => SiteShell(
    child: div([
      SeoHead(
        title: 'Componentes do Sião',
        description:
            'Galeria interna de componentes da landing, alinhada ao app Sião.',
        keywords: 'Sião, componentes, design system',
        path: '/componentes',
        noIndex: true,
      ),
      section(classes: 'section', id: 'componentes', [
        p(classes: 'kicker', [.text('Design system')]),
        h1(classes: 'component-title', [.text('Componentes do Sião')]),
        p(classes: 'components-intro', [
          .text(
            'Galeria de conferência visual. Cada peça abaixo usa as mesmas medidas do AppTheme e do family_ui do app.',
          ),
        ]),
        div(classes: 'component-stack', [
          _block(
            'Botões',
            'FamilyFilledButton e FamilyOutlinedButton: altura 48, raio 14, peso 800, padding horizontal 18.',
            [
              div(classes: 'component-row', [
                a(href: '#', classes: 'ds-button ds-button-primary', [
                  appIcon('person-add'),
                  .text('Criar nosso espaço'),
                ]),
                a(href: '#', classes: 'ds-button ds-button-secondary', [
                  appIcon('login'),
                  .text('Entrar'),
                ]),
                button(classes: 'ds-button ds-button-primary', disabled: true, [
                  .text('Indisponível'),
                ]),
              ]),
            ],
          ),
          _block(
            'Cards',
            'FamilyCard: raio 18, padding 20, borda primary 22%, sombra primary 7% com blur 18 e offset (0, 8).',
            [
              div(classes: 'component-grid', [
                article(classes: 'ds-card demo-card', [
                  h3([.text('Família')]),
                  p([
                    .text(
                      'A rotina, as conversas e os pequenos rituais que fortalecem o lar.',
                    ),
                  ]),
                ]),
                article(classes: 'ds-card demo-card', [
                  h3([.text('História familiar')]),
                  p([
                    .text(
                      'Fotos, cartas e nomes organizados para a próxima geração encontrar o caminho de volta.',
                    ),
                  ]),
                ]),
              ]),
            ],
          ),
          _block(
            'Campos',
            'FamilyTextField: preenchimento card 78%, raio 14, padding 14/12, borda primary 22% e foco primary 1.4.',
            [
              div(classes: 'component-grid', [
                label(classes: 'ds-field', [
                  span([.text('Nome')]),
                  input(
                    type: InputType.text,
                    classes: 'ds-input',
                    attributes: const {'placeholder': 'Seu nome'},
                  ),
                ]),
                label(classes: 'ds-field', [
                  span([.text('Email')]),
                  input(
                    type: InputType.email,
                    classes: 'ds-input',
                    attributes: const {'placeholder': 'voce@exemplo.com'},
                  ),
                ]),
                label(classes: 'ds-field', [
                  span([.text('Relação')]),
                  select(classes: 'ds-select', [
                    option(value: 'husband', [.text('Marido')]),
                    option(value: 'wife', [.text('Esposa')]),
                    option(value: 'children', [.text('Filho(a)')]),
                    option(value: 'friends', [.text('Amigo(a)')]),
                  ]),
                ]),
                label(classes: 'ds-field', [
                  span([.text('Data')]),
                  input(type: InputType.date, classes: 'ds-date'),
                ]),
                label(classes: 'ds-field', [
                  span([.text('Mensagem')]),
                  textarea(
                    classes: 'ds-textarea',
                    placeholder: 'Escreva uma mensagem para a família',
                    const [],
                  ),
                ]),
              ]),
            ],
          ),
          _block(
            'Header',
            'Logo 44, título 23 w700, tagline 13 muted, botão Entrar outlined 48/14. O exemplo é o header desta página.',
            [
              div(classes: 'component-row', [
                span(classes: 'ds-chip', [.text('logo 44')]),
                span(classes: 'ds-chip', [.text('título 23 / 700')]),
                span(classes: 'ds-chip', [.text('tagline 13')]),
                span(classes: 'ds-chip', [.text('botão 48 / 14')]),
              ]),
            ],
          ),
          _block(
            'Chips',
            'FamilyChip: raio 999, padding 12/8, fonte 12 w800, selecionado primary 12% e borda primary.',
            [
              div(classes: 'component-row', [
                span(classes: 'ds-chip', [.text('Família')]),
                span(classes: 'ds-chip is-selected', [.text('Selecionado')]),
              ]),
            ],
          ),
          _block(
            'Cores',
            'Tokens do AppPalette usados na landing e no app: primary, paper, paperDeep e ink.',
            [
              div(classes: 'component-row', [
                span(classes: 'ds-chip', [.text('--wine #9f4d4d')]),
                span(classes: 'ds-chip', [.text('--paper #fefbf3')]),
                span(classes: 'ds-chip', [.text('--paper-deep #fbebdc')]),
                span(classes: 'ds-chip', [.text('--ink #542a30')]),
              ]),
            ],
          ),
        ]),
      ]),
    ]),
  );

  Component _block(String title, String note, List<Component> children) =>
      section(classes: 'ds-card component-block', [
        h2([.text(title)]),
        p([.text(note)]),
        ...children,
      ]);
}
