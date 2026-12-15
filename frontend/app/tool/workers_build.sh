#!/usr/bin/env bash
set -euo pipefail

# Cloudflare Workers Builds entrypoint.
# Release build marker: 0.0.1
# Root directory in Workers Builds: frontend/app
# Deploy command in Workers Builds: npx wrangler deploy
ROOT="$(cd "$(dirname "$0")/../../.." && pwd)"
APP="$ROOT/frontend/app"

SITE_URL="${SITE_URL:-https://siao.fer.tec.br}"
API_URL="${API_URL:-$SITE_URL/api}"

API_BASE_URL="${API_BASE_URL:-$SITE_URL/api}"
SOCKET_URL="${SOCKET_URL:-$SITE_URL}"
LANDING_URL="${LANDING_URL:-$SITE_URL}"

export PATH="$HOME/.local/bin:$PATH"

# The Worker imports shared API source from workers/api. Install its runtime
# and type dependencies so Wrangler can bundle the API in this build.
if [[ -f "$ROOT/workers/api/package-lock.json" ]]; then
  (cd "$ROOT/workers/api" && npm ci)
fi

# Flutter is not part of the Workers Builds image.
FLUTTER_HOME="${FLUTTER_HOME:-$HOME/flutter}"
if [[ ! -x "$FLUTTER_HOME/bin/flutter" ]]; then
  git clone --depth 1 --branch stable https://github.com/flutter/flutter.git "$FLUTTER_HOME"
fi
export PATH="$FLUTTER_HOME/bin:$PATH"
flutter config --no-analytics >/dev/null

cd "$APP"
flutter pub get
flutter build web --release --base-href / \
  --no-wasm-dry-run \
  --web-content-hash \
  --dart-define=API_BASE_URL="$API_BASE_URL" \
  --dart-define=SOCKET_URL="$SOCKET_URL" \
  --dart-define=LANDING_URL="$LANDING_URL" \
  --dart-define=FIREBASE_API_KEY="${FIREBASE_API_KEY:-AIzaSyDvQAQeTB2ujsAOmVKkYMXB5yN-xWG_-5o}" \
  --dart-define=FIREBASE_APP_ID="${FIREBASE_APP_ID:-1:54228332324:web:b55dcde4c4781fe4dc4db1}" \
  --dart-define=FIREBASE_ANDROID_API_KEY="${FIREBASE_ANDROID_API_KEY:-}" \
  --dart-define=FIREBASE_ANDROID_APP_ID="${FIREBASE_ANDROID_APP_ID:-}" \
  --dart-define=FIREBASE_MESSAGING_SENDER_ID="${FIREBASE_MESSAGING_SENDER_ID:-54228332324}" \
  --dart-define=FIREBASE_PROJECT_ID="${FIREBASE_PROJECT_ID:-siao-app}" \
  --dart-define=FIREBASE_AUTH_DOMAIN="${FIREBASE_AUTH_DOMAIN:-siao-app.firebaseapp.com}" \
  --dart-define=FIREBASE_STORAGE_BUCKET="${FIREBASE_STORAGE_BUCKET:-siao-app.firebasestorage.app}" \
  --dart-define=FIREBASE_WEB_PUSH_CERTIFICATE_KEY="${FIREBASE_WEB_PUSH_CERTIFICATE_KEY:-}"

# The landing content lives in the Flutter app. This step writes the same copy
# into web/index.html as semantic HTML for crawlers and link previews.
dart run tool/prerender.dart "$SITE_URL"

bash tool/build_site.sh
