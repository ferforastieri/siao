#!/usr/bin/env bash
set -euo pipefail

# Workers Builds "Deploy command".
# Configure no painel Cloudflare (Workers & Pages > siao > Settings > Build):
#   Deploy command: bash tool/deploy.sh
#
# O passo de deploy do Workers Builds é o que recebe as credenciais da
# Cloudflare. Por isso as migrações do D1 rodam aqui, antes de publicar o
# Worker: se alguma migração falhar, o deploy é interrompido (fail closed).

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

if [[ "${WORKERS_CI_BRANCH:-main}" == "main" ]]; then
  npx wrangler d1 migrations apply siao --remote
fi

npx wrangler deploy
