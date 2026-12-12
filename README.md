# Sião

Um espaço privado para a família guardar memórias, organizar a rotina e conversar.

O Sião é um aplicativo multi-família: cada família tem seu próprio espaço,
seus membros, suas permissões e seu conteúdo. A mesma pessoa pode participar de
mais de uma família e alternar entre elas sem criar outra conta.

## Estado atual

O projeto está em transição para uma stack nova: **Bun + Elysia + MongoDB**, em
um CT no servidor do Fernando. O Cloudflare antigo do Sião já foi removido,
incluindo Worker, D1, R2 antigo, fila, Durable Objects, domínio e DNS. O novo
R2 é apenas o bucket privado `siao-media` para a mídia.

- A documentação da stack alvo está em [`docs/`](docs/).
- O código em `workers/api` e `workers/web` é a implementação legada em
  Hono/Cloudflare. Ele fica no repositório para referência e não é mais
  publicado.
- O app continua Flutter e o site continua Jaspr. Se o Fernando mudar uma das
  duas plataformas, a documentação será ajustada.
- A infraestrutura do CT 135 está preparada, mas o primeiro deploy da stack
  nova ainda não foi executado. O workflow de deploy já está versionado; o
  primeiro disparo depende do merge na `main`. O domínio
  `siao.vira.ia.br` já está publicado pelo Worker `siao-proxy`, que encaminha
  para o hostname de origem `siao-origin.fer.tec.br` e para o túnel `siao`; a
  validação da origem no CT 135 e do WSS está em andamento. Ver
  [`docs/deploy.md`](docs/deploy.md).

## O que dá para fazer

- Guardar fotos e vídeos em álbuns privados.
- Escrever notas, cartas e capítulos da história da família.
- Montar listas compartilhadas e marcar itens.
- Conversar no chat da família, com mensagens, fotos, respostas e indicadores de
  leitura.
- Compartilhar a localização em tempo real, com locais seguros, alertas de
  chegada/saída, bateria baixa, SOS e check-in.
- Criar playlists de músicas que marcaram momentos.
- Jogar quizzes e mini jogos em família.
- Receber notificações no aplicativo e no navegador.
- Convidar pessoas e definir o que cada uma pode acessar.

## Arquitetura

```mermaid
flowchart LR
  App["App Flutter Web e Android"] -->|"HTTPS e WSS"| Edge["Cloudflare<br/>TLS na borda"]
  Site["Site Jaspr"] -->|"HTTPS"| Edge
  Edge -->|"siao.vira.ia.br"| Proxy["Worker siao-proxy<br/>rota siao.vira.ia.br/*"]
  Proxy -->|"siao-origin.fer.tec.br"| Tunnel["cloudflared no CT 135<br/>túnel siao"]
  Tunnel -->|"/ws"| WS["API Bun e Elysia"]
  Tunnel -->|"/api/auth, /health"| HTTP["HTTP"]
  WS --> Mongo[("MongoDB 8")]
  HTTP --> Mongo
  WS --> R2[("Cloudflare R2<br/>bucket siao-media")]
  WS --> Push["FCM e Web Push"]
```

- **Uma conexão WebSocket por sessão** carrega as operações JSON do app.
- **Ingresso** por Cloudflare Tunnel dedicado, com TLS na borda. O subdomínio
  público passa pelo Worker `siao-proxy` (`siao.vira.ia.br/*`), que encaminha
  para `siao-origin.fer.tec.br`, o hostname de origem do túnel. O CNAME direto
  não é usado porque a rota wildcard `*.vira.ia.br/*` do Worker `vira` captura
  o subdomínio. O CT não abre 80/443; o Caddy interno é opcional e fica em
  `127.0.0.1:8080`.
- **HTTP** fica para `/health`, login, refresh, logout, troca de tenant,
  localização em segundo plano com Bearer e webhook do Stripe. A lista completa
  e as demais exceções de bootstrap estão em
  [`docs/architecture.md`](docs/architecture.md).
- **MongoDB** guarda usuários, famílias, membros, conteúdo, chat, localização,
  notificações, jogos e billing.
- **Mídia** fica no Cloudflare R2, bucket privado `siao-media`, com URL
  pré-assinada de curta duração. O binário não passa pelo WebSocket nem pelo
  HTTP da API.
- **Push** usa FCM no Android e Web Push no navegador.
- **Tempo real** usa salas por família e por conversa, com heartbeat,
  reconexão e backpressure definidos em
  [`docs/ws-protocol.md`](docs/ws-protocol.md).

## Documentação

| Documento | Conteúdo |
| --- | --- |
| [`docs/architecture.md`](docs/architecture.md) | Componentes, fluxo de uma requisição WS, autenticação, limites e ADRs |
| [`docs/ws-protocol.md`](docs/ws-protocol.md) | Envelope, ações, eventos, erros, heartbeat, reconexão, backpressure e mapeamento das rotas atuais |
| [`docs/mongodb.md`](docs/mongodb.md) | Coleções, campos, índices, unique, TTL e consultas principais |
| [`docs/deploy.md`](docs/deploy.md) | CT 135, Bun, MongoDB, Cloudflare Tunnel, health check, backup e rollback |
| [`server/README.md`](server/README.md) | Pacote da API nova, variáveis, handshake, ações, índices e testes |

## Estrutura do repositório

```text
frontend/app                 aplicativo Flutter (Web e Android)
frontend/landing             landing pública em Jaspr
frontend/packages/family_ui  pacote de UI compartilhado
server/                      API nova em Bun, Elysia, MongoDB e WebSocket
workers/api                  API legada em Hono/Cloudflare (referência)
workers/web                  entrypoint legado do Worker combinado (referência)
docs/                        arquitetura, protocolo, MongoDB e deploy
```

A fundação da API nova está em [`server/`](server/README.md), com `/health`,
`/ws`, configuração validada, índices e testes. Os domínios ainda não foram
migrados; o desenho completo está em
[`docs/architecture.md`](docs/architecture.md).

## Como rodar

### Pré-requisitos

- Bun 1.4.5
- MongoDB 8
- Flutter estável
- Dart 3.10 ou superior para o site Jaspr

### MongoDB local

Para desenvolvimento, um MongoDB local com replica set de nó único permite
transações:

```bash
mongod --replSet rs0 --dbpath /tmp/siao-mongo --bind_ip 127.0.0.1
mongosh --eval 'rs.initiate()'
```

O banco de desenvolvimento se chama `siao`. Nenhum dado real deve ser usado em
testes locais.

### API nova

```bash
cd server
bun install
cp .env.example .env
bun run dev
```

A API escuta em `http://localhost:3000`. O `/health` confirma o processo e o
`/ws` atende o protocolo descrito em
[`docs/ws-protocol.md`](docs/ws-protocol.md). As variáveis, os testes e o
handshake estão em [`server/README.md`](server/README.md). Nenhum segredo vai
para o repositório.

O código legado em `workers/api` não roda sem os recursos do Cloudflare e não
deve ser usado com `wrangler`.

### Aplicativo

```bash
cd frontend/app
flutter pub get
flutter run -d chrome \
  --dart-define=API_BASE_URL=http://localhost:3000/api \
  --dart-define=SOCKET_URL=http://localhost:3000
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

O deploy da stack nova será feito no CT 135, com Bun, MongoDB 8 local,
Cloudflare Tunnel e mídia no R2. O TLS termina na Cloudflare e o CT não abre
80/443. O runbook, as dependências e o rollback estão em
[`docs/deploy.md`](docs/deploy.md). O primeiro deploy ainda não foi executado.

- **Ingresso** pelo Worker `siao-proxy`, que leva `siao.vira.ia.br` ao hostname
  de origem `siao-origin.fer.tec.br` e ao túnel `siao`; o Caddy interno é
  opcional e fica em `127.0.0.1:8080`.
- **Deploy** pelo workflow `.gitea/workflows/deploy.yml`, com o Gitea
  espelhando o GitHub e o `act_runner` no próprio CT. O helper só roda depois
  de `bun install --frozen-lockfile`, `bun test` e `bun run typecheck` verdes
  em `server/`.
- **Backup** pelo `vzdump` diário do CT, com o MongoDB em modo snapshot
  crash-consistent. A mídia fica no R2, fora do `vzdump`. Ainda faltam teste de
  restauração completa e cópia externa do `vzdump`.
- **APK Android** continua sendo gerado pelo GitHub Actions e publicado na
  página de releases. O workflow precisa das novas URLs de API e socket.
- **Cloudflare Workers Builds** não é mais usado.

## Segurança e privacidade

- Login por **email e senha**. Não há telefone, SMS ou WhatsApp no fluxo.
- Senhas são protegidas com Argon2id; nunca são armazenadas em texto puro.
- A sessão usa cookies `HttpOnly`, `Secure` e `SameSite=Lax`, com refresh
  token rotativo e CSRF nas mutações HTTP.
- O WebSocket autentica por cookie ou ticket de uso único de 60 segundos.
- Toda operação é limitada à família da sessão. O identificador da família nunca
  vem do corpo da requisição.
- Cada membro tem um papel (`owner`, `admin` ou `member`) e permissões por área.
- Uploads e leituras de mídia usam URLs temporárias e assinadas.
- A administração da família e da plataforma fica dentro do próprio aplicativo,
  com permissões por papel.
- Segredos ficam no servidor, em arquivo com permissão restrita, e nunca no
  repositório.

## Links

- [Aplicativo Android](https://github.com/ferforastieri/siao/releases/latest/download/app-release.apk)
- [Repositório](https://github.com/ferforastieri/siao)
- Site e aplicativo web: `siao.vira.ia.br` publicado pelo Worker `siao-proxy`
  até o túnel `siao` no CT 135. A validação da origem e do WSS está em
  andamento. O endereço antigo não é mais publicado pelo Cloudflare.

## Licença

Projeto privado da família. Todos os direitos reservados.
