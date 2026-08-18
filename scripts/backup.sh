#!/usr/bin/env sh
# Creates one backup set: Postgres dump + Passbolt GPG keys + JWT keys.
# Official checklist: https://www.passbolt.com/docs/hosting/maintenance/backup/from-docker/
set -eu

BACKUP_DIR="${BACKUP_DIR:-/backups}"
RETENTION_DAYS="${BACKUP_RETENTION_DAYS:-14}"
TIMESTAMP="$(date -u +"%Y-%m-%dT%H-%M-%SZ")"
WORK="${BACKUP_DIR}/${TIMESTAMP}"

mkdir -p "${WORK}/gpg" "${WORK}/jwt"

export PGPASSWORD="${POSTGRES_PASSWORD:?POSTGRES_PASSWORD is required}"
export PGHOST="${POSTGRES_HOST:-db}"
export PGPORT="${POSTGRES_PORT:-5432}"
export PGUSER="${POSTGRES_USER:?POSTGRES_USER is required}"
export PGDATABASE="${POSTGRES_DB:?POSTGRES_DB is required}"
export PGSSLMODE="${PGSSLMODE:-prefer}"

echo "Dumping database ${PGDATABASE} on ${PGHOST}:${PGPORT}..."
# Dedicated local DB: full dump. Shared DB (e.g. Supabase postgres): passbolt schema only.
if [ "${PGDATABASE}" = "postgres" ]; then
  pg_dump --no-owner --no-acl --format=plain --schema="${POSTGRES_SCHEMA:-passbolt}" \
    > "${WORK}/database.sql"
else
  pg_dump --no-owner --no-acl --format=plain > "${WORK}/database.sql"
fi

if [ -d /etc/passbolt/gpg ]; then
  cp -a /etc/passbolt/gpg/. "${WORK}/gpg/" 2>/dev/null || true
fi
if [ -d /etc/passbolt/jwt ]; then
  cp -a /etc/passbolt/jwt/. "${WORK}/jwt/" 2>/dev/null || true
fi

cat > "${WORK}/meta.txt" <<EOF
created_at_utc=${TIMESTAMP}
postgres_host=${PGHOST}
postgres_db=${PGDATABASE}
postgres_user=${PGUSER}
contents=database.sql,gpg/,jwt/
note=User private OpenPGP keys are NOT included. Each user must keep their own recovery kit.
EOF

tar -C "${BACKUP_DIR}" -czf "${BACKUP_DIR}/${TIMESTAMP}.tar.gz" "${TIMESTAMP}"
rm -rf "${WORK}"

if command -v sha256sum >/dev/null 2>&1; then
  (cd "${BACKUP_DIR}" && sha256sum "${TIMESTAMP}.tar.gz" > "${TIMESTAMP}.tar.gz.sha256")
fi

chmod 600 "${BACKUP_DIR}/${TIMESTAMP}.tar.gz" || true
ln -sfn "${TIMESTAMP}.tar.gz" "${BACKUP_DIR}/latest.tar.gz"

echo "Wrote ${BACKUP_DIR}/${TIMESTAMP}.tar.gz"

if [ "${RETENTION_DAYS}" -gt 0 ] 2>/dev/null; then
  find "${BACKUP_DIR}" -maxdepth 1 -type f -name "*.tar.gz" ! -name "latest.tar.gz" -mtime "+${RETENTION_DAYS}" -delete
  find "${BACKUP_DIR}" -maxdepth 1 -type f -name "*.tar.gz.sha256" -mtime "+${RETENTION_DAYS}" -delete
fi
