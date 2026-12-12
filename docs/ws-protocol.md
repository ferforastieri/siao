# Protocolo WebSocket do Sião

Contrato da conexão entre o app Flutter e a API Bun/Elysia. Toda operação JSON do app passa por aqui. HTTP fica para as exceções listadas em `docs/architecture.md`.

- Versão do protocolo: `1`
- Subprotocolo: `siao.v1`
- Endpoint: `wss://<host>/ws`
- Formato: JSON UTF-8
- Uma conexão por sessão de app, por dispositivo

## 1. Convenções

- Campos em `camelCase`.
- IDs são strings. O servidor usa ULID de 26 caracteres com prefixo de tipo (`usr_`, `ten_`, `lst_`, `itm_`, `cnv_`, `msg_`).
- Datas são strings ISO 8601 em UTC, por exemplo `2026-12-12T18:30:00.000Z`.
- `tenantId` nunca aparece no payload. Ele vem da sessão.
- Listas paginadas usam `page` e `limit` na entrada e `{ items, page, limit, total, pages }` na saída. `page` e `limit` menores que 1 são normalizados para 1; `limit` é limitado a 100; página além do fim devolve `items: []` com `total` correto.
- Campos opcionais podem ser omitidos. `null` só quando o contrato permitir.
- O cliente deve ignorar campos e eventos desconhecidos. Isso permite evolução aditiva dentro da versão 1.
- Excluir recurso inexistente retorna `NOT_FOUND`. Repetir uma exclusão só é idempotente quando a ação declara isso; `chat.message.delete` é a exceção e devolve o tombstone com sucesso.
- Mutações críticas aceitam `clientMutationId`; chat aceita também `clientMessageId`. A idempotência está na seção 11.
- Datas de entrada e saída são ISO 8601 em UTC. O app converte para o fuso da família.

## 2. Conexão e versão

O cliente abre a conexão com o subprotocolo:

```http
GET /ws HTTP/1.1
Host: siao.example.com
Upgrade: websocket
Connection: Upgrade
Sec-WebSocket-Key: <chave gerada pelo cliente>
Sec-WebSocket-Version: 13
Sec-WebSocket-Protocol: siao.v1
Origin: https://siao.example.com
Cookie: siao_access=<jwt>
```

O servidor responde `101` e ecoa `siao.v1`. Sem o subprotocolo ou com um subprotocolo não suportado, responde `400` antes do upgrade; `4004` só se a falha ocorrer depois do upgrade.

Regras de versão:

- Mudanças aditivas (novo campo opcional, novo evento, nova ação) não mudam a versão.
- Mudança incompatível cria `siao.v2` e um período de convivência com `siao.v1`.
- O servidor informa `protocol: 1` em `session.ready`.
- O cliente não deve enviar campos de versões futuras.

Origem:

- Navegador precisa enviar `Origin` na allowlist. Origem fora da lista recebe `403` antes do upgrade.
- Cliente nativo (Android) pode omitir `Origin`, mas só autentica com ticket de curta duração. Sem `Origin` e sem ticket, o upgrade é recusado.
- O servidor nunca aceita `Origin` arbitrário, mesmo com ticket.

## 3. Handshake e autenticação

### 3.1 Cookie de sessão

No navegador e no Android, quando o cookie está disponível, o upgrade leva `siao_access`. O servidor valida o JWT e carrega o principal. Token sem `exp`, inválido ou expirado recebe `401` antes do upgrade. O socket fecha no vencimento do `exp`, e a sessão em `authSessions` é revalidada antes de cada ação; logout ou revogação impede a reconexão e derruba o socket. A revalidação exige o mesmo `tenantId` da conexão e conta no limite de ações em voo da conexão.

Vantagem: uma ida a menos. Limitação: alguns clientes Android não enviam `Cookie` no upgrade com a mesma facilidade que o navegador.

### 3.2 Ticket de curta duração

O app pede um ticket por HTTP, com cookie e CSRF:

```http
POST /api/auth/ws-ticket
Cookie: siao_access=<jwt>; siao_csrf=<token>
X-CSRF-Token: <token>
```

```json
{
  "ok": true,
  "data": {
    "ticket": "t_01J8Z3K4M5N6P7Q8R9S0T1U2V3",
    "expiresIn": 60
  },
  "timestamp": "2026-12-12T18:30:00.000Z"
}
```

Depois:

```text
wss://siao.example.com/ws?ticket=t_01J8Z3K4M5N6P7Q8R9S0T1U2V3
```

Regras do ticket:

- 60 segundos de validade.
- Uso único. O consumo é atômico; o segundo uso falha.
- Guardado apenas como hash.
- Ao consumir, o servidor recarrega o principal do banco. O ticket não carrega permissões.
- Ticket inválido, expirado ou já usado recebe `401` antes do upgrade; `4002` só se a falha ocorrer depois do upgrade.

### 3.3 Sessão pronta

Assim que o upgrade é aceito, o servidor envia:

```json
{
  "event": "session.ready",
  "payload": {
    "connectionId": "conn_01J8Z3K4M5N6P7Q8R9S0T1U2V3",
    "protocol": 1,
    "user": {
      "id": "usr_01J8Z3K4M5N6P7Q8R9S0T1U2V3",
      "name": "Ana",
      "membershipRole": "member",
      "relationship": "wife",
      "access": ["memorias", "listas", "chat", "notas"]
    },
    "tenant": {
      "id": "ten_01J8Z3K4M5N6P7Q8R9S0T1U2V3",
      "slug": "familia-exemplo",
      "locationEnabled": true
    },
    "heartbeatIntervalMs": 25000,
    "maxPayloadBytes": 262144
  },
  "meta": {
    "seq": 1,
    "serverTime": "2026-12-12T18:30:00.000Z"
  }
}
```

O cliente só deve considerar a sessão utilizável depois de `session.ready`.

A troca de família passa por `POST /api/auth/switch-tenant`, que rotaciona os cookies e emite um novo `sid` ligado ao novo tenant. O cliente fecha o socket antigo e abre outro; o novo `session.ready` traz o tenant e as permissões atualizadas. O socket antigo não muda de contexto: a revalidação exige `authSessions.tenantId` igual ao tenant da conexão, sem `null` como curinga, então o `sid` antigo deixa de valer para o tenant novo. Se o usuário não tiver vínculo com o tenant pedido, o HTTP retorna `403` e o socket antigo não muda de contexto.

## 4. Envelope

### 4.1 Requisição

```json
{
  "id": "c-1",
  "action": "lists.items.create",
  "payload": {
    "listId": "lst_01J8Z3K4M5N6P7Q8R9S0T1U2V3",
    "text": "Comprar pão"
  }
}
```

| Campo | Tipo | Obrigatório | Regra |
| --- | --- | --- | --- |
| `id` | string | sim | Único na conexão, 1 a 64 caracteres, devolvido igual no ack |
| `action` | string | sim | Uma ação do catálogo da seção 7 |
| `payload` | object | não | Padrão `{}`. Máximo de 256 KB |

O cliente deve ter no máximo 8 requisições em voo e timeout de 20 segundos por ack. JSON malformado recebe `BAD_REQUEST`; frame binário inesperado ou reincidência fecha com `1008`, sem derrubar os outros sockets.

### 4.2 Resposta de sucesso

```json
{
  "id": "c-1",
  "ok": true,
  "data": {
    "id": "itm_01J8Z3K4M5N6P7Q8R9S0T1U2V3",
    "listId": "lst_01J8Z3K4M5N6P7Q8R9S0T1U2V3",
    "text": "Comprar pão",
    "checked": false,
    "createdAt": "2026-12-12T18:31:00.000Z"
  },
  "meta": {
    "requestId": "req_01J8Z3K4M5N6P7Q8R9S0T1U2V3",
    "serverTime": "2026-12-12T18:31:00.000Z"
  }
}
```

### 4.3 Resposta de erro

```json
{
  "id": "c-1",
  "ok": false,
  "error": {
    "code": "VALIDATION_FAILED",
    "message": "Informe o texto do item.",
    "details": [
      { "path": "text", "message": "text é obrigatório" }
    ],
    "retryable": false
  },
  "meta": {
    "requestId": "req_01J8Z3K4M5N6P7Q8R9S0T1U2V3",
    "serverTime": "2026-12-12T18:31:00.000Z"
  }
}
```

Quando `code` for `RATE_LIMITED`, `error` inclui `retryAfterMs` em milissegundos, além de `retryable: true`. Os demais erros omitem o campo.

### 4.4 Evento

```json
{
  "event": "lists.items.created",
  "payload": {
    "id": "itm_01J8Z3K4M5N6P7Q8R9S0T1U2V3",
    "listId": "lst_01J8Z3K4M5N6P7Q8R9S0T1U2V3",
    "text": "Comprar pão",
    "checked": false,
    "createdBy": "usr_01J8Z3K4M5N6P7Q8R9S0T1U2V3",
    "createdAt": "2026-12-12T18:31:00.000Z",
    "updatedAt": "2026-12-12T18:31:00.000Z"
  },
  "meta": {
    "seq": 42,
    "serverTime": "2026-12-12T18:31:00.000Z"
  }
}
```

`seq` é um contador por conexão, não por tenant. Ele serve para detectar lacunas e depurar. Não há replay de evento: ao reconectar, o cliente refaz a leitura da tela atual.

## 5. Heartbeat e sessão

O servidor é o dono do heartbeat:

1. A cada 25 segundos, envia `session.ping` com um `nonce`.
2. O cliente responde com a ação `session.pong` e o mesmo `nonce`.
3. O servidor fecha com `1001` se não receber o pong em 10 segundos.
4. O cliente considera a conexão morta se não receber nenhum frame em 60 segundos.

```json
{
  "event": "session.ping",
  "payload": {
    "nonce": "p_01J8Z3K4M5N6P7Q8R9S0T1U2V3",
    "sentAt": "2026-12-12T18:32:00.000Z"
  }
}
```

```json
{
  "id": "c-2",
  "action": "session.pong",
  "payload": {
    "nonce": "p_01J8Z3K4M5N6P7Q8R9S0T1U2V3"
  }
}
```

O cliente pode enviar `ping` a qualquer momento para medir latência. O servidor responde com `pong` e `serverTime`.

### 5.1 Logout, expiração e remoção de vínculo

- Logout HTTP revoga a sessão, revoga o token de localização do usuário e fecha todos os sockets daquela sessão com `4001`, sem esperar a próxima ação.
- Access token expirado faz a próxima ação retornar `AUTH_EXPIRED`; o cliente pode fazer um refresh HTTP e reconectar. O socket não fica aceitando ações com sessão vencida.
- Remoção de membership, tenant suspenso ou tenant excluído fecha os sockets do usuário ou do tenant com `4003`.
- Depois do fechamento, o servidor remove a sessão do registry e não entrega mais eventos. A próxima ação, se o socket ainda existir por algum instante, retorna `FORBIDDEN`.
- O cliente não deve tentar reconectar em loop nesses casos. `4001` pede refresh uma vez; `4003` pede voltar para a seleção de família ou para o login.
- Em `SIGTERM`, o servidor para de aceitar novas conexões, fecha as existentes com `1001` e drena por até 20 segundos. O cliente reconecta com backoff quando a API voltar.

## 6. Códigos de erro

| Código | HTTP equivalente | Retryable | Quando ocorre |
| --- | --- | --- | --- |
| `BAD_REQUEST` | 400 | não | Envelope ou JSON inválido |
| `VALIDATION_FAILED` | 422 | não | Schema do payload falhou, com `details` |
| `AUTH_REQUIRED` | 401 | não | Conexão sem sessão válida |
| `AUTH_EXPIRED` | 401 | sim, após refresh | JWT expirou durante a sessão |
| `FORBIDDEN` | 403 | não | Sem membership, sem acesso ou papel insuficiente |
| `NOT_FOUND` | 404 | não | Recurso inexistente ou fora do tenant |
| `CONFLICT` | 409 | não | Email, slug, palavra ou configuração duplicada |
| `MUTATION_IN_PROGRESS` | 409 | sim | Outra requisição com o mesmo `clientMutationId` ainda está em andamento |
| `RATE_LIMITED` | 429 | sim | Limite por sessão, IP ou ação, com `retryAfterMs` |
| `PAYLOAD_TOO_LARGE` | 413 | não | JSON acima de 256 KB |
| `UNSUPPORTED_ACTION` | 400 | não | Ação fora do catálogo ou desconhecida |
| `DEMO_RESTRICTED` | 403 | não | Ação bloqueada no tenant de demonstração |
| `QUOTA_EXCEEDED` | 403 | não | Limite do plano, como 10 fotos no Free |
| `SERVICE_UNAVAILABLE` | 503 | sim | Mongo ou dependência externa fora |
| `INTERNAL` | 500 | talvez | Erro inesperado, com `requestId` para suporte |

Quando `retryable` for `true`, o cliente pode tentar de novo com backoff. Nunca repita uma mutação sem `clientMutationId` ou `clientMessageId`; veja a seção 11.

### 6.1 Códigos de fechamento

| Código | Motivo |
| --- | --- |
| `1000` | Fechamento normal |
| `1001` | Servidor saindo ou heartbeat perdido |
| `1008` | Violação de política, origem ou autenticação inválida |
| `1011` | Erro interno do servidor |
| `1013` | Backpressure, tente novamente |
| `4001` | Sessão expirada ou revogada, faça refresh e reconecte |
| `4002` | Ticket inválido, expirado ou já usado, quando a falha ocorre depois do upgrade; antes dele, HTTP `401` |
| `4003` | Tenant suspenso, excluído, demo expirada ou membership removida |
| `4004` | Versão de protocolo não suportada, quando a falha ocorre depois do upgrade; antes dele, HTTP `400` |
| `4008` | Limite de conexões simultâneas por usuário excedido; requisições usam `RATE_LIMITED` |
| `4010` | Servidor em manutenção |

## 7. Catálogo de ações

Toda ação exige conexão autenticada. O guard indica a permissão adicional. Ações de criação de conteúdo e billing aceitam `clientMutationId`; chat aceita `clientMutationId` e `clientMessageId`. Esses campos não aparecem em todas as linhas para não repetir a convenção da seção 11.

Legenda de guard:

- `auth`: qualquer membro ativo do tenant.
- `access:<chave>`: admin ou membro com a chave.
- `admin`: `owner` ou `admin`.
- `platform`: `platformRole: super_admin`.
- `demo-block`: bloqueada em tenant demo.
- `public`: não exige sessão, mas hoje só existe em HTTP.

### 7.1 Sessão e perfil

| Ação | Payload | Retorno | Eventos | Guard |
| --- | --- | --- | --- | --- |
| `session.pong` | `{ nonce }` | `{ ok: true }` | nenhum | auth |
| `ping` | `{}` | `{ pong: true, serverTime }` | nenhum | auth |
| `auth.me` | `{}` | `{ user, tenant }` | nenhum | auth |
| `auth.tenants.list` | `{}` | `{ items }` | nenhum | auth |
| `auth.locationToken.create` | `{}` | `{ token, expiresIn }` | nenhum | access:localizacao |
| `profile.update` | `{ name? }` | `{ user }` | `tenant.members.changed` | auth, demo-block |
| `profile.avatar.set` | `{ key }` | `{ user }` | `tenant.members.changed` | auth, demo-block |
| `preferences.get` | `{}` | `{ primaryColor, fontFamily, themeMode, homeScene }` | nenhum | auth |
| `preferences.update` | `{ primaryColor?, fontFamily?, themeMode?, homeScene? }` | preferências completas | nenhum | auth |

### 7.2 Tenant, membros, convites e plataforma

| Ação | Payload | Retorno | Eventos | Guard |
| --- | --- | --- | --- | --- |
| `tenant.get` | `{}` | `{ tenant }` | nenhum | auth |
| `tenant.update` | `{ name }` | `{ tenant }` | `tenant.updated` | admin, demo-block |
| `tenant.location.set` | `{ enabled }` | `{ tenant }` | `location.settings` | admin, demo-block |
| `tenant.branding.logo.set` | `{ key }` | `{ tenant }` | `tenant.updated` | admin, demo-block |
| `tenant.members.list` | `{}` | `{ items }` | nenhum | admin |
| `tenant.invitations.list` | `{}` | `{ items }` | nenhum | admin |
| `tenant.invitations.create` | `{ email, membershipRole?, relationship?, access? }` | `{ id, email, role, expiresAt, token }` | `tenant.invitations.changed` | admin, demo-block |
| `tenant.invitations.revoke` | `{ id }` | `{ ok }` | `tenant.invitations.changed` | admin, demo-block |
| `invitation.accept` | `{ token }` | `{ tenant }` | `tenant.members.changed` | auth |
| `users.list` | `{ page?, limit? }` | paginação de membros | nenhum | admin |
| `users.get` | `{ id }` | membro | nenhum | admin |
| `users.update` | `{ id, membershipRole?, relationship?, access? }` | membro atualizado | `tenant.members.changed` | admin, demo-block |
| `users.remove` | `{ id }` | `{ ok }` | `tenant.members.changed` | admin, demo-block |
| `platform.tenants.list` | `{ page?, limit? }` | paginação de tenants | nenhum | platform |
| `platform.tenants.status.update` | `{ id, status }` | tenant | `tenant.updated` | platform |
| `platform.settings.get` | `{}` | `{ terms, privacy, logoVersion, updatedAt }` | nenhum | platform |
| `platform.settings.update` | `{ terms?, privacy? }` | `{ ok }` | `platform.settings.updated` | platform |
| `platform.logo.set` | `{ key }` | `{ version }` | `platform.settings.updated` | platform |

Regras de membros:

- Só `owner` altera `owner` ou promove/rebaixa administradores.
- O `owner` não pode ser removido. A transferência de propriedade fica para uma ação futura.
- `membershipRole` é `owner`, `admin` ou `member`. `relationship` é `husband`, `wife`, `children` ou `friends`.
- Convite expira em 7 dias e só pode ser aceito pelo email convidado.

### 7.3 Conteúdo

| Ação | Payload | Retorno | Eventos | Guard |
| --- | --- | --- | --- | --- |
| `notes.list` | `{ page?, limit? }` | paginação de notas | nenhum | access:notas |
| `notes.create` | `{ title, content, date? }` | nota | nenhum | access:notas |
| `notes.update` | `{ id, title?, content?, date? }` | nota | nenhum | access:notas |
| `notes.delete` | `{ id }` | `{ ok }` | nenhum | access:notas |
| `letters.list` | `{ page?, limit? }` | paginação de cartas | nenhum | access:cartas |
| `letters.get` | `{ id }` | carta | nenhum | access:cartas |
| `letters.create` | `{ title, content, date? }` | carta | `notifications.created` | access:cartas |
| `letters.update` | `{ id, title?, content?, date? }` | carta | nenhum | access:cartas |
| `letters.delete` | `{ id }` | `{ ok }` | nenhum | access:cartas |
| `journey.list` | `{ page?, limit? }` | paginação de capítulos | nenhum | access:nossaHistoria |
| `journey.get` | `{ id }` | capítulo | nenhum | access:nossaHistoria |
| `journey.create` | `{ title, content, date? }` | capítulo | nenhum | access:nossaHistoria |
| `journey.update` | `{ id, title?, content?, date? }` | capítulo | nenhum | access:nossaHistoria |
| `journey.delete` | `{ id }` | `{ ok }` | nenhum | access:nossaHistoria |
| `songs.list` | `{ page?, limit? }` | paginação de músicas | nenhum | access:playlist |
| `songs.get` | `{ id }` | música | nenhum | access:playlist |
| `songs.create` | `{ title, artist, spotifyUrl, moment, description?, date? }` | música | nenhum | access:playlist |
| `songs.update` | `{ id, title?, artist?, spotifyUrl?, moment?, description?, date? }` | música | nenhum | access:playlist |
| `songs.delete` | `{ id }` | `{ ok }` | nenhum | access:playlist |
| `lists.list` | `{ page?, limit? }` | paginação de listas | nenhum | access:listas |
| `lists.create` | `{ title, description? }` | lista | `lists.created` | access:listas |
| `lists.update` | `{ id, title?, description? }` | lista | `lists.updated` | access:listas |
| `lists.delete` | `{ id }` | `{ ok }` | `lists.deleted` | access:listas |
| `lists.items.list` | `{ listId, page?, limit? }` | paginação de itens | nenhum | access:listas |
| `lists.items.create` | `{ listId, text, checked? }` | item | `lists.items.created` | access:listas |
| `lists.items.update` | `{ id, text?, checked? }` | item | `lists.items.updated` | access:listas |
| `lists.items.delete` | `{ id }` | `{ ok }` | `lists.items.deleted` | access:listas |
| `home.get` | `{}` | configuração da Home | nenhum | auth |
| `home.update` | `{ events, galleryImages?, galleryOrder?, galleryTitle?, galleryTitleVisible?, galleryTitleLayout? }` | configuração da Home | `home.updated` | auth |

Regras de conteúdo:

- `letters.create` gera `notifications.created` com título, sem o corpo da carta.
- `spotifyUrl` é validado como URL. Link inválido retorna `VALIDATION_FAILED`.
- Edição concorrente usa a última gravação e mantém `updatedAt` coerente. Não há bloqueio otimista no primeiro corte.
- Excluir ID inexistente retorna `NOT_FOUND`. A exceção é `chat.message.delete`, que é idempotente e devolve o tombstone na segunda chamada.

### 7.4 Fotos e mídia

| Ação | Payload | Retorno | Eventos | Guard |
| --- | --- | --- | --- | --- |
| `photos.list` | `{ page?, limit?, album? }` | paginação de fotos | nenhum | access:memorias |
| `photos.albums` | `{}` | `{ items: [{ album, count }] }` | nenhum | access:memorias |
| `photos.get` | `{ id }` | foto | nenhum | access:memorias |
| `photos.create` | `{ mediaKey, type, caption?, album?, takenAt? }` | foto | `photos.created` | access:memorias |
| `photos.update` | `{ id, caption?, album?, takenAt? }` | foto | `photos.updated` | access:memorias |
| `photos.delete` | `{ id }` | `{ ok }` | `photos.deleted` | access:memorias |
| `media.url.get` | `{ key }` | `{ url, expiresAt }` | nenhum | access da área |
| `media.upload.prepare` | `{ kind, contentType, sizeBytes }` | `{ key, uploadUrl, method, expiresAt, maxBytes }` | nenhum | access da área |
| `media.upload.complete` | `{ key }` | `{ key, size, contentType }` | nenhum | access da área |
| `media.upload.status` | `{ jobId }` | `{ state, progress, result }` | nenhum | access da área |

`kind`: `photo`, `video`, `avatar`, `tenant-logo` ou `platform-logo`. O guard por tipo é: `avatar` exige `auth`; `tenant-logo` exige `admin`; `platform-logo` exige `platform`; `photo` e `video` exigem `access:memorias`. O servidor valida a permissão pelo tipo e pelo tenant.

Ordem obrigatória para avatar e logo:

1. `media.upload.prepare` devolve a key de quarentena e a URL pré-assinada.
2. O cliente envia os bytes com `PUT` direto ao R2.
3. `media.upload.complete` valida o objeto e o move da quarentena para o prefixo definitivo.
4. Só depois da conclusão, `profile.avatar.set`, `tenant.branding.logo.set` ou `platform.logo.set` grava a key no perfil, no tenant ou na plataforma.

`media.upload.complete` é o único dono da finalização: nenhuma ação `*.set` move objeto. As ações `*.set` aceitam apenas key já finalizada; key ainda em quarentena retorna `VALIDATION_FAILED` com `details.reason = "MEDIA_NOT_FINALIZED"`. Key de outro tenant retorna `FORBIDDEN` ou `NOT_FOUND`.

Regras de mídia:

- A mídia final fica no Cloudflare R2, bucket `siao-media`, privado. O endpoint S3 é `https://3511b03a1384eea0ca5e69de8d026bf5.r2.cloudflarestorage.com`.
- `media.upload.prepare` devolve uma URL pré-assinada de `PUT` para o prefixo de quarentena do R2. O cliente envia os bytes direto ao R2, sem passar pelo WebSocket nem pelo HTTP da API.
- `media.upload.complete` valida o objeto no R2, move da quarentena para o prefixo definitivo do tenant e registra o metadado. É o único passo que finaliza a mídia. É idempotente para a mesma key. Se a key não existir na quarentena, retorna `NOT_FOUND`; se já tiver sido movida, devolve o mesmo resultado.
- `profile.avatar.set`, `tenant.branding.logo.set` e `platform.logo.set` só gravam a referência a uma key já finalizada. Eles não movem, não copiam e não validam bytes; a validação do objeto é responsabilidade de `media.upload.complete`.
- `media.url.get` devolve uma URL pré-assinada de `GET` com validade curta. O servidor valida tenant, tipo e permissão antes de assinar; o cliente nunca recebe as credenciais do R2.
- `photos.create` só aceita `mediaKey` final do próprio tenant, já movida da quarentena, e com tipo compatível. Key de outro tenant, quarentena ou tipo divergente retorna `FORBIDDEN` ou `VALIDATION_FAILED`.
- URL pré-assinada inválida, expirada ou de outro tenant não grava bytes.
- Avatar e logo têm limite de 8 MB. Imagem de memória tem limite de 25 MB. Vídeo tem limite de 100 MB.
- SVG e MIME falso são recusados. O tipo é validado pelo conteúdo e pelo header, não só pela extensão.
- `photos.delete` apaga o metadado e o objeto no R2. A limpeza de demo apaga a mídia pelo prefixo do tenant no R2.

### 7.5 Notificações

| Ação | Payload | Retorno | Eventos | Guard |
| --- | --- | --- | --- | --- |
| `notifications.list` | `{ page?, limit?, type? }` | paginação de notificações, sem as que o usuário limpou | nenhum | auth |
| `notifications.subscribe` | `{ subscription?, webPush?, userAgent? }` | `{ ok }` | nenhum | auth, demo-block |
| `notifications.unsubscribe` | `{ token? , endpoint? }` | `{ ok }` | nenhum | auth |
| `notifications.clear` | `{}` | `{ ok, count, scope }` | `notifications.cleared` ou `notifications.mine.cleared` | auth |
| `notifications.readAll` | `{}` | `{ ok, count }` | nenhum | auth |
| `notifications.scheduled.list` | `{ page?, limit?, status? }` | paginação de agendamentos | nenhum | admin, demo-block |
| `notifications.scheduled.create` | `{ title, body?, url?, scheduledAt }` | `{ id, scheduledAt }` | `notifications.scheduled.changed` | admin, demo-block |
| `notifications.send` | `{ title, body?, url? }` | notificação e `sent` | `notifications.created` | admin, demo-block |
| `notifications.scheduled.delete` | `{ id }` | `{ ok }` | `notifications.scheduled.changed` | admin |
| `notifications.read` | `{ id }` | notificação | nenhum | auth |
| `notifications.get` | `{ id }` | notificação | nenhum | admin |
| `notifications.create` | `{ title, body?, url?, icon?, type? }` | notificação | `notifications.created` | admin, demo-block |
| `notifications.update` | `{ id, title?, body?, url?, icon?, type? }` | notificação | `notifications.updated` | admin |
| `notifications.delete` | `{ id }` | `{ ok }` | `notifications.deleted` | admin |

Regras de limpeza:

- `notifications.clear` é role-aware. `owner` ou `admin` apaga o feed da família e emite `notifications.cleared` para o tenant. `member` apenas grava o próprio usuário em `clearedBy`, esconde as notificações para ele e emite `notifications.mine.cleared` para as conexões dele. O retorno traz `scope: "tenant"` ou `scope: "user"`.
- `notifications.readAll` marca como lidas para o usuário da sessão, sem afetar os demais. `readBy` e `clearedBy` são por usuário.

### 7.6 Localização

| Ação | Payload | Retorno | Eventos | Guard |
| --- | --- | --- | --- | --- |
| `location.update` | `{ latitude, longitude, accuracy?, altitude?, speed?, heading?, batteryLevel?, isCharging?, platform? }` | `{ ok }` | `location.updated` | access:localizacao, demo-block |
| `location.sharing.set` | `{ enabled }` | `{ ok, enabled }` | `location.settings` | access:localizacao, demo-block |
| `location.latest.list` | `{ page?, limit? }` | paginação de posições | nenhum | access:localizacao, demo-block |
| `location.places.list` | `{}` | `{ items }` | nenhum | access:localizacao, demo-block |
| `location.places.create` | `{ name, description?, latitude, longitude, radiusMeters, active?, notifyOnArrive?, notifyOnLeave? }` | local | `location.places.changed` | access:localizacao, demo-block |
| `location.places.update` | `{ id, name?, description?, latitude?, longitude?, radiusMeters?, active?, notifyOnArrive?, notifyOnLeave? }` | local | `location.places.changed` | access:localizacao, demo-block |
| `location.places.delete` | `{ id }` | `{ ok }` | `location.places.changed` | access:localizacao, demo-block |
| `location.sos` | `{}` | `{ ok }` | `notifications.created` | access:localizacao, demo-block |
| `location.checkIn` | `{}` | `{ ok }` | `notifications.created` | access:localizacao, demo-block |

`location.update` no WS é para o app em primeiro plano. Em segundo plano, o app usa `POST /api/location/update` com o token de localização. Ver a seção 14.

Regras de localização:

- `tenant.locationEnabled=false` bloqueia leitura e escrita de localização no servidor, remove `locationLatest`, `locationPresences` e `locationTokens` do tenant e emite `location.settings`. Não é só esconder na interface.
- `location.sharing.set` com `enabled: false` remove a posição e as presenças do próprio usuário e apaga os tokens dele. Com `true`, o usuário volta a poder enviar.
- `auth.locationToken.create` rotaciona o token do usuário com upsert em `locationTokens` (`{ userId: 1 }` unique). Só existe um documento e um token válido por vez; o token anterior deixa de valer na mesma operação. O logout revoga o token de localização do usuário. Com `tenant.locationEnabled=false` ou `membership.locationSharing=false`, retorna `FORBIDDEN`.
- `radiusMeters` é normalizado para a faixa de 20 a 5000 metros.
- Chegada e saída geram no máximo uma notificação por transição. Bateria baixa gera no máximo uma notificação por hora por usuário.
- O autor da posição, do SOS ou do check-in não recebe a própria notificação.
- O `POST /api/location/update` em segundo plano também valida `tenant.locationEnabled` e `membership.locationSharing`; o Bearer não é um passe livre.

### 7.7 Jogos

| Ação | Payload | Retorno | Eventos | Guard |
| --- | --- | --- | --- | --- |
| `games.quiz.list` | `{ page?, limit? }` | paginação de perguntas ativas, sem `correctIndex` | nenhum | access:jogos |
| `games.quiz.listAdmin` | `{ page?, limit? }` | paginação de todas as perguntas | nenhum | access:jogos, admin |
| `games.quiz.create` | `{ question, options, correctIndex, active? }` | pergunta | nenhum | access:jogos, admin |
| `games.quiz.update` | `{ id, question?, options?, correctIndex?, active? }` | pergunta | nenhum | access:jogos, admin |
| `games.quiz.delete` | `{ id }` | `{ ok }` | nenhum | access:jogos, admin |
| `games.words.list` | `{ page?, limit? }` | paginação de palavras ativas | nenhum | access:jogos |
| `games.words.listAdmin` | `{ page?, limit? }` | paginação de todas as palavras | nenhum | access:jogos, admin |
| `games.words.create` | `{ word, active? }` | palavra | nenhum | access:jogos, admin |
| `games.words.update` | `{ id, word?, active? }` | palavra | nenhum | access:jogos, admin |
| `games.words.delete` | `{ id }` | `{ ok }` | nenhum | access:jogos, admin |
| `games.mini.list` | `{ page?, limit? }` | paginação de mini jogos ativos | nenhum | access:jogos |
| `games.mini.listAdmin` | `{ page?, limit? }` | paginação de todos os mini jogos | nenhum | access:jogos, admin |
| `games.mini.create` | `{ type, title, instructions?, items, active? }` | mini jogo | nenhum | access:jogos, admin |
| `games.mini.update` | `{ id, type?, title?, instructions?, items?, active? }` | mini jogo | nenhum | access:jogos, admin |
| `games.mini.delete` | `{ id }` | `{ ok }` | nenhum | access:jogos, admin |
| `games.complete` | `{ game, playerName?, score?, total? }` | conclusão | nenhum | access:jogos |
| `games.stats` | `{ page?, limit? }` | paginação de estatísticas | nenhum | access:jogos, admin |

Regras de jogos:

- `games.quiz.list` nunca devolve `correctIndex`. Só `games.quiz.listAdmin` devolve a resposta correta.
- `games.complete` usa o usuário e o nome da sessão. O payload não aceita `userId` de outra pessoa.
- Palavra e tipo de mini jogo têm índice único por tenant. A duplicata retorna `CONFLICT`.

### 7.8 Billing

| Ação | Payload | Retorno | Eventos | Guard |
| --- | --- | --- | --- | --- |
| `billing.prices` | `{}` | `{ items: [{ plan, currency, amountMinor, priceId }] }` | nenhum | auth |
| `billing.checkout` | `{ plan }` com `monthly` ou `yearly` | `{ url }` | nenhum | auth |
| `billing.portal` | `{}` | `{ url }` | nenhum | auth |

O webhook do Stripe continua em HTTP. Ver a seção 14. `billing.checkout` e `billing.portal` aceitam `clientMutationId`; repetir com o mesmo ID em até 24 horas devolve a mesma URL em vez de criar outra sessão no Stripe.

### 7.9 Chat

| Ação | Payload | Retorno | Eventos | Guard |
| --- | --- | --- | --- | --- |
| `chat.users` | `{}` | `{ items }` | nenhum | access:chat |
| `chat.conversations` | `{ page?, limit? }` | paginação de conversas | nenhum | access:chat |
| `chat.conversation.create` | `{ participantIds, title? }` | conversa | `chat.conversation.created` | access:chat |
| `chat.subscribe` | `{ conversationId }` | `{ ok }` | nenhum | access:chat |
| `chat.unsubscribe` | `{ conversationId }` | `{ ok }` | nenhum | access:chat |
| `chat.messages` | `{ conversationId, page?, limit? }` | paginação de mensagens | nenhum | access:chat |
| `chat.message.send` | `{ conversationId, text?, mediaKey?, mediaType?, replyToMessageId?, clientMessageId? }` | mensagem | `chat.message.created` | access:chat |
| `chat.message.edit` | `{ messageId, text }` | mensagem | `chat.message.updated` | access:chat |
| `chat.message.delete` | `{ messageId }` | mensagem | `chat.message.updated` | access:chat |
| `chat.messages.read` | `{ conversationId }` | `{ conversationId, userId }` | `chat.messages.read` | access:chat |
| `chat.typing` | `{ conversationId, isTyping }` | `{ conversationId, isTyping }` | `chat.typing` | access:chat |

Regras do chat:

- O chat global é criado sob demanda e é único por tenant. O socket entra automático na sala global, sem `chat.subscribe`.
- Conversa direta só é visível para os participantes e exige `chat.subscribe` explícito. O servidor valida o participante antes de assinar.
- `clientMessageId` é opcional, mas recomendado. O servidor grava um índice único por conversa para não duplicar mensagem em retry. `clientMutationId` também é aceito para a idempotência de 24 horas.
- Mensagem apagada vira tombstone: `text: null`, `mediaKey: null`, `mediaType: null` e `deletedAt` preenchido. O histórico e o tombstone não são removidos; a mídia deixa de ser acessível.
- `chat.message.delete` é idempotente: a primeira chamada grava o tombstone e devolve a mensagem; a segunda devolve o mesmo tombstone com sucesso, sem `NOT_FOUND`. Mensagem que nunca existiu retorna `NOT_FOUND`.
- Só o autor edita ou apaga a própria mensagem. Admin não apaga mensagem de outra pessoa sem uma regra explícita futura.
- Digitação não é persistida. O evento vai para os assinantes da conversa, exceto o remetente.

## 8. Catálogo de eventos

| Evento | Payload | Quem recebe |
| --- | --- | --- |
| `session.ready` | conexão, usuário, tenant e limites | a conexão que abriu |
| `session.ping` | `{ nonce, sentAt }` | a conexão |
| `tenant.updated` | tenant | membros do tenant |
| `tenant.members.changed` | membro ou `{ id }` | membros do tenant |
| `tenant.invitations.changed` | convite ou `{ id }` | admins do tenant |
| `platform.settings.updated` | `{ logoVersion, updatedAt }` | conexões de super admin |
| `lists.created` | lista | membros com `listas` |
| `lists.updated` | lista | membros com `listas` |
| `lists.deleted` | `{ id }` | membros com `listas` |
| `lists.items.created` | item | membros com `listas` |
| `lists.items.updated` | item | membros com `listas` |
| `lists.items.deleted` | `{ id, listId }` | membros com `listas` |
| `notifications.created` | notificação | membros do tenant |
| `notifications.updated` | notificação | membros do tenant |
| `notifications.deleted` | `{ id }` | membros do tenant |
| `notifications.cleared` | `null` | membros do tenant |
| `notifications.mine.cleared` | `{ count }` | conexões do usuário |
| `notifications.scheduled.changed` | `{ id, scheduledAt?, deleted? }` | admins do tenant |
| `location.updated` | posição | membros com `localizacao` |
| `location.settings` | `{ enabled, userId? }` | membros com `localizacao` |
| `location.places.changed` | local ou `{ id }` | membros com `localizacao` |
| `photos.created` | foto | membros com `memorias` |
| `photos.updated` | foto | membros com `memorias` |
| `photos.deleted` | `{ id }` | membros com `memorias` |
| `chat.conversation.created` | conversa | participantes |
| `chat.message.created` | mensagem | assinantes da conversa |
| `chat.message.updated` | mensagem | assinantes da conversa |
| `chat.messages.read` | `{ conversationId, userId }` | assinantes da conversa |
| `chat.typing` | `{ conversationId, userId, senderName, isTyping }` | assinantes, exceto o remetente |
| `home.updated` | configuração da Home | membros do tenant |

Eventos de localização e digitação são efêmeros e podem ser coalescidos. Eventos de mensagem, lista e notificação são duráveis e não devem ser descartados por coalescência.

## 9. Reconexão

Estratégia do cliente:

1. Se o socket fechar sem intenção, aguarde `0.8s`, `1.6s`, `3.2s`, `6.4s`, `12.8s`, `25.6s`, com teto de 30s e jitter de 20%.
2. Antes de reconectar, peça um ticket novo. Se o erro for `4001` ou `401`, faça `POST /api/auth/refresh` uma vez com o cookie de refresh.
3. Se o refresh falhar, limpe a sessão e leve para o login. Não entre em loop de refresh.
4. Se o fechamento for `4003`, não reconecte. O vínculo ou o tenant mudou; volte para a seleção de família ou para o login.
5. Ao reconectar, espere `session.ready`, reenvie `chat.subscribe` para as conversas abertas e refaça a leitura da tela atual.
6. Não há replay de eventos. A lacuna de `seq` serve para detectar perda; a recuperação é sempre uma nova leitura.
7. Requisições em voo no momento da queda falham no cliente. Só repita mutações idempotentes ou com `clientMutationId` ou `clientMessageId`.
8. Em mobile, pause as tentativas quando o app estiver em segundo plano e retome quando voltar ao primeiro plano.

O servidor não guarda fila de eventos por usuário. Um cliente que ficou offline perde os eventos, mas recupera o estado ao ler de novo.

## 10. Backpressure

O servidor mede o buffer de saída de cada socket.

- Limite alto: 1 MB. Limite de aviso: 512 KB.
- Eventos efêmeros (`chat.typing`, `location.updated`, presença) podem ser descartados ou coalescidos quando o buffer passa do aviso.
- Eventos duráveis (`chat.message.created`, `notifications.created`, `lists.*`) entram em fila prioritária.
- Se o buffer ficar acima de 1 MB por 10 segundos, o servidor fecha com `1013`. O cliente reconecta e refaz a leitura.
- Uma sessão lenta não bloqueia as outras: o fan-out é por socket, com fila independente.
- Requisições por sessão: até 8 em processamento e 32 na fila. Acima disso, `RATE_LIMITED` com `retryAfterMs`.
- Payload JSON máximo: 256 KB (262144 bytes). O limite é inclusivo: 262144 bytes passam; 262145 bytes recebem `PAYLOAD_TOO_LARGE` sem derrubar o processo. Binário máximo: 25 MB para imagem, 100 MB para vídeo.

O cliente também deve evitar produzir eventos demais: digitação no máximo a cada 2 segundos, localização no máximo a cada 5 segundos em primeiro plano.

## 11. Ordenação e idempotência

- A gravação no Mongo acontece antes do ack.
- O evento pode chegar antes do ack, porque o broadcast é disparado logo após a gravação. O cliente deve aceitar evento e ack em qualquer ordem.
- Mensagens têm `clientMessageId` opcional. O índice único `(tenantId, conversationId, clientMessageId)` impede duplicata em retry.
- Mutações críticas aceitam `clientMutationId`: chat, criação de conteúdo (notas, cartas, journey, músicas, fotos, listas e itens) e billing. O servidor grava o resultado na coleção `idempotencyKeys`, com TTL de 24 horas, e devolve o mesmo ack para o mesmo ID.
- A chave de idempotência é derivada de `tenantId`, `userId`, `action` e `clientMutationId`. O mesmo ID em outra ação ou outro usuário não colide.
- Se a primeira requisição ainda estiver em andamento, a segunda recebe `MUTATION_IN_PROGRESS` com `retryable: true`.
- Nas demais mutações, a idempotência é best effort em memória. Após um reinício, o cliente relê o estado antes de repetir.
- Leituras são idempotentes e podem ser repetidas sem risco.
- Eventos de uma mesma conversa devem ser ordenados por `createdAt` e, no empate, pelo `seq` da conexão.

## 12. Limites e rate limit

| Escopo | Limite inicial | Resposta |
| --- | --- | --- |
| Ações por sessão | 60 por minuto, burst de 20 em 10s | `RATE_LIMITED` |
| Login e registro | 10 por minuto por IP | HTTP `429` |
| Tickets WS | 30 por minuto por sessão | `RATE_LIMITED` |
| Mensagens de chat | 30 por minuto por usuário | `RATE_LIMITED` |
| Localização em primeiro plano | 1 a cada 5 segundos | descarte silencioso do excesso |
| Localização em segundo plano | 1 a cada 30 segundos | HTTP `429` |
| Upload de mídia | 20 preparos por hora por sessão | `RATE_LIMITED` |
| Conexões por usuário | 5 simultâneas | `4008` |

Estes são os limites iniciais fixados para o G1: 5 conexões por usuário, 8 ações em voo, 32 na fila, payload JSON de 256 KB, imagem de 25 MB e vídeo de 100 MB. Eles serão ajustados depois das medições de RAM e CPU no CT. O primeiro corte usa memória do processo. Se houver mais de uma instância, migrar para um contador compartilhado.

## 13. Exemplos

### 13.1 Criar item de lista

```json
{ "id": "c-10", "action": "lists.items.create", "payload": { "listId": "lst_01J8Z3K4M5N6P7Q8R9S0T1U2V3", "text": "Comprar pão" } }
```

```json
{
  "id": "c-10",
  "ok": true,
  "data": {
    "id": "itm_01J8Z3K4M5N6P7Q8R9S0T1U2V3",
    "listId": "lst_01J8Z3K4M5N6P7Q8R9S0T1U2V3",
    "text": "Comprar pão",
    "checked": false,
    "createdBy": "usr_01J8Z3K4M5N6P7Q8R9S0T1U2V3",
    "createdAt": "2026-12-12T18:31:00.000Z",
    "updatedAt": "2026-12-12T18:31:00.000Z"
  },
  "meta": { "requestId": "req_01J8Z3K4M5N6P7Q8R9S0T1U2V3", "serverTime": "2026-12-12T18:31:00.000Z" }
}
```

Evento para os outros membros:

```json
{
  "event": "lists.items.created",
  "payload": {
    "id": "itm_01J8Z3K4M5N6P7Q8R9S0T1U2V3",
    "listId": "lst_01J8Z3K4M5N6P7Q8R9S0T1U2V3",
    "text": "Comprar pão",
    "checked": false,
    "createdBy": "usr_01J8Z3K4M5N6P7Q8R9S0T1U2V3",
    "createdAt": "2026-12-12T18:31:00.000Z",
    "updatedAt": "2026-12-12T18:31:00.000Z"
  },
  "meta": { "seq": 43, "serverTime": "2026-12-12T18:31:00.000Z" }
}
```

### 13.2 Enviar mensagem no chat

```json
{
  "id": "c-11",
  "action": "chat.message.send",
  "payload": {
    "conversationId": "cnv_01J8Z3K4M5N6P7Q8R9S0T1U2V3",
    "text": "Chego em 10 minutos.",
    "clientMessageId": "cm_01J8Z3K4M5N6P7Q8R9S0T1U2V3"
  }
}
```

```json
{
  "id": "c-11",
  "ok": true,
  "data": {
    "id": "msg_01J8Z3K4M5N6P7Q8R9S0T1U2V3",
    "conversationId": "cnv_01J8Z3K4M5N6P7Q8R9S0T1U2V3",
    "senderId": "usr_01J8Z3K4M5N6P7Q8R9S0T1U2V3",
    "senderName": "Ana",
    "text": "Chego em 10 minutos.",
    "clientMessageId": "cm_01J8Z3K4M5N6P7Q8R9S0T1U2V3",
    "readBy": ["usr_01J8Z3K4M5N6P7Q8R9S0T1U2V3"],
    "deliveredBy": [],
    "at": "2026-12-12T18:32:00.000Z"
  },
  "meta": { "requestId": "req_01J8Z3K4M5N6P7Q8R9S0T1U2V3", "serverTime": "2026-12-12T18:32:00.000Z" }
}
```

### 13.3 Atualizar localização

```json
{
  "id": "c-12",
  "action": "location.update",
  "payload": {
    "latitude": -23.55052,
    "longitude": -46.633308,
    "accuracy": 12,
    "batteryLevel": 64,
    "isCharging": false,
    "platform": "android"
  }
}
```

```json
{
  "id": "c-12",
  "ok": true,
  "data": { "ok": true },
  "meta": { "requestId": "req_01J8Z3K4M5N6P7Q8R9S0T1U2V3", "serverTime": "2026-12-12T18:33:00.000Z" }
}
```

Evento:

```json
{
  "event": "location.updated",
  "payload": {
    "userId": "usr_01J8Z3K4M5N6P7Q8R9S0T1U2V3",
    "userName": "Ana",
    "latitude": -23.55052,
    "longitude": -46.633308,
    "accuracy": 12,
    "batteryLevel": 64,
    "isCharging": false,
    "platform": "android",
    "updatedAt": "2026-12-12T18:33:00.000Z"
  },
  "meta": { "seq": 44, "serverTime": "2026-12-12T18:33:00.000Z" }
}
```

### 13.4 Erro de validação

```json
{
  "id": "c-13",
  "ok": false,
  "error": {
    "code": "VALIDATION_FAILED",
    "message": "Informe o texto do item.",
    "details": [{ "path": "text", "message": "text é obrigatório" }],
    "retryable": false
  },
  "meta": { "requestId": "req_01J8Z3K4M5N6P7Q8R9S0T1U2V3", "serverTime": "2026-12-12T18:34:00.000Z" }
}
```

### 13.5 Preparar upload de mídia

```json
{
  "id": "c-14",
  "action": "media.upload.prepare",
  "payload": { "kind": "photo", "contentType": "image/jpeg", "sizeBytes": 4839201 }
}
```

```json
{
  "id": "c-14",
  "ok": true,
  "data": {
    "key": "quarantine/ten_01J8Z3K4M5N6P7Q8R9S0T1U2V3/photos/01J8Z3K4M5N6P7Q8R9S0T1U2V3.jpg",
    "uploadUrl": "https://3511b03a1384eea0ca5e69de8d026bf5.r2.cloudflarestorage.com/siao-media/quarantine/ten_01J8Z3K4M5N6P7Q8R9S0T1U2V3/photos/01J8Z3K4M5N6P7Q8R9S0T1U2V3.jpg?X-Amz-Algorithm=AWS4-HMAC-SHA256&X-Amz-Expires=300&X-Amz-Signature=<assinatura>",
    "method": "PUT",
    "expiresAt": "2026-12-12T18:40:00.000Z",
    "maxBytes": 25000000
  },
  "meta": { "requestId": "req_01J8Z3K4M5N6P7Q8R9S0T1U2V3", "serverTime": "2026-12-12T18:35:00.000Z" }
}
```

## 14. Mapeamento das rotas atuais

A tabela cobre todas as rotas do código legado. `:id`, `:token` e similares viram campos do payload. Rotas HTTP que continuam existem apenas pelas exceções da seção 8 de `docs/architecture.md`.

### 14.1 Saúde e autenticação

| Rota atual | Novo destino | Observação |
| --- | --- | --- |
| `GET /ws` | WS `/ws` | Transporte da versão 1; o handshake está na seção 3 |
| `GET /api/health` | HTTP `GET /health` | Liveness |
| `GET /api/health/live` | HTTP `GET /health` | Equivalente |
| `GET /api/health/ready` | HTTP `GET /health/ready` | Checa Mongo e conectividade com o R2 |
| `POST /api/auth/register` | HTTP `POST /api/auth/register` | Define cookies e sessão |
| `POST /api/auth/login` | HTTP `POST /api/auth/login` | Define cookies e sessão |
| `GET /api/auth/csrf` | HTTP `GET /api/auth/csrf` | Renova o token CSRF |
| `POST /api/auth/refresh` | HTTP `POST /api/auth/refresh` | Rotaciona refresh |
| `POST /api/auth/logout` | HTTP `POST /api/auth/logout` | Limpa cookies |
| `GET /api/auth/me` | WS `auth.me` | Sessão atual |
| `GET /api/auth/tenants` | WS `auth.tenants.list` | Famílias do usuário |
| `POST /api/auth/ws-ticket` | HTTP `POST /api/auth/ws-ticket` | Ticket de 60s |
| `POST /api/auth/location-token` | WS `auth.locationToken.create` | Token de 30 dias para segundo plano |
| `POST /api/auth/switch-tenant` | HTTP `POST /api/auth/switch-tenant` | Rotaciona cookies |
| `PATCH /api/auth/me` | WS `profile.update` | Nome do perfil |
| `POST /api/auth/avatar` | WS `media.upload.prepare` + `media.upload.complete` + `profile.avatar.set` | Upload direto no R2; `*.set` só aceita key finalizada |
| `GET /api/auth/avatar` | WS `media.url.get` | URL pré-assinada do R2 |
| `GET /api/auth/preferences` | WS `preferences.get` | Preferências visuais |
| `PATCH /api/auth/preferences` | WS `preferences.update` | Preferências visuais |

### 14.2 Tenant, membros e plataforma

| Rota atual | Novo destino | Observação |
| --- | --- | --- |
| `GET /api/tenant` | WS `tenant.get` | Tenant da sessão |
| `PATCH /api/tenant` | WS `tenant.update` | Admin |
| `PATCH /api/tenant/location` | WS `tenant.location.set` | Admin |
| `GET /api/tenant/members` | WS `tenant.members.list` | Admin |
| `GET /api/tenant/invitations` | WS `tenant.invitations.list` | Admin |
| `POST /api/tenant/invitations` | WS `tenant.invitations.create` | Admin, demo bloqueada |
| `DELETE /api/tenant/invitations/:id` | WS `tenant.invitations.revoke` | Admin, demo bloqueada |
| `POST /api/invitations/:token/accept` | WS `invitation.accept` | Token no payload |
| `GET /api/users` | WS `users.list` | Admin, paginado |
| `GET /api/users/:id` | WS `users.get` | Admin |
| `PATCH /api/users/:id` | WS `users.update` | Admin, demo bloqueada |
| `DELETE /api/users/:id` | WS `users.remove` | Admin, demo bloqueada |
| `GET /api/platform/tenants` | WS `platform.tenants.list` | Super admin |
| `PATCH /api/platform/tenants/:id/status` | WS `platform.tenants.status.update` | Super admin |

### 14.3 Conteúdo, listas e Home

| Rota atual | Novo destino | Observação |
| --- | --- | --- |
| `GET /api/notas` | WS `notes.list` | Paginado |
| `POST /api/notas` | WS `notes.create` | |
| `PUT /api/notas/:id` | WS `notes.update` | |
| `DELETE /api/notas/:id` | WS `notes.delete` | |
| `GET /api/cartas` | WS `letters.list` | Paginado |
| `GET /api/cartas/:id` | WS `letters.get` | |
| `POST /api/cartas` | WS `letters.create` | Gera notificação |
| `PUT /api/cartas/:id` | WS `letters.update` | |
| `DELETE /api/cartas/:id` | WS `letters.delete` | |
| `GET /api/journey` | WS `journey.list` | Paginado |
| `GET /api/journey/:id` | WS `journey.get` | |
| `POST /api/journey` | WS `journey.create` | |
| `PUT /api/journey/:id` | WS `journey.update` | |
| `DELETE /api/journey/:id` | WS `journey.delete` | |
| `GET /api/musicas` | WS `songs.list` | Paginado |
| `GET /api/musicas/:id` | WS `songs.get` | |
| `POST /api/musicas` | WS `songs.create` | |
| `PUT /api/musicas/:id` | WS `songs.update` | |
| `DELETE /api/musicas/:id` | WS `songs.delete` | |
| `GET /api/lists` | WS `lists.list` | Paginado |
| `POST /api/lists` | WS `lists.create` | |
| `PUT /api/lists/:id` | WS `lists.update` | |
| `DELETE /api/lists/:id` | WS `lists.delete` | Remove itens junto |
| `GET /api/lists/:listId/items` | WS `lists.items.list` | Paginado |
| `POST /api/lists/:listId/items` | WS `lists.items.create` | |
| `PUT /api/lists/items/:id` | WS `lists.items.update` | |
| `DELETE /api/lists/items/:id` | WS `lists.items.delete` | |
| `GET /api/home/settings` | WS `home.get` | |
| `PUT /api/home/settings` | WS `home.update` | |

### 14.4 Fotos e mídia

| Rota atual | Novo destino | Observação |
| --- | --- | --- |
| `GET /api/fotos` | WS `photos.list` | Paginado, filtro por álbum |
| `GET /api/fotos/albums` | WS `photos.albums` | Contagem por álbum |
| `GET /api/fotos/file-url` | WS `media.url.get` | URL pré-assinada do R2 |
| `GET /api/fotos/file` | WS `media.url.get` | URL pré-assinada do R2 |
| `POST /api/fotos/upload` | WS `media.upload.prepare` + `media.upload.complete` | Upload direto no R2 |
| `POST /api/fotos/upload-url` | WS `media.upload.prepare` | URL pré-assinada do R2 |
| `POST /api/fotos/upload-complete` | WS `media.upload.complete` | Move da quarentena no R2 |
| `GET /api/fotos/upload-status/:jobId` | WS `media.upload.status` | Compatibilidade de UI |
| `GET /api/fotos/:id` | WS `photos.get` | |
| `POST /api/fotos` | WS `photos.create` | Metadado |
| `PUT /api/fotos/:id` | WS `photos.update` | |
| `DELETE /api/fotos/:id` | WS `photos.delete` | Remove objeto no R2 |
| `PUT /api/uploads/:key` | WS `media.upload.prepare` | URL pré-assinada do R2 |

### 14.5 Notificações

| Rota atual | Novo destino | Observação |
| --- | --- | --- |
| `GET /api/notifications` | WS `notifications.list` | Paginado, filtro por tipo |
| `POST /api/notifications/subscribe` | WS `notifications.subscribe` | FCM ou Web Push |
| `POST /api/notifications/unsubscribe` | WS `notifications.unsubscribe` | |
| `DELETE /api/notifications` | WS `notifications.clear` | Admin limpa o feed da família; membro limpa só o próprio estado |
| `PATCH /api/notifications/read-all` | WS `notifications.readAll` | |
| `GET /api/notifications/scheduled/list` | WS `notifications.scheduled.list` | Admin, demo bloqueada |
| `POST /api/notifications/schedule` | WS `notifications.scheduled.create` | Admin, demo bloqueada |
| `POST /api/notifications/send` | WS `notifications.send` | Admin, demo bloqueada |
| `DELETE /api/notifications/scheduled/:id` | WS `notifications.scheduled.delete` | Admin |
| `PATCH /api/notifications/:id/read` | WS `notifications.read` | |
| `GET /api/notifications/:id` | WS `notifications.get` | Admin |
| `POST /api/notifications` | WS `notifications.create` | Admin, demo bloqueada |
| `PATCH /api/notifications/:id` | WS `notifications.update` | Admin |
| `DELETE /api/notifications/:id` | WS `notifications.delete` | Admin |

### 14.6 Localização

| Rota atual | Novo destino | Observação |
| --- | --- | --- |
| `POST /api/location/update` | WS `location.update` em primeiro plano; HTTP em segundo plano | Exceção documentada com token de 30 dias |
| `POST /api/location/sharing` | WS `location.sharing.set` | |
| `GET /api/location/latest` | WS `location.latest.list` | Paginado |
| `GET /api/location/places` | WS `location.places.list` | |
| `POST /api/location/places` | WS `location.places.create` | |
| `PUT /api/location/places/:id` | WS `location.places.update` | |
| `DELETE /api/location/places/:id` | WS `location.places.delete` | |
| `POST /api/location/sos` | WS `location.sos` | Gera notificação |
| `POST /api/location/check-in` | WS `location.checkIn` | Gera notificação |

### 14.7 Jogos

| Rota atual | Novo destino | Observação |
| --- | --- | --- |
| `GET /api/games/quiz` | WS `games.quiz.list` | Ativas e sem `correctIndex` |
| `GET /api/games/quiz/admin` | WS `games.quiz.listAdmin` | Admin |
| `POST /api/games/quiz` | WS `games.quiz.create` | Admin |
| `PUT /api/games/quiz/:id` | WS `games.quiz.update` | Admin |
| `DELETE /api/games/quiz/:id` | WS `games.quiz.delete` | Admin |
| `GET /api/games/words` | WS `games.words.list` | Ativas |
| `GET /api/games/words/admin` | WS `games.words.listAdmin` | Admin |
| `POST /api/games/words` | WS `games.words.create` | Admin |
| `PUT /api/games/words/:id` | WS `games.words.update` | Admin |
| `DELETE /api/games/words/:id` | WS `games.words.delete` | Admin |
| `GET /api/games/mini` | WS `games.mini.list` | Ativos |
| `GET /api/games/mini/admin` | WS `games.mini.listAdmin` | Admin |
| `POST /api/games/mini` | WS `games.mini.create` | Admin |
| `PUT /api/games/mini/:id` | WS `games.mini.update` | Admin |
| `DELETE /api/games/mini/:id` | WS `games.mini.delete` | Admin |
| `POST /api/games/complete` | WS `games.complete` | |
| `GET /api/games/stats` | WS `games.stats` | Admin |

### 14.8 Demo, mapa, billing e branding

| Rota atual | Novo destino | Observação |
| --- | --- | --- |
| `POST /api/public/demo-sessions` | HTTP `POST /api/public/demo-sessions` | Cria conta e cookies sem sessão |
| `GET /api/map/tiles/:z/:x/:y` | HTTP `GET /api/map/tiles/:z/:x/:y` | PNG público e cacheável |
| `GET /api/billing/prices` | WS `billing.prices` | |
| `POST /api/billing/checkout` | WS `billing.checkout` | |
| `POST /api/billing/portal` | WS `billing.portal` | |
| `POST /api/billing/webhook` | HTTP `POST /api/billing/webhook` | Stripe |
| `GET /api/public/branding/logo` | HTTP `GET /api/public/branding/logo` | Redireciona para URL assinada do R2 |
| `GET /api/public/legal` | HTTP `GET /api/public/legal` | Landing e login |
| `GET /api/tenant/branding/logo` | WS `media.url.get` | URL pré-assinada do R2 |
| `POST /api/tenant/branding/logo` | WS `media.upload.prepare` + `media.upload.complete` + `tenant.branding.logo.set` | Upload direto no R2; `*.set` só aceita key finalizada |
| `GET /api/platform/settings` | WS `platform.settings.get` | Super admin |
| `PUT /api/platform/settings` | WS `platform.settings.update` | Super admin |
| `POST /api/platform/logo` | WS `media.upload.prepare` + `media.upload.complete` + `platform.logo.set` | Upload direto no R2; `*.set` só aceita key finalizada |

## 15. Decisões fixadas para o G1

Estas decisões fecham a seção 18 da matriz de QA da issue #8. Elas valem para o protocolo 1 e para os testes do primeiro gate.

1. **Logout e expiração fecham o socket.** O logout HTTP revoga a sessão, apaga o token de localização do usuário e fecha todos os sockets daquela sessão com `4001` na hora. Expiração de access token também encerra a sessão: o servidor não espera a próxima mensagem para recusar. Se a próxima ação chegar antes do fechamento, ela retorna `AUTH_EXPIRED` e o socket é fechado. O cliente faz no máximo um refresh HTTP e reconecta; não entra em loop.

2. **`tenant.locationEnabled=false` bloqueia no servidor.** Leitura e escrita de localização retornam `FORBIDDEN`, inclusive no `POST /api/location/update` com Bearer. O servidor remove `locationLatest`, `locationPresences` e `locationTokens` do tenant e emite `location.settings`. Não é só esconder na interface. `membership.locationSharing=false` remove a posição, as presenças e os tokens do próprio usuário.

3. **Chat global é automático; conversa direta exige assinatura.** O socket entra na sala global do tenant ao conectar. Conversas diretas só recebem eventos depois de `chat.subscribe`, com validação de participante. `chat.unsubscribe` remove a sala.

4. **`notifications.clear` é role-aware.** Só `owner` ou `admin` apaga o feed da família, com `notifications.cleared` para o tenant. Membro que chama a mesma ação apenas esconde as notificações do próprio estado, com `notifications.mine.cleared` só para ele. `notifications.readAll` marca como lidas sem afetar os outros. A leitura e a limpeza de um membro nunca apagam o feed da família.

5. **`clientMutationId` persiste por 24 horas.** Mutações críticas de chat, criação de conteúdo e billing gravam o resultado na coleção `idempotencyKeys`, com TTL de 24 horas. Repetir o mesmo ID devolve o mesmo ack; se a primeira ainda estiver em andamento, a segunda recebe `MUTATION_IN_PROGRESS`. Nas demais mutações, a idempotência é best effort. Chat mantém também `clientMessageId` único por conversa.

6. **Limites iniciais.** 5 conexões por usuário, 8 ações em voo, 32 na fila, payload JSON de 256 KB, imagem de 25 MB e vídeo de 100 MB. Ajustar depois das medições de RAM e CPU no CT, sem mudar o contrato.

7. **Retenção.** Mensagem apagada vira tombstone com `deletedAt` e texto nulo, e não é removida do histórico. Mídia da família fica até exclusão explícita. Demo expira e é limpa, incluindo os objetos no R2. Não há purge automático de mídia familiar. Notificações, sessões, tickets, tokens e eventos do Stripe seguem os TTLs do `docs/mongodb.md`.

Exceções HTTP confirmadas: `/health`, `/health/ready`, login, refresh, logout e troca de tenant por cookie, localização em background com Bearer e webhook do Stripe. Registro, CSRF, ticket do WS, demo pública e leituras públicas sem sessão são passos de bootstrap ou leitura, não rotas de dados. A mídia não é exceção HTTP: upload e download usam URLs pré-assinadas do R2. O resto do JSON vai por WebSocket.

## 16. Decisões em aberto

- Nome final do host e do subdomínio. Afeta cookie, CORS e exemplos.
- Necessidade de replay de eventos. O primeiro corte não tem; se o chat perder mensagens em reconexão, reavaliar.
- Estratégia de múltiplas instâncias. O primeiro corte é um processo só.
- Retenção de `gameCompletions`. A decisão 7 não fixa prazo para estatísticas de jogos.
- Dedupe de notificações com `dedupeKey` ou agrupamento em consulta. Depende da regra de produto.
