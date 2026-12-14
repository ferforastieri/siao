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
            'Card de seção',
            'FamilyCard que agrupa a seção inteira: padding 20 (28 em wide), heading dentro e conteúdo no mesmo card. É a composição de SUD, recursos, planos e FAQ.',
            [
              div(classes: 'ds-card section-card', [
                div(classes: 'card-head', [
                  p(classes: 'kicker', [.text('Público e propósito')]),
                  h2([
                    .text('Feito para famílias SUD, com a família no centro.'),
                  ]),
                  p(classes: 'section-lede', [
                    .text(
                      'O heading fica dentro do card, com a descrição e os valores abaixo.',
                    ),
                  ]),
                ]),
                div(classes: 'value-grid', [
                  div(classes: 'value', [
                    span(classes: 'value-icon', [
                      appIcon('favorite', size: 21),
                    ]),
                    div([
                      h3([.text('Família')]),
                      p([
                        .text(
                          'A rotina, as conversas e os pequenos rituais que fortalecem o lar.',
                        ),
                      ]),
                    ]),
                  ]),
                  div(classes: 'value', [
                    span(classes: 'value-icon', [appIcon('shield', size: 21)]),
                    div([
                      h3([.text('Valores que edificam')]),
                      p([
                        .text(
                          'Conteúdo privado, sem feed público, para cultivar o que aproxima a família.',
                        ),
                      ]),
                    ]),
                  ]),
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
            'Logo 44, título 23 w700, tagline 13 muted, botão Entrar outlined 48/14. Os links de navegação são específicos da landing e ficam no mesmo header.',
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
            'Planos',
            'FamilyCard de plano: título 21 w900, preço 28 w900 primary, descrição 14, itens com check 18 e botão primário de largura total.',
            [
              article(classes: 'ds-card plan demo-plan', [
                h3([.text('Mensal')]),
                p(classes: 'plan-price', [
                  strong([.text('R\$ 30,00')]),
                  span([.text('por mês')]),
                ]),
                p(classes: 'plan-desc', [
                  .text('Para viver o Sião sem limites.'),
                ]),
                ul(classes: 'plan-list', [
                  li([
                    appIcon('check', size: 18),
                    span([.text('Todas as funções liberadas')]),
                  ]),
                  li([
                    appIcon('check', size: 18),
                    span([.text('Fotos sem limite')]),
                  ]),
                ]),
                a(href: '#', classes: 'ds-button ds-button-primary', [
                  .text('Criar conta e assinar'),
                ]),
              ]),
            ],
          ),
          _block(
            'FAQ',
            'Perguntas e respostas do app, sempre visíveis, em cards FamilyCard 18 e grid de 2 colunas quando a área interna passa de 760.',
            [
              div(classes: 'faq-grid', [
                article(classes: 'ds-card faq-item', [
                  h3([.text('O que é o Sião?')]),
                  p([
                    .text(
                      'É um app para a família guardar memórias, organizar a rotina e conversar em um espaço privado.',
                    ),
                  ]),
                ]),
                article(classes: 'ds-card faq-item', [
                  h3([.text('O Sião é oficial da Igreja?')]),
                  p([
                    .text(
                      'Não. O Sião é um projeto independente, sem vínculo ou endosso oficial da Igreja.',
                    ),
                  ]),
                ]),
              ]),
            ],
          ),
          _block(
            'Footer',
            'Footer do app: divisor primary 16,5%, © 2026 Sião 12 e links Termos e Privacidade 13 w700 primary. O exemplo real está no fim desta página.',
            [
              div(classes: 'component-row', [
                span(classes: 'ds-chip', [.text('divisor 1px / 16,5%')]),
                span(classes: 'ds-chip', [.text('© 2026 Sião / 12')]),
                span(classes: 'ds-chip', [
                  .text('Termos e Privacidade / 13 / 700'),
                ]),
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
