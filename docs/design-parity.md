# Paridade visual da landing com o app

A referência é o app, não a landing antiga:

- `frontend/app/lib/features/auth/presentation/welcome_page.dart` (landing nativa em `family_ui`);
- `frontend/app/lib/core/theme/app_theme.dart` (`AppPalette`, `AppTextThemes`, `InputDecorationTheme`, botões);
- `frontend/packages/family_ui` (`FamilyButton`, `FamilyCard`, `FamilyChip`, `FamilyTextField`).

A landing mantém o conteúdo, os preços, o SEO e as rotas. O desenho, a composição e a copy seguem o `WelcomePage`, com o agrupamento de seção pedido nesta revisão.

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

## Composição

| Seção | `WelcomePage` nativo | Landing |
|---|---|---|
| Header | logo 44, título 23, divisor, tagline 13 e `Entrar` outlined; sem sticky | mesmo componente e medidas; links de navegação próprios da landing |
| Hero | kicker, h1, lede, primário `Criar nosso espaço` + outlined `Entrar`, nota curta | mesmas ações e nota; `Ver o que cabe aqui` é link de texto |
| Público e propósito | um `FamilyCard` com heading, quatro valores com ícone e disclaimer | mesmo card, mesmos valores e mesmo texto |
| Recursos | heading aberto, quatro cards de recurso | um `FamilyCard` de seção com heading dentro e os mesmos quatro cards |
| Planos | heading aberto, três cards, descrições e checks | um `FamilyCard` de seção com heading dentro e os mesmos três cards |
| FAQ | heading aberto, seis perguntas sempre visíveis em cards | um `FamilyCard` de seção com heading dentro e as mesmas seis perguntas |
| CTA final | `FamilyCard` 30/22, primário + outlined `Entrar no Sião`, nota | mesmo card e botões; links de download e versões ficam abaixo |
| Footer | divisor, `© 2026 Sião`, `Termos` e `Privacidade` | mesma estrutura, mesmos tamanhos e links para o app |

## Componentes

| Componente do app | Classe na landing | Medidas |
|---|---|---|
| `FamilyButton` primary | `.ds-button.ds-button-primary` | altura 48, raio 14, peso 800, padding horizontal 18, gap 8, sem borda |
| `FamilyButton` secondary | `.ds-button.ds-button-secondary` | altura 48, raio 14, peso 800, borda primary 1px, texto primary |
| foco dos botões/links | `:focus-visible` | outline 3px primary, offset 4 |
| `FamilyCard` | `.ds-card` | raio 18, padding 20, borda primary 22%, fundo `#fffdf8`, sombra primary 7% (blur 18, offset 0 8) |
| `FamilyCard` de seção | `.section-card`, `.sud-card` | padding 20; 28 em wide (`>= 900`); heading dentro do card |
| heading dentro do card | `.card-head` | kicker 10 de margem, h2 30/24, descrição 15.5, largura máxima 820; 20 de margem (22 no SUD) |
| valor do SUD | `.value` / `.value-icon` | ícone 42 com 21, raio 12, primary 10%; título 15.5 w900; corpo 14/1.4 |
| card de recurso | `.feature-card` | `FamilyCard` 18; ícone 46 com 23; título 17 w900; corpo 14/1.45 |
| card de plano | `.plan` / `.plan-featured` | `FamilyCard` 20; título 21; preço 28 w900 primary; descrição 14; checks 18; botão de largura total |
| card de FAQ | `.faq-item` | `FamilyCard` 18; pergunta 15.5 w900; resposta 13.5/1.45 |
| header do app | `.site-header` / `.nav` / `.brand` | topo 18 + linha 48 = 66, logo 44, título 23 w700, divisor 1x18 em primary 12%, tagline 13 muted, botão outlined 48/14 |
| título do hero | `.hero h1` | 48 / 36 / 30, line-height 1.06, letter-spacing -1.4 / -0.8, peso 700 |
| lede do hero | `.hero-lede` | 17 wide / 15.5 narrow, muted, line-height 1.5, largura máxima 690 |
| nota de independência | `.hero-note` | padding 14/11, raio 14, fundo primary 6%, borda primary 14%, 13 w600 |
| link de marketing do hero | `.hero-more` | 13.5, primary w800, 12 abaixo da nota |
| título de seção | `.card-head h2` | 30 wide / 24 narrow, line-height 1.12, letter-spacing -.5, peso 700 |
| descrição de seção | `.section-lede` | 15.5, line-height 1.5, muted, largura máxima 820 |
| CTA final | `.final-cta` | card 30/22, fundo `--paper-deep`, borda primary 32%, título 32/26, nota 12.5 |
| rodapé | `.site-footer` / `.footer-inner` | largura da página, divisor primary 16.5%, `© 2026 Sião` 12, links 13 w700 primary, padding 14/34 |

## Copy igualada ao app

| Ponto | Antes na landing | Agora |
|---|---|---|
| Ações do hero | `Criar nosso espaço` + `Ver o que cabe aqui` + `Já tem uma conta? Entrar no Sião` | `Criar nosso espaço` primário + `Entrar` outlined; `Ver o que cabe aqui` virou link de texto |
| Nota de independência | `Família, história familiar, convênio e templo no centro. Projeto independente...` | `Projeto independente, sem vínculo ou endosso oficial da Igreja.` |
| Quarto valor | `Privacidade por família` / `Cada família tem seu espaço isolado...` | `Valores que edificam` / `Conteúdo privado, sem feed público, para cultivar o que aproxima a família.` |
| Terceiro recurso | `Rotina e conversa` / `Listas, lembretes e o chat da família...` | `Listas e rotina compartilhada` / `O que precisa ser feito, sem virar mais um grupo perdido no celular.` |
| Quarto recurso | `Presença e localização` / `Compartilhe onde está, celebre chegadas...` | `Chat e presença` / `Conversa, respostas e leitura em um só lugar, com a família certa.` |
| Planos | sem descrição por plano; nota com link | descrições `Comece sem pagar nada.`, `Para viver o Sião sem limites.` e `A melhor escolha para a família.`; nota `Planos e valores atuais do app.` |
| FAQ | sete perguntas, incluindo versão nova; lead `abra o app...` | seis perguntas do app; lead `Se a sua dúvida não estiver aqui, entre ou crie o espaço da sua família para conhecer o app.` |
| Header | botão `Abrir o Sião` | botão `Entrar` outlined, como no app |
| Footer | quatro colunas de marketing | divisor, `© 2026 Sião`, `Termos` e `Privacidade`, como no app |

## Diferenças intencionais da landing

- Agrupamento de recursos, planos e FAQ em um `FamilyCard` de seção com o heading dentro, conforme o pedido de composição. No `WelcomePage` de `main`, o heading dessas três seções fica fora do card; só o SUD e o CTA final são `FamilyCard` nativos.
- Links de navegação no header (`Para famílias SUD`, `Recursos`, `Planos`, `Dúvidas`): usam o mesmo header e a mesma escala do app, mas são âncoras de marketing; ficam ocultos abaixo de 1000, para não apertar o header do app.
- `Ver o que cabe aqui`: link de texto abaixo da nota do hero, para não competir com `Entrar`.
- `Baixar para Android` e `Ver versões`: links de texto no CTA final. O app não precisa deles; a landing é a porta de download.
- Ramos laterais e o ramo do CTA final: decoração da landing, fora do fluxo e sem impacto nas medidas.
- SEO, âncoras e metadados continuam específicos da landing.

## Espaçamentos e breakpoints

Os valores vêm do `WelcomePage` nativo:

- página: `min(1064px, 100% - 56px)` (o app usa 1120 com 28 de padding em cada lado); compacto `< 480`: `100% - 36px`;
- header: 18 de topo + 48 de linha = 66; hero: 66/42 antes e 58/44 depois; seções: 54/42 no topo;
- cards de seção: 20 de padding; 28 a partir de 900;
- valores do SUD: 20 de gap; recursos, planos e FAQ: 16/14;
- duas colunas nos valores, recursos e FAQ quando o card interno passa de 760, o que na landing acontece a partir de 856 de viewport;
- planos em três colunas a partir de 900;
- wide: `>= 900px`; compacto: `< 480px`;
- ramos decorativos: visíveis `>= 1100px`, regra que não é de componente.

## Galeria

`/componentes` (noindex, fora do sitemap e bloqueada no robots) mostra botões, card de seção, cards, campos, chips, planos, FAQ, header, footer e tokens para conferência lado a lado com o app. O `tool/finalize.dart` remove a rota do sitemap gerado pelo Jaspr e o `robots.txt` a bloqueia; `tool/build_site.sh` copia `componentes/` para o site publicado, porque o Worker só monta a raiz por padrão.
