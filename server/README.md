# Servidor do Sião

Fundação do backend novo: Bun 1.4.5, Elysia, MongoDB 8 e um gateway WebSocket multiplexado. Esta entrega não migra domínios; ela prepara o processo, a configuração, a sessão do WebSocket e o desligamento gracioso.

## Escopo desta entrega

- Configuração por variáveis de ambiente, validada na subida.
- Conexão com MongoDB, `ping` e comando idempotente de índices da fundação.
- `GET /health` e `GET /health/ready`.
- `GET /ws` com handshake por cookie ou ticket, uma conexão por sessão, heartbeat e limite de payload.
- Envelope `request`/`response`, roteamento de ações por módulo, logs JSON e shutdown gracioso.
- `bun test`, `bun run typecheck` e `README` do pacote.

Fora de escopo: login, refresh, tenants, conteúdo, chat, localização, notificações, jogos, billing, mídia, deploy no CT e alterações no app Flutter ou no site Jaspr.

## Requisitos

- Bun 1.4.5
- MongoDB 8 acessível pela URI configurada

## Instalação

```bash
cd server
bun install
cp .env.example .env
```

Edite `.env` apenas no ambiente local. Nunca commite `.env`, tokens ou senhas.

Para desenvolvimento, `JWT_SECRET` pode ficar vazio: o processo gera um segredo efêmero e avisa no log. Em produção, `JWT_SECRET` é obrigatório, com pelo menos 32 caracteres:

```bash
openssl rand -hex 32
```

## Rodar

```bash
cd server
bun run dev
```

O padrão é `127.0.0.1:3000`. Para conferir:

```bash
curl -fsS http://127.0.0.1:3000/health
curl -fsS http://127.0.0.1:3000/health/ready
```

`/health` é liveness e não depende do Mongo. `/health/ready` faz `ping` no Mongo e responde `503` quando ele está fora.

## Variáveis

As principais estão em `.env.example`:

| Variável | Padrão | Uso |
| --- | --- | --- |
| `APP_ENV` | `development` | `development`, `test` ou `production` |
| `HOST` | `127.0.0.1` | Interface de escuta |
| `PORT` | `3000` | Porta HTTP e WS |
| `MONGODB_URI` | `mongodb://127.0.0.1:27017/siao` em dev | Conexão com o Mongo |
| `MONGODB_DB` | `siao` | Banco usado pela API |
| `JWT_SECRET` | efêmero em dev | Assinatura dos cookies e tickets |
| `PUBLIC_ORIGIN` | `http://localhost:3000` em dev | Origem pública |
| `CORS_ORIGIN` | igual a `PUBLIC_ORIGIN` | Origens aceitas no handshake |
| `WS_HEARTBEAT_INTERVAL_MS` | `25000` | Intervalo do `session.ping` |
| `WS_HEARTBEAT_TIMEOUT_MS` | `10000` | Prazo para o `session.pong` |
| `WS_MAX_PAYLOAD_BYTES` | `262144` | Limite do JSON por frame |
| `WS_MAX_CONNECTIONS_PER_USER` | `5` | Conexões simultâneas por usuário |
| `WS_MAX_IN_FLIGHT` | `8` | Ações em processamento por conexão |
| `WS_MAX_QUEUE` | `32` | Ações na fila por conexão |
| `MEDIA_TMP_DIR` | vazio | Temporários de mídia, quando o módulo existir |
| `MEDIA_QUARANTINE_DIR` | vazio | Quarentena de mídia, quando o módulo existir |

`MEDIA_TMP_DIR` e `MEDIA_QUARANTINE_DIR` não têm caminho absoluto no código. No CT 135 os valores canônicos são `/opt/siao/shared/tmp` e `/opt/siao/shared/quarantine`. Esta entrega não processa mídia nem lê o R2.

## Handshake do WebSocket

O cliente abre `GET /ws` com o subprotocolo `siao.v1`. Sem ele, o upgrade é recusado com `400`.

1. **Cookie**: `siao_access` com JWT HS256. Claims obrigatórias: `sub` (usuário), `tenantId`, `sid` (sessão) e `exp` (vencimento). O JWT usa `iss=siao-api` e `aud=siao-app`.
2. **Ticket**: `?ticket=t_...`, válido por 60 segundos, uso único e guardado apenas como hash em `wsTickets`. O ticket carrega `sub`, `tenantId` e `sid`, nunca permissões.
3. O principal é recarregado de `users`, `memberships`, `tenants` e `authSessions`. Sessão revogada ou expirada, tenant suspenso, excluído, demo expirada ou vínculo ausente recusam o upgrade. O `tenantId` da sessão precisa ser igual ao tenant da conexão; `null` não vale como curinga.
4. Navegador precisa mandar `Origin` na allowlist. Cliente sem `Origin` só autentica com ticket.
5. O servidor aceita uma conexão ativa por `sid`. Uma conexão nova fecha a anterior com `4001` e motivo `session_replaced`. O `exp` do access token fecha o socket no vencimento, e a sessão é revalidada antes de cada ação, dentro do mesmo limite de ações em voo da conexão.

O endpoint HTTP que emite tickets entra com o módulo de auth. O serviço `JwtTicketService.issue` já está pronto para ele.

### Exemplo de envelope

```json
{ "id": "c-1", "action": "ping", "payload": {} }
```

Resposta:

```json
{
  "id": "c-1",
  "ok": true,
  "data": { "pong": true, "serverTime": "2026-12-12T18:30:00.000Z" },
  "meta": {
    "requestId": "req_01J8Z3K4M5N6P7Q8R9S0T1U2V3",
    "serverTime": "2026-12-12T18:30:00.000Z"
  }
}
```

Ações desta fundação: `ping`, `echo` (diagnóstico) e `session.pong`. Os domínios registram seus próprios mapas de ação depois.

### Heartbeat e limites

- O servidor envia `session.ping` a cada `WS_HEARTBEAT_INTERVAL_MS`.
- O cliente responde `session.pong` com o mesmo `nonce`.
- Sem pong em `WS_HEARTBEAT_TIMEOUT_MS`, o socket fecha com `1001`.
- JSON acima de `WS_MAX_PAYLOAD_BYTES` recebe `PAYLOAD_TOO_LARGE` e fecha com `1008`.
- Acima de 8 ações em processamento, a próxima espera na fila; com 32 na fila, retorna `RATE_LIMITED`. A revalidação de sessão conta como ação em processamento.

## Índices

`bun run db:indexes` conecta, cria os índices e sai. Rodar de novo é seguro: `createIndexes` é idempotente para a mesma definição.

A fundação cobre:

- `users`: email único e papel de plataforma.
- `authSessions`: hash do refresh único, listagem por usuário e TTL.
- `wsTickets`: hash único, listagem por usuário e TTL.
- `tenants`: slug único, status, demo e IDs do Stripe.
- `memberships`: vínculo único por tenant/usuário e listagens.

O deploy roda `bun run --cwd /opt/siao/releases/<data>-<sha>/server db:indexes` na release nova, antes de trocar o symlink e reiniciar. O boot da API não cria índice. No desenvolvimento, `bun run dev` executa `db:indexes` uma vez antes de iniciar o servidor.

## Testes e typecheck

```bash
cd server
bun test
bun run typecheck
```

Os testes cobrem configuração, envelope, índices idempotentes, `/health`, handshake por cookie e ticket, JWT inválido e expirado, ticket expirado, rejeição sem sessão, origem e protocolo, `ping`/`echo`, uma conexão por sessão, limite de 4008, revogação de sessão, `RATE_LIMITED` com `retryAfterMs`, heartbeat, limite de payload e shutdown com fechamento do cliente Mongo.

O teste de integração com Mongo real fica desligado por padrão. Para rodar:

```bash
MONGODB_URI=mongodb://127.0.0.1:27017/siao-test bun test test/mongo.integration.test.ts
```

## Shutdown

`SIGTERM` e `SIGINT`:

1. Param de aceitar novas conexões.
2. Fecham os WebSockets com `1001`.
3. Fecham o servidor HTTP.
4. Fecham o cliente MongoDB.

O processo tem `SHUTDOWN_TIMEOUT_MS` para concluir; depois disso, o CLI encerra com código 1.

## Estrutura

```text
src/
  index.ts              entrada, Mongo, índices, sinais
  app.ts                Elysia HTTP, Bun.serve e shutdown
  config.ts             leitura e validação do ambiente
  errors.ts             códigos e erros de aplicação
  logger.ts             logs JSON
  ids.ts                IDs e hash
  auth/                 JWT, ticket, principal e cookie
  db/                   conexão, índices e CLI
  realtime/             gateway, envelope, ações e sessões
test/                   bun test
```
