# Sião

Um espaço privado para a família guardar memórias, organizar a rotina e conversar.

O Sião nasceu do amor e da saudade de Jade, filha do criador do projeto.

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
que se identificam com esses valores. Hinos e materiais oficiais da Igreja são
acessados diretamente dos serviços públicos oficiais, com atribuição, sem que o
Sião se apresente como fonte oficial ou tenha promessa de endosso.

## SEO e conteúdo público

A landing é o próprio app Flutter na raiz. O conteúdo público fica em
`frontend/app/lib/features/landing/landing_content.dart`, a mesma fonte usada
pela tela e pelo HTML pré-renderizado. Depois de `flutter build web`, o comando
`dart run tool/prerender.dart <site-url>` grava no `index.html` o texto
semântico, `title`, `description`, canonical, Open Graph/Twitter, `lang="pt-BR"`
e JSON-LD (`Organization`, `WebSite`, `SoftwareApplication` e `FAQPage`). Também
gera `sitemap.xml` e `robots.txt`.

O HTML estático é servido a todas as pessoas e o Flutter assume a página em
seguida. Crawlers e prévias de link recebem o mesmo conteúdo, sem troca por
User-Agent. Ao mudar o posicionamento, atualize o conteúdo da landing, este
README e `docs/produto.md`, para que tela, HTML e documentação continuem dizendo
a mesma coisa.

## O que dá para fazer

- Guardar fotos e vídeos em álbuns privados.
- Escrever notas, cartas e capítulos da história da família.
- Montar listas compartilhadas e marcar itens.
- Conversar no chat da família, com mensagens, fotos, respostas e indicadores de
  leitura.
- Compartilhar a localização em tempo real, com locais seguros, alertas de chegada/saída, bateria baixa, SOS e check-in.
- Criar playlists de músicas que marcaram momentos.
- Ouvir hinos do hinário, hinos para casa e igreja e músicas para crianças, com
  letras e partituras oficiais.
- Consultar e abrir arquivos oficiais da Igreja, como escrituras, manuais,
  revistas e materiais para a família.
- Jogar quizzes e mini jogos em família.
- Receber notificações no aplicativo e no navegador.
- Receber um aviso curto e baixar o APK direto do GitHub pela tela de perfil quando houver uma versão nova do app.
- Convidar pessoas e definir o que cada uma pode acessar.

## Arquitetura

```
Aplicativo e landing (Flutter Web/Android)
                    │
                    │ HTTPS e WebSocket
                    ▼
            Cloudflare Workers
            API Hono na borda
                    │
        ┌───────────┼────────────┬────────────┬────────────┐
        │           │            │            │            │
     Banco D1    Mídia R2    Tempo real   Filas/Cron   Firebase
     (dados)     (fotos)    (Durable Obj.) (rotinas)    (push)
```

- **Aplicativo e site** rodam na Cloudflare e conversam com a API pela
  mesma origem, o que mantém cookies, sessões e WebSocket simples e seguros.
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
frontend/app       aplicativo Flutter e landing pública (Web e Android)
workers/api        código da API, banco, tempo real, filas e notificações
workers/web        entrypoint do Worker combinado (site, SEO e API)
```

## Como rodar

### Pré-requisitos

- Node.js 22 ou superior
- Flutter estável (inclui o Dart usado pelo gerador de SEO)
- Conta Cloudflare com Workers, D1 e R2 para o ambiente completo

### API

Em produção, a API roda dentro do Worker `siao`, em `/api` e `/ws`. Para
desenvolvimento local do Worker completo:

```bash
cd frontend/app
flutter build web --release --base-href /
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

### Landing e SEO

```bash
cd frontend/app
flutter build web --release --base-href / \
  --no-wasm-dry-run --web-content-hash \
  --dart-define=API_BASE_URL=http://localhost:8787/api \
  --dart-define=SOCKET_URL=http://localhost:8787
dart run tool/prerender.dart http://localhost:8080
bash tool/build_site.sh
```

O diretório `build/site` contém o site completo: HTML pré-renderizado, bundle
Flutter, `sitemap.xml`, `robots.txt` e os headers de segurança.

## Deploy

- **Site e API** são publicados automaticamente pelo Cloudflare Workers Builds
  no Worker `siao`. O build roda `frontend/app/tool/workers_build.sh` e o deploy
  roda `frontend/app/tool/deploy.sh`.
- **Cloudflare Workers Builds:** root directory `frontend/app`, build command
  `bash tool/workers_build.sh`, deploy command `bash tool/deploy.sh`.
  Watch paths: `frontend/app/**` e `workers/**`.
  O script instala Flutter, gera o app web, pré-renderiza o HTML de SEO e monta
  o site com `tool/build_site.sh`.
- O GitHub Actions cuida somente do APK Android.
- **Aplicativo Android** é gerado pelo GitHub Actions e publicado na página de
  releases. O título da release recebe a versão do `pubspec.yaml`, que o app usa
  para avisar quando há uma versão mais nova.
- **Migrações do D1:** o deploy command `bash tool/deploy.sh` aplica as
  migrações pendentes com `wrangler d1 migrations apply siao --remote` antes de
  executar `wrangler deploy`. O `wrangler deploy` sozinho não aplica migrações,
  por isso o Deploy command no painel da Cloudflare precisa estar configurado
  como `bash tool/deploy.sh` (e não o padrão `npx wrangler deploy`). As
  migrações são aditivas e compatíveis com o código anterior; se uma migração
  falhar, o deploy não é publicado. Para aplicar manualmente:

```bash
cd frontend/app
npx wrangler d1 migrations apply siao --remote
# ou: cd workers/api && npm run db:migrate
```

- Configurações e credenciais ficam nos painéis da Cloudflare e do GitHub; nada
  sensível é versionado.

## Links

- Site e aplicativo web: https://siao.fer.tec.br
- Aplicativo Android: https://github.com/ferforastieri/siao/releases/latest/download/app-release.apk
- API: https://siao.fer.tec.br/api/health

## Licença

Projeto privado da família. Todos os direitos reservados.
