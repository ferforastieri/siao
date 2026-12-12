# Modelo MongoDB do Sião

Modelo da nova stack. O banco nasce vazio, sem migração do D1. Este documento cobre coleções, campos, índices, unique, TTL e a justificativa de cada escolha.

- Banco: `siao`
- MongoDB: 8.0.40, em replica set de nó único `rs0` para permitir transações
- Driver: oficial `mongodb` para Bun
- IDs: ULID de 26 caracteres com prefixo de tipo (`usr_`, `ten_`, `lst_`, `itm_`), gerado pela API

## 1. Convenções

- `_id` é um ULID de 26 caracteres com prefixo do tipo (`usr_`, `ten_`, `lst_`, `itm_`, `cnv_`, `msg_`). O app já trabalha com IDs string e ULID é ordenável por tempo.
- `tenantId` é string e aparece em todo documento de família. Toda consulta filtra por ele.
- Datas são BSON `Date`. A API converte para ISO 8601 nas respostas.
- Campos em `camelCase`. Nada de `snake_case` no banco novo.
- `createdAt` e `updatedAt` existem em todos os documentos de domínio.
- Referências são por ID. Nomes de exibição são denormalizados quando evitam uma consulta por item, como `senderName` e `userName`.
- Arrays são pequenos e limitados pelo tamanho da família. `readBy`, `participantIds` e `access` não devem crescer sem controle.
- Exclusão é física, exceto mensagem de chat, que usa `deletedAt` para manter o histórico.
- Índices compostos começam por `tenantId`, seguindo a regra Equality, Sort, Range (ESR): igualdade primeiro, ordenação depois, faixa por último.
- Índices únicos impedem duplicidade mesmo com requisição repetida. A API também valida antes de gravar.

## 2. Visão geral

```mermaid
erDiagram
  TENANTS ||--o{ MEMBERSHIPS : has
  USERS ||--o{ MEMBERSHIPS : joins
  TENANTS ||--o{ INVITATIONS : invites
  TENANTS ||--o{ NOTES : owns
  TENANTS ||--o{ LETTERS : owns
  TENANTS ||--o{ SONGS : owns
  TENANTS ||--o{ PHOTOS : owns
  TENANTS ||--o{ LISTS : owns
  LISTS ||--o{ LIST_ITEMS : contains
  TENANTS ||--o{ CONVERSATIONS : owns
  CONVERSATIONS ||--o{ MESSAGES : contains
  TENANTS ||--o{ LOCATION_PLACES : owns
  TENANTS ||--o{ NOTIFICATIONS : owns
  USERS ||--o{ AUTH_SESSIONS : has
```

Coleções por domínio:

| Domínio | Coleções |
| --- | --- |
| Auth e sessão | `users`, `authSessions`, `wsTickets`, `locationTokens` |
| Tenant e membros | `tenants`, `memberships`, `invitations` |
| Preferências e plataforma | `userPreferences`, `platformSettings` |
| Conteúdo | `notes`, `letters`, `songs`, `photos`, `homeSettings` |
| Listas | `lists`, `listItems` |
| Chat | `conversations`, `messages` |
| Localização | `locationLatest`, `locationPlaces`, `locationPresences` |
| Notificações e push | `notifications`, `pushSubscriptions`, `scheduledNotifications` |
| Jogos | `quizQuestions`, `gameWords`, `miniGameConfigs`, `gameCompletions` |
| Billing | `planPrices`, `stripeEvents` |
| Operação | `idempotencyKeys`, `jobsLeases` |

## 3. Auth e sessão

### 3.1 `users`

| Campo | Tipo | Regra |
| --- | --- | --- |
| `_id` | string | ULID com prefixo |
| `email` | string | Minúsculo, normalizado, único |
| `passwordHash` | string | Argon2id |
| `name` | string \| null | Nome de exibição |
| `platformRole` | `"super_admin"` \| null | Administração da plataforma |
| `avatarKey` | string \| null | Chave do objeto no R2; não é caminho de filesystem. Só é gravada depois de `media.upload.complete` |
| `createdAt` | Date | |
| `updatedAt` | Date | |

Índices:

- `{ email: 1 }` unique. Login e cadastro dependem disso.
- `{ platformRole: 1 }` partial, `platformRole: "super_admin"`. Lista de super admins é rara, mas o índice evita varredura.

TTL: nenhum. Conta não expira.

### 3.2 `authSessions`

| Campo | Tipo | Regra |
| --- | --- | --- |
| `_id` | string | ULID com prefixo |
| `userId` | string | Referência a `users` |
| `tokenHash` | string | SHA-256 do refresh token, único |
| `tenantId` | string \| null | Tenant ativo da sessão |
| `userAgent` | string \| null | Auditoria |
| `expiresAt` | Date | 90 dias |
| `revokedAt` | Date \| null | Rotação ou logout |
| `createdAt` | Date | |
| `lastUsedAt` | Date \| null | Último refresh |

Índices:

- `{ tokenHash: 1 }` unique. Refresh busca por hash.
- `{ userId: 1, createdAt: -1 }`. Listagem e revogação por usuário.
- `{ expiresAt: 1 }` TTL com `expireAfterSeconds: 0`.

TTL: remove sessão vencida. Sessão revogada permanece até `expiresAt` para auditoria e para impedir reutilização.

### 3.3 `wsTickets`

| Campo | Tipo | Regra |
| --- | --- | --- |
| `_id` | string | ULID com prefixo |
| `tokenHash` | string | SHA-256 do ticket, único |
| `userId` | string | |
| `tenantId` | string | |
| `expiresAt` | Date | 60 segundos |
| `usedAt` | Date \| null | Consumo atômico |
| `createdAt` | Date | |

Índices:

- `{ tokenHash: 1 }` unique. Consumo por hash.
- `{ expiresAt: 1 }` TTL com `expireAfterSeconds: 0`.
- `{ userId: 1, createdAt: -1 }`. Limite de tickets por sessão.

TTL: ticket é descartável. Usado ou não, some em 60 segundos.

### 3.4 `locationTokens`

| Campo | Tipo | Regra |
| --- | --- | --- |
| `_id` | string | ULID com prefixo |
| `tokenHash` | string | SHA-256 do token, único |
| `userId` | string | |
| `tenantId` | string | |
| `expiresAt` | Date | 30 dias |
| `createdAt` | Date | |
| `rotatedAt` | Date | Última emissão ou rotação |

Índices:

- `{ tokenHash: 1 }` unique.
- `{ userId: 1 }` unique. Um único token ativo por usuário, em qualquer tenant.
- `{ expiresAt: 1 }` TTL com `expireAfterSeconds: 0`.

TTL: o token de localização em segundo plano não pode viver para sempre. 30 dias é o mesmo prazo do código atual.

Fluxo: `auth.locationToken.create` faz upsert por `userId`, substitui `tokenHash`, `tenantId`, `expiresAt` e `rotatedAt` no mesmo documento e invalida o token anterior sem precisar de `delete` prévio. O logout apaga o documento do usuário. `location.sharing.set(false)` e `tenant.locationEnabled=false` também apagam os tokens correspondentes. O índice unique garante que duas emissões concorrentes não deixem dois tokens válidos.

## 4. Tenant e membros

### 4.1 `tenants`

| Campo | Tipo | Regra |
| --- | --- | --- |
| `_id` | string | ULID com prefixo |
| `name` | string | |
| `slug` | string | Único, minúsculo, reservado bloqueado |
| `status` | `"active"` \| `"suspended"` \| `"deleted"` | |
| `planCode` | `"free"` \| `"monthly"` \| `"yearly"` \| `"demo"` | |
| `subscriptionStatus` | `"active"` \| `"past_due"` \| `"cancelled"` | |
| `billingInterval` | `"monthly"` \| `"yearly"` \| null | |
| `accessUntil` | Date \| null | Fim do período pago |
| `subscriptionEndingAt` | Date \| null | Cancelamento agendado |
| `theme` | object | `primaryColor`, `fontFamily` |
| `isDemo` | boolean | |
| `locationEnabled` | boolean | |
| `logoKey` | string \| null | |
| `logoUpdatedAt` | Date \| null | |
| `stripeCustomerId` | string \| null | |
| `stripeSubscriptionId` | string \| null | |
| `expiresAt` | Date \| null | Só para demo |
| `createdAt` | Date | |
| `updatedAt` | Date | |

Índices:

- `{ slug: 1 }` unique. Endereço da família.
- `{ status: 1, createdAt: -1 }`. Painel da plataforma.
- `{ isDemo: 1, expiresAt: 1 }` partial, `isDemo: true`. Job de limpeza de demo.
- `{ stripeCustomerId: 1 }` unique partial, quando o campo existe. Evita duas famílias no mesmo cliente Stripe.
- `{ stripeSubscriptionId: 1 }` unique partial. Idempotência do webhook.

TTL: nenhum em `tenants`. O job de demo precisa encontrar o tenant e apagar os objetos de mídia no R2 antes de remover o documento. TTL apagaria o registro e deixaria objetos órfãos.

Suspender ou excluir um tenant fecha os sockets dele com `4003` e invalida as sessões daquele tenant. O status não é só cosmético.

### 4.2 `memberships`

| Campo | Tipo | Regra |
| --- | --- | --- |
| `_id` | string | ULID com prefixo |
| `tenantId` | string | |
| `userId` | string | |
| `role` | `"owner"` \| `"admin"` \| `"member"` | Papel na família |
| `relationship` | `"husband"` \| `"wife"` \| `"children"` \| `"friends"` | Relação familiar |
| `access` | string[] | Chaves de acesso |
| `locationSharing` | boolean | |
| `createdAt` | Date | |
| `updatedAt` | Date | |

Índices:

- `{ tenantId: 1, userId: 1 }` unique. Uma membership por pessoa e família.
- `{ userId: 1, createdAt: 1 }`. Lista de famílias do usuário.
- `{ tenantId: 1, createdAt: 1 }`. Lista de membros.

TTL: nenhum. Remover membro é operação explícita. A remoção revoga as sessões daquele usuário no tenant e fecha os sockets com `4003`.

### 4.3 `invitations`

| Campo | Tipo | Regra |
| --- | --- | --- |
| `_id` | string | ULID com prefixo |
| `tenantId` | string | |
| `email` | string | Minúsculo |
| `membershipRole` | `"admin"` \| `"member"` | `owner` não é convidável |
| `relationship` | string | |
| `access` | string[] | |
| `tokenHash` | string | SHA-256, único |
| `expiresAt` | Date | 7 dias |
| `status` | `"pending"` \| `"accepted"` \| `"revoked"` | |
| `invitedBy` | string \| null | |
| `acceptedAt` | Date \| null | |
| `createdAt` | Date | |
| `updatedAt` | Date | |

Índices:

- `{ tokenHash: 1 }` unique. Aceite por token.
- `{ tenantId: 1, status: 1, expiresAt: 1 }`. Convites pendentes e válidos.
- `{ email: 1 }`. Busca por convidado.
- `{ expiresAt: 1 }` TTL com `expireAfterSeconds: 0`.

TTL: convite expirado não serve para nada. O histórico de convite aceito também pode sumir depois de 7 dias; a membership é a fonte de verdade.

## 5. Preferências e plataforma

### 5.1 `userPreferences`

| Campo | Tipo | Regra |
| --- | --- | --- |
| `_id` | string | `userId` |
| `primaryColor` | string | `#RRGGBB` |
| `fontFamily` | `"nunitoSans"` \| `"cormorantGaramond"` | |
| `themeMode` | `"light"` \| `"dark"` | |
| `homeScene` | `"flowers"` \| `"aurora"` \| `"ocean"` \| `"night"` | |
| `createdAt` | Date | |
| `updatedAt` | Date | |

Índices: `_id` já é único. Não há consulta por outro campo.

TTL: nenhum.

### 5.2 `platformSettings`

| Campo | Tipo | Regra |
| --- | --- | --- |
| `_id` | string | Sempre `"platform"` |
| `terms` | string | Termos de uso |
| `privacy` | string | Política de privacidade |
| `logoKey` | string \| null | |
| `logoUpdatedAt` | Date \| null | |
| `updatedAt` | Date | |

Índices: nenhum além de `_id`.

TTL: nenhum.

## 6. Conteúdo

### 6.1 `notes`

| Campo | Tipo |
| --- | --- |
| `_id` | string |
| `tenantId` | string |
| `title` | string |
| `content` | string |
| `date` | Date |
| `createdAt` | Date |
| `updatedAt` | Date |

Índices:

- `{ tenantId: 1, updatedAt: -1 }`. Lista por edição recente.
- `{ tenantId: 1, date: -1 }`. Lista cronológica, se a tela mudar para data.

TTL: nenhum.

### 6.2 `letters`

| Campo | Tipo | Regra |
| --- | --- | --- |
| `_id` | string | |
| `tenantId` | string | |
| `kind` | `"letter"` \| `"journey"` | Cartas e Nossa História na mesma coleção |
| `title` | string | |
| `content` | string | |
| `date` | Date | |
| `createdAt` | Date | |
| `updatedAt` | Date | |

Índices:

- `{ tenantId: 1, kind: 1, date: -1 }`. Lista por tipo e data.
- `{ tenantId: 1, kind: 1, updatedAt: -1 }`. Lista por edição, se necessária.

TTL: nenhum.

### 6.3 `songs`

| Campo | Tipo |
| --- | --- |
| `_id` | string |
| `tenantId` | string |
| `title` | string |
| `artist` | string |
| `spotifyUrl` | string |
| `description` | string \| null |
| `moment` | string |
| `date` | Date |
| `createdAt` | Date |
| `updatedAt` | Date |

Índices:

- `{ tenantId: 1, date: -1 }`. Playlist por data.

TTL: nenhum.

### 6.4 `photos`

| Campo | Tipo | Regra |
| --- | --- | --- |
| `_id` | string | |
| `tenantId` | string | |
| `mediaKey` | string | Chave do objeto no bucket R2, única |
| `type` | `"image"` \| `"video"` | |
| `caption` | string \| null | |
| `album` | string \| null | `Geral` quando vazio |
| `takenAt` | Date \| null | Data da memória |
| `createdAt` | Date | |
| `updatedAt` | Date | |

Índices:

- `{ tenantId: 1, takenAt: -1, createdAt: -1 }`. Galeria ordenada.
- `{ tenantId: 1, album: 1, takenAt: -1 }`. Filtro por álbum.
- `{ mediaKey: 1 }` unique. Evita dois metadados para o mesmo arquivo.

TTL: nenhum. A remoção é explícita e apaga o objeto no R2 junto.

### 6.5 `homeSettings`

| Campo | Tipo | Regra |
| --- | --- | --- |
| `_id` | string | |
| `tenantId` | string | |
| `key` | string | Sempre `"home"` |
| `events` | array | `title`, `icon`, `date`, `message`, `countDirection`, `hidden` |
| `galleryImages` | string[] | Chaves de mídia |
| `galleryOrder` | number | |
| `galleryTitle` | string | |
| `galleryTitleVisible` | boolean | |
| `galleryTitleLayout` | `"arc"` \| `"straight"` | |
| `createdAt` | Date | |
| `updatedAt` | Date | |

Índices:

- `{ tenantId: 1, key: 1 }` unique. Uma Home por família.

TTL: nenhum.

## 7. Listas

### 7.1 `lists`

| Campo | Tipo |
| --- | --- |
| `_id` | string |
| `tenantId` | string |
| `title` | string |
| `description` | string \| null |
| `createdBy` | string |
| `createdAt` | Date |
| `updatedAt` | Date |

Índices:

- `{ tenantId: 1, updatedAt: -1 }`. Lista de listas.

### 7.2 `listItems`

| Campo | Tipo |
| --- | --- |
| `_id` | string |
| `tenantId` | string |
| `listId` | string |
| `text` | string |
| `checked` | boolean |
| `createdBy` | string |
| `createdAt` | Date |
| `updatedAt` | Date |

Índices:

- `{ tenantId: 1, listId: 1, checked: 1, createdAt: -1 }`. Itens abertos primeiro, depois os mais recentes.
- `{ tenantId: 1, listId: 1, createdAt: -1 }`. Paginação simples.

TTL: nenhum.

## 8. Chat

### 8.1 `conversations`

| Campo | Tipo | Regra |
| --- | --- | --- |
| `_id` | string | |
| `tenantId` | string | |
| `type` | `"global"` \| `"direct"` | |
| `title` | string | |
| `participantIds` | string[] | |
| `directKey` | string \| null | IDs ordenados e unidos por `:`, só em direct |
| `createdBy` | string \| null | |
| `lastMessageAt` | Date | Ordenação |
| `createdAt` | Date | |
| `updatedAt` | Date | |

Índices:

- `{ tenantId: 1, type: 1 }` unique partial, `type: "global"`. Um chat global por família.
- `{ tenantId: 1, directKey: 1 }` unique partial, `type: "direct"`. Evita conversa direta duplicada.
- `{ tenantId: 1, participantIds: 1, lastMessageAt: -1 }`. Conversas do usuário.
- `{ tenantId: 1, type: 1, lastMessageAt: -1 }`. Lista administrativa e global.

TTL: nenhum. Histórico de conversa fica até decisão de retenção.

### 8.2 `messages`

| Campo | Tipo | Regra |
| --- | --- | --- |
| `_id` | string | |
| `tenantId` | string | |
| `conversationId` | string | |
| `senderId` | string \| null | |
| `senderName` | string | Denormalizado |
| `text` | string \| null | |
| `mediaKey` | string \| null | |
| `mediaType` | `"image"` \| `"video"` \| `"sticker"` \| null | |
| `replyToMessageId` | string \| null | |
| `clientMessageId` | string \| null | Idempotência do cliente |
| `readBy` | string[] | |
| `deliveredBy` | string[] | |
| `editedAt` | Date \| null | |
| `deletedAt` | Date \| null | |
| `createdAt` | Date | |

Índices:

- `{ tenantId: 1, conversationId: 1, createdAt: -1 }`. Histórico paginado.
- `{ tenantId: 1, senderId: 1, createdAt: -1 }`. Mensagens por autor.
- `{ tenantId: 1, conversationId: 1, clientMessageId: 1 }` unique partial, `clientMessageId` existe. Retry não duplica.

TTL: nenhum. Mensagem apagada é soft delete.

Observação: `readBy` e `deliveredBy` são arrays no documento. Para o tamanho de uma família, funciona. Se o grupo passar de centenas de pessoas, migrar para uma coleção de recibos.

## 9. Localização

### 9.1 `locationLatest`

| Campo | Tipo | Regra |
| --- | --- | --- |
| `_id` | string | |
| `tenantId` | string | |
| `userId` | string | |
| `userName` | string | Denormalizado |
| `latitude` | number | |
| `longitude` | number | |
| `accuracy` | number \| null | |
| `altitude` | number \| null | |
| `speed` | number \| null | |
| `heading` | number \| null | |
| `batteryLevel` | number \| null | 0 a 100 |
| `isCharging` | boolean \| null | |
| `platform` | string | |
| `lastBatteryAlertAt` | Date \| null | |
| `updatedAt` | Date | |

Índices:

- `{ tenantId: 1, userId: 1 }` unique. Upsert da posição atual.
- `{ tenantId: 1, updatedAt: -1 }`. Lista da família.
- `{ updatedAt: 1 }` TTL com `expireAfterSeconds: 2592000` (30 dias).

TTL: posição parada há 30 dias é lixo operacional e dado sensível que não precisa ficar para sempre. O upsert renova `updatedAt`.

Quando `tenant.locationEnabled` vira `false`, a API apaga `locationLatest`, `locationPresences` e `locationTokens` do tenant na mesma operação de atualização do tenant. Quando `membership.locationSharing` vira `false`, apaga os documentos daquele usuário e os tokens dele.

### 9.2 `locationPlaces`

| Campo | Tipo | Regra |
| --- | --- | --- |
| `_id` | string | |
| `tenantId` | string | |
| `name` | string | |
| `description` | string \| null | |
| `location` | GeoJSON Point | `{ type: "Point", coordinates: [lng, lat] }` |
| `radiusMeters` | number | 20 a 5000 |
| `active` | boolean | |
| `notifyOnArrive` | boolean | |
| `notifyOnLeave` | boolean | |
| `createdAt` | Date | |
| `updatedAt` | Date | |

Índices:

- `{ tenantId: 1, active: 1, name: 1 }`. Lista de locais.
- `{ location: "2dsphere" }`. Consulta de proximidade e detecção de chegada/saída.

TTL: nenhum.

### 9.3 `locationPresences`

| Campo | Tipo | Regra |
| --- | --- | --- |
| `_id` | string | |
| `tenantId` | string | |
| `userId` | string | |
| `placeId` | string | |
| `inside` | boolean | |
| `userName` | string | |
| `placeName` | string | |
| `createdAt` | Date | |
| `updatedAt` | Date | |

Índices:

- `{ tenantId: 1, userId: 1, placeId: 1 }` unique. Um estado por pessoa e local.
- `{ tenantId: 1, placeId: 1, inside: 1 }`. Quem está no local.

TTL: nenhum. O estado é atualizado a cada transição e apagado quando o local ou o compartilhamento é removido.

## 10. Notificações e push

### 10.1 `notifications`

| Campo | Tipo | Regra |
| --- | --- | --- |
| `_id` | string | |
| `tenantId` | string | |
| `title` | string | |
| `body` | string | |
| `url` | string | |
| `icon` | string \| null | |
| `type` | string | `manual`, `push`, `chat`, `location`, `letter`, `system` |
| `readBy` | string[] | Leitura por usuário |
| `clearedBy` | string[] | Usuários que esconderam a notificação do próprio feed |
| `createdAt` | Date | |

Índices:

- `{ tenantId: 1, createdAt: -1 }`. Feed.
- `{ tenantId: 1, type: 1, createdAt: -1 }`. Filtro por tipo.
- `{ createdAt: 1 }` TTL com `expireAfterSeconds: 15552000` (180 dias).

TTL: o código atual já apaga notificação com mais de 180 dias. O TTL faz o mesmo sem job.

Limpeza: `notifications.clear` é role-aware. `owner` ou `admin` apaga os documentos do tenant. `member` apenas adiciona o `userId` em `clearedBy`; a lista filtra `clearedBy: { $ne: userId }`. Para o tamanho de uma família, o array é suficiente. A limpeza do membro não emite exclusão para os outros.

Deduplicação: a lista atual agrupa por `title`, `body`, `url` e `type`. O novo serviço pode manter um `dedupeKey` calculado e agrupar por ele. Se isso for necessário, adicionar `dedupeKey` e o índice `{ tenantId: 1, dedupeKey: 1, createdAt: -1 }`. Não criar antes de confirmar a regra de produto.

### 10.2 `pushSubscriptions`

| Campo | Tipo | Regra |
| --- | --- | --- |
| `_id` | string | |
| `tenantId` | string | |
| `userId` | string | |
| `kind` | `"fcm"` \| `"webpush"` | |
| `fcmToken` | string \| null | |
| `endpoint` | string \| null | Web Push |
| `p256dh` | string \| null | |
| `auth` | string \| null | |
| `platform` | string | |
| `userAgent` | string \| null | |
| `createdAt` | Date | |
| `lastSeenAt` | Date \| null | |

Índices:

- `{ fcmToken: 1 }` unique partial, quando existe. Um token FCM por dispositivo.
- `{ endpoint: 1 }` unique partial, quando existe. Um endpoint Web Push por navegador.
- `{ tenantId: 1, userId: 1 }`. Envio por usuário.

TTL: nenhum. A assinatura é removida quando o provedor responde `404`, `410` ou `UNREGISTERED`, ou quando o usuário desativa.

### 10.3 `scheduledNotifications`

| Campo | Tipo | Regra |
| --- | --- | --- |
| `_id` | string | |
| `tenantId` | string | |
| `title` | string | |
| `body` | string | |
| `url` | string | |
| `scheduledAt` | Date | |
| `status` | `"pending"` \| `"sent"` \| `"failed"` | |
| `sentAt` | Date \| null | |
| `error` | string \| null | |
| `purgeAt` | Date \| null | 90 dias depois de sent ou failed |
| `createdAt` | Date | |
| `updatedAt` | Date | |

Índices:

- `{ status: 1, scheduledAt: 1 }`. Job pega os pendentes vencidos.
- `{ tenantId: 1, scheduledAt: -1 }`. Lista administrativa.
- `{ purgeAt: 1 }` TTL com `expireAfterSeconds: 0`.

TTL: agendamento antigo não precisa ficar para sempre. `purgeAt` é preenchido quando o status vira `sent` ou `failed`; pendente não tem `purgeAt`.

## 11. Jogos

### 11.1 `quizQuestions`

| Campo | Tipo |
| --- | --- |
| `_id` | string |
| `tenantId` | string |
| `question` | string |
| `options` | string[] |
| `correctIndex` | number |
| `active` | boolean |
| `createdAt` | Date |
| `updatedAt` | Date |

Índices:

- `{ tenantId: 1, active: 1, createdAt: -1 }`. Quiz do membro.
- `{ tenantId: 1, createdAt: -1 }`. Admin.

O quiz do membro usa projeção sem `correctIndex`. Só a consulta admin devolve a resposta correta.

### 11.2 `gameWords`

| Campo | Tipo |
| --- | --- |
| `_id` | string |
| `tenantId` | string |
| `word` | string |
| `active` | boolean |
| `createdAt` | Date |
| `updatedAt` | Date |

Índices:

- `{ tenantId: 1, word: 1 }` unique. Palavra normalizada.
- `{ tenantId: 1, active: 1, word: 1 }`. Lista do jogo.

### 11.3 `miniGameConfigs`

| Campo | Tipo | Regra |
| --- | --- | --- |
| `_id` | string | |
| `tenantId` | string | |
| `type` | `"memory_match"` \| `"love_order"` \| `"this_or_that"` | |
| `title` | string | |
| `instructions` | string | |
| `items` | string[] | |
| `active` | boolean | |
| `createdAt` | Date | |
| `updatedAt` | Date | |

Índices:

- `{ tenantId: 1, type: 1 }` unique. Um config por tipo.
- `{ tenantId: 1, active: 1, createdAt: 1 }`. Lista do jogo.

### 11.4 `gameCompletions`

| Campo | Tipo |
| --- | --- |
| `_id` | string |
| `tenantId` | string |
| `game` | string |
| `playerName` | string |
| `userId` | string \| null |
| `score` | number \| null |
| `total` | number \| null |
| `createdAt` | Date |

Índices:

- `{ tenantId: 1, game: 1, createdAt: -1 }`. Histórico.
- `{ tenantId: 1, game: 1, playerName: 1, createdAt: -1 }`. Estatísticas por jogador.

TTL: nenhum no primeiro corte. Se o histórico crescer, avaliar 365 dias.

## 12. Billing

### 12.1 `planPrices`

| Campo | Tipo | Regra |
| --- | --- | --- |
| `_id` | `"monthly"` \| `"yearly"` | |
| `currency` | string | `brl` |
| `amountMinor` | number | Centavos |
| `stripePriceId` | string | Único |
| `active` | boolean | |
| `updatedAt` | Date | |

Índices:

- `{ stripePriceId: 1 }` unique.
- `{ active: 1 }`. Lista pública de preços.

### 12.2 `stripeEvents`

| Campo | Tipo | Regra |
| --- | --- | --- |
| `_id` | string | ID do evento no Stripe |
| `type` | string | |
| `processedAt` | Date | |
| `tenantId` | string \| null | Rastreio |

Índices:

- `{ processedAt: 1 }` TTL com `expireAfterSeconds: 7776000` (90 dias).

TTL: a janela de reenvio do Stripe é curta. 90 dias é folga suficiente para idempotência.

## 13. Operação

### 13.1 `idempotencyKeys`

| Campo | Tipo | Regra |
| --- | --- | --- |
| `_id` | string | SHA-256 de `tenantId`, `userId`, `action` e `clientMutationId` |
| `tenantId` | string | |
| `userId` | string | |
| `action` | string | |
| `clientMutationId` | string | |
| `requestHash` | string | Hash do payload para detectar reuso indevido do ID |
| `status` | `"pending"` \| `"completed"` \| `"failed"` | |
| `response` | object \| null | Ack gravado para replay |
| `createdAt` | Date | |
| `expiresAt` | Date | 24 horas |

Índices:

- `_id` é único por construção. A inserção concorrente com o mesmo ID falha com `E11000`.
- `{ expiresAt: 1 }` TTL com `expireAfterSeconds: 0`.
- `{ tenantId: 1, userId: 1, createdAt: -1 }` para auditoria e limpeza manual.

Fluxo:

1. A API calcula a chave e tenta inserir `status: "pending"`.
2. Se a inserção falhar por duplicidade, lê o documento.
3. `completed`: devolve `response` sem repetir o efeito.
4. `pending`: devolve `MUTATION_IN_PROGRESS`, com `retryable: true`.
5. `failed`: permite nova tentativa. A API remove a chave ou marca como falha com retry.
6. Se a mesma chave chegar com `requestHash` diferente, retorna `CONFLICT`; o cliente não deve reutilizar um ID para outro payload.

Abrange chat, criação de conteúdo e billing. As demais mutações usam idempotência best effort em memória. O campo `response` guarda só o ack da mutação, nunca uma listagem inteira, para não chegar perto do limite de 16 MB por documento.

### 13.2 `jobsLeases`

| Campo | Tipo | Regra |
| --- | --- | --- |
| `_id` | string | Nome do job |
| `owner` | string | ID da instância |
| `lockedUntil` | Date | |
| `updatedAt` | Date | |

Índices:

- `{ updatedAt: 1 }` TTL com `expireAfterSeconds: 604800` (7 dias). Lease órfão some.

## 14. Resumo de TTL

| Coleção | Campo | Prazo | Justificativa |
| --- | --- | --- | --- |
| `authSessions` | `expiresAt` | 90 dias | Sessão vencida não pode ser usada |
| `wsTickets` | `expiresAt` | 60 segundos | Ticket é descartável e de uso único |
| `locationTokens` | `expiresAt` | 30 dias | Token de segundo plano com prazo |
| `invitations` | `expiresAt` | 7 dias | Convite expirado não serve |
| `locationLatest` | `updatedAt` | 30 dias | Posição parada é dado sensível e inútil |
| `notifications` | `createdAt` | 180 dias | Mesmo prazo da limpeza atual |
| `scheduledNotifications` | `purgeAt` | 90 dias após envio | Histórico operacional curto |
| `stripeEvents` | `processedAt` | 90 dias | Janela de idempotência |
| `idempotencyKeys` | `expiresAt` | 24 horas | Replay de mutação crítica sem duplicar efeito |
| `jobsLeases` | `updatedAt` | 7 dias | Lease órfão |
| `tenants` | `expiresAt` | sem TTL | O job precisa apagar a mídia antes |
| `messages` | `createdAt` | sem TTL | Tombstone permanece; retenção definida na seção 19 |
| `gameCompletions` | `createdAt` | sem TTL | Histórico de jogos ainda não decidido |

## 15. Consultas principais e índices

| Consulta | Índice |
| --- | --- |
| Login por email | `users.email` unique |
| Sessão por refresh | `authSessions.tokenHash` unique |
| Token de localização por usuário | `locationTokens.userId` unique |
| Principal por usuário e tenant | `memberships(tenantId, userId)` unique + `tenants._id` + `users._id` |
| Famílias do usuário | `memberships(userId, createdAt)` |
| Membros da família | `memberships(tenantId, createdAt)` |
| Convites pendentes | `invitations(tenantId, status, expiresAt)` |
| Notas por edição | `notes(tenantId, updatedAt desc)` |
| Cartas por data | `letters(tenantId, kind, date desc)` |
| Músicas por data | `songs(tenantId, date desc)` |
| Galeria | `photos(tenantId, takenAt desc, createdAt desc)` |
| Álbuns | `photos(tenantId, album, takenAt desc)` + agregação por `album` |
| Listas | `lists(tenantId, updatedAt desc)` |
| Itens de lista | `listItems(tenantId, listId, checked, createdAt desc)` |
| Home | `homeSettings(tenantId, key)` unique |
| Conversas do usuário | `conversations(tenantId, participantIds, lastMessageAt desc)` |
| Chat global | `conversations(tenantId, type)` unique partial |
| Conversa direta única | `conversations(tenantId, directKey)` unique partial |
| Mensagens | `messages(tenantId, conversationId, createdAt desc)` |
| Deduplicação de mensagem | `messages(tenantId, conversationId, clientMessageId)` unique partial |
| Última localização | `locationLatest(tenantId, userId)` unique |
| Locais próximos | `locationPlaces.location` 2dsphere |
| Presença | `locationPresences(tenantId, userId, placeId)` unique |
| Feed de notificações | `notifications(tenantId, createdAt desc)`; filtro de `clearedBy` no serviço |
| Notificações por tipo | `notifications(tenantId, type, createdAt desc)` |
| Agendamentos vencidos | `scheduledNotifications(status, scheduledAt)` |
| Push por usuário | `pushSubscriptions(tenantId, userId)` |
| Quiz ativo | `quizQuestions(tenantId, active, createdAt desc)` |
| Palavras | `gameWords(tenantId, active, word)` |
| Mini jogos | `miniGameConfigs(tenantId, active, createdAt)` |
| Estatísticas | `gameCompletions(tenantId, game, playerName, createdAt desc)` |
| Tenants da plataforma | `tenants(status, createdAt desc)` |
| Demo expirada | `tenants(isDemo, expiresAt)` partial |
| Preços | `planPrices.active` |
| Webhook Stripe | `stripeEvents._id` |
| Idempotência de mutação | `idempotencyKeys._id` e TTL `expiresAt` |

## 16. Transações e consistência

O MongoDB roda como replica set de nó único `rs0` para permitir transações. Operações que mexem em mais de uma coleção usam transação:

- Cadastro: `users` + `tenants` + `memberships` + `authSessions`.
- Aceite de convite: `invitations` + `memberships` + `authSessions`.
- Exclusão de lista: `lists` + `listItems`.
- Exclusão de demo: todas as coleções do tenant + `tenants` + `users` órfãos.
- Webhook do Stripe: `tenants` + `stripeEvents`.
- Transferência de propriedade, se existir: duas `memberships`.

Operações de um documento só, como criar nota ou enviar mensagem, não precisam de transação. O ack só é enviado depois da confirmação de escrita.

Concorrência:

- Aceite de convite usa `updateOne({ _id, status: "pending", expiresAt: { $gt: now } }, { $set: { status: "accepted" } })`. Se `matchedCount` for 0, retorna `CONFLICT`. Só uma requisição cria a membership.
- Mutações críticas gravam o efeito e o `idempotencyKeys` com `status: "completed"` na mesma transação quando o efeito cabe em uma transação. Se o efeito envolver arquivo ou Stripe, o registro passa por `pending` e é reconciliado; o cliente recebe `MUTATION_IN_PROGRESS` até concluir.
- O `clientMutationId` não substitui a chave natural. Chat continua com `clientMessageId` único por conversa; billing continua com o `stripeEvents._id` único.

## 17. Volume e capacidade

O Sião é uma aplicação familiar. A estimativa inicial é de dezenas de tenants, milhares de usuários, dezenas de milhares de mensagens e algumas dezenas de milhares de fotos.

O desenho aprovado usa o CT 135 com 2 GB de RAM e 40 GB de disco, MongoDB 8.0.40 local. A estimativa anterior de 4 GB de RAM foi substituída por 2 GB; o disco de 40 GB foi confirmado pelo Sérgio. A mídia fica no Cloudflare R2 e não ocupa o disco do CT. Para o volume inicial, 2 GB são o alvo, mas a margem de RAM é curta: memória e o tamanho do banco entram no monitoramento desde o primeiro dia.

Se o volume crescer:

- Aumentar o plano ou o bucket do R2, não o disco do CT.
- Migrar recibos de leitura para uma coleção própria.
- Adicionar réplica de leitura.
- Trocar o fan-out em memória por change streams ou Redis.

Nada disso é necessário no primeiro corte.

## 18. Criação de índices

O deploy é o dono da criação dos índices. O helper `siao-deploy` roda `bun run --cwd /opt/siao/releases/<data>-<sha>/server db:indexes` na release nova, antes de trocar o symlink e reiniciar o `siao.service`; se o comando falhar, o deploy falha e não publica a release. O comando é idempotente, usa `createIndexes` e nomes estáveis. Exemplo do formato, sem credenciais:

```js
await db.collection('messages').createIndex(
  { tenantId: 1, conversationId: 1, createdAt: -1 },
  { name: 'idx_messages_tenant_conversation_created' },
);
await db.collection('messages').createIndex(
  { tenantId: 1, conversationId: 1, clientMessageId: 1 },
  {
    name: 'uniq_messages_client_message',
    unique: true,
    partialFilterExpression: { clientMessageId: { $type: 'string' } },
  },
);
```

O boot da API não cria nem apaga índice: ele só assume que o deploy já rodou `db:indexes`. O deploy não apaga índice existente nem roda migração destrutiva. Mudança de índice entra em um script versionado, revisado e com rollback documentado.

## 19. Retenção

Regras fixadas para o G1:

- **Mensagem apagada é tombstone.** O documento continua com `deletedAt` preenchido, `text: null`, `mediaKey: null` e `mediaType: null`. O histórico não é removido. A mídia referenciada deixa de ser acessível e pode ser apagada do R2.
- **Mídia da família fica até exclusão explícita.** `photos` não tem TTL. Foto, vídeo, avatar e logo só saem por ação do usuário, exclusão de conta ou limpeza de demo. Não há purge automático de mídia familiar.
- **Demo expira e limpa.** O job de demo apaga documentos e objetos por prefixo no R2. Esse é o único fluxo que remove mídia sem uma ação explícita da família.
- **Notificações** somem em 180 dias por TTL. **Sessões, tickets e tokens** somem pelo TTL curto. **Localização** some em 30 dias. **Eventos do Stripe** somem em 90 dias. **Idempotência** some em 24 horas.
- **Backup** é o `vzdump` do CT, com o MongoDB em modo snapshot crash-consistent. A mídia não entra no `vzdump`; ela fica no R2. Um documento apagado pode continuar no backup até a rotação; isso precisa estar claro na política de privacidade.
- **`gameCompletions`** ainda não tem prazo definido. Até a decisão do Fernando, não há TTL.

## 20. Decisões em aberto

- Retenção de conclusões de jogos.
- Necessidade de `dedupeKey` em notificações.
- Uso de change streams para múltiplas instâncias.
- Política de backup e restauração testada.
- Retenção e ciclo de vida dos objetos no bucket R2.
