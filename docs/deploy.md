# Deploy do Sião no CT

Rascunho do deploy da nova stack em um CT no servidor do Fernando. Nada foi executado: o CT, o MongoDB, o domínio e o runner do Gitea ainda não foram informados. Este documento separa o que já está decidido do que depende do Sérgio e do Fernando.

- Status: rascunho para revisão.
- Alvo: Bun + Elysia + MongoDB em um CT Linux.
- Fora de escopo: deploy real, migração de dados e configuração de produção sem acesso.

## 1. Topologia proposta

```mermaid
flowchart TB
  Internet["Internet"] -->|"80 e 443"| Caddy["Caddy no CT"]
  Caddy -->|"arquivos estáticos"| Public["/srv/siao/shared/public"]
  Caddy -->|"/api e /ws"| Bun["API Bun na porta 3000"]
  Bun --> Mongo[("MongoDB em 127.0.0.1:27017")]
  Bun --> Media[("Mídia em /srv/siao/shared/media")]
  Bun --> Providers["FCM, Web Push e Stripe"]
  Runner["Runner do Gitea"] -->|"deploy por SSH ou local"| Releases["/srv/siao/releases"]
  Backup["Backup externo"] --> Mongo
  Backup --> Media
```

Um único CT, um processo Bun e um MongoDB local. O proxy TLS fica na frente. O MongoDB não abre porta para a internet.

## 2. O que falta definir

| Item | Depende de | Estado | Impacto |
| --- | --- | --- | --- |
| Hostname e IP do CT | Sérgio | pendente | Bloqueia DNS, TLS e deploy |
| Acesso SSH e usuário de deploy | Sérgio | pendente | Bloqueia instalação |
| Sistema operacional do CT | Sérgio | proposto Ubuntu 24.04 LTS | Muda comandos de instalação |
| Domínio final | Fernando | pendente | Cookie, CORS, links e app Android |
| Registro DNS | Sérgio ou Fernando | pendente | Bloqueia TLS |
| Runner do Gitea | Fernando | pendente | Bloqueia pipeline automático |
| Repositório no Gitea | Fernando | pendente | Bloqueia checkout no CT |
| MongoDB e credenciais | Sérgio | pendente | Bloqueia `ready` |
| Firebase | Fernando | pendente | Push Android desligado |
| Stripe | Fernando | pendente | Billing desligado |
| VAPID | Fernando | pendente | Web Push desligado |
| Destino de backup | Sérgio | pendente | Bloqueia política de recuperação |
| Monitor externo | Sérgio | pendente | Bloqueia alerta de queda |
| Retenção de estatísticas de jogos | Fernando | pendente | `gameCompletions` ainda sem prazo |

## 3. Especificação do CT

Proposta inicial:

| Recurso | Valor |
| --- | --- |
| Sistema | Ubuntu 24.04 LTS, 64 bits |
| CPU | 2 vCPU |
| RAM | 4 GB |
| Disco | 40 GB SSD para sistema, Mongo e releases |
| Disco de mídia | 40 GB adicionais ou volume separado, se possível |
| Rede | IP fixo, portas 80 e 443 abertas |
| Acesso | SSH por chave, sem senha |
| Fuso | UTC no servidor; app exibe no fuso da família |
| Swap | 2 GB, se o provedor não entregar |

A mídia cresce mais rápido que o banco. Se o CT tiver um só disco, o backup precisa incluir `/srv/siao/shared/media` e o espaço livre deve ser monitorado. Para uma família pequena, 40 GB atendem por bastante tempo; para vídeos, um volume extra é recomendado.

## 4. Usuários e diretórios

Usuários:

- `siao`: dono da aplicação e da mídia, sem login interativo.
- `deploy`: usado pelo runner para publicar releases, com chave restrita.
- `mongod`: usuário do MongoDB, criado pelo pacote.

Diretórios:

```text
/srv/siao/
  releases/
    20261212-abc1234/
  current -> /srv/siao/releases/20261212-abc1234
  shared/
    media/
      tenants/
      quarantine/
    public/
      site/
    tmp/
  backups/
/etc/siao/
  api.env
  firebase-service-account.json
```

`/srv/siao/shared` é persistente entre releases. `current` é um symlink atômico para a release ativa.

Permissões:

- `/etc/siao/api.env`: `root:root`, `600`.
- `/etc/siao/firebase-service-account.json`: `root:siao`, `640`.
- `/srv/siao/shared/media`: `siao:siao`, `750`.
- Releases: `deploy:siao`, leitura para o serviço.

## 5. Instalação base

Comandos de referência, a ajustar ao que o Sérgio padronizar:

```bash
sudo apt update
sudo apt install -y curl ca-certificates gnupg lsb-release ufw fail2ban unzip
curl -fsSL https://bun.sh/install | bash
sudo install -m 0755 /home/deploy/.bun/bin/bun /usr/local/bin/bun
```

MongoDB 8 Community:

```bash
curl -fsSL https://www.mongodb.org/static/pgp/server-8.0.asc \
  | sudo gpg --dearmor -o /usr/share/keyrings/mongodb-server-8.0.gpg
echo "deb [ signed-by=/usr/share/keyrings/mongodb-server-8.0.gpg ] https://repo.mongodb.org/apt/ubuntu noble/mongodb-org/8.0 multiverse" \
  | sudo tee /etc/apt/sources.list.d/mongodb-org-8.0.list
sudo apt update
sudo apt install -y mongodb-org
```

O Sérgio pode preferir instalar pelo repositório da distribuição. O importante é a versão suportada e o replica set.

Caddy:

```bash
sudo apt install -y debian-keyring debian-archive-keyring apt-transport-https
curl -1sLf https://dl.cloudsmith.io/public/caddy/stable/gpg.key \
  | sudo gpg --dearmor -o /usr/share/keyrings/caddy-stable-archive-keyring.gpg
curl -1sLf https://dl.cloudsmith.io/public/caddy/stable/debian.deb.txt \
  | sudo tee /etc/apt/sources.list.d/caddy-stable.list
sudo apt update
sudo apt install -y caddy
```

Alternativa: Nginx com `certbot`. A configuração muda, mas o desenho de proxy e TLS é o mesmo.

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

O bind em `127.0.0.1` é obrigatório. Não abrir 27017 no firewall.

### 6.2 Replica set de nó único

Transações do MongoDB exigem replica set. Um nó único `rs0` atende o primeiro corte e já deixa a porta aberta para change streams.

```bash
sudo systemctl enable --now mongod
mongosh --eval 'rs.initiate({ _id: "rs0", members: [{ _id: 0, host: "127.0.0.1:27017" }] })'
```

Criar usuário administrativo e usuário da aplicação:

```bash
mongosh
```

```js
db.getSiblingDB('admin').createUser({
  user: 'siao_admin',
  pwd: '<senha-forte-gerada-no-servidor>',
  roles: [{ role: 'root', db: 'admin' }],
});

db.getSiblingDB('siao').createUser({
  user: 'siao_app',
  pwd: '<outra-senha-forte>',
  roles: [{ role: 'readWrite', db: 'siao' }],
});
```

As senhas são geradas no servidor, guardadas no gerenciador de segredos do Fernando e no `api.env`. Nunca no repositório, no chat ou neste documento.

### 6.3 Índices

A API cria os índices de forma idempotente no boot. O deploy deve rodar o comando de índices antes de reiniciar o serviço e falhar se ele não terminar. Nenhum índice destrutivo entra no deploy.

## 7. Variáveis de ambiente

`/etc/siao/api.env`:

```dotenv
APP_ENV=production
HOST=127.0.0.1
PORT=3000
PUBLIC_ORIGIN=https://<dominio>
CORS_ORIGIN=https://<dominio>
MONGODB_URI=mongodb://siao_app:<senha>@127.0.0.1:27017/siao?authSource=siao&replicaSet=rs0
JWT_SECRET=<segredo-gerado-no-servidor>
COOKIE_SECURE=true
COOKIE_SAME_SITE=lax
MEDIA_ROOT=/srv/siao/shared/media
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
- O Stripe e o Firebase podem ficar vazios no primeiro boot; as funções correspondentes respondem `SERVICE_UNAVAILABLE` até configurar.

## 8. Serviço systemd

`/etc/systemd/system/siao-api.service`:

```ini
[Unit]
Description=Siao API
After=network-online.target mongod.service
Wants=network-online.target mongod.service

[Service]
Type=simple
User=siao
Group=siao
WorkingDirectory=/srv/siao/current
EnvironmentFile=/etc/siao/api.env
ExecStart=/usr/local/bin/bun run start
Restart=on-failure
RestartSec=3
TimeoutStopSec=20
KillSignal=SIGTERM
NoNewPrivileges=true
PrivateTmp=true
ProtectSystem=strict
ProtectHome=true
ReadWritePaths=/srv/siao/shared/media /srv/siao/shared/tmp
LimitNOFILE=65535

[Install]
WantedBy=multi-user.target
```

O `ExecStart` exato depende do `package.json` da nova API. O contrato é: escutar em `127.0.0.1:3000` e encerrar de forma limpa no `SIGTERM`, drenando as conexões WS.

Health check opcional no systemd:

```ini
ExecStartPost=/usr/bin/curl -fsS http://127.0.0.1:3000/health
```

Se `curl` não estiver disponível, usar `wget -qO-` ou deixar o monitor externo cuidar disso.

## 9. Proxy TLS com Caddy

`/etc/caddy/Caddyfile`:

```caddyfile
<dominio> {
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
    root * /srv/siao/shared/public/site
    try_files {path} /index.html
    file_server
  }
}
```

Pontos de atenção:

- O Caddy faz upgrade de WebSocket sem configuração extra. Não configurar timeout curto de idle para `/ws`; o heartbeat do protocolo cuida da conexão morta.
- `max_size` precisa cobrir o maior vídeo permitido, com folga. Se o proxy limitar menos que a API, o upload falha antes de chegar ao serviço.
- O bloco `request_body` exige uma versão recente do Caddy. Se a versão instalada não tiver o diretivo, aplicar o limite no provedor ou validar o tamanho na API e registrar a diferença.
- A aplicação Flutter fica em `/`, e o snapshot SEO da landing fica em `/seo`. O roteamento por `User-Agent` do Worker antigo precisa ser reproduzido no proxy ou em um pequeno handler. O acesso direto a `/seo` deve continuar bloqueado.
- `/termos` e `/privacidade` redirecionam para `/#/termos` e `/#/privacidade`, como hoje.
- Cabeçalhos de segurança e CSP entram no Caddy ou em um `_headers` equivalente. A política atual está em `frontend/app/tool/site_headers.txt` e no `finalize.dart` da landing.
- TLS automático do Caddy usa Let's Encrypt. O DNS precisa apontar para o CT antes do primeiro boot.

## 10. DNS e TLS

1. Criar o registro `A` (e `AAAA`, se houver IPv6) para o domínio final.
2. Abrir 80 e 443 no firewall do provedor e no `ufw`.
3. Subir o Caddy e confirmar o certificado.
4. Testar `https://<dominio>/health` e `https://<dominio>/health/ready`.
5. Testar o upgrade WS com `wscat` ou ferramenta equivalente.

O domínio atual do Sião foi removido junto com o Cloudflare. O novo nome precisa ser confirmado pelo Fernando. Até lá, os exemplos usam `<dominio>`.

## 11. Pipeline de deploy

Proposta com runner do Gitea:

```text
push na main
  -> checkout
  -> bun install --frozen-lockfile
  -> bun run lint e bun test (quando existirem)
  -> flutter build web e jaspr build
  -> criar release em /srv/siao/releases/<sha>
  -> copiar artefatos estáticos para /srv/siao/shared/public/site
  -> rodar índices do Mongo
  -> trocar o symlink current
  -> systemctl restart siao-api
  -> smoke test /health/ready
  -> rollback automático se o smoke test falhar
```

Regras:

- Um deploy por vez. O runner usa um lock.
- O build do Flutter e do Jaspr pode rodar no runner, não no CT, para não competir com a API. Se o runner estiver no mesmo CT, aceitar a janela de CPU e memória.
- O artefato da API é a release com `node_modules` instalado ou um bundle do Bun. A escolha fica para a implementação.
- O deploy não roda migração destrutiva. Índice novo é aditivo.
- O smoke test cobre `GET /health/ready`, login de teste e uma ação WS de leitura.
- O runner nunca tem a senha do MongoDB; ele só reinicia o serviço e chama o health check.

Se o runner do Gitea não estiver disponível, o deploy manual segue os mesmos passos. O importante é não inventar um pipeline no Cloudflare.

## 12. Release e rollback

Estrutura:

```text
/srv/siao/releases/20261212-abc1234/
/srv/siao/releases/20261211-def5678/
/srv/siao/current -> 20261212-abc1234
```

Troca atômica:

```bash
ln -sfn /srv/siao/releases/<novo> /srv/siao/current.new
mv -Tf /srv/siao/current.new /srv/siao/current
sudo systemctl restart siao-api
curl -fsS https://<dominio>/health/ready
```

Rollback:

```bash
ln -sfn /srv/siao/releases/<anterior> /srv/siao/current.new
mv -Tf /srv/siao/current.new /srv/siao/current
sudo systemctl restart siao-api
curl -fsS https://<dominio>/health/ready
```

Regras de rollback:

- Manter as 5 últimas releases.
- A release anterior precisa ter os mesmos índices ou índices compatíveis. Índice aditivo não quebra código antigo.
- Se houve migração de dados, o rollback de código não basta: restaurar o dump anterior e avisar o Fernando.
- O rollback de deploy é diferente do rollback de dados. O primeiro é rápido; o segundo é uma restauração e pode perder dados entre o dump e a falha.

## 13. Backup e restauração

Banco:

```bash
mongodump --uri="$MONGODB_URI" --gzip --archive=/srv/siao/backups/mongo-$(date +%F-%H%M).gz
```

- Rodar diariamente.
- Guardar 7 diários, 4 semanais e 6 mensais.
- Cifrar o backup em repouso.
- Testar restauração em um banco temporário pelo menos uma vez por mês.
- Não colocar a URI na linha de comando em produção; ler de um arquivo `600` ou de uma variável protegida.

Mídia:

```bash
rsync -a /srv/siao/shared/media/ /srv/siao/backups/media/
```

- A cópia precisa sair do CT. Backup no mesmo disco não protege contra perda do CT.
- O destino depende do Sérgio: outro CT, storage S3-compatible ou disco externo.
- Mídia da família fica até exclusão explícita. Não há purge automático de foto ou vídeo familiar.
- Mensagem apagada é tombstone no banco; a mídia correspondente deixa de ser acessível e pode ser removida do disco.
- Demo expira e é limpa pelo job, incluindo a mídia por prefixo. Esse é o único fluxo automático de remoção.
- Documento ou arquivo apagado pode continuar no backup até a rotação. A política de privacidade precisa dizer isso.
- A retenção do backup segue a política do Fernando: 7 diários, 4 semanais e 6 mensais.

Restauração:

1. Parar a API.
2. Restaurar o dump do Mongo no banco `siao`.
3. Restaurar a mídia.
4. Rodar os índices.
5. Subir a API e validar `ready`.
6. Testar login, uma leitura e uma escrita.

## 14. Firewall e segurança do servidor

```bash
sudo ufw default deny incoming
sudo ufw default allow outgoing
sudo ufw allow 22/tcp
sudo ufw allow 80/tcp
sudo ufw allow 443/tcp
sudo ufw enable
```

- SSH só por chave. Desabilitar login de root e senha.
- `fail2ban` para SSH.
- MongoDB só em `127.0.0.1`.
- `unattended-upgrades` para patches de segurança.
- Logs e backups fora do alcance público.
- Nenhum segredo em `docker-compose`, script de deploy ou variável de build do Flutter.
- O app Flutter recebe apenas URLs públicas e chaves públicas do Firebase e VAPID.

## 15. Health check e monitoramento

- `GET /health`: processo vivo. Usado pelo proxy e pelo sistema.
- `GET /health/ready`: Mongo responde e a mídia aceita escrita. Usado pelo deploy e pelo monitor externo.
- Monitor externo a cada 1 a 5 minutos, com alerta para o Fernando.
- `systemd` reinicia em falha. `OnFailure` pode disparar um aviso.
- Logs no `journald`: `journalctl -u siao-api -f`.
- Alertas mínimos: API fora, `ready` falhando, disco acima de 80%, backup atrasado.

## 16. Checklist de cutover

- [ ] CT criado, SSH e firewall conferidos.
- [ ] MongoDB em replica set, usuário da aplicação criado.
- [ ] Domínio e DNS apontando para o CT.
- [ ] Caddy com TLS válido.
- [ ] `api.env` com todos os segredos, permissão `600`.
- [ ] Índices criados.
- [ ] `GET /health/ready` verde.
- [ ] Login, WS, chat, lista, foto e notificação testados.
- [ ] App web rebuildado com `API_BASE_URL` e `SOCKET_URL` novos.
- [ ] APK Android rebuildado e publicado.
- [ ] Backup do Mongo e da mídia rodando.
- [ ] Monitor externo ativo.
- [ ] Rollback ensaiado com uma release anterior.
- [ ] Aviso ao Fernando com janela e risco.

## 17. O que não foi verificado

- Não há CT, MongoDB, domínio, DNS ou runner configurados.
- Nenhum comando deste documento foi executado em produção.
- O tempo de build do Flutter e do Jaspr no CT não foi medido.
- O volume real de mídia e o espaço em disco não foram medidos.
- A restauração de backup não foi testada.
- O comportamento do Caddy com o snapshot SEO e o app na mesma origem ainda precisa de validação.
- A versão do MongoDB e o suporte a transações no CT precisam ser confirmados pelo Sérgio.
- As credenciais de Firebase, Stripe e VAPID não foram configuradas.
- O app Flutter ainda não foi adaptado ao novo protocolo WS.

## 18. Decisões que dependem do Fernando

- Nome final do domínio e quem controla o DNS.
- Quem opera o Gitea e onde o runner roda.
- Política de retenção de estatísticas de jogos e janela de backup.
- Janela de cutover e comunicação com a família.
- Contratação ou não de storage externo para mídia.
- Uso de monitor externo pago ou Uptime Kuma no próprio servidor.
