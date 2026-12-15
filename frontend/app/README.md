# App Flutter

Cliente Web/Android do projeto Sião. Este app e parte de um projeto de estudos para praticar Flutter, Firebase Messaging, Socket.IO, mapas, upload, notificacoes e tracking mobile.

## Tecnologias

- Flutter
- Dart
- Firebase Core e Firebase Messaging
- Flutter Local Notifications
- Geolocator
- Flutter Map
- Socket.IO client
- Shared Preferences e Secure Storage

## Areas Do App

- Home
- Memorias/fotos
- Playlist
- Cartas
- Listas
- Jogos
- Chat
- Localizacao
- Administracao
- Perfil

## Notificacoes Mobile

No Android, o app inicializa Firebase pelo `google-services.json` nativo quando nao houver configuracao via `dart-define`.

Fluxo esperado:

1. App inicializa Firebase.
2. Usuario concede permissao de notificacao.
3. App chama `FirebaseMessaging.getToken()`.
4. Token e enviado ao backend em `notifications.subscribe`.
5. Backend salva o token e usa Firebase Admin para envio.

O arquivo `google-services.json` e necessario para build Android, mas nao deve ser versionado.

## Localizacao Em Background

O tracking Android usa servico nativo:

- Foreground service.
- Notificacao persistente.
- `FusedLocationProviderClient`.
- Envio para o backend por endpoint HTTP autenticado.
- Reinicio apos boot/update quando ja configurado.

## Landing pública, SEO e onboarding

A raiz `/` é a landing em Flutter. O conteúdo fica em
`lib/features/landing/landing_content.dart`; a tela usa os mesmos widgets do app
(`family_ui`, `AppPalette`, `AppTextThemes`) e os ramos reais da logo em
`assets/brand/landing/`.

Depois do build web, gere o HTML para crawlers e prévias de link:

```bash
dart run tool/prerender.dart <site-url>
bash tool/build_site.sh
```

O `Entrar` do topo abre o login no próprio app. Se a pessoa já estiver logada,
ele abre `/inicio`. Ao criar uma conta, o onboarding animado pergunta o nome da
família, quantas pessoas fazem parte e quem são; os convites com e-mail são
enviados na hora.

## Desenvolvimento

```bash
flutter pub get
flutter run -d chrome \
  --dart-define=API_BASE_URL=<api-url> \
  --dart-define=SOCKET_URL=<socket-url>
```

Android:

```bash
flutter devices
flutter run -d <device-id> \
  --dart-define=API_BASE_URL=<api-url> \
  --dart-define=SOCKET_URL=<socket-url>
```

## Builds

```bash
flutter analyze
flutter build web --release --no-wasm-dry-run --web-content-hash
flutter build apk --debug
flutter build apk --release
```

## Seguranca

- Nao versionar `google-services.json`.
- Nao colocar IPs, tokens ou chaves nos READMEs.
- Usar secrets do GitHub Actions ou arquivos locais ignorados para configuracao real.
