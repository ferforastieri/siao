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
- uma fonte de doutrina, conteúdo oficial ou orientação religiosa.

A nota de independência deve aparecer no site, no README e nos materiais
públicos do produto.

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

A landing pública em `frontend/landing` é a fonte do conteúdo indexável. Ela é
pré-renderizada no build e inclui:

- `title`, `description` e `keywords` com o posicionamento SUD;
- canonical e `lang="pt-BR"`;
- Open Graph e Twitter Card com imagem própria;
- JSON-LD de `Organization` e `SoftwareApplication`;
- títulos, seções e textos que repetem os mesmos termos de forma natural, sem
  keyword stuffing.

O Worker serve o HTML pré-renderizado da landing na raiz, em `/`, para todos os
visitantes. O app Flutter fica em `/app/`; `/termos` e `/privacidade`
redirecionam para as rotas equivalentes dentro do app. Ao alterar o
posicionamento, mantenha landing, README e este documento alinhados.

## Aviso de nova versão

Ao abrir, o app consulta a última release do GitHub e compara com a versão
instalada. O aviso usa o toast existente, com um link curto para baixar. A
consulta falha em silêncio sem rede, com limite de requisições ou resposta
inesperada, e não bloqueia a inicialização.

O workflow do APK grava a versão do `pubspec.yaml` no título da release, porque
o tag técnico da release é `latest`. O app lê a versão do tag quando ele é
semântico e, quando não é, do título da release ou do nome de um APK.
