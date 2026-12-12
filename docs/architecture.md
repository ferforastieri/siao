# Arquitetura do Sião

Documento da stack alvo: **Bun + Elysia + MongoDB**, com uma conexão WebSocket por sessão para operações JSON. O app continua Flutter e o site continua Jaspr. O código atual em `workers/api` é a implementação legada em Hono/Cloudflare e será substituído, não migrado.

- Status: proposta para revisão. Nada foi implantado.
- Escopo: arquitetura, fluxo de uma requisição WS, autenticação, limites e decisões.
- Fora de escopo: código de produção, migração de dados e deploy real.

## 1. Resumo

Uma única API Bun/Elysia roda no CT 135 do servidor do Fernando. O MongoDB guarda o estado. O ingresso é um Cloudflare Tunnel dedicado, com TLS na borda, e o CT não abre 80/443. Toda operação de dados do app passa por `/ws`; o HTTP fica restrito a saúde, autenticação de sessão, mídia binária e poucas exceções documentadas.

```mermaid
flowchart TB
  subgraph Clientes
    App["App Flutter Web e Android"]
    Site["Site Jaspr"]
  end
  Edge["Cloudflare<br/>TLS na borda"]
  Tunnel["cloudflared no CT 135<br/>túnel siao"]
  Proxy["Caddy interno opcional<br/>127.0.0.1:8080"]
  App -->|"HTTPS e WSS"| Edge
  Site -->|"HTTPS"| Edge
  Edge -->|"túnel siao"| Tunnel
  Tunnel -->|"HTTP 127.0.0.1:3000"| Gateway["API Bun/Elysia<br/>Gateway WS e HTTP"]
  Tunnel -.->|"se Caddy existir"| Proxy
  Proxy -.->|"/ws e /api"| Gateway
  Gateway --> Services["Serviços de domínio"]
  Services --> Mongo[("MongoDB 8<br/>127.0.0.1:27017")]
  Services --> Media[("Mídia em /srv/siao/media")]
  Services --> FCM["FCM"]
  Services --> WebPush["Web Push"]
  Scheduler["Agendador no processo"] --> Services
```

A mesma origem é uma decisão de segurança e de simplicidade: cookies `HttpOnly`, CSRF, WebSocket e mídia assinada funcionam sem CORS aberto e sem um domínio extra para a API.

## 2. Contexto e premissas

- O Cloudflare do Sião já foi removido: Worker, D1, R2, fila, Durable Objects, domínio e DNS. Nada nesta proposta usa `wrangler`.
- Não há migração de dados nem compatibilidade com o código atual. O banco novo nasce vazio.
- O desenho do CT 135 está fechado com o Sérgio: Ubuntu 24.04, 2 vCPU, 2 GB de RAM, 40 GB de disco, MongoDB 8 local, ingresso por Cloudflare Tunnel dedicado e `act_runner` com label `siao:host`. Ainda dependem de terceiros o host Proxmox e o acesso SSH, a autorização e o token do túnel, o domínio final e as credenciais do MongoDB.
- O app Flutter e o site Jaspr continuam como estão. Se o Fernando trocar uma das duas plataformas, este documento e o protocolo precisam de ajuste.
- Operações JSON passam por WebSocket. HTTP fica para `/health`, transferência binária de mídia e as exceções da seção 8.
- O Sião é multi-família. O `tenantId` vem sempre da sessão autenticada, nunca do corpo da requisição.

## 3. Componentes

| Componente | Responsabilidade | Observação |
| --- | --- | --- |
| Cloudflare + Tunnel | Termina TLS na borda e entrega o tráfego ao `cloudflared` | Túnel dedicado `siao`; nenhuma porta 80/443 no CT |
| Caddy interno (opcional) | Serve estáticos e repassa `/api` e `/ws` ao Bun | Só em `127.0.0.1:8080`, sem TLS próprio |
| API Bun/Elysia | Autenticação, autorização, regras de negócio, HTTP e WebSocket | `siao.service` em `127.0.0.1:3000`, um processo no CT 135 |
| Gateway WebSocket | Handshake, sessão, heartbeat, backpressure, roteamento de ações | Em memória, no mesmo processo da API |
| Serviços de domínio | Conteúdo, listas, chat, localização, notificações, jogos, billing | Validam tenant, papel e permissão |
| MongoDB | Estado durável, índices, TTL e agregações | MongoDB 8 local em `127.0.0.1:27017`, transações com replica set |
| Armazenamento de mídia | Fotos, vídeos, avatares e logos | Disco local no CT, acesso por URL assinada |
| Agendador | Notificações vencidas, limpeza de demo e limpeza periódica | `setInterval` no processo com lease no Mongo |
| Push | FCM no Android e Web Push no navegador | Credenciais em variáveis de ambiente |
| act_runner | Executa o workflow de deploy no CT 135 | `siao:host` (label `siao`, modo host); `sudo` só no helper `siao-deploy` |
| Gitea (CT 134) | Espelha o GitHub e dispara o deploy | Código e PRs continuam no GitHub |
| App Flutter | Interface Web e Android | Consome WS e HTTP de mídia |
| Site Jaspr | Landing pública e SEO | Consome apenas leitura pública e o logo |

## 4. Estrutura sugerida da API

```text
api/
  src/
    index.ts              cria Elysia, HTTP e upgrade WS
    config.ts             lê e valida variáveis de ambiente
    db/                   conexão, índices e repositórios
    auth/                 sessão, senha, ticket e principal
    realtime/             gateway, sessões, salas e heartbeat
    domains/              auth, tenants, content, lists, chat,
                          photos, location, notifications, games,
                          billing, branding
    media/                upload, assinatura e entrega
    jobs/                 agendador e tarefas periódicas
    http/                 health, auth bootstrap, webhooks e mídia
```

Cada domínio expõe ações WS e, quando necessário, uma rota HTTP. O gateway não contém regra de negócio: ele autentica, valida o envelope, chama o serviço e devolve o ack.

## 5. Fluxo de uma requisição WS

```mermaid
sequenceDiagram
  participant C as Cliente
  participant E as Cloudflare
  participant T as cloudflared
  participant A as API Bun
  participant M as MongoDB
  participant R as Realtime
  participant O as Outros clientes
  C->>E: GET /ws com cookie ou ticket
  E->>T: túnel siao
  T->>A: Upgrade WebSocket em 127.0.0.1:3000
  A->>A: Valida origem, versão e autenticação
  A->>M: Carrega usuário, membership e tenant
  M-->>A: Principal
  A->>R: Registra sessão na sala do tenant
  A-->>C: session.ready
  C->>A: id, action, payload
  A->>A: Valida payload, papel e permissão
  A->>M: Lê ou grava
  M-->>A: Resultado
  A-->>C: response com id, ok e data
  A->>R: Publica evento de domínio
  R-->>O: event com payload
```

Com Caddy interno, o `cloudflared` entrega em `127.0.0.1:8080` e o Caddy repassa o upgrade para o Bun. O restante do fluxo é igual.

Passo a passo:

1. O cliente abre `wss://<host>/ws` com o subprotocolo `siao.v1` e autentica por cookie de sessão ou ticket de uso único.
2. A API valida a origem, consome o ticket quando houver, verifica o JWT de acesso e carrega o principal com `userId`, `tenantId`, papel, vínculo e permissões.
3. Tenant suspenso, excluído, demo expirada ou membership ausente encerram o upgrade com erro antes de aceitar a conexão.
4. A conexão entra na sala do tenant e na sala do usuário. O servidor envia `session.ready` com `connectionId`, versão e limites.
5. O cliente envia `{ "id": "...", "action": "...", "payload": { ... } }`. O `id` é único na conexão e volta igual no ack.
6. O gateway valida o envelope, o tamanho e o schema da ação. Payload inválido retorna `VALIDATION_FAILED` sem chamar o serviço.
7. O serviço aplica as regras: tenant da sessão, acesso por área, papel de admin, restrição de demo e quotas do plano.
8. A resposta volta como `{ "id": "...", "ok": true, "data": { ... } }` ou `{ "id": "...", "ok": false, "error": { ... } }`.
9. Efeitos colaterais viram eventos de domínio para as salas interessadas. Exemplos: `chat.message.created`, `lists.items.updated`, `notifications.created`, `location.updated`.
10. O cliente pode ter mais de uma requisição em voo, mas o servidor limita a concorrência por sessão. Ver `docs/ws-protocol.md`.

## 6. Autenticação e sessão

### Cookies

- `siao_access`: JWT de acesso, 15 minutos, `HttpOnly`, `Secure`, `SameSite=Lax`.
- `siao_refresh`: token opaco de 90 dias, guardado apenas como hash no banco, `HttpOnly`, `Secure`, rotacionado a cada refresh.
- `siao_csrf`: token legível pelo app, enviado no header `X-CSRF-Token` em mutações HTTP.
- O refresh token é de uso único: cada refresh revoga o anterior e cria outro.

### Handshake do WebSocket

Duas formas, nesta ordem:

1. **Cookie de sessão**: usada no navegador e no Android quando o cookie está disponível. O servidor lê `siao_access` no upgrade. Se o token expirou, responde `401` antes do upgrade.
2. **Ticket de curta duração**: `POST /api/auth/ws-ticket` com cookie e CSRF devolve um ticket de 60 segundos, uso único, guardado como hash. O app abre `wss://<host>/ws?ticket=<ticket>`. O consumo é atômico no Mongo: `usedAt` só é gravado uma vez.

O ticket resolve o caso do Android e de clientes que não controlam o header `Cookie` no upgrade. Ele não substitui a sessão: o ticket só identifica `userId` e `tenantId`, e o principal é recarregado do banco no handshake.

### Autorização

- `membership.role`: `owner`, `admin` ou `member`.
- `membership.access`: lista de áreas liberadas (`memorias`, `playlist`, `cartas`, `jogos`, `listas`, `notas`, `localizacao`, `chat`, `nossaHistoria`).
- `platformRole`: `super_admin` apenas para administração da plataforma.
- Admin da família passa em qualquer área. `member` precisa da chave de acesso.
- `tenantId` nunca vem do payload. Toda consulta e toda gravação incluem o tenant da sessão.
- Demo: tenant com `isDemo` e `expiresAt`. Ações de escrita bloqueadas por `demoRestricted` retornam `DEMO_RESTRICTED`.
- Logout, expiração de sessão ou revogação fecham todos os sockets daquela sessão com `4001` e recusam ações na hora. O servidor não espera a próxima mensagem.
- Remoção de membership, tenant suspenso ou tenant excluído fecham os sockets do usuário ou do tenant com `4003`. A próxima ação também retorna `FORBIDDEN`.

## 7. Modelo de tempo real

- Uma conexão por sessão de app. Várias conexões do mesmo usuário são permitidas, uma por dispositivo.
- Salas automáticas: `tenant:<tenantId>` e `user:<userId>`.
- Chat global: o socket entra automaticamente na sala global do tenant, sem `chat.subscribe`.
- Conversas diretas: a sala `chat:<tenantId>:<conversationId>` exige `chat.subscribe` explícito e validação de participante.
- Eventos de tenant (listas, notificações, localização) são filtrados por acesso antes de entrar na fila do socket.
- Mensagens diretas só vão para participantes da conversa. O servidor não confia no filtro do cliente.
- Digitação, presença e localização em tempo real são efêmeras: ficam em memória e não são gravadas no Mongo, exceto a última localização.
- O fan-out é local ao processo. Se o deploy passar a ter mais de uma instância, será necessário um barramento (Mongo change streams ou Redis). Essa decisão fica para depois.

## 8. HTTP permitido

O HTTP não é o caminho padrão de dados. Nenhuma rota de dados da família fica em HTTP. Estas são as exceções, cada uma com motivo:

| Exceção | Rotas | Motivo |
| --- | --- | --- |
| Saúde | `GET /health`, `GET /health/ready` | Monitoramento e proxy não têm sessão WS |
| Login | `POST /api/auth/login` | Define cookies `HttpOnly` |
| Refresh | `POST /api/auth/refresh` | Rotaciona o refresh token e os cookies |
| Logout | `POST /api/auth/logout` | Limpa cookies e revoga a sessão |
| Troca de tenant | `POST /api/auth/switch-tenant` | Rotaciona os cookies para o novo tenant |
| Registro | `POST /api/auth/register` | Bootstrap da conta e dos cookies, mesma família do login |
| CSRF | `GET /api/auth/csrf` | Renova o token CSRF; pode ser dobrado no login e no refresh no futuro |
| Ticket do WebSocket | `POST /api/auth/ws-ticket` | É o passo anterior ao próprio WS |
| Demo pública | `POST /api/public/demo-sessions` | Cria conta e cookies sem sessão existente |
| Webhook de billing | `POST /api/billing/webhook` | O Stripe é o chamador externo |
| Mídia binária | `POST /api/media/upload`, `PUT /api/media/upload/:key`, `GET /api/media/:key`, `POST /api/media/avatar`, `POST /api/media/tenant-logo`, `POST /api/media/platform-logo` | Upload e download de bytes não passam por JSON no WS |
| Mapa | `GET /api/map/tiles/:z/:x/:y` | PNG público, cacheável, sem sessão |
| Leitura pública | `GET /api/public/legal`, `GET /api/public/branding/logo` | Landing, SEO e tela de login antes da sessão |
| Localização em segundo plano | `POST /api/location/update` com `Authorization: Bearer <location-token>` | O app pode estar em segundo plano, sem WS aberto |

As exceções de sessão, mídia binária, localização em segundo plano, webhook do Stripe e tiles do mapa são as confirmadas para o G1. Registro, CSRF, ticket, demo e leituras públicas são passos de bootstrap ou leituras sem sessão, não rotas de dados do app. Qualquer nova rota HTTP precisa entrar nesta tabela com o mesmo nível de justificativa. As decisões de contrato estão em `docs/ws-protocol.md`, seção 15.

## 9. Mídia

- O binário nunca passa pelo WebSocket.
- O app pede `media.upload.prepare` no WS e recebe `key`, `uploadUrl`, `expiresAt` e `maxBytes`.
- O upload vai para `PUT /api/media/upload/:key` com URL assinada e curta. O arquivo entra em quarentena.
- `media.upload.complete` valida o objeto, move para o diretório definitivo e registra o metadado.
- Leitura usa `GET /api/media/:key?expires=...&signature=...`, com validação de tenant e tipo.
- Limites iniciais: imagem até 25 MB, vídeo até 100 MB, avatar e logo até 8 MB.
- Tipos aceitos: `image/jpeg`, `image/png`, `image/webp`, `image/gif`, `video/mp4`, `video/webm`.
- O disco do CT guarda `/srv/siao/media/tenants/<tenantId>/...` e `/srv/siao/media/quarantine/...`.
- A limpeza de demo e a exclusão explícita de conta removem os arquivos por prefixo. Não há purge automático de mídia familiar. O backup da mídia é separado do backup do Mongo: snapshots por hardlink em `/var/backups/siao/media` às 03:40, com retenção de 14 dias. O `vzdump` do host às 04:30 cobre o rootfs inteiro em disco separado; ainda não há cópia externa ao servidor.

## 10. Jobs e push

O agendador roda dentro do processo da API, a cada 30 segundos:

- Notificações agendadas vencidas: até 100 por ciclo.
- Limpeza de tenants demo expirados, incluindo arquivos de mídia.
- Limpeza de sessões, tickets e tokens vencidos que o TTL do Mongo ainda não removeu.
- Reenvio de push com falha temporária fica para uma fase posterior; o primeiro corte só registra a falha.

Para evitar trabalho duplicado se houver mais de uma instância, cada ciclo tenta um lease curto no Mongo (`jobs_leases`). Com uma instância, o lease é barato e deixa a porta aberta para escala.

Push:

- FCM HTTP v1 no Android, com service account em variável de ambiente.
- Web Push com VAPID no navegador.
- Assinaturas inválidas (`404`, `410`, `UNREGISTERED`) são removidas.
- O chat envia push para os destinatários da conversa, sem gravar notificação duplicada no feed quando `includeNotification` for falso.

## 11. Segurança

- Cookies `HttpOnly`, `Secure` e `SameSite=Lax`. CSRF obrigatório em mutações HTTP.
- Origem do upgrade WS conferida contra uma allowlist. Origem desconhecida: `403` antes do upgrade.
- Senhas com Argon2id via `Bun.password.hash` e verificação em tempo constante.
- Tokens opacos guardados como SHA-256. Nunca em texto puro.
- Validação de schema em toda ação. Nada de `any` vindo do cliente.
- Toda consulta tem `tenantId` da sessão. Índices compostos começam por `tenantId`.
- Limite de payload JSON: 256 KB. Limite de binário: imagem 25 MB e vídeo 100 MB.
- Rate limit por IP, por sessão e por ação sensível.
- `tenant.locationEnabled=false` bloqueia leitura e escrita de localização no servidor, remove posições, presenças e tokens do tenant. Não é só esconder na interface. `membership.locationSharing=false` bloqueia o envio do próprio usuário.
- Mutações críticas usam `clientMutationId` persistido por 24 horas em coleção de idempotência. Chat usa também `clientMessageId` por conversa.
- Logs em JSON com `requestId`, `sessionId`, `tenantId`, `action`, duração e resultado. Sem conteúdo de mensagem, senha, token ou dado pessoal.
- Segredos só em `/etc/siao/siao.env` e `/etc/cloudflared`, com permissão `600` e dono `root`. Nunca no repositório, no banco ou no chat.
- Retenção: sessões e tickets por TTL; notificações por 180 dias; localização por 30 dias; eventos do Stripe por 90 dias. Mensagem apagada vira tombstone com `deletedAt` e texto nulo. Mídia da família fica até exclusão explícita; demo expira e limpa. Não há purge automático de mídia familiar.

## 12. Observabilidade

- `GET /health`: processo vivo, sem tocar no banco.
- `GET /health/ready`: ping no Mongo e teste de escrita no diretório de mídia. Retorna `503` quando algo essencial está fora.
- Logs estruturados no `journald`, com rotação pelo próprio systemd.
- Cada resposta e cada evento carrega `requestId` ou `connectionId` para correlacionar.
- Métricas ficam para depois. O primeiro corte usa health check, logs e um monitor externo simples.

## 13. Decisões (ADRs curtos)

| ID | Decisão | Motivo | Consequência |
| --- | --- | --- | --- |
| ADR-01 | WS para JSON, HTTP para exceções | Menos latência, um canal autenticado, eventos no mesmo lugar | App e API precisam de reconexão e heartbeat bem definidos |
| ADR-02 | Bun + Elysia | Runtime único, WebSocket nativo, tipagem e validação boas, deploy simples | Menos familiaridade que Node/Express; exige treino |
| ADR-03 | MongoDB | Documentos por tenant, listas e conversas cabem bem, TTL e índices resolvem retenção | Transações multi-documento exigem cuidado |
| ADR-04 | IDs ULID em string, com prefixo de tipo | Já são strings no app, ordenáveis por tempo, sem conversão de ObjectId | O prefixo deixa o tipo visível; um pouco maiores que ObjectId, sem problema no volume do Sião |
| ADR-05 | Um processo por CT | Simples de operar e barato para o tamanho da família | Fan-out em memória; escala horizontal exige barramento |
| ADR-06 | Mídia em disco local | Custo e simplicidade; o volume é pequeno | Backup e restauração do disco entram no plano de deploy |
| ADR-07 | Sem migração de dados | O Cloudflare já foi removido e o novo modelo é diferente | O banco nasce vazio; dados antigos não são importados |
| ADR-08 | Jobs no processo com lease | Evita mais um serviço no primeiro corte | Um reinício atrasa jobs; o lease evita duplicidade |
| ADR-09 | Mesma origem para app, site e API | Cookies, CSRF e WS sem CORS complexo | O proxy precisa rotear `/`, `/api` e `/ws` no mesmo host |
| ADR-10 | Flutter e Jaspr mantidos | Premissa do Fernando; reduz o escopo da mudança | O app precisa de uma camada WS nova e o site só de leitura pública |
| ADR-11 | Idempotência de 24h para mutações críticas | Retry e reconexão não podem duplicar chat, conteúdo ou billing | Uma coleção com TTL e uma chave por usuário e ação |
| ADR-12 | Retenção com tombstone e mídia até exclusão | Preserva histórico e evita purge automático de memória familiar | Backups precisam respeitar a janela de retenção |
| ADR-13 | Ingress por Cloudflare Tunnel dedicado, sem 80/443 público | Reduz a superfície exposta e deixa o TLS na borda | Depende da Cloudflare e do túnel `siao`; o `cloudflared` vira processo crítico |

## 14. Limites e não objetivos

- Não há compatibilidade com o código Hono/D1 atual.
- Não há importação de dados do D1, R2 ou Durable Objects.
- Não há múltiplas regiões, CDN ou replicação de Mongo no primeiro corte.
- Não há vídeo transcode, miniatura ou antivírus no primeiro corte. O upload valida tipo e tamanho.
- Não há busca full-text. Fica para uma fase posterior, se o volume justificar.
- Ainda não há deploy automático: o `act_runner` já está online no CT 135, mas o workflow `.gitea/workflows/deploy.yml` será criado com a API.

## 15. Pendências que dependem de outras pessoas

| Pendência | Depende de | Impacto |
| --- | --- | --- |
| Acesso SSH ao CT 135 | Sérgio | Bloqueia operação e diagnóstico |
| Autorização e token do túnel `siao` | Fernando e Sérgio | Bloqueia URL pública, TLS e WSS |
| Domínio final e DNS | Fernando | Bloqueia cookie, CORS e links públicos |
| Credenciais do MongoDB | Sérgio | Bloqueia `ready` e persistência |
| Teste de restauração completa do CT 135 | Sérgio | Valida o RTO e o procedimento |
| Cópia externa ao servidor | Sérgio e Fernando | Protege contra perda do host |
| Firebase, Stripe e VAPID | Fernando | Push e billing ficam desligados até configurar |
| Retenção de estatísticas de jogos | Fernando | Define TTL de `gameCompletions` |
| Monitor externo | Sérgio | Define alerta de queda |
| Limite de upload do plano Cloudflare | Fernando e Sérgio | Pode limitar o vídeo de 100 MB |

Enquanto essas pendências existirem, o deploy fica em rascunho. Ver `docs/deploy.md`.
