# Deploy do Sião no CT 135

Runbook da stack nova no CT 135 do servidor do Fernando. A infraestrutura foi preparada pelo Sérgio em 12/12/2026; o primeiro deploy real ainda não foi executado. O desenho está fechado e este documento separa o que já existe do que ainda depende de terceiros.

- Status: infraestrutura preparada, primeiro deploy pendente.
- Alvo: CT 135 com Bun 1.4.5, Elysia e MongoDB 8.0.40 local, atrás de um Cloudflare Tunnel dedicado.
- Fora de escopo: deploy manual, migração de dados e criação do workflow nesta entrega de documentação.

Referência das decisões: [issue #7](https://github.com/ferforastieri/siao/issues/7).

## 1. Topologia

```mermaid
flowchart TB
  Internet["Internet"] -->|"HTTPS e WSS"| Edge["Cloudflare<br/>TLS na borda"]
  Edge -->|"túnel siao"| Tunnel["cloudflared 2026.12.0<br/>CT 135"]
  Tunnel -->|"HTTP 127.0.0.1:3000"| Bun["siao.service<br/>Bun 1.4.5"]
  Tunnel -.->|"se Caddy existir"| Caddy["Caddy interno<br/>127.0.0.1:8080"]
  Caddy -.->|"/api, /ws e estáticos"| Bun
  Bun --> Mongo[("MongoDB 8.0.40<br/>127.0.0.1:27017")]
  Bun --> Media[("Mídia em /srv/siao/media")]
  Bun --> Providers["FCM, Web Push e Stripe"]
  Gitea["Gitea CT 134<br/>espelho a cada 1 min"] -->|"push espelhado"| Runner["act_runner siao-ct135<br/>label siao:host"]
  Runner -->|"sudo siao-deploy"| Releases["/opt/siao/releases<br/>3 releases"]
  Releases --> Bun
  Backup["Backups locais<br/>Mongo 03:30 e mídia 03:40"] --> Mongo
  Backup --> Media
  Backup -->|"rootfs incluído"| Vzdump["vzdump do host<br/>04:30, disco separado"]
  Vzdump -.->|"falta cópia externa"| Offsite["fora do servidor"]
```

O tráfego público entra pela Cloudflare e chega ao CT 135 pelo túnel `siao`. O CT não abre 80/443: o `cloudflared` faz uma conexão de saída e entrega em `127.0.0.1:3000`. O TLS termina na borda da Cloudflare; o CT só fala HTTP em loopback.

O desenho atual não tem Caddy instalado. Se os estáticos forem separados da API, um Caddy interno em `127.0.0.1:8080` serve o app e o site e repassa `/api` e `/ws` ao Bun. Caddy, Bun e MongoDB nunca escutam em endereço público.

## 2. Decidido e pendente

### 2.1 Decidido

| Item | Valor atual |
| --- | --- |
| CT | 135, `192.168.15.39`, Ubuntu 24.04.5, 2 vCPU, 2 GB de RAM, 40 GB, unprivileged, onboot |
| MongoDB | 8.0.40 local, `127.0.0.1:27017`, autenticação ligada, banco `siao`, usuário de app `siao` com `readWrite` |
| Runtime | Bun 1.4.5, serviço systemd `siao.service` em `127.0.0.1:3000` |
| Ingress | `cloudflared` 2026.12.0, túnel dedicado `siao`, sem portas públicas; CNAME previsto `siao.fer.tec.br` |
| Caddy | não instalado; se entrar, fica interno em `127.0.0.1:8080` e sem TLS próprio |
| Runner | `act_runner` v0.2.13, nome `siao-ct135`, label `siao:host` (label `siao` em modo host), online |
| Workflow | `.gitea/workflows/deploy.yml` com `runs-on: siao`, checkout em `/opt/siao/app`, `bun install`/`bun test`, `sudo siao-deploy` e validação de `/health` |
| Gitea | CT 134 espelha o GitHub a cada 1 min; o sync foi testado e o Gitea só dispara o deploy |
| Releases | `/opt/siao/releases/<data>-<sha>`, symlink `current`, 3 releases guardadas e rollback automático |
| Mídia | `/srv/siao/media`, fora de `/opt/siao/releases`; `MEDIA_ROOT` aponta para lá |
| Backup do Mongo | diário às 03:30, `/var/backups/siao/siao-AAAAMMDD-HHMMSS.gz`, script `siao-backup`, units `siao-backup.service` e `.timer`, retenção de 14 dias |
| Backup de mídia | diário às 03:40, snapshots por hardlink em `/var/backups/siao/media/<data>-<hora>-<ns>`, script `siao-media-backup`, unit `siao-media-backup.timer`, retenção de 14 dias |
| vzdump do host | job global `all 1`, diário às 04:30 America/Sao_Paulo, modo snapshot, zstd, destino `backup-internal`, retenção 3 diários + 2 semanais + 1 mensal |

### 2.2 Pendente

| Item | Depende de | Impacto |
| --- | --- | --- |
| Autorização da zona `fer.tec.br` e do túnel `siao` | Fernando | Bloqueia URL pública, TLS e WSS |
| Token e credenciais do túnel | Fernando e Sérgio | Bloqueia o `cloudflared` de produção |
| Confirmação do domínio `siao.fer.tec.br` | Fernando | Bloqueia cookie, CORS, links e app Android |
| Credenciais do MongoDB no `siao.env` | Sérgio | Bloqueia `/health/ready` e persistência |
| Firebase, Stripe e VAPID | Fernando | Push e billing ficam desligados |
| Teste de restauração completa do CT 135 | Sérgio | Valida o RTO e o procedimento |
| Cópia externa ao servidor | Sérgio e Fernando | Protege contra perda do host |
| Monitor externo | Sérgio | Bloqueia alerta de queda |
| Retenção de estatísticas de jogos | Fernando | Define o TTL de `gameCompletions` |
| Limite de upload do plano Cloudflare | Fernando e Sérgio | Pode limitar o vídeo de 100 MB |

O que já está decidido não volta para esta lista. A ausência de um item aqui significa que ele já tem dono e valor acordado.

## 3. Especificação do CT 135

| Recurso | Valor |
| --- | --- |
| Identificador | CT 135 `siao` |
| Host/IP | `192.168.15.39`, rede interna do Proxmox |
| Sistema | Ubuntu 24.04.5 LTS, 64 bits, unprivileged, onboot |
| CPU | 2 vCPU |
| RAM | 2 GB |
| Disco | 40 GB SSD para sistema, MongoDB, releases e mídia |
| Swap | 1 GB |
| Rede | sem portas públicas; saída para Cloudflare, GitHub, FCM e Stripe |
| Acesso | SSH por chave na rede interna, sem senha |
| Fuso | UTC no servidor; o app exibe no fuso da família |

A mídia fica em `/srv/siao/media`, fora de `/opt/siao/releases`, no mesmo disco de 40 GB do CT. O espaço livre e o crescimento da mídia entram no monitoramento desde o primeiro dia. Se o volume crescer, um volume separado ou storage S3-compatible entra sem mudar o desenho da API.

O dimensionamento anterior de 4 GB de RAM foi substituído por 2 GB, conforme o CT 135 real. O disco de 40 GB foi confirmado pelo Sérgio. A margem de RAM é curta e precisa de medição após o primeiro deploy.

## 4. Usuários e diretórios

Usuários:

- `siao`: dono da aplicação, da mídia e do checkout; também executa o `act_runner`.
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
/srv/siao/
  media/
    tenants/
    quarantine/
/var/backups/siao/
  siao-20261212-033000.gz
  media/
    20261212-034000-123456789/
/etc/siao/
  siao.env
  firebase-service-account.json
/etc/cloudflared/
  config.yml
  <tunnel-id>.json
/usr/local/sbin/
  siao-deploy
  siao-backup
  siao-media-backup
```

`/opt/siao/shared` é persistente entre releases. `/srv/siao/media` é a raiz da mídia, fora das releases, e entra no backup diário do CT. `current` é um symlink atômico para a release ativa. O checkout em `/opt/siao/app` é atualizado pelo workflow com `git fetch` e `git reset --hard origin/main`; ele não é a release ativa.

Permissões:

- `/etc/siao/siao.env`: `root:root`, `600`.
- `/etc/siao/firebase-service-account.json`: `root:siao`, `640`.
- `/etc/cloudflared`: `root:root`, `700`; `config.yml` e credenciais `600`.
- `/srv/siao`: `root:siao`, `750`.
- `/srv/siao/media`: `siao:siao`, `750`.
- `/var/backups/siao`: `root:root`, `700`.
- `/var/backups/siao/media`: `root:root`, `700`; o usuário `siao` não pode apagar os snapshots.
- `/opt/siao/releases`: `siao:siao`, `755`; o serviço só lê.
- `/usr/local/sbin/siao-deploy`, `/usr/local/sbin/siao-backup` e `/usr/local/sbin/siao-media-backup`: `root:root`, `0755`.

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

O deploy é o dono dos índices. O helper `siao-deploy` roda `bun run db:indexes` antes de trocar o symlink e reiniciar o `siao.service`; se o comando falhar, o deploy falha e não publica a release. Nenhum índice destrutivo entra no deploy. O boot da API não cria índice.

## 7. Variáveis de ambiente

`/etc/siao/siao.env`:

```dotenv
APP_ENV=production
HOST=127.0.0.1
PORT=3000
PUBLIC_ORIGIN=https://<dominio>
CORS_ORIGIN=https://<dominio>
MONGODB_URI=mongodb://siao:<senha>@127.0.0.1:27017/siao?authSource=siao&replicaSet=rs0
JWT_SECRET=<segredo-gerado-no-servidor>
COOKIE_SECURE=true
COOKIE_SAME_SITE=lax
MEDIA_ROOT=/srv/siao/media
MEDIA_BASE_URL=https://<dominio>/api/media
MEDIA_SIGNING_SECRET=<segredo-gerado-no-servidor>
FIREBASE_SERVICE_ACCOUNT_FILE=/etc/siao/firebase-service-account.json
STRIPE_SECRET_KEY=<chave-do-stripe>
STRIPE_WEBHOOK_SECRET=<segredo-do-webhook>
VAPID_PUBLIC_KEY=<chave-publica>
VAPID_PRIVATE_KEY=<chave-privada>
VAPID_SUBJECT=mailto:<email-de-contato>
RATE_LIMIT_ACTIONS_PER_MINUTE=60
RATE_LIMIT_LOGIN_PER_MINUTE=10
```

Regras:

- O arquivo é `root:root` e `600`. O systemd lê como root antes de baixar para o usuário `siao`.
- O segredo do JWT e o segredo de mídia são diferentes.
- `MONGODB_URI` não aparece em log, em `ps` ou em script versionado.
- O Stripe, o Firebase e o VAPID podem ficar vazios no primeiro boot; as funções correspondentes respondem `SERVICE_UNAVAILABLE` até configurar.
- Quando o domínio final for confirmado, `PUBLIC_ORIGIN`, `CORS_ORIGIN` e `MEDIA_BASE_URL` são atualizados no mesmo deploy.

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
WorkingDirectory=/opt/siao/current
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
ReadWritePaths=/srv/siao/media /opt/siao/shared/tmp
LimitNOFILE=65535

[Install]
WantedBy=multi-user.target
```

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

O CT 135 não tem Caddy instalado. O caminho atual é:

```text
Internet -> Cloudflare (TLS) -> túnel siao -> cloudflared -> 127.0.0.1:3000 (Bun)
```

O `cloudflared` roda como serviço no CT e não abre porta de entrada. A conexão é de saída para a Cloudflare. O TLS é terminado na borda; o trecho até o CT é o túnel criptografado.

Configuração de referência em `/etc/cloudflared/config.yml`:

```yaml
tunnel: siao
credentials-file: /etc/cloudflared/<tunnel-id>.json
ingress:
  - hostname: siao.fer.tec.br
    service: http://127.0.0.1:3000
  - service: http_status:404
```

O hostname `siao.fer.tec.br` é o previsto e depende da autorização da zona `fer.tec.br` pelo Fernando. O token e as credenciais do túnel ficam no gerenciador de segredos e em arquivo `600`; nunca no repositório, no chat ou no histórico do shell.

### 9.1 Caddy interno (opcional)

Se o app e o site forem servidos por um processo separado, o Caddy fica em `127.0.0.1:8080`, sem TLS próprio, e o ingress do túnel aponta para ele:

```yaml
ingress:
  - hostname: siao.fer.tec.br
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
- `max_size` precisa cobrir o maior vídeo permitido, com folga. O limite de upload do plano Cloudflare também precisa ser confirmado; o vídeo de 100 MB pode esbarrar nesse limite.
- O bloco `request_body` exige uma versão recente do Caddy. Se a versão instalada não tiver o diretivo, validar o tamanho na API e registrar a diferença.
- A aplicação Flutter fica em `/`, e o snapshot SEO da landing fica em `/seo`. O roteamento por `User-Agent` do Worker antigo precisa ser reproduzido no proxy ou em um pequeno handler. O acesso direto a `/seo` deve continuar bloqueado.
- `/termos` e `/privacidade` redirecionam para `/#/termos` e `/#/privacidade`, como hoje.
- Cabeçalhos de segurança e CSP entram no Caddy ou em um `_headers` equivalente. A política atual está em `frontend/app/tool/site_headers.txt` e no `finalize.dart` da landing.
- O Caddy não usa Let's Encrypt e não abre 80/443. O certificado público é da Cloudflare.

## 10. DNS e TLS

1. O Fernando autoriza a zona `fer.tec.br` e o túnel `siao`.
2. O túnel é criado e as credenciais são guardadas no Vault e em `/etc/cloudflared`.
3. O CNAME `siao.fer.tec.br` aponta para `<tunnel-id>.cfargotunnel.com`, criado por `cloudflared tunnel route dns siao siao.fer.tec.br` ou pelo painel da Cloudflare.
4. O ingress aponta para `http://127.0.0.1:3000` (ou `http://127.0.0.1:8080`, com Caddy).
5. Testar `https://siao.fer.tec.br/health` e o upgrade WS com `wscat` ou ferramenta equivalente.

Não criar registro `A` ou `AAAA` para o CT e não abrir 80/443. O TLS público é da Cloudflare; o CT só recebe HTTP em loopback.

O domínio `siao.fer.tec.br` ainda depende da autorização da zona e da confirmação do Fernando. Se o nome mudar, atualizar `PUBLIC_ORIGIN`, `CORS_ORIGIN`, `MEDIA_BASE_URL`, o app Flutter e o CNAME.

## 11. Espelho, runner e pipeline

O código e os PRs continuam no GitHub. O Gitea do CT 134 mantém um espelho de pull do repositório `ferforastieri/siao`, branch `main`, com intervalo de 1 min. O sync foi testado. O Gitea não recebe PR, não faz merge e não é a fonte da verdade: ele só dispara o deploy.

O `act_runner` v0.2.13 está registrado no CT 135 como `siao-ct135`, com label `siao:host` (label `siao`, modo host), online. O workflow roda como o usuário `siao` e usa `sudo` apenas no helper.

Workflow `.gitea/workflows/deploy.yml` na `main`:

```yaml
name: deploy
on:
  push:
    branches: [main]
  workflow_dispatch:

jobs:
  deploy:
    runs-on: siao
    steps:
      - name: Checkout
        run: |
          cd /opt/siao/app
          git fetch origin main
          git reset --hard origin/main

      - name: Install
        working-directory: /opt/siao/app
        run: bun install --frozen-lockfile

      - name: Test
        working-directory: /opt/siao/app
        run: bun test

      - name: Deploy
        run: sudo /usr/local/sbin/siao-deploy

      - name: Health
        run: curl -fsS http://127.0.0.1:3000/health
```

Ordem real do deploy:

```text
merge na main no GitHub
  -> espelho do Gitea sincroniza (cerca de 1 min)
  -> workflow .gitea/workflows/deploy.yml no runner siao
  -> checkout em /opt/siao/app (git fetch + reset --hard origin/main)
  -> bun install --frozen-lockfile
  -> bun test
  -> sudo /usr/local/sbin/siao-deploy
  -> release em /opt/siao/releases/<data>-<sha>
  -> bun run db:indexes
  -> troca do symlink current
  -> systemctl restart siao.service
  -> curl http://127.0.0.1:3000/health
  -> rollback automático se o /health falhar
```

Contrato do `siao-deploy`:

- É o único comando com `sudo` permitido para o usuário `siao`.
- Cria a release com data e SHA, copia os artefatos e roda `bun run db:indexes`.
- Troca o symlink `current`, reinicia `siao.service` e valida `GET /health`.
- Se o health falhar, volta para a release anterior e reinicia o serviço.
- Guarda as 3 últimas releases.
- Não recebe senha do MongoDB. O `siao.env` é lido pelo systemd, não pelo runner.

Regras:

- Não fazer deploy manual. O caminho é o workflow.
- Um deploy por vez. O helper usa um lock.
- Nenhum segredo no repositório, no workflow ou em variável de build do Flutter.
- O workflow atual cobre a API. O build do app Flutter e do site Jaspr entra quando os estáticos forem integrados ao repositório; não faz parte deste contrato inicial.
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
- Se houve migração de dados, o rollback de código não basta: restaurar o dump anterior e avisar o Fernando.
- O rollback de deploy é diferente do rollback de dados. O primeiro é rápido; o segundo é uma restauração e pode perder dados entre o dump e a falha.
- O rollback automático cobre falha de `/health`. Falha de banco ou de migração exige decisão humana.

## 13. Backup e restauração

### 13.1 MongoDB

O backup do MongoDB roda diariamente às 03:30, com retenção de 14 dias:

- Diretório: `/var/backups/siao/`.
- Arquivos: `siao-AAAAMMDD-HHMMSS.gz`.
- Script: `/usr/local/sbin/siao-backup`, `root:root`, `0755`.
- Units: `siao-backup.service` e `siao-backup.timer`.
- O script lê a URI de um arquivo `600` fora do repositório. O caminho exato fica no script, não no repositório.
- O arquivo contém apenas a URI, no formato `mongodb://siao:<senha>@127.0.0.1:27017/siao?authSource=siao&replicaSet=rs0`. A URI nunca aparece na linha de comando, no histórico do shell, no repositório ou no chat.

`siao-backup.service`:

```ini
[Unit]
Description=Siao MongoDB backup
After=network-online.target mongod.service
Wants=network-online.target mongod.service

[Service]
Type=oneshot
ExecStart=/usr/local/sbin/siao-backup
```

`siao-backup.timer`:

```ini
[Unit]
Description=Daily Siao MongoDB backup

[Timer]
OnCalendar=*-*-* 03:30:00
Persistent=true
RandomizedDelaySec=5min

[Install]
WantedBy=timers.target
```

O script faz:

1. `mongodump --gzip --archive` para `/var/backups/siao/siao-<data>-<hora>.gz`.
2. `mongorestore --dryRun` sobre o arquivo gerado para validar antes de considerar o backup bom.
3. Remoção dos arquivos com mais de 14 dias (`find /var/backups/siao -maxdepth 1 -type f -mtime +14 -delete`). O `-maxdepth 1` impede que a limpeza entre em `/var/backups/siao/media`.

Comandos de referência, sem a URI na linha de comando:

```bash
sudo systemctl enable --now siao-backup.timer
systemctl list-timers siao-backup.timer
sudo systemctl status siao-backup.service
```

- Testar restauração em um banco temporário pelo menos uma vez por mês.
- Cifrar o backup em repouso é recomendado antes de uma cópia externa.
- O dump local no CT serve para erro lógico, exclusão acidental ou corrupção do banco. Ele não protege contra a perda do disco do CT. Essa camada é o `vzdump` do host, na seção 13.3.

### 13.2 Mídia

A raiz da mídia é `/srv/siao/media`, fora de `/opt/siao/releases`. O pai `/srv/siao` é `root:siao` `0750` e a pasta de mídia é `siao:siao` `0750`. `MEDIA_ROOT=/srv/siao/media` no `/etc/siao/siao.env`.

O backup de mídia roda diariamente às 03:40, com atraso aleatório de até 5 minutos:

- Script: `/usr/local/sbin/siao-media-backup`, `root:root`, `0755`.
- Unit: `siao-media-backup.timer`, com o service correspondente.
- Snapshots por hardlink em `/var/backups/siao/media/<data>-<hora>-<ns>`, criados com `rsync --link-dest`.
- Retenção de 14 dias.
- Snapshots `root:root`; o usuário `siao` não pode apagá-los.
- O script usa lock para impedir duas execuções simultâneas e aborta se houver menos de 2 GB livres.

Limitação: o backup fica no mesmo disco do CT. Ele serve para erro lógico, exclusão acidental ou arquivo corrompido, não para perda do disco. A proteção contra a perda do CT é o `vzdump` do host, na seção 13.3; ele também não protege contra a perda do host.

Restauração da mídia: copiar o snapshot escolhido para `/srv/siao/media` e ajustar o dono para `siao:siao` com permissão `0750`.

- Mídia da família fica até exclusão explícita. Não há purge automático de foto ou vídeo familiar.
- Mensagem apagada é tombstone no banco; a mídia correspondente deixa de ser acessível e pode ser removida do disco.
- Demo expira e é limpa pelo job, incluindo a mídia por prefixo. Esse é o único fluxo automático de remoção.
- Documento ou arquivo apagado pode continuar no backup até a rotação. A política de privacidade precisa dizer isso.

### 13.3 vzdump do host

O host do Proxmox protege o CT inteiro com o job global `all 1`:

- Horário: diário às 04:30 America/Sao_Paulo.
- Modo: snapshot; o CT continua rodando durante o backup.
- Compressão: zstd.
- Destino: `backup-internal`, em `/mnt/storage/Backups/proxmox`.
- Retenção: 3 diários + 2 semanais + 1 mensal.

O destino fica em `/dev/sda1` (931,5 GB), disco físico separado do `nvme0n1` (465,8 GB) onde ficam os CTs. Hoje há 372 GB livres.

O job cobre o rootfs inteiro do CT 135, incluindo `/srv/siao/media`, `/var/backups/siao` e `/var/lib/mongodb`. Não há bind mount.

Último backup do CT 135: manual de 12/12 às 14:27, 882 MB, `zstd -t` OK. O primeiro com mídia será em 13/12 às 04:30.

Restauração completa ainda não foi testada; só a integridade do arquivo. A estimativa é de RTO de cerca de 20 s para 1,1 GB, crescendo com a mídia.

Capacidade: se a mídia chegar a cerca de 30 GB, até 6 retenções podem consumir cerca de 180 GB no `backup-internal`. Monitorar o espaço livre.

Limitação: não há cópia fora do servidor. Se o host for perdido, os dois discos podem ir junto.

| Camada | Horário | O que protege | Limite |
| --- | --- | --- | --- |
| Dump do Mongo | 03:30 | erro lógico, exclusão ou corrupção do banco | mesmo disco do CT |
| Snapshot de mídia | 03:40 | erro lógico, exclusão ou arquivo corrompido | mesmo disco do CT |
| vzdump do host | 04:30 | perda do CT ou do disco `nvme0n1`, restauração do rootfs | mesmo host; não cobre perda do host |
| Cópia externa | não existe | perda do host | pendente |

O que falta: testar a restauração completa do CT 135 e definir uma cópia fora do servidor.

### 13.4 Restauração

Restauração lógica:

1. Parar o `siao.service`.
2. Restaurar o dump do Mongo no banco `siao`.
3. Restaurar a mídia: copiar o snapshot de `/var/backups/siao/media/<data>-<hora>-<ns>` para `/srv/siao/media` e ajustar o dono para `siao:siao`.
4. Rodar `bun run db:indexes`.
5. Subir o serviço e validar `/health`.
6. Testar login, uma leitura e uma escrita.

Restauração do CT inteiro: selecionar o backup `all 1` no Proxmox e restaurar o rootfs. O procedimento ainda não foi testado; a estimativa de RTO é a da seção 13.3.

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
- Caddy, se existir, só em `127.0.0.1:8080`.
- Conferir com `ss -ltnp`: nenhuma porta de aplicação em `0.0.0.0`.
- `unattended-upgrades` para patches de segurança.
- Logs e backups fora do alcance público.
- Nenhum segredo em script de deploy, workflow ou variável de build do Flutter.
- O app Flutter recebe apenas URLs públicas e chaves públicas do Firebase e VAPID.

## 15. Health check e monitoramento

- `GET /health`: processo vivo. O bootstrap atual responde `200` com `mode: "bootstrap"`; o deploy valida este endpoint.
- `GET /health/ready`: quando a API real entrar, verifica Mongo e escrita na mídia. Usado pelo monitor externo.
- Monitor externo a cada 1 a 5 minutos, com alerta para o Fernando.
- `systemd` reinicia em falha. `OnFailure` pode disparar um aviso.
- Logs no `journald`: `journalctl -u siao.service -f`.
- Alertas mínimos: API fora, `ready` falhando, disco acima de 80%, backup atrasado.

## 16. Checklist de cutover

Estado em 12/12/2026. Itens marcados foram informados pelo Sérgio; não foram verificados por mim.

- [x] CT 135 criado em `192.168.15.39`, 2 vCPU, 2 GB, 40 GB, Ubuntu 24.04.5, sem portas públicas.
- [x] MongoDB 8.0.40 local, replica set, autenticação e usuário `siao` com `readWrite`.
- [x] Bun 1.4.5 e `siao.service` em `127.0.0.1:3000`, com `/health` de bootstrap `200`.
- [x] `act_runner` v0.2.13 online, nome `siao-ct135`, label `siao:host`.
- [x] Espelho do Gitea a cada 1 min, sync testado.
- [x] Backup do MongoDB diário às 03:30, `/var/backups/siao`, script `siao-backup`, retenção de 14 dias.
- [x] Backup de mídia às 03:40, snapshots em `/var/backups/siao/media`, retenção de 14 dias.
- [x] `vzdump` do host: job global `all 1`, 04:30 America/Sao_Paulo, snapshot, zstd, `backup-internal`, retenção 3 diários + 2 semanais + 1 mensal.
- [ ] Teste de restauração completa do CT 135.
- [ ] Cópia externa ao servidor.
- [ ] `/health` real e workflow `.gitea/workflows/deploy.yml` na `main`.
- [ ] Autorização da zona `fer.tec.br` e do túnel `siao` pelo Fernando.
- [ ] CNAME `siao.fer.tec.br` e ingress para `127.0.0.1:3000`.
- [ ] `siao.env` com todos os segredos, permissão `600`.
- [ ] Índices criados.
- [ ] Primeiro deploy pelo workflow, sem deploy manual.
- [ ] `GET /health` verde depois do deploy.
- [ ] Login, WS, chat, lista, foto e notificação testados.
- [ ] App web rebuildado com `API_BASE_URL` e `SOCKET_URL` novos.
- [ ] APK Android rebuildado e publicado.
- [ ] Restauração do Mongo testada.
- [ ] Restauração de um snapshot de mídia testada.
- [ ] Monitor externo ativo.
- [ ] Rollback ensaiado com uma release anterior.
- [ ] Aviso ao Fernando com janela e risco.

## 17. O que não foi verificado

- Não acessei o CT 135. Os valores de IP, versões, serviço, runner, espelho e backup vêm do levantamento do Sérgio.
- O primeiro deploy real não foi executado.
- O `/health` real e o workflow ainda não estão na `main` nesta entrega.
- O túnel `siao` ainda não tem autorização da zona; não existe URL pública.
- O CNAME `siao.fer.tec.br` ainda não foi criado.
- A restauração de backup não foi testada.
- O backup do MongoDB foi informado pelo Sérgio; não executei o `siao-backup` nem o `mongorestore --dryRun`.
- O backup de mídia foi informado pelo Sérgio; não executei o `siao-media-backup` nem a restauração de um snapshot.
- O `vzdump` foi informado pelo Sérgio: último backup manual do CT 135 em 12/12 às 14:27, 882 MB, `zstd -t` OK. O primeiro com mídia será em 13/12 às 04:30.
- A restauração completa do CT 135 não foi testada; só a integridade do arquivo foi validada.
- Não existe cópia externa ao servidor. Se o host for perdido, os dois discos podem ir junto.
- A capacidade do `backup-internal` com a mídia em cerca de 30 GB não foi medida; a estimativa é de até 180 GB para 6 retenções.
- O Caddy interno não está instalado; o caminho opcional com estáticos não foi validado.
- O limite de upload do plano Cloudflare não foi confirmado.
- O tempo de build e o consumo de RAM com o runner no CT não foram medidos.
- O volume real de mídia e o espaço em disco não foram medidos.
- As credenciais de Firebase, Stripe e VAPID não foram configuradas.
- O app Flutter ainda não foi adaptado ao novo protocolo WS.
- Nenhum comando deste documento foi executado em produção por mim.

## 18. Decisões que dependem do Fernando

- Autorizar a zona `fer.tec.br` e o túnel `siao`, com o token entregue pelo Vault.
- Confirmar o domínio final `siao.fer.tec.br` e quem controla o DNS.
- Definir a janela de cutover e a comunicação com a família.
- Definir a retenção de estatísticas de jogos.
- Definir uma cópia externa ao servidor e testar a restauração completa do CT 135.
- Avaliar storage pago se a mídia crescer além da capacidade do `backup-internal`.
- Definir o monitor externo, pago ou Uptime Kuma no próprio servidor.
- Confirmar o limite de upload do plano Cloudflare para vídeos de 100 MB.
