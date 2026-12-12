# Deploy do Sião no CT 135

Runbook da stack nova no CT 135 do servidor do Fernando. A infraestrutura foi preparada pelo Sérgio em 12/12/2026; o primeiro deploy real ainda não foi executado. O desenho está fechado e este documento separa o que já existe do que ainda depende de terceiros.

- Status: infraestrutura preparada, domínio publicado e primeiro deploy pendente. A mídia vai para o Cloudflare R2; o backup do CT é só o `vzdump` do host.
- Alvo: CT 135 com Bun 1.4.5, Elysia, MongoDB 8.0.40 local e mídia no Cloudflare R2, atrás de um Cloudflare Tunnel dedicado.
- Fora de escopo: deploy manual, migração de dados e implementação do R2 nesta entrega de documentação.

Referência das decisões: [issue #6](https://github.com/ferforastieri/siao/issues/6) e [issue #7](https://github.com/ferforastieri/siao/issues/7).

## 1. Topologia

```mermaid
flowchart TB
  Internet["Internet"] -->|"HTTPS e WSS"| Edge["Cloudflare<br/>TLS na borda"]
  Edge -->|"siao.vira.ia.br"| Proxy["Worker siao-proxy<br/>rota siao.vira.ia.br/*"]
  Proxy -->|"siao-origin.fer.tec.br"| Tunnel["cloudflared-siao 2026.12.0<br/>CT 135"]
  Tunnel -->|"HTTP 127.0.0.1:3000"| Bun["siao.service<br/>Bun 1.4.5"]
  Tunnel -.->|"se Caddy existir"| Caddy["Caddy interno<br/>127.0.0.1:8080"]
  Caddy -.->|"/api, /ws e estáticos"| Bun
  Bun --> Mongo[("MongoDB 8.0.40<br/>127.0.0.1:27017")]
  Bun --> R2[("Cloudflare R2<br/>bucket siao-media<br/>privado")]
  Bun --> Temp[("Temp e quarentena<br/>/opt/siao/shared")]
  Bun --> Providers["FCM, Web Push e Stripe"]
  Gitea["Gitea CT 134<br/>espelho a cada 1 min"] -->|"push espelhado"| Runner["act_runner siao-ct135<br/>label siao:host"]
  Runner -->|"sudo siao-deploy"| Releases["/opt/siao/releases<br/>3 releases"]
  Releases --> Bun
  Bun -.->|"rootfs do CT"| Vzdump["vzdump do host<br/>04:30, disco separado"]
  Mongo -.-> Vzdump
  Temp -.-> Vzdump
  R2 -.->|"fora do vzdump"| Offsite["R2 é externo ao CT"]
```

O tráfego público entra pela Cloudflare e chega ao CT 135 pelo túnel `siao`. O domínio `siao.vira.ia.br` é publicado pelo Worker `siao-proxy`, com a rota `siao.vira.ia.br/*`, que encaminha para o hostname de origem `siao-origin.fer.tec.br`. Esse hostname é um CNAME proxied do túnel, e o `cloudflared-siao` entrega em `127.0.0.1:3000`. O CT não abre 80/443: o `cloudflared` faz uma conexão de saída. O TLS termina na borda da Cloudflare; o CT só fala HTTP em loopback.

O CNAME direto de `siao.vira.ia.br` para o túnel não é usado porque a zona `vira.ia.br` tem a rota wildcard `*.vira.ia.br/*` do Worker `vira`, que captura o subdomínio antes da origem. A rota específica do `siao-proxy` é a via pública; `siao-origin.fer.tec.br` serve só como alvo do proxy e não é divulgado como endereço do app.

A mídia final fica no bucket R2 privado; o CT guarda apenas temporários e quarentena. O backup do CT é o `vzdump` do host; o MongoDB entra em modo snapshot, então a cópia é crash-consistent, não um dump lógico.

O desenho atual não tem Caddy instalado. Se os estáticos forem separados da API, um Caddy interno em `127.0.0.1:8080` serve o app e o site e repassa `/api` e `/ws` ao Bun. Caddy, Bun e MongoDB nunca escutam em endereço público.

## 2. Decidido e pendente

### 2.1 Decidido

| Item | Valor atual |
| --- | --- |
| CT | 135, `192.168.15.39`, Ubuntu 24.04.5, 2 vCPU, 2 GB de RAM, 40 GB, unprivileged, onboot |
| MongoDB | 8.0.40 local, `127.0.0.1:27017`, autenticação ligada, banco `siao`, usuário de app `siao` com `readWrite`; entra no `vzdump` em modo snapshot, crash-consistent |
| Runtime | Bun 1.4.5, serviço systemd `siao.service` em `127.0.0.1:3000` |
| Ingress | `cloudflared-siao` 2026.12.0, túnel dedicado `siao`, sem portas públicas; domínio `siao.vira.ia.br` publicado pelo Worker `siao-proxy` até o hostname de origem `siao-origin.fer.tec.br` |
| Caddy | não instalado; se entrar, fica interno em `127.0.0.1:8080` e sem TLS próprio |
| Runner | `act_runner` v0.2.13, nome `siao-ct135`, label `siao:host` (label `siao` em modo host), online |
| Workflow | `.gitea/workflows/deploy.yml` com `runs-on: siao`, checkout em `/opt/siao/app`, `bun install --frozen-lockfile`/`bun test`/`bun run typecheck` em `/opt/siao/app/server`, `sudo siao-deploy` e validação de `/health` |
| Gitea | CT 134 espelha o GitHub a cada 1 min; o sync foi testado e o Gitea só dispara o deploy |
| Releases | `/opt/siao/releases/<data>-<sha>`, symlink `current`, 3 releases guardadas e rollback automático |
| Mídia | Cloudflare R2, bucket `siao-media`, privado, endpoint S3 `https://3511b03a1384eea0ca5e69de8d026bf5.r2.cloudflarestorage.com`; upload e download por URL pré-assinada, sem domínio público |
| Temp e quarentena | `/opt/siao/shared/tmp` e `/opt/siao/shared/quarantine`; o CT não guarda a mídia final |
| vzdump do host | job global `all 1`, diário às 04:30 America/Sao_Paulo, modo snapshot, zstd, destino `backup-internal`, retenção 3 diários + 2 semanais + 1 mensal |

### 2.2 Pendente

| Item | Depende de | Impacto |
| --- | --- | --- |
| Validação da origem no CT 135 | Sérgio | Confirma que o tráfego público chega ao Bun do CT 135 e não a outro guest |
| Validação do WSS público | Sérgio e Elias | Bloqueia o app em tempo real pelo domínio publicado |
| Credenciais do MongoDB no `siao.env` | Sérgio | Bloqueia `/health/ready` e persistência |
| Integração R2 no backend | Elias | Credenciais já estão no `siao.env`; falta o código de upload/download e validar as URLs pré-assinadas |
| Firebase, Stripe e VAPID | Fernando | Push e billing ficam desligados |
| Teste de restauração completa do CT 135 | Sérgio | Valida o RTO e o procedimento |
| Cópia externa do `vzdump` | Sérgio e Fernando | Protege contra perda do host |
| Monitor externo | Sérgio | Bloqueia alerta de queda |
| Retenção de estatísticas de jogos | Fernando | Define o TTL de `gameCompletions` |

O que já está decidido não volta para esta lista. A ausência de um item aqui significa que ele já tem dono e valor acordado.

## 3. Especificação do CT 135

| Recurso | Valor |
| --- | --- |
| Identificador | CT 135 `siao` |
| Host/IP | `192.168.15.39`, rede interna do Proxmox |
| Sistema | Ubuntu 24.04.5 LTS, 64 bits, unprivileged, onboot |
| CPU | 2 vCPU |
| RAM | 2 GB |
| Disco | 40 GB SSD para sistema, MongoDB, releases, temporários e quarentena |
| Swap | 1 GB |
| Rede | sem portas públicas; saída para Cloudflare, GitHub, FCM e Stripe |
| Acesso | SSH por chave na rede interna, sem senha |
| Fuso | UTC no servidor; o app exibe no fuso da família |

A mídia final fica no Cloudflare R2 e não ocupa o disco do CT. O CT guarda apenas `/opt/siao/shared/tmp` e `/opt/siao/shared/quarantine` para validação e processamento temporário. O disco de 40 GB atende sistema, MongoDB e releases; o espaço livre ainda precisa de monitoramento, mas o crescimento da mídia não entra nessa conta.

O dimensionamento anterior de 4 GB de RAM foi substituído por 2 GB, conforme o CT 135 real. O disco de 40 GB foi confirmado pelo Sérgio. A margem de RAM é curta e precisa de medição após o primeiro deploy.

## 4. Usuários e diretórios

Usuários:

- `siao`: dono da aplicação, dos temporários e do checkout; também executa o `act_runner`.
- `mongod`: usuário do MongoDB, criado pelo pacote.
- `root`: systemd, `cloudflared` e o helper de deploy.

O usuário `siao` tem uma única regra de `sudo`, restrita ao helper:

```text
siao ALL=(root) NOPASSWD: /usr/local/sbin/siao-deploy
```

O helper é `root:root`, `0755`, não é gravável por `siao` e valida o SHA e os caminhos antes de publicar. Nenhum outro comando recebe `sudo`.

Diretórios:

```text
/opt/siao/
  app/                  checkout do espelho Gitea
  releases/
    20261212-abc1234/
  current -> /opt/siao/releases/20261212-abc1234
  shared/
    public/
      site/
    tmp/
    quarantine/
/etc/siao/
  siao.env
  firebase-service-account.json
/etc/cloudflared/
  tunnel.token
/usr/local/sbin/
  siao-deploy
```

`/opt/siao/shared` é persistente entre releases. `tmp` e `quarantine` guardam apenas arquivos temporários; a mídia final fica no R2. `current` é um symlink atômico para a release ativa. O checkout em `/opt/siao/app` é atualizado pelo workflow com `git fetch` e `git reset --hard origin/main`; ele não é a release ativa.

Permissões:

- `/etc/siao/siao.env`: `root:root`, `600`.
- `/etc/siao/firebase-service-account.json`: `root:siao`, `640`.
- `/etc/cloudflared`: `root:root`, `700`; `tunnel.token` `600`.
- `/opt/siao/shared/tmp` e `/opt/siao/shared/quarantine`: `siao:siao`, `750`.
- `/opt/siao/releases`: `siao:siao`, `755`; o serviço só lê.
- `/usr/local/sbin/siao-deploy`: `root:root`, `0755`.

As pastas de trabalho são criadas e corrigidas pelo `siao-deploy` antes de cada release:

```bash
sudo install -d -o siao -g siao -m 0750 /opt/siao/shared/tmp /opt/siao/shared/quarantine
```

A instalação inicial pode antecipá-las, mas o deploy é o dono do estado: ele garante dono, grupo e permissão antes do restart. Não criar caminhos alternativos fora de `/opt/siao/shared`.

## 5. Instalação base

O CT 135 já tem Bun 1.4.5, MongoDB 8.0.40 e `cloudflared` 2026.12.0. Os comandos abaixo são referência para reconstrução ou conferência, não um passo a repetir no servidor em produção.

```bash
sudo apt update
sudo apt install -y curl ca-certificates gnupg lsb-release ufw fail2ban unzip
```

Bun 1.4.5:

```bash
curl -fsSL https://bun.sh/install | bash
sudo install -m 0755 /home/siao/.bun/bin/bun /usr/local/bin/bun
bun --version
```

MongoDB 8.0:

```bash
curl -fsSL https://www.mongodb.org/static/pgp/server-8.0.asc \
  | sudo gpg --dearmor -o /usr/share/keyrings/mongodb-server-8.0.gpg
echo "deb [ signed-by=/usr/share/keyrings/mongodb-server-8.0.gpg ] https://repo.mongodb.org/apt/ubuntu noble/mongodb-org/8.0 multiverse" \
  | sudo tee /etc/apt/sources.list.d/mongodb-org-8.0.list
sudo apt update
sudo apt install -y mongodb-org
```

`cloudflared` 2026.12.0:

```bash
sudo mkdir -p --mode=0755 /usr/share/keyrings
curl -fsSL https://pkg.cloudflare.com/cloudflare-main.gpg \
  | sudo tee /usr/share/keyrings/cloudflare-main.gpg >/dev/null
echo "deb [signed-by=/usr/share/keyrings/cloudflare-main.gpg] https://pkg.cloudflare.com/cloudflared any main" \
  | sudo tee /etc/apt/sources.list.d/cloudflared.list
sudo apt update
sudo apt install -y cloudflared
cloudflared --version
```

O Caddy não faz parte da instalação atual. Se for adotado, a instalação e a configuração ficam na seção 9.

## 6. MongoDB

### 6.1 Configuração

`/etc/mongod.conf`, com os valores reais fora do repositório:

```yaml
storage:
  dbPath: /var/lib/mongodb
systemLog:
  destination: file
  path: /var/log/mongodb/mongod.log
  logAppend: true
net:
  port: 27017
  bindIp: 127.0.0.1
security:
  authorization: enabled
replication:
  replSetName: rs0
```

O bind em `127.0.0.1` é obrigatório. Não abrir 27017 no firewall. O MongoDB 8.0.40 usa autenticação e um replica set de nó único para permitir transações.

### 6.2 Replica set de nó único

```bash
sudo systemctl enable --now mongod
mongosh --eval 'rs.initiate({ _id: "rs0", members: [{ _id: 0, host: "127.0.0.1:27017" }] })'
```

Criar usuário administrativo e usuário da aplicação:

```js
db.getSiblingDB('admin').createUser({
  user: 'siao_admin',
  pwd: '<senha-forte-gerada-no-servidor>',
  roles: [{ role: 'root', db: 'admin' }],
});

db.getSiblingDB('siao').createUser({
  user: 'siao',
  pwd: '<outra-senha-forte>',
  roles: [{ role: 'readWrite', db: 'siao' }],
});
```

As senhas são geradas no servidor, guardadas no gerenciador de segredos do Fernando e no `siao.env`. Nunca no repositório, no chat ou neste documento.

### 6.3 Índices

O deploy é o dono dos índices. O helper `siao-deploy` roda `bun run --cwd /opt/siao/releases/<data>-<sha>/server db:indexes` na release nova, antes de trocar o symlink e reiniciar o `siao.service`; se o comando falhar, o deploy falha e não publica a release. Nenhum índice destrutivo entra no deploy. O boot da API não cria índice.

Use `bun run --cwd <caminho> <script>` ou `bun --cwd=<caminho> run <script>`. No Bun 1.4.5, `bun --cwd <caminho> run <script>` imprime o help do `bun run` e sai com `0`, sem executar o script.

Backup: o MongoDB não tem dump lógico dedicado. O `vzdump` do host captura `/var/lib/mongodb` em modo snapshot com o `mongod` rodando; a cópia é crash-consistent, como um desligamento abrupto, e não um dump consistente do banco. A restauração precisa validar os dados e rodar `bun run --cwd /opt/siao/current/server db:indexes`.

## 7. Variáveis de ambiente

`/etc/siao/siao.env`:

```dotenv
APP_ENV=production
HOST=127.0.0.1
PORT=3000
LOG_LEVEL=info
SHUTDOWN_TIMEOUT_MS=20000
PUBLIC_ORIGIN=https://siao.vira.ia.br
CORS_ORIGIN=https://siao.vira.ia.br
MONGODB_URI=mongodb://siao:<senha>@127.0.0.1:27017/siao?authSource=siao&replicaSet=rs0
MONGODB_DB=siao
JWT_SECRET=<segredo-gerado-no-servidor>
COOKIE_SECURE=true
COOKIE_SAME_SITE=lax
R2_ENDPOINT=https://3511b03a1384eea0ca5e69de8d026bf5.r2.cloudflarestorage.com
R2_REGION=auto
R2_BUCKET=siao-media
R2_ACCESS_KEY_ID=<chave-de-acesso>
R2_SECRET_ACCESS_KEY=<segredo-de-acesso>
FIREBASE_SERVICE_ACCOUNT_FILE=/etc/siao/firebase-service-account.json
STRIPE_SECRET_KEY=<chave-do-stripe>
STRIPE_WEBHOOK_SECRET=<segredo-do-webhook>
VAPID_PUBLIC_KEY=<chave-publica>
VAPID_PRIVATE_KEY=<chave-privada>
VAPID_SUBJECT=mailto:<email-de-contato>
RATE_LIMIT_ACTIONS_PER_MINUTE=60
RATE_LIMIT_LOGIN_PER_MINUTE=10
WS_HEARTBEAT_INTERVAL_MS=25000
WS_HEARTBEAT_TIMEOUT_MS=10000
WS_MAX_PAYLOAD_BYTES=262144
WS_MAX_CONNECTIONS_PER_USER=5
WS_MAX_IN_FLIGHT=8
WS_MAX_QUEUE=32
MEDIA_TMP_DIR=/opt/siao/shared/tmp
MEDIA_QUARANTINE_DIR=/opt/siao/shared/quarantine
```

Regras:

- O arquivo é `root:root` e `600`. O systemd lê como root antes de baixar para o usuário `siao`.
- O segredo do JWT e as credenciais do R2 são segredos distintos.
- `MONGODB_URI` e `R2_SECRET_ACCESS_KEY` não aparecem em log, em `ps`, no repositório ou no chat.
- O bucket `siao-media` é privado. Upload e download usam URLs pré-assinadas e curtas; não há domínio público de mídia.
- O Stripe, o Firebase, o VAPID e o R2 podem ficar vazios no primeiro boot; as funções correspondentes respondem `SERVICE_UNAVAILABLE` até configurar.
- O domínio público é `siao.vira.ia.br`. Se ele mudar, `PUBLIC_ORIGIN`, `CORS_ORIGIN`, a rota do Worker e o app Flutter são atualizados no mesmo deploy.

### 7.1 CORS do bucket R2

O upload direto do Flutter Web e a leitura por URL pré-assinada acontecem no navegador, então o bucket precisa de CORS além da assinatura. A regra fica no bucket `siao-media` e cobre a origem pública do app.

```json
{
  "CORSRules": [
    {
      "AllowedOrigins": ["https://siao.vira.ia.br"],
      "AllowedMethods": ["PUT", "GET", "HEAD"],
      "AllowedHeaders": ["Content-Type", "Content-MD5", "Cache-Control", "Range"],
      "ExposeHeaders": ["ETag", "Content-Range", "Accept-Ranges"],
      "MaxAgeSeconds": 3600
    }
  ]
}
```

- A origem é `https://siao.vira.ia.br`, a mesma de `PUBLIC_ORIGIN` e `CORS_ORIGIN`; se o domínio mudar, atualizar a regra no mesmo deploy.
- Não usar `*` em produção. Para desenvolvimento local, cadastrar a origem exata do Flutter Web, nunca liberar todas.
- `PUT` atende o upload pré-assinado; `GET` e `HEAD` atendem imagem, avatar, logo e vídeo. `Range` permite busca no vídeo; `ETag`, `Content-Range` e `Accept-Ranges` deixam o navegador validar e retomar.
- `Content-Type` precisa entrar nos headers assinados e no CORS. Se o cliente enviar `Content-MD5`, ele também entra.
- O app Android não usa CORS. A regra existe para o Flutter Web.
- Testar com preflight `OPTIONS` da origem do app e com um `PUT` e um `GET` reais; a URL assinada não dispensa a regra de CORS.
- A regra é aplicada com `PutBucketCors` na API S3 do R2 ou pelo painel; o bucket continua privado.

## 8. Serviço systemd

`/etc/systemd/system/siao.service`:

```ini
[Unit]
Description=Siao API
After=network-online.target mongod.service
Wants=network-online.target mongod.service

[Service]
Type=simple
User=siao
Group=siao
WorkingDirectory=/opt/siao/current/server
EnvironmentFile=/etc/siao/siao.env
ExecStart=/usr/local/bin/bun run start
Restart=on-failure
RestartSec=3
TimeoutStopSec=20
KillSignal=SIGTERM
NoNewPrivileges=true
PrivateTmp=true
ProtectSystem=strict
ProtectHome=true
ReadWritePaths=/opt/siao/shared/tmp /opt/siao/shared/quarantine
LimitNOFILE=65535

[Install]
WantedBy=multi-user.target
```

`ReadWritePaths` libera `/opt/siao/shared/tmp` e `/opt/siao/shared/quarantine` para escrita persistente. Com `ProtectSystem=strict`, o restante do filesystem fica somente leitura, exceto o `/tmp` privado do serviço. As duas pastas precisam existir antes do restart; o `siao-deploy` as cria com `siao:siao` e `0750`.

A release mantém o layout do repositório, com o pacote da API em `server/`. Por isso o `WorkingDirectory` aponta para `/opt/siao/current/server`. O helper roda os índices na release nova, antes de trocar o symlink, com `bun run --cwd /opt/siao/releases/<data>-<sha>/server db:indexes`.

O `ExecStart` exato depende do `package.json` da API. O contrato é: escutar em `127.0.0.1:3000`, responder `/health` e encerrar de forma limpa no `SIGTERM`, drenando as conexões WS.

O `siao.service` atual roda em modo bootstrap e responde:

```json
{"status":"ok","app":"siao","mode":"bootstrap"}
```

O primeiro deploy real substitui o código da release, não a unit.

Health check opcional no systemd:

```ini
ExecStartPost=/usr/bin/curl -fsS http://127.0.0.1:3000/health
```

Se `curl` não estiver disponível, usar `wget -qO-` ou deixar o monitor externo cuidar disso.

## 9. Ingress com Cloudflare Tunnel

O CT 135 não tem Caddy instalado. O caminho público é:

```text
Internet -> Cloudflare (TLS) -> Worker siao-proxy (siao.vira.ia.br/*)
         -> siao-origin.fer.tec.br -> túnel siao -> cloudflared-siao
         -> 127.0.0.1:3000 (Bun)
```

O `cloudflared-siao` roda como serviço systemd no CT, usa o token em `/etc/cloudflared/tunnel.token` (`root:root`, `600`) e não abre porta de entrada. A conexão é de saída para a Cloudflare. O TLS é terminado na borda; o trecho até o CT é o túnel criptografado.

O ingress do túnel é gerenciado no painel ou pela API da Cloudflare e aponta dois hostnames para `http://127.0.0.1:3000`: `siao-origin.fer.tec.br`, que é o alvo do Worker, e `siao.vira.ia.br`, o nome público. O `siao-proxy` é quem atende o público; o hostname de origem não deve ser divulgado. O CNAME direto não é usado porque a rota wildcard `*.vira.ia.br/*` do Worker `vira` captura o subdomínio.

O hostname de origem `siao-origin.fer.tec.br` fica protegido por Cloudflare Access com service token; o Worker `siao-proxy` é o cliente autorizado. O workflow e o deploy validam `/health` em `127.0.0.1:3000` dentro do CT, não pela origem.

Referência de configuração local, se o túnel for migrado de token para arquivo:

```yaml
tunnel: siao
credentials-file: /etc/cloudflared/<tunnel-id>.json
ingress:
  - hostname: siao-origin.fer.tec.br
    service: http://127.0.0.1:3000
  - hostname: siao.vira.ia.br
    service: http://127.0.0.1:3000
  - service: http_status:404
```

O token e as credenciais ficam no gerenciador de segredos e em arquivo `600`; nunca no repositório, no chat ou no histórico do shell.

### 9.1 Caddy interno (opcional)

Se o app e o site forem servidos por um processo separado, o Caddy fica em `127.0.0.1:8080`, sem TLS próprio, e o ingress do túnel aponta para ele:

```yaml
ingress:
  - hostname: siao-origin.fer.tec.br
    service: http://127.0.0.1:8080
  - hostname: siao.vira.ia.br
    service: http://127.0.0.1:8080
  - service: http_status:404
```

`/etc/caddy/Caddyfile`:

```caddyfile
{
  auto_https off
}

http://127.0.0.1:8080 {
  encode zstd gzip

  request_body {
    max_size 110MB
  }

  @api path /api/* /health /health/*
  handle @api {
    reverse_proxy 127.0.0.1:3000
  }

  @ws path /ws
  handle @ws {
    reverse_proxy 127.0.0.1:3000
  }

  handle {
    root * /opt/siao/shared/public/site
    try_files {path} /index.html
    file_server
  }
}
```

Pontos de atenção:

- O Caddy faz upgrade de WebSocket sem configuração extra. Não configurar timeout curto de idle para `/ws`; o heartbeat do protocolo precisa caber no idle timeout da Cloudflare.
- O upload de mídia não passa pelo Caddy nem pelo túnel: o cliente envia direto ao R2 com URL pré-assinada. `max_size` cobre apenas requests da API.
- O bloco `request_body` exige uma versão recente do Caddy. Se a versão instalada não tiver o diretivo, validar o tamanho na API e registrar a diferença.
- A aplicação Flutter fica em `/`, e o snapshot SEO da landing fica em `/seo`. O roteamento por `User-Agent` do Worker antigo precisa ser reproduzido no proxy ou em um pequeno handler. O acesso direto a `/seo` deve continuar bloqueado.
- `/termos` e `/privacidade` redirecionam para `/#/termos` e `/#/privacidade`, como hoje.
- Cabeçalhos de segurança e CSP entram no Caddy ou em um `_headers` equivalente. A política atual está em `frontend/app/tool/site_headers.txt` e no `finalize.dart` da landing.
- O Caddy não usa Let's Encrypt e não abre 80/443. O certificado público é da Cloudflare.

## 10. DNS, TLS e publicação

O domínio público `siao.vira.ia.br` está publicado. O caminho atual:

1. A zona `vira.ia.br` tem a rota wildcard `*.vira.ia.br/*` do Worker `vira`, que respondia 404 para `siao`. Por isso o subdomínio não é ligado por CNAME direto ao túnel.
2. A rota específica `siao.vira.ia.br/*` do Worker `siao-proxy` encaminha para o hostname de origem `siao-origin.fer.tec.br`.
3. `siao-origin.fer.tec.br` é um CNAME proxied para o túnel `siao`; o `cloudflared-siao` no CT 135 entrega em `http://127.0.0.1:3000` (ou `127.0.0.1:8080`, com Caddy).
4. Testar `https://siao.vira.ia.br/health` e o upgrade WSS com `wscat` ou ferramenta equivalente. A validação da origem no CT 135 e do WSS está em andamento.
5. Não chamar `siao-origin.fer.tec.br` diretamente: a origem exige o service token do Access. O teste do workflow é `curl -fsS http://127.0.0.1:3000/health` dentro do CT.

Não criar registro `A` ou `AAAA` para o CT e não abrir 80/443. O TLS público é da Cloudflare; o CT só recebe HTTP em loopback.

O domínio público é `siao.vira.ia.br`. Se o nome mudar, atualizar `PUBLIC_ORIGIN`, `CORS_ORIGIN`, a rota do Worker, o ingress do túnel e o app Flutter. O endpoint do R2 não muda com o domínio.

## 11. Espelho, runner e pipeline

O código e os PRs continuam no GitHub. O Gitea do CT 134 mantém um espelho de pull do repositório `ferforastieri/siao`, branch `main`, com intervalo de 1 min. O sync foi testado. O Gitea não recebe PR, não faz merge e não é a fonte da verdade: ele só dispara o deploy.

O `act_runner` v0.2.13 está registrado no CT 135 como `siao-ct135`, com label `siao:host` (label `siao`, modo host), online. O workflow roda como o usuário `siao` e usa `sudo` apenas no helper.

Workflow `.gitea/workflows/deploy.yml` na `main` (o arquivo é a fonte da verdade; o bloco abaixo é a cópia de referência):

```yaml
# Deploy da API no CT 135. O Gitea espelha a main do GitHub e o act_runner
# roda no proprio CT; o checkout persistente fica em /opt/siao/app e o helper
# cria a release a partir dele. Nenhum segredo e usado no workflow.
name: deploy

on:
  push:
    branches: [main]
  workflow_dispatch:

jobs:
  deploy:
    runs-on: siao
    steps:
      - name: Update checkout
        working-directory: /opt/siao/app
        run: |
          set -eu
          git fetch --prune origin
          git reset --hard origin/main
          git log -1 --format='deploying %H %s'

      - name: Install dependencies
        working-directory: /opt/siao/app/server
        run: |
          set -eu
          bun --version
          bun install --frozen-lockfile

      - name: Test
        working-directory: /opt/siao/app/server
        run: |
          set -eu
          bun test

      - name: Typecheck
        working-directory: /opt/siao/app/server
        run: |
          set -eu
          bun run typecheck

      - name: Deploy release
        run: sudo /usr/local/sbin/siao-deploy

      - name: Check health
        run: |
          set -eu
          curl -fsS http://127.0.0.1:3000/health
```

Ordem real do deploy:

```text
merge na main no GitHub
  -> espelho do Gitea sincroniza (cerca de 1 min)
  -> workflow .gitea/workflows/deploy.yml no runner siao
  -> checkout em /opt/siao/app (git fetch + reset --hard origin/main)
  -> bun install --frozen-lockfile em server/
  -> bun test em server/
  -> bun run typecheck em server/
  -> sudo /usr/local/sbin/siao-deploy
  -> release em /opt/siao/releases/<data>-<sha>
  -> bun run --cwd /opt/siao/releases/<data>-<sha>/server db:indexes
  -> troca do symlink current
  -> systemctl restart siao.service
  -> curl http://127.0.0.1:3000/health
  -> rollback automático se o /health falhar
```

Contrato do `siao-deploy`:

- É o único comando com `sudo` permitido para o usuário `siao`.
- Cria a release com data e SHA, copia os artefatos e roda `bun run --cwd /opt/siao/releases/<data>-<sha>/server db:indexes`.
- Garante `/opt/siao/shared/tmp` e `/opt/siao/shared/quarantine` com dono `siao:siao` e permissão `0750` antes do restart.
- Troca o symlink `current`, reinicia `siao.service` e valida `GET /health`.
- Se o health falhar, volta para a release anterior e reinicia o serviço.
- Guarda as 3 últimas releases.
- Não recebe senha do MongoDB. O `siao.env` é lido pelo systemd, não pelo runner.

Regras:

- Não fazer deploy manual. O caminho é o workflow.
- Um deploy por vez. O helper usa um lock.
- Nenhum segredo no repositório, no workflow ou em variável de build do Flutter.
- O workflow atual cobre a API e só chama o helper depois de `bun install --frozen-lockfile`, `bun test` e `bun run typecheck` verdes em `server/`. O build do app Flutter e do site Jaspr entra quando os estáticos forem integrados ao repositório; não faz parte deste contrato inicial.
- Se o espelho do Gitea atrasar ou falhar, o deploy não começa. Isso é operação do Sérgio, não um motivo para rodar o helper à mão.

## 12. Release e rollback

Estrutura:

```text
/opt/siao/releases/20261212-abc1234/
/opt/siao/releases/20261211-def5678/
/opt/siao/current -> 20261212-abc1234
```

O helper faz a troca atômica e o restart. Os comandos abaixo são referência do que ele executa, não um convite ao deploy manual:

```bash
ln -sfn /opt/siao/releases/<novo> /opt/siao/current.new
mv -Tf /opt/siao/current.new /opt/siao/current
sudo systemctl restart siao.service
curl -fsS http://127.0.0.1:3000/health
```

Rollback:

```bash
ln -sfn /opt/siao/releases/<anterior> /opt/siao/current.new
mv -Tf /opt/siao/current.new /opt/siao/current
sudo systemctl restart siao.service
curl -fsS http://127.0.0.1:3000/health
```

Regras de rollback:

- Manter as 3 últimas releases.
- A release anterior precisa ter os mesmos índices ou índices compatíveis. Índice aditivo não quebra código antigo.
- Se houve migração de dados, o rollback de código não basta: restaurar o CT pelo `vzdump` anterior e avisar o Fernando.
- O rollback de deploy é diferente do rollback de dados. O primeiro é rápido; o segundo é uma restauração do CT e pode perder dados entre o backup e a falha.
- O rollback automático cobre falha de `/health`. Falha de banco ou de migração exige decisão humana.

## 13. Backup e restauração

### 13.1 vzdump do CT 135

O único backup do CT é o `vzdump` do host. Não há dump lógico do MongoDB nem snapshot local de mídia.

O host do Proxmox usa o job global `all 1`:

- Horário: diário às 04:30 America/Sao_Paulo.
- Modo: snapshot; o CT continua rodando durante o backup.
- Compressão: zstd.
- Destino: `backup-internal`, em `/mnt/storage/Backups/proxmox`.
- Retenção: 3 diários + 2 semanais + 1 mensal.

O destino fica em `/dev/sda1` (931,5 GB), disco físico separado do `nvme0n1` (465,8 GB) onde ficam os CTs. Hoje há 372 GB livres, compartilhados com outros guests do host; esse espaço não é exclusivo do Sião.

O job cobre o rootfs inteiro do CT 135, incluindo `/var/lib/mongodb`, `/opt/siao/shared/tmp` e `/opt/siao/shared/quarantine`. Não há bind mount. A mídia final fica no R2 e não entra no `vzdump`.

O MongoDB é capturado em modo snapshot, com o `mongod` rodando. A cópia é crash-consistent, como um desligamento abrupto, não um dump lógico. A restauração precisa validar os dados e rodar `bun run --cwd /opt/siao/current/server db:indexes`.

Último backup do CT 135: manual de 12/12 às 14:27, 882 MB, `zstd -t` OK. O primeiro depois da mudança para o R2 ainda não foi medido.

Restauração completa ainda não foi testada; só a integridade do arquivo. A estimativa é de RTO de cerca de 20 s para 882 MB, o último `vzdump` real, crescendo com o volume do MongoDB, dos temporários e da mídia em quarentena no CT.

Limitação: não há cópia fora do servidor. Se o host for perdido, os dois discos podem ir junto. O R2 guarda a mídia, mas não o MongoDB nem o CT.

| Camada | Horário (America/Sao_Paulo) | O que protege | Limite |
| --- | --- | --- | --- |
| `vzdump` do host | 04:30 | perda do CT ou do disco `nvme0n1`, restauração do rootfs; MongoDB crash-consistent | mesmo host; não cobre perda do host |
| Cloudflare R2 | contínuo | mídia final fora do CT | não é backup do MongoDB nem do CT; depende da Cloudflare |
| Cópia externa do `vzdump` | não existe | perda do host | pendente |

O que falta: testar a restauração completa do CT 135 e definir uma cópia do `vzdump` fora do servidor.

### 13.2 Restauração

1. Selecionar o backup `all 1` do CT 135 no Proxmox.
2. Restaurar o rootfs do CT.
3. Subir o `siao.service` e validar `/health`.
4. Rodar `bun run --cwd /opt/siao/current/server db:indexes`.
5. Validar o MongoDB com uma leitura e uma escrita.
6. Testar login, upload e download de mídia pelo R2.

A restauração do CT inteiro ainda não foi testada. A mídia final não é restaurada pelo `vzdump`: ela continua no bucket R2, fora do CT. Se o bucket for perdido ou precisar de restauração, o procedimento depende da Cloudflare e ainda não foi documentado.

## 14. Firewall e segurança do servidor

```bash
sudo ufw default deny incoming
sudo ufw default allow outgoing
sudo ufw allow 22/tcp
sudo ufw enable
sudo ufw status verbose
```

- SSH só por chave, restrito à rede administrativa quando possível. Desabilitar login de root e senha.
- `fail2ban` para SSH.
- Não abrir 80/443. O ingresso é o túnel de saída do `cloudflared`.
- MongoDB só em `127.0.0.1`.
- Bun só em `127.0.0.1:3000`.
- O acesso ao R2 é de saída por HTTPS; nenhuma porta de entrada é aberta para a mídia.
- Caddy, se existir, só em `127.0.0.1:8080`.
- Conferir com `ss -ltnp`: nenhuma porta de aplicação em `0.0.0.0`.
- `unattended-upgrades` para patches de segurança.
- Logs e backups fora do alcance público.
- Nenhum segredo em script de deploy, workflow ou variável de build do Flutter.
- O app Flutter recebe apenas URLs públicas e chaves públicas do Firebase e VAPID.

## 15. Health check e monitoramento

- `GET /health`: processo vivo. O bootstrap atual responde `200` com `mode: "bootstrap"`; o deploy valida este endpoint.
- `GET /health/ready`: quando a API real entrar, verifica Mongo e conectividade com o R2. Usado pelo monitor externo.
- Monitor externo a cada 1 a 5 minutos, com alerta para o Fernando.
- `systemd` reinicia em falha. `OnFailure` pode disparar um aviso.
- Logs no `journald`: `journalctl -u siao.service -f`.
- Alertas mínimos: API fora, `ready` falhando, disco acima de 80%, backup atrasado.

## 16. Checklist de cutover

Estado em 12/12/2026. Itens marcados foram informados pelo Sérgio ou entregues no repositório; não foram verificados em produção.

- [x] CT 135 criado em `192.168.15.39`, 2 vCPU, 2 GB, 40 GB, Ubuntu 24.04.5, sem portas públicas.
- [x] MongoDB 8.0.40 local, replica set, autenticação e usuário `siao` com `readWrite`.
- [x] Bun 1.4.5 e `siao.service` em `127.0.0.1:3000`, com `/health` de bootstrap `200`.
- [x] `act_runner` v0.2.13 online, nome `siao-ct135`, label `siao:host`.
- [x] Espelho do Gitea a cada 1 min, sync testado.
- [x] `vzdump` do host: job global `all 1`, 04:30 America/Sao_Paulo, snapshot, zstd, `backup-internal`, retenção 3 diários + 2 semanais + 1 mensal.
- [ ] Teste de restauração completa do CT 135.
- [ ] Cópia externa do `vzdump`.
- [x] Credenciais R2 no `siao.env` e token `siao-media-rw` testado (list/PUT/GET/DELETE).
- [ ] CORS do bucket `siao-media` e URLs pré-assinadas de upload/download validadas.
- [x] Workflow `.gitea/workflows/deploy.yml` versionado no repositório.
- [ ] Primeiro disparo do workflow na `main` e `/health` real do backend validados no CT.
- [x] Túnel `siao` criado; `cloudflared-siao` ativo e token em `/etc/cloudflared/tunnel.token` com `600`.
- [x] CNAME proxied de `siao-origin.fer.tec.br` para o túnel `siao`; domínio `siao.vira.ia.br` publicado pelo Worker `siao-proxy`.
- [ ] Validação da origem no CT 135: `/health` público responde `200` com `mode: "bootstrap"`, mas a origem ainda não foi confirmada.
- [ ] WSS público validado pelo domínio.
- [ ] `siao.env` com todos os segredos, permissão `600`.
- [ ] Índices criados.
- [ ] Primeiro deploy pelo workflow, sem deploy manual.
- [ ] `GET /health` verde depois do deploy.
- [ ] Login, WS, chat, lista, foto e notificação testados.
- [ ] App web rebuildado com `API_BASE_URL` e `SOCKET_URL` novos.
- [ ] APK Android rebuildado e publicado.
- [ ] MongoDB validado depois da restauração do CT.
- [ ] Monitor externo ativo.
- [ ] Rollback ensaiado com uma release anterior.
- [ ] Aviso ao Fernando com janela e risco.

## 17. O que não foi verificado

- Não acessei o CT 135. Os valores de IP, versões, serviço, runner, espelho e backup vêm do levantamento do Sérgio.
- O primeiro deploy real não foi executado.
- O workflow `.gitea/workflows/deploy.yml` está versionado e foi validado por sintaxe e pelos mesmos comandos rodados localmente, mas nunca foi disparado no runner; o primeiro deploy real e o `/health` do backend no CT 135 continuam pendentes.
- O domínio `siao.vira.ia.br` está publicado pelo Worker `siao-proxy` até `siao-origin.fer.tec.br`. O `/health` público respondeu `200` com `mode: "bootstrap"` em 12/12 às 18:54, mas não confirmei que a resposta vem do processo do CT 135; o WSS público não foi validado.
- Não inspecionei o código do Worker `siao-proxy` nem o ingress gerenciado no painel da Cloudflare.
- O `vzdump` foi informado pelo Sérgio: último backup manual do CT 135 em 12/12 às 14:27, 882 MB, `zstd -t` OK. O primeiro depois da mudança para o R2 ainda não foi medido.
- A restauração completa do CT 135 não foi testada; só a integridade do arquivo foi validada.
- Não existe cópia externa do `vzdump`. Se o host for perdido, os dois discos podem ir junto.
- O espaço do `backup-internal` é compartilhado com outros guests; o consumo do CT 135 não foi medido.
- A integração com o R2 ainda não está implementada; o token foi testado (list/PUT/GET/DELETE) e as credenciais estão no `siao.env`, mas as URLs pré-assinadas do backend não foram validadas.
- O Caddy interno não está instalado; o caminho opcional com estáticos não foi validado.
- O limite de upload do R2 para vídeos de 100 MB não foi validado.
- O tempo de build e o consumo de RAM com o runner no CT não foram medidos.
- O tamanho do MongoDB e dos temporários no disco do CT não foi medido.
- As credenciais de Firebase, Stripe e VAPID não foram configuradas.
- O app Flutter ainda não foi adaptado ao novo protocolo WS.
- Nenhum comando deste documento foi executado em produção por mim.

## 18. Decisões que dependem do Fernando

- Definir a janela de cutover e a comunicação com a família.
- Definir a retenção de estatísticas de jogos.
- Definir uma cópia externa do `vzdump` e testar a restauração completa do CT 135.
- Confirmar custo, limites e retenção do bucket R2 `siao-media`.
- Definir o monitor externo, pago ou Uptime Kuma no próprio servidor.
