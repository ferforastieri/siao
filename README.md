# Sião

Um espaço privado para a família guardar memórias, organizar a rotina e conversar.

O Sião é um aplicativo multi-família: cada família tem seu próprio espaço,
seus membros, suas permissões e seu conteúdo. A mesma pessoa pode participar de
mais de uma família e alternar entre elas sem criar outra conta.

## Para quem é

O Sião é um **app religioso independente com foco no público SUD**, isto é,
Santos dos Últimos Dias. O produto foi desenhado para famílias que querem
guardar o que é sagrado e cotidiano no mesmo lugar, com privacidade.

Os valores que orientam a experiência são:

- **Família**: a rotina, as conversas e os pequenos rituais que fortalecem o lar.
- **História familiar**: fotos, cartas e nomes para a próxima geração encontrar
  o caminho de volta.
- **Convênio e templo**: um lugar para guardar memórias e propósitos que
  acompanham a vida de convênio.
- **Valores que edificam**: conteúdo privado, sem feed público, para cultivar o
  que aproxima a família.

O Sião **não é afiliado, endossado ou operado pela Igreja de Jesus Cristo dos
Santos dos Últimos Dias**. É um projeto independente, feito para servir famílias
que se identificam com esses valores. Não há doutrina, conteúdo oficial da
Igreja ou promessa de endosso dentro do produto.

## SEO e conteúdo público

A landing em `frontend/landing` é escrita em Jaspr e pré-renderizada em HTML no
build. O HTML inclui `title`, `description`, `keywords`, canonical, Open
Graph/Twitter, `lang="pt-BR"` e JSON-LD (`Organization` + `SoftwareApplication`)
com o mesmo posicionamento SUD da página. A landing é a raiz do site, servida em
HTML para qualquer visitante; o app Flutter fica em `/app/`.

Ao mudar o posicionamento, atualize em conjunto a landing, este README e
`docs/produto.md`, para que site, documentação e metadados continuem dizendo a
mesma coisa.

## O que dá para fazer

- Guardar fotos e vídeos em álbuns privados.
- Escrever notas, cartas e capítulos da história da família.
- Montar listas compartilhadas e marcar itens.
- Conversar no chat da família, com mensagens, fotos, respostas e indicadores de
  leitura.
- Compartilhar a localização em tempo real, com locais seguros, alertas de chegada/saída, bateria baixa, SOS e check-in.
- Criar playlists de músicas que marcaram momentos.
- Jogar quizzes e mini jogos em família.
- Receber notificações no aplicativo e no navegador.
- Receber um aviso curto quando houver uma versão nova do app no GitHub.
- Convidar pessoas e definir o que cada uma pode acessar.

## Arquitetura

```
Aplicativo (Flutter Web/Android)          Site (Jaspr)
                    │                            │
                    └──────── HTTPS e WebSocket ──┘
                                       │
                              Cloudflare Workers
                              API Hono na borda
                                       │
        ┌──────────────┬───────────────┼──────────────┬─────────────┐
        │              │               │              │             │
     Banco D1       Mídia R2      Tempo real      Filas/Cron    Firebase
     (dados)        (fotos)      (Durable Objects) (rotinas)     (push)
```

- **Aplicativo e site** rodam na Cloudflare e conversam com a API pela
  mesma origem, o que mantém cookies, sessões e WebSocket simples e seguros.
  A landing pública ocupa a raiz (`/`) e o app Flutter fica em `/app/`.
- **API** concentra autenticação, permissões, regras de negócio e acesso aos dados.
- **Banco** guarda usuários, famílias, membros e todo o conteúdo textual.
- **Mídia** fica em armazenamento privado; o acesso é sempre temporário e assinado.
- **Tempo real** mantém o chat, as listas e as notificações sincronizados entre os
  aparelhos da mesma família.
- **Rotinas** cuidam de notificações agendadas, limpeza de sessões e remoção de
  demonstrações expiradas.
- **Push** usa Web Push no navegador e Firebase no Android.

## Segurança e privacidade

- Login por **email e senha**. Não há telefone, SMS ou WhatsApp no fluxo.
- Senhas são protegidas por hash; nunca são armazenadas em texto puro.
- A sessão usa cookies seguros e tokens de curta duração.
- Toda operação é limitada à família da sessão. O identificador da família nunca
  vem do corpo da requisição.
- Cada membro tem um papel (`owner`, `admin` ou `member`) e permissões por área.
- Uploads e leituras de mídia usam URLs temporárias.
- A administração da família e da plataforma fica dentro do próprio aplicativo, com permissões por papel.

## Estrutura do repositório

```
frontend/app       aplicativo Flutter (Web e Android)
frontend/landing   fonte da landing pública (build incorporado ao siao)
workers/api        código da API, banco, tempo real, filas e notificações
workers/web        entrypoint do Worker combinado (landing, app, API e WebSocket)
```

## Como rodar

### Pré-requisitos

- Node.js 22 ou superior
- Flutter estável
- Dart 3.13 ou superior
- Conta Cloudflare com Workers, D1 e R2 para o ambiente completo

### API

Em produção, a API roda dentro do Worker `siao`, em `/api` e `/ws`. Para
desenvolvimento local do Worker completo:

```bash
cd frontend/app
flutter build web --release --base-href /app/
npx wrangler dev
```

O arquivo `.dev.vars` contém apenas configurações locais; os valores de produção
ficam nos segredos do Worker na Cloudflare.

### Aplicativo

```bash
cd frontend/app
flutter pub get
flutter run -d chrome \
  --dart-define=API_BASE_URL=http://localhost:8787/api \
  --dart-define=SOCKET_URL=http://localhost:8787
```

Para Android, use o mesmo comando com um dispositivo ou emulador conectado.

### Site

```bash
cd frontend/landing
dart pub get
dart pub global activate jaspr_cli 0.23.4
jaspr serve
```

## Deploy

- **Site e API** são publicados automaticamente pelo Cloudflare Workers Builds
  no Worker `siao`. O build roda `frontend/app/tool/workers_build.sh` e o deploy
  roda `npx wrangler deploy`.
- **Cloudflare Workers Builds:** root directory `frontend/app`, build command
  `bash tool/workers_build.sh`, deploy command `npx wrangler deploy`.
  Watch paths: `frontend/app/**`, `frontend/landing/**` e `workers/**`.
  O script instala Flutter/Dart, gera o app em `/app/` e a landing na raiz.
- O GitHub Actions cuida somente do APK Android.
- **Aplicativo Android** é gerado pelo GitHub Actions e publicado na página de
  releases. O título da release recebe a versão do `pubspec.yaml`, que o app usa
  para avisar quando há uma versão mais nova.
- Configurações e credenciais ficam nos painéis da Cloudflare e do GitHub; nada
  sensível é versionado.

## Links

- Landing pública: https://siao.fer.tec.br
- Aplicativo web: https://siao.fer.tec.br/app/
- Aplicativo Android: https://github.com/ferforastieri/siao/releases/latest/download/app-release.apk
- API: https://siao.fer.tec.br/api/health

## Licença

Projeto privado da família. Todos os direitos reservados.
