#!/usr/bin/env sh
# Restore a backup created by scripts/backup.sh into the running stack.
# Usage: ./scripts/restore.sh [backups/YYYY-mm-ddTHH-MM-SSZ.tar.gz]
set -eu

ROOT="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)"
cd "$ROOT"

if [ ! -f .env ]; then
  echo "Fehlt: .env" >&2
  exit 1
fi

# shellcheck disable=SC1091
set -a
. ./.env
set +a

ARCHIVE="${1:-backups/latest.tar.gz}"
if [ ! -f "${ARCHIVE}" ]; then
  echo "Backup nicht gefunden: ${ARCHIVE}" >&2
  exit 1
fi

WORKDIR="$(mktemp -d)"
cleanup() { rm -rf "${WORKDIR}"; }
trap cleanup EXIT

tar -xzf "${ARCHIVE}" -C "${WORKDIR}"
SRC="$(find "${WORKDIR}" -mindepth 1 -maxdepth 1 -type d | head -n 1)"
if [ ! -f "${SRC}/database.sql" ]; then
  echo "Ungültiges Backup: database.sql fehlt." >&2
  exit 1
fi

echo "Stoppe Passbolt..."
docker compose stop passbolt

echo "Stelle Datenbank wieder her auf ${POSTGRES_HOST:-db}/${POSTGRES_DB}..."

# Never DROP DATABASE postgres (Supabase / shared instances). Recreate schema only.
if [ "${POSTGRES_DB}" = "postgres" ]; then
  docker compose exec -T backup \
    env \
      PGPASSWORD="${POSTGRES_PASSWORD}" \
      PGHOST="${POSTGRES_HOST:-db}" \
      PGPORT="${POSTGRES_PORT:-5432}" \
      PGUSER="${POSTGRES_USER}" \
      PGSSLMODE="${PGSSLMODE:-prefer}" \
    psql -v ON_ERROR_STOP=1 -d postgres <<SQL
DROP SCHEMA IF EXISTS ${POSTGRES_SCHEMA:-passbolt} CASCADE;
CREATE SCHEMA ${POSTGRES_SCHEMA:-passbolt};
SQL
else
  docker compose exec -T backup \
    env \
      PGPASSWORD="${POSTGRES_PASSWORD}" \
      PGHOST="${POSTGRES_HOST:-db}" \
      PGPORT="${POSTGRES_PORT:-5432}" \
      PGUSER="${POSTGRES_USER}" \
      PGSSLMODE="${PGSSLMODE:-prefer}" \
    psql -v ON_ERROR_STOP=1 -d postgres <<SQL
SELECT pg_terminate_backend(pid)
FROM pg_stat_activity
WHERE datname = '${POSTGRES_DB}' AND pid <> pg_backend_pid();
DROP DATABASE IF EXISTS ${POSTGRES_DB};
CREATE DATABASE ${POSTGRES_DB} OWNER ${POSTGRES_USER};
SQL
fi

docker compose exec -T backup \
  env \
    PGPASSWORD="${POSTGRES_PASSWORD}" \
    PGHOST="${POSTGRES_HOST:-db}" \
    PGPORT="${POSTGRES_PORT:-5432}" \
    PGUSER="${POSTGRES_USER}" \
    PGDATABASE="${POSTGRES_DB}" \
    PGSSLMODE="${PGSSLMODE:-prefer}" \
  psql -v ON_ERROR_STOP=1 -d "${POSTGRES_DB}" < "${SRC}/database.sql"

echo "Starte Passbolt, um Keys einzuspielen..."
docker compose up -d passbolt

if [ -d "${SRC}/gpg" ]; then
  echo "Stelle GPG-Serverkeys wieder her..."
  docker compose cp "${SRC}/gpg/." passbolt:/etc/passbolt/gpg/
  docker compose exec -T passbolt sh -c \
    'chown -R www-data:www-data /etc/passbolt/gpg && chmod 440 /etc/passbolt/gpg/serverkey*.asc 2>/dev/null || true'
fi

if [ -d "${SRC}/jwt" ]; then
  echo "Stelle JWT-Keys wieder her..."
  docker compose cp "${SRC}/jwt/." passbolt:/etc/passbolt/jwt/
  docker compose exec -T passbolt sh -c \
    'chown -R www-data:www-data /etc/passbolt/jwt && chmod 440 /etc/passbolt/jwt/* 2>/dev/null || true'
fi

docker compose restart passbolt
echo "Restore fertig. Healthcheck: ./scripts/health.sh"
