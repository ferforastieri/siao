#!/usr/bin/env bash
set -euo pipefail

# Assembles the single deployable site:
#   /      -> the Jaspr landing for everyone (people and crawlers)
#   /app   -> the Flutter app (base href /app/)
#   /api   -> separate API Worker through service binding
# The API remains a separate Worker and is reached through /api and /ws.
ROOT="$(cd "$(dirname "$0")/../../.." && pwd)"
APP="$ROOT/frontend/app"
LANDING="$ROOT/frontend/landing"
SITE="$APP/build/site"

if [[ ! -f "$APP/build/web/index.html" ]]; then
  echo "Missing $APP/build/web/index.html. Run the Flutter web build first." >&2
  exit 1
fi
if [[ ! -f "$LANDING/build/jaspr/index.html" ]]; then
  echo "Missing $LANDING/build/jaspr/index.html. Run the Jaspr build first." >&2
  exit 1
fi

rm -rf "$SITE"
mkdir -p "$SITE/app"

# The landing is the public root.
cp "$LANDING/build/jaspr/index.html" "$SITE/index.html"
cp -R "$LANDING/build/jaspr/assets" "$SITE/assets"
cp "$LANDING/build/jaspr/styles.css" "$SITE/styles.css"
cp "$LANDING/build/jaspr/design-system.css" "$SITE/design-system.css"
cp "$LANDING/build/jaspr"/main.client.dart.js* "$SITE/"
if [ -d "$LANDING/build/jaspr/packages" ]; then
  cp -R "$LANDING/build/jaspr/packages" "$SITE/packages"
fi
cp "$LANDING/build/jaspr/sitemap.xml" "$SITE/sitemap.xml"
cp "$LANDING/build/jaspr/robots.txt" "$SITE/robots.txt"

# Static secondary routes from the landing (the internal component gallery).
if [ -d "$LANDING/build/jaspr/componentes" ]; then
  cp -R "$LANDING/build/jaspr/componentes" "$SITE/componentes"
fi

# Unregisters the Flutter web service worker that used to control the root
# before the app moved to /app/. Browsers with the old app cached pick this
# file up on their next update check, clear the caches and reload.
if [[ -f "$LANDING/build/jaspr/flutter_service_worker.js" ]]; then
  cp "$LANDING/build/jaspr/flutter_service_worker.js" "$SITE/flutter_service_worker.js"
fi

# Flutter app under /app/. Its _headers is inert outside the site root.
cp -R "$APP/build/web/." "$SITE/app/"
rm -f "$SITE/app/_headers"

# One shared policy for the landing and the app.
cp "$APP/tool/site_headers.txt" "$SITE/_headers"
echo "Site assembled at $SITE"
