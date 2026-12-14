#!/usr/bin/env bash
set -euo pipefail

# Assembles the single deployable site:
#   /      -> Flutter landing (the same app people use after login)
#   /api   -> separate API Worker through service binding
#   /ws    -> realtime Worker
# The landing HTML was prerendered into build/web/index.html by
# tool/prerender.dart before this script runs.
ROOT="$(cd "$(dirname "$0")/../../.." && pwd)"
APP="$ROOT/frontend/app"
SITE="$APP/build/site"

if [[ ! -f "$APP/build/web/index.html" ]]; then
  echo "Missing $APP/build/web/index.html. Run the Flutter web build first." >&2
  exit 1
fi
if [[ ! -f "$APP/build/web/sitemap.xml" ]]; then
  echo "Missing the SEO prerender. Run: dart run tool/prerender.dart <site-url>" >&2
  exit 1
fi

rm -rf "$SITE"
mkdir -p "$SITE"
cp -R "$APP/build/web/." "$SITE/"

# One shared policy for the landing, the app and the legal pages.
cp "$APP/tool/site_headers.txt" "$SITE/_headers"
echo "Site assembled at $SITE"
