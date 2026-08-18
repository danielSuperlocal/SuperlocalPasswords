#!/usr/bin/env sh
set -eu

ROOT="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)"
cd "$ROOT"

if [ -f .env ]; then
  echo ".env existiert bereits. Nichts geändert."
  exit 0
fi

if [ ! -f .env.example ]; then
  echo "Fehlt: .env.example" >&2
  exit 1
fi

PASSWORD="$(openssl rand -hex 24)"
SALT="$(openssl rand -hex 32)"

sed \
  -e "s/change-me-password/${PASSWORD}/g" \
  -e "s/change-me-salt/${SALT}/g" \
  .env.example > .env

chmod 600 .env
echo "Neue .env mit zufälligem Postgres-Passwort und SECURITY_SALT erzeugt."
echo "Als Nächstes: docker compose up -d"
