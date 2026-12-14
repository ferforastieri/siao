# Paridade visual da landing com o app

A referência deste documento é o app, não a landing antiga:

- `frontend/app/lib/features/auth/presentation/welcome_page.dart` (landing nativa em `family_ui`, antes de sair do fluxo);
- `frontend/app/lib/core/theme/app_theme.dart` (`AppPalette`, `AppTextThemes`, `InputDecorationTheme`, botões);
- `frontend/packages/family_ui` (`FamilyButton`, `FamilyCard`, `FamilyChip`, `FamilyTextField`).

A landing mantém o conteúdo, os preços, o SEO e as rotas. O que mudou foi o desenho.

## Tokens

| Papel no app | Token | Valor |
|---|---|---|
| `AppPalette.primary` | `--wine` | `#9f4d4d` |
| `AppPalette.primaryDark` | `--wine-dark` | `#864141` |
| `AppPalette.bgStart` | `--paper` | `#fefbf3` |
| `AppPalette.bgEnd` | `--paper-deep` | `#fbebdc` |
| `AppPalette.card` | `--card` / `--ds-white` | `#fffdf8` |
| `AppPalette.foreground` | `--ink` | `#542a30` |
| `AppPalette.muted` | `--muted` | `#7b3c3f` |
| `AppPalette.border` | `--line` / `--ds-line` | `rgb(159 77 77 / 22%)` |
| Sombra do `FamilyCard` | `--shadow` / `--ds-shadow` | `0 8px 18px rgb(159 77 77 / 7%)` |
| Fonte padrão | `--font-body` / `--ds-font-body` | Nunito Sans |

`AppPalette.muted` é `Color.lerp(primary, foreground, .48)` no app; o valor acima é o resultado em light mode.

## Componentes

| Componente do app | Classe na landing | Medidas |
|---|---|---|
| `FamilyButton` primary | `.ds-button.ds-button-primary` | altura 48, raio 14, peso 800, padding horizontal 18, gap 8, sem borda |
| `FamilyButton` secondary | `.ds-button.ds-button-secondary` | altura 48, raio 14, peso 800, borda primary 1px, texto primary |
| `FamilyButton` ghost | `.ds-button.ds-button-ghost` | altura 48, sem fundo, texto primary |
| foco dos botões/links | `:focus-visible` | outline 3px primary, offset 4 |
| `FamilyCard` | `.ds-card` | raio 18, padding 20, borda primary 22%, fundo `#fffdf8`, sombra primary 7% (blur 18, offset 0 8) |
| `FamilyCard` em seção larga | `.final-cta` | padding 30 (wide) / 22 (compact) |
| `FamilyChip` | `.ds-chip` | raio 999, padding 12/8, fonte 12 w800, borda primary 22% |
| `FamilyChip` selecionado | `.ds-chip.is-selected` | fundo primary 12%, borda primary |
| `FamilyTextField` | `.ds-input`, `.ds-select`, `.ds-textarea`, `.ds-date` | fundo card 78%, raio 14, padding 14/12, borda primary 22%, foco primary 1.4 |
| rótulo de campo | `.ds-field` | 13px w600, muted, gap 6 |
| header do app | `.site-header` / `.nav` / `.brand` | logo 44, título 23 w700, tagline 13 muted, botão outlined 48/14 |
| título do hero | `.hero h1` | 48 / 36 / 30, line-height 1.06, letter-spacing -1.4 / -0.8, peso 700 |
| lede do hero | `.hero-lede` | 17 wide / 15.5 narrow, muted, line-height 1.5, largura máxima 690 |
| nota de independência | `.hero-note` | padding 14/11, raio 14, fundo primary 6%, borda primary 14%, 13 w600 |
| título de seção | `.section-head h2` | 30 wide / 24 narrow, line-height 1.12, letter-spacing -.5, peso 700 |
| descrição de seção | `.section-lede` | 15.5, line-height 1.5, muted, largura máxima 820 |
| card de valor SUD | `.value-card` | `FamilyCard` 20, título 15.5 w900, corpo 14/1.4 |
| card de recurso | `.feature-card` | `FamilyCard` 18, título 17 w900, corpo 14/1.45 |
| card de plano | `.plan` / `.plan-featured` | `FamilyCard` 20; destacado com borda primary 55% e fundo `--paper-deep`; preço 28 w900 primary |
| FAQ | `.faq-card` | `FamilyCard` 20; pergunta 15.5 w900, resposta 13.5/1.5 |
| CTA final | `.final-cta` | card 30/22, fundo `--paper-deep`, borda primary 32%, título 32/26 |
| rodapé | `.site-footer` | borda primary 22%, fundo `--paper-deep`, links 14, notas 12 |

## Deltas corrigidos

| # | Antes | Depois |
|---|---|---|
| 1 | Títulos em Cormorant Garamond | Nunito Sans em h1/h2/h3, corpo e botões; o wordmark também usa Nunito Sans |
| 2 | `ds-card` com padding 24 e sombra `0 22px 60px 12%` | padding 20 (18 em recurso, 30/22 no CTA), sombra `0 8px 18px` primary 7% |
| 3 | Botão primário com borda 1px | primário sem borda; secundário/ghost com borda primary 1px; 48/14/800/18 |
| 4 | Inputs com fundo paper e foco 2px | fundo card 78%, raio 14, 14/12, foco primary 1.4 |
| 5 | Chip 0.85rem com borda `--line` e fundo branco | 12px w800, 12/8, raio 999, selecionado primary 12% |
| 6 | Header com logo 50, título serifado 1.6rem e botão primário | logo 44, título 23 w700, tagline 13 muted, botão outlined 48/14 |
| 7 | Hero h1 até 5.4rem, lede 1.2rem | h1 48/36/30, lede 17/15.5, nota 14/11 com primary 6% |
| 8 | Seções com padding até 5.4rem e título serifado | seções 54/42, títulos 30/24, grid 20/16, wide >= 900 e compact < 480 |
| 9 | Fundo com padrão de bolinhas e bandas com borda | gradiente `bgStart` → `bgEnd` do app, sem bolinhas; bandas sem borda |
| 10 | Acentos dourados (`--gold`) em kicker, listas e FAQ | primary do app em kicker, marcadores e ícones de FAQ |
| 11 | Fonte Cormorant publicada em `web/assets/fonts` | removida junto com a licença, porque não é mais usada |
| 12 | Sprig do hero e divisores entre seções no fluxo | removidos do fluxo para respeitar 66/58 e 54/42; ramo lateral e rosa do CTA final mantidos |
| 13 | Header sticky com borda inferior | header sem borda, como o topo do app |
| 14 | Links de navegação no mobile | ocultos abaixo de 900, deixando logo, título e botão como no app |
| 15 | Conteúdo em 1120 px sem padding interno | 1064 px, que é 1120 menos 28 px de cada lado, para começar no mesmo x do app |

## Espaçamentos e breakpoints

Os valores vêm do `WelcomePage` nativo:

- página: `min(1064px, 100% - 56px)` (o app usa 1120 com 28 de padding em cada lado); compacto `< 480`: `100% - 36px`;
- header/hero: 66/42 antes do hero; 58/44 depois;
- seções: 54/42, aplicados só no topo para o intervalo entre seções não dobrar; título → conteúdo: 20; grids: 20 (valores) e 16 (recursos, planos);
- wide: `>= 900px`; compacto: `< 480px`;
- ramos decorativos: visíveis `>= 1100px`, regra que não é de componente.

## Galeria

`/componentes` (noindex, fora do sitemap e bloqueada no robots) mostra botões, cards, campos, chips, header e tokens para conferência lado a lado com o app. O `tool/finalize.dart` remove a rota do sitemap gerado pelo Jaspr e o `robots.txt` a bloqueia; `tool/build_site.sh` copia `componentes/` para o site publicado, porque o Worker só monta a raiz por padrão.
