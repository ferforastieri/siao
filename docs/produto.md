# Produto: Sião

## Em uma frase

O Sião é um app religioso independente para famílias Santos dos Últimos Dias
(SUD) guardarem memórias, história familiar e rotina em um espaço privado.

## Público

Famílias SUD que querem reunir a vida da família em um só lugar, com privacidade
e sem a lógica de rede social. O produto fala com quem valoriza família,
história familiar, convênio e templo, sem transformar a intimidade em conteúdo
público.

## Posicionamento

O Sião é:

- um app de família com foco no público SUD;
- um espaço privado por família, acessível por convite;
- um lugar para fotos, cartas, história, listas, chat, localização, músicas e
  jogos;
- um projeto independente.

O Sião não é:

- um app oficial da Igreja de Jesus Cristo dos Santos dos Últimos Dias;
- afiliado, endossado ou operado pela Igreja;
- um feed público ou uma rede social;
- uma fonte de doutrina ou orientação religiosa.

Hinos e arquivos oficiais da Igreja podem ser consultados no app por meio de
links e do catálogo público oficial, sempre com atribuição e abertura no domínio
da Igreja. O conteúdo não é copiado nem hospedado pelo Sião.

A nota de independência deve aparecer no site, no README e nos materiais
públicos do produto.

## Motivação

O Sião nasceu do amor e da saudade de Jade, filha do criador do projeto. A
landing apresenta essa motivação logo abaixo dos planos, com um convite para
conhecer a flor desenhada em memória de Jade.

## Termos que usamos

- Santos dos Últimos Dias (SUD)
- família
- história familiar
- convênio
- templo
- valores que edificam

Não inventamos doutrina, números, depoimentos ou promessas de endosso. Quando um
dado não existe, a página não apresenta número ou prova social.

## SEO

A landing é o app Flutter na raiz. O conteúdo público fica em
`frontend/app/lib/features/landing/landing_content.dart` e alimenta tanto a tela
quanto o HTML pré-renderizado por `frontend/app/tool/prerender.dart`. O build
gera:

- `title`, `description` e `keywords` com o posicionamento SUD;
- canonical, `lang="pt-BR"`, Open Graph e Twitter Card com imagem própria;
- JSON-LD de `Organization`, `WebSite`, `SoftwareApplication` e `FAQPage`;
- títulos, seções, FAQ e preços em HTML semântico, com o mesmo texto da tela;
- `sitemap.xml` e `robots.txt`;
- os ramos reais da logo como imagens PNG transparentes, sem desenho vetorial.

O HTML estático é servido a todas as pessoas; o Flutter assume a página em
seguida. Não há troca de conteúdo por User-Agent. Ao alterar o posicionamento,
mantenha conteúdo, README e este documento alinhados.

## Aviso de nova versão

Ao abrir, o app consulta a última release do GitHub e compara com a versão
instalada. O aviso usa o toast existente, com um link curto para baixar. A
consulta falha em silêncio sem rede, com limite de requisições ou resposta
inesperada, e não bloqueia a inicialização.

O workflow do APK grava a versão do `pubspec.yaml` no título da release, porque
o tag técnico da release é `latest`. O app lê a versão do tag quando ele é
semântico e, quando não é, do título da release ou do nome de um APK.
